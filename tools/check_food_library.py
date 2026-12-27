#!/usr/bin/env python3
"""Kiểm ngữ nghĩa thư viện món đã đóng gói (app/assets/food_library.db) so với công thức món Việt.

Chạy trong CI, không cần tải dữ liệu USDA:
  - Công thức chỉ "đã biết đường bổ sung" khi mọi nguyên liệu có lượng đều đã biết.
  - Công thức đã biết: lượng đường bổ sung mỗi 100 g bằng trung bình theo gam của nguyên liệu; chưa biết: cùng cách
    tính cho phần đã biết, không có phần nào thì không có dòng đường bổ sung.
  - Món có retinol thì có vitamin A tổng, không nhỏ hơn retinol.
  - Món tìm được luôn có số năng lượng; món thiếu có tên tiếng Việt thì có bản đủ số cùng tên để tìm.
  - Chỉ món có thể được thêm axit folic (21 CFR 172.345) mới ghi là chưa tách axit folic.
  - Chỉ món có thể được thêm niacin mới ghi là chưa tách niacin; mọi món có axit folic thêm vào đều mang dấu.
  - Tên khẩu phần USDA dạng "{số} {tên tiếng Việt} ({gam} g)", không còn NLEA, RACC.
"""
import json
import pathlib
import re
import sqlite3
import sys
import unicodedata

from food_coverage import nutrients_without_food_data

ROOT = pathlib.Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "app/assets/food_library.db"
RECIPES_PATH = ROOT / "tools/data/vn_recipes.json"
MANIFEST_PATH = ROOT / "app/assets/food_library_manifest.json"
PACK_PATH = ROOT / "packages/health_engine/assets/reference_pack.json"

errors: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def main() -> int:
    con = sqlite3.connect(f"file:{DB_PATH}?mode=ro", uri=True)
    recipes = json.loads(RECIPES_PATH.read_text(encoding="utf-8"))

    # Danh sách chất thiếu số liệu trong manifest khớp số đếm lại từ thư viện (đặc tả later-batch-1, mục 4).
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    pack = json.loads(PACK_PATH.read_text(encoding="utf-8"))
    sparse = nutrients_without_food_data(con, pack)
    if manifest.get("nutrientsWithoutFoodData") != sparse:
        err(f"manifest nutrientsWithoutFoodData={manifest.get('nutrientsWithoutFoodData')} nhưng đếm lại ra {sparse}")

    # Tên khẩu phần USDA là tiếng Việt kèm số gam, không còn chữ viết tắt kỹ thuật (rà soát UX 09/12/2026, U4).
    portion_re = re.compile(r"^\d+(?:,\d+)? .+ \(\d+(?:,\d)? g\)$")
    for pid, label in con.execute("SELECT id, label_vi FROM food_portions WHERE food_id LIKE 'usda:%'"):
        if not portion_re.match(label) or re.search(r"NLEA|RACC|NFS|serving|\bcup\b", label, re.IGNORECASE):
            err(f"{pid}: tên khẩu phần {label!r} chưa đúng dạng '{{số}} {{tên}} ({{gam}} g)'")

    def food(fid: str):
        return con.execute("SELECT added_sugar_known FROM foods WHERE id = ?", (fid,)).fetchone()

    def added_sugar(fid: str):
        row = con.execute(
            "SELECT amount FROM food_nutrients_per_100g WHERE food_id = ? AND nutrient_id = 'addedSugar'", (fid,)
        ).fetchone()
        return None if row is None else row[0]

    for rec in recipes:
        rid = f"recipe:{rec['slug']}"
        row = food(rid)
        if row is None:
            err(f"{rid}: không có trong thư viện")
            continue
        ings = [i for i in rec["ingredients"] if i["grams"] > 0]
        total = sum(i["grams"] for i in rec["ingredients"])
        known_ings = []
        all_known = True
        for i in ings:
            fr = food(f"usda:{i['fdcId']}")
            if fr is None:
                err(f"{rid}: thiếu nguyên liệu usda:{i['fdcId']}")
                all_known = False
                continue
            if fr[0] != 1:
                all_known = False
            if fr[0] == 1:
                known_ings.append(i)
        recipe_known = row[0] == 1
        if recipe_known != all_known:
            err(f"{rid}: added_sugar_known={row[0]} nhưng nguyên liệu {'đều' if all_known else 'không đều'} đã biết")
        got = added_sugar(rid)
        want = sum((added_sugar(f"usda:{i['fdcId']}") or 0.0) * i["grams"] / total for i in known_ings)
        if all_known or want > 0:
            if got is None or abs(got - want) > 1e-3:
                err(f"{rid}: đường bổ sung {got} g/100 g, mong {want:.5f}")
        elif got is not None:
            err(f"{rid}: không nguyên liệu nào rõ là có đường bổ sung nhưng vẫn có dòng {got} g/100 g")

    # Vitamin A tổng gồm cả retinol (kiểm toán 24/12/2026, D09); cho lệch 1 µg vì USDA làm tròn từng dòng.
    for fid, retinol, vit_a in con.execute(
        """
        SELECT r.food_id, r.amount,
          (SELECT v.amount FROM food_nutrients_per_100g v WHERE v.food_id = r.food_id AND v.nutrient_id = 'vitA')
        FROM food_nutrients_per_100g r WHERE r.nutrient_id = 'retinol' AND r.amount > 0
        """
    ):
        if vit_a is None or vit_a < retinol - 1:
            err(f"{fid}: retinol {retinol} µg/100 g nhưng vitamin A tổng {vit_a}")

    # Món ghi "chưa tách axit folic" (kiểm toán dinh dưỡng, mục 3; thử trên S24 27/12/2026): bột, bánh, mì, gạo, ngũ cốc.
    # Rau quả tươi, sữa, hạt, đậu và bột ghi "unenriched" không được thêm axit folic nên không mang dấu.
    def folate_unseparated(fid: str) -> bool:
        return con.execute("SELECT folate_unseparated FROM foods WHERE id = ?", (fid,)).fetchone() == (1,)

    for fid, name, want in (
        ("usda:2758993", "Bánh mì gối trắng", True),
        ("usda:789890", "Bột mì đa dụng, enriched", True),
        ("usda:2758998", "Mì Ý khô, enriched", True),
        ("usda:324317", "Onion rings, breaded", True),
        ("usda:321360", "Cà chua bi (sống)", False),
        ("usda:328637", "Phô mai cheddar", False),
        ("usda:748967", "Trứng gà (sống)", False),
        ("usda:2262072", "Bơ đậu phộng", False),
        ("usda:790214", "Flour, rice, white, unenriched", False),
    ):
        if folate_unseparated(fid) != want:
            err(f"{fid} ({name}): folate_unseparated phải là {int(want)}")
    unseparated = con.execute("SELECT count(*) FROM foods WHERE folate_unseparated = 1").fetchone()[0]
    if unseparated != 52:
        err(f"{unseparated} món chưa tách axit folic, mong 52: món mới thì xem có thuộc loại được thêm axit folic không")

    # Món ghi "Niacin tăng cường chưa tách riêng" (thử trên S24 27/12/2026): món có bột, gạo tăng cường hoặc thuộc loại hay
    # được thêm niacin (may_have_added_niacin trong build_food_library.py). Thịt, cá, rau quả, đậu phộng thì không.
    for fid, name, want in (
        ("usda:2758993", "Bánh mì gối trắng", True),
        ("usda:789890", "Bột mì đa dụng, enriched", True),
        ("usda:2708445", "Ngũ cốc ăn sáng", True),
        ("usda:2708101", "Thanh ngũ cốc granola", True),
        ("recipe:banh-mi-op-la", "Bánh mì ốp la", True),
        ("usda:321360", "Cà chua bi (sống)", False),
        ("usda:748967", "Trứng gà (sống)", False),
        ("usda:2262072", "Bơ đậu phộng", False),
        ("usda:790214", "Flour, rice, white, unenriched", False),
        ("recipe:pho-bo", "Phở bò", False),
    ):
        got = con.execute("SELECT niacin_fortified_unseparated FROM foods WHERE id = ?", (fid,)).fetchone()
        if got != (int(want),):
            err(f"{fid} ({name}): niacin_fortified_unseparated là {got}, phải là {int(want)}")
    missing = con.execute(
        """
        SELECT f.id FROM foods f WHERE f.niacin_fortified_unseparated = 0
          AND EXISTS (SELECT 1 FROM food_nutrients_per_100g n WHERE n.food_id = f.id AND n.nutrient_id = 'folicAcid')
          AND EXISTS (SELECT 1 FROM food_nutrients_per_100g n WHERE n.food_id = f.id AND n.nutrient_id = 'niacin')
        """
    ).fetchall()
    if missing:
        err(f"{len(missing)} món có axit folic thêm vào nhưng không ghi là chưa tách niacin, vd. {missing[:3]}")
    niacin_unseparated = con.execute("SELECT count(*) FROM foods WHERE niacin_fortified_unseparated = 1").fetchone()[0]
    if niacin_unseparated != 2674:
        err(f"{niacin_unseparated} món chưa tách niacin, mong 2674: món mới thì xem có thể được thêm niacin không")

    # Cồn (đặc tả ruou-bia-nang-luong): năng lượng của đạm, béo, carb, cồn khớp calo của món, lệch không quá 10%.
    factors = pack["energyPerGram"]
    alcohol_foods = con.execute(
        """
        SELECT food_id, unit, amount,
          (SELECT e.amount FROM food_nutrients_per_100g e WHERE e.food_id = a.food_id AND e.nutrient_id = 'energyKcal')
        FROM food_nutrients_per_100g a WHERE nutrient_id = 'alcohol'
        """
    ).fetchall()
    if len(alcohol_foods) != 108:
        err(f"{len(alcohol_foods)} món có cồn, mong 108 (USDA, chất 1018 lớn hơn 0)")
    for fid, unit, grams, kcal in alcohol_foods:
        parts = dict(con.execute(
            "SELECT nutrient_id, amount FROM food_nutrients_per_100g WHERE food_id = ? "
            "AND nutrient_id IN ('protein', 'fat', 'carbohydrate')", (fid,)
        ))
        total = grams * factors["alcohol"] + sum(v * factors[k] for k, v in parts.items())
        if unit != "g" or grams <= 0 or kcal is None or abs(total - kcal) > 0.1 * kcal:
            err(f"{fid}: cồn {grams} {unit}, bốn phần cộng ra {total:.1f} kcal nhưng món ghi {kcal}")
    beer = dict((r[0], r[2]) for r in alcohol_foods).get("usda:2710616")
    if beer != 3.9:
        err(f"usda:2710616 (Bia): cồn {beer} g/100 g, mong 3,9 (USDA)")

    # Năng lượng (rà soát chất lượng 08/12/2026, mục 2): 0 kcal nguồn ghi rõ có dòng số 0; nguồn không có số thì không
    # có dòng (app hiện "chưa rõ"). Công thức có năng lượng khi và chỉ khi mọi nguyên liệu có lượng đều có.
    def energy(fid: str):
        row = con.execute(
            "SELECT amount FROM food_nutrients_per_100g WHERE food_id = ? AND nutrient_id = 'energyKcal'", (fid,)
        ).fetchone()
        return None if row is None else row[0]

    if energy("usda:2710707") != 0:  # Water, tap (FNDDS): nguồn ghi 0 kcal
        err(f"usda:2710707 (nước máy): năng lượng {energy('usda:2710707')}, mong 0 (nguồn ghi rõ)")
    if energy("usda:748608") is not None:  # Oil, olive, extra virgin (Foundation): nguồn không có số năng lượng
        err("usda:748608 (dầu ô liu): nguồn không có số năng lượng nhưng thư viện có dòng")
    if energy("usda:746775") != 0:  # Salt, table, iodized: lấy 0 kcal của Salt, table (ZERO_ENERGY_FROM)
        err(f"usda:746775 (muối i-ốt): năng lượng {energy('usda:746775')}, mong 0 như muối ăn usda:173468")
    # Chỉ mục tìm gồm đúng những món có số năng lượng (kiểm toán 24/12/2026, D10). Bảng *_docsize có một dòng cho mỗi món
    # đã đưa vào chỉ mục; đọc thẳng bảng FTS5 thì ra mọi món vì nội dung lấy từ `foods`.
    has_energy = "SELECT f.rowid FROM foods f JOIN food_nutrients_per_100g n ON n.food_id = f.id AND n.nutrient_id = 'energyKcal'"
    for table in ("foods_fts", "foods_fts_vi"):
        for fid, name in con.execute(
            f"SELECT id, name_vi FROM foods WHERE (rowid IN (SELECT id FROM {table}_docsize)) != (rowid IN ({has_energy}))"
        ):
            err(f"{table}: {fid} ({name}) {'không có' if energy(fid) is None else 'có'} số năng lượng nhưng chỉ mục ngược lại")
    for rec in recipes:
        rid = f"recipe:{rec['slug']}"
        all_energy = all(energy(f"usda:{i['fdcId']}") is not None for i in rec["ingredients"] if i["grams"] > 0)
        if (energy(rid) is not None) != all_energy:
            err(f"{rid}: năng lượng {energy(rid)} nhưng nguyên liệu {'đều' if all_energy else 'không đều'} có số")

    # Cơm trắng (rà soát chất lượng 08/12/2026, mục 4): dùng cơm nấu không muối; bát 150 g dưới 10 mg natri.
    row = con.execute(
        "SELECT amount FROM food_nutrients_per_100g WHERE food_id = 'recipe:com-trang' AND nutrient_id = 'sodium'"
    ).fetchone()
    if row is None or row[0] * 1.5 >= 10:
        err(f"recipe:com-trang: natri {None if row is None else row[0]} mg/100 g, mong cơm nấu không muối")
    for rec in recipes:
        if any(i["fdcId"] == 168935 for i in rec["ingredients"]):
            err(f"recipe:{rec['slug']}: dùng usda:168935 (cơm nấu có muối)")

    check_recipe_ingredients(con, recipes)
    n_vi, n_cases = check_vi_names(con)

    if errors:
        print("THƯ VIỆN MÓN LỖI:")
        for e in errors:
            print("  -", e)
        return 1
    known = sum(1 for r in recipes if food(f"recipe:{r['slug']}")[0] == 1)
    print(f"Thư viện món OK: {len(recipes)} công thức, {known} đã biết đường bổ sung")
    print(f"Tên tiếng Việt OK: {n_vi} món, {n_cases} truy vấn tiếng Việt ra đúng món trong {TOP_N} kết quả đầu")
    return 0


def check_recipe_ingredients(con: sqlite3.Connection, recipes: list[dict]) -> None:
    """Nguyên liệu món mẫu để chép sang Món nhà nấu (đặc tả docs/specs/home-recipe-from-template.md)."""
    rows: dict[str, list[tuple[int, str, float]]] = {}
    for fid, pos, ing, grams in con.execute(
        "SELECT food_id, position, ingredient_id, grams FROM recipe_ingredients ORDER BY food_id, position"
    ):
        rows.setdefault(fid, []).append((pos, ing, grams))
    want_ids = {f"recipe:{r['slug']}" for r in recipes}
    for extra in sorted(set(rows) - want_ids):
        err(f"recipe_ingredients: {extra} không phải món mẫu")
    for rec in recipes:
        rid = f"recipe:{rec['slug']}"
        got = rows.get(rid, [])
        want = [(pos, f"usda:{i['fdcId']}", float(i["grams"])) for pos, i in enumerate(rec["ingredients"])]
        if got != want:
            err(f"{rid}: recipe_ingredients {got} khác vn_recipes.json {want}")
            continue
        for _, ing, grams in got:
            if grams <= 0:
                err(f"{rid}: nguyên liệu {ing} có {grams} g (Món nhà nấu cần > 0)")
            if con.execute("SELECT 1 FROM foods WHERE id = ?", (ing,)).fetchone() is None:
                err(f"{rid}: nguyên liệu {ing} không có trong foods")
        total = sum(g for _, _, g in got)
        default = con.execute(
            "SELECT p.grams FROM foods f JOIN food_portions p ON p.id = f.default_portion_id WHERE f.id = ?", (rid,)
        ).fetchone()
        if default is None or abs(default[0] - total) > 1e-6:
            err(f"{rid}: tổng {total} g nguyên liệu khác khẩu phần mặc định {None if default is None else default[0]} g")
        # Số mỗi 100 g tính lại từ bảng nguyên liệu khớp số của món mẫu (chép sang Món nhà nấu, chia 1 phần, ra cùng số).
        acc: dict[tuple, float] = {}
        for _, ing, grams in got:
            for nid, src, form, unit, amt in con.execute(
                "SELECT nutrient_id, source, form, unit, amount FROM food_nutrients_per_100g WHERE food_id = ?", (ing,)
            ):
                key = (nid, src, form, unit)
                acc[key] = acc.get(key, 0.0) + amt * grams / total
        stored = {
            (nid, src, form, unit): amt
            for nid, src, form, unit, amt in con.execute(
                "SELECT nutrient_id, source, form, unit, amount FROM food_nutrients_per_100g WHERE food_id = ?", (rid,)
            )
        }
        for key, amt in stored.items():
            if key[0] == "addedSugar" and key not in acc and amt == 0:
                continue  # mọi nguyên liệu đã biết, không có đường thêm: món ghi rõ 0 g
            if abs(acc.get(key, 0.0) - amt) > 1e-4 + 1e-6 * abs(amt):
                err(f"{rid}: {key} món mẫu {amt}, tính lại từ nguyên liệu {acc.get(key)}")
        for key in acc:
            if key not in stored and key[0] not in ("addedSugar", "energyKcal"):
                err(f"{rid}: {key} có ở nguyên liệu nhưng món mẫu không có")


# Tên tiếng Việt (đặc tả docs/specs/food-names-vi.md).
VI_NAMES_PATH = ROOT / "tools/data/vi_food_names.json"
VI_SEARCH_CASES_PATH = ROOT / "tools/data/vi_search_cases.json"
MIN_VI_NAMES = 500
TOP_N = 5
VI_GROUPS = {
    "tinh-bot", "thit", "ca-hai-san", "trung-sua", "dau-hat", "rau-cu", "trai-cay", "gia-vi", "dau-mo", "do-uong",
    "banh-keo",
}

# Cùng cách tìm ba tầng với SqliteFoodLibraryRepository.search (packages/food_library; đặc tả
# docs/specs/food-search-exact-word.md): khớp trọn từ đúng dấu, rồi trọn từ không dấu, rồi đầu từ không dấu.
TIER_SQL = """
SELECT f.id FROM {table} JOIN foods f ON f.rowid = {table}.rowid
WHERE {table} MATCH ?
ORDER BY (f.kind = 'recipe') DESC, bm25({table}, {weights}), length(f.name_vi)
LIMIT ?
"""
FTS_WEIGHTS = {"foods_fts": "10.0, 5.0, 8.0, 3.0", "foods_fts_vi": "10.0, 5.0"}


def accented_tokens(text: str) -> list[str] | None:
    """Từ có dấu như bàn phím gửi vào (chữ thường); None nếu không có từ nào mang dấu hoặc có dấu tổ hợp rời."""
    tokens: list[str] = []
    cur = ""
    for ch in text.lower():
        if unicodedata.category(ch) == "Mn":
            return None
        if search_ascii(ch):
            cur += ch
        else:
            if cur:
                tokens.append(cur)
            cur = ""
    if cur:
        tokens.append(cur)
    if not any(search_ascii(t) != t for t in tokens):
        return None
    return tokens


def tiered_search(con: sqlite3.Connection, q: str, limit: int) -> list[str]:
    ascii_tokens = [t for t in search_ascii(q).split(" ") if t]
    if not ascii_tokens:
        return []
    tiers = []
    vi = accented_tokens(q)
    if vi:
        tiers.append(("foods_fts_vi", " ".join(f'"{t}"' for t in vi)))
    tiers.append(("foods_fts", " ".join(f'"{t}"' for t in ascii_tokens)))
    tiers.append(("foods_fts", " ".join(f'"{t}"*' for t in ascii_tokens)))
    ids: list[str] = []
    for table, match in tiers:
        if len(ids) >= limit:
            break
        sql = TIER_SQL.format(table=table, weights=FTS_WEIGHTS[table])
        for (fid,) in con.execute(sql, (match, limit)):
            if fid not in ids:
                ids.append(fid)
    return ids[:limit]


def search_ascii(text: str) -> str:
    """Bỏ dấu tiếng Việt, chữ thường, chỉ giữ chữ và số (như norm_ascii của build_food_library và normalizeSearchAscii)."""
    s = unicodedata.normalize("NFKD", (text or "").replace("đ", "d").replace("Đ", "D").lower())
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    return " ".join(re.findall(r"[a-z0-9]+", s))


def check_vi_names(con: sqlite3.Connection) -> tuple[int, int]:
    entries = json.loads(VI_NAMES_PATH.read_text(encoding="utf-8"))
    if len(entries) < MIN_VI_NAMES:
        err(f"vi_food_names.json: {len(entries)} món, cần ít nhất {MIN_VI_NAMES}")
    seen_ids: set[int] = set()
    seen_names: dict[str, int] = {}
    hidden: dict[int, str] = {}  # món thiếu năng lượng: không tìm được, giữ tên cho món nhà nấu đã lưu
    for e in entries:
        fid = e["fdcId"]
        if fid in seen_ids:
            err(f"vi_food_names.json: fdcId {fid} lặp")
        seen_ids.add(fid)
        if e["group"] not in VI_GROUPS:
            err(f"usda:{fid}: nhóm {e['group']!r} không có trong danh sách")
        if not e["name"].strip() or any(not a.strip() for a in e["aliases"]):
            err(f"usda:{fid}: tên hoặc một tên gọi khác rỗng")
        key = search_ascii(e["name"])
        if con.execute(
            "SELECT 1 FROM food_nutrients_per_100g WHERE food_id = ? AND nutrient_id = 'energyKcal'", (f"usda:{fid}",)
        ).fetchone():
            if key in seen_names:
                err(f"usda:{fid}: tên {e['name']!r} trùng với usda:{seen_names[key]} (sau khi bỏ dấu)")
            seen_names[key] = fid
        else:
            hidden[fid] = e["name"]
        row = con.execute("SELECT name_vi, name_en, aliases_vi FROM foods WHERE id = ?", (f"usda:{fid}",)).fetchone()
        if row is None:
            err(f"usda:{fid}: có trong vi_food_names.json nhưng không có trong thư viện")
        elif row[0] != e["name"] or row[1] != e["usda"] or row[2] != ("; ".join(e["aliases"]) or None):
            err(f"usda:{fid}: thư viện ghi {row!r}, tệp tên ghi {(e['name'], e['usda'])!r}; chạy lại build_food_library.py")

    for fid, name in hidden.items():
        if search_ascii(name) not in seen_names:
            err(f"usda:{fid}: {name!r} thiếu năng lượng nên không tìm được, và không có bản đủ số nào cùng tên")

    cases = json.loads(VI_SEARCH_CASES_PATH.read_text(encoding="utf-8"))
    for c in cases:
        ids = tiered_search(con, c["q"], TOP_N)
        if c["expect"] not in ids:
            err(f"tìm {c['q']!r}: {c['expect']} không nằm trong {TOP_N} kết quả đầu ({ids})")
    return len(entries), len(cases)


if __name__ == "__main__":
    sys.exit(main())
