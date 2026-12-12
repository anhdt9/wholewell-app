#!/usr/bin/env python3
"""Kiểm ngữ nghĩa thư viện món đã đóng gói (app/assets/food_library.db) so với công thức món Việt.

Chạy trong CI, không cần tải dữ liệu USDA:
  - Công thức chỉ "đã biết đường bổ sung" khi mọi nguyên liệu có lượng đều đã biết.
  - Công thức đã biết: lượng đường bổ sung mỗi 100 g bằng trung bình theo gam của nguyên liệu; chưa biết: không có dòng
    đường bổ sung (không ghi tổng dở).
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
            known_ings.append(i)
        recipe_known = row[0] == 1
        if recipe_known != all_known:
            err(f"{rid}: added_sugar_known={row[0]} nhưng nguyên liệu {'đều' if all_known else 'không đều'} đã biết")
        got = added_sugar(rid)
        if all_known:
            want = sum((added_sugar(f"usda:{i['fdcId']}") or 0.0) * i["grams"] / total for i in known_ings)
            if got is None or abs(got - want) > 1e-3:
                err(f"{rid}: đường bổ sung {got} g/100 g, mong {want:.5f}")
        elif got is not None:
            err(f"{rid}: chưa rõ đường bổ sung nhưng vẫn có dòng {got} g/100 g")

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
        if key in seen_names:
            err(f"usda:{fid}: tên {e['name']!r} trùng với usda:{seen_names[key]} (sau khi bỏ dấu)")
        seen_names[key] = fid
        row = con.execute("SELECT name_vi, name_en, aliases_vi FROM foods WHERE id = ?", (f"usda:{fid}",)).fetchone()
        if row is None:
            err(f"usda:{fid}: có trong vi_food_names.json nhưng không có trong thư viện")
        elif row[0] != e["name"] or row[1] != e["usda"] or row[2] != ("; ".join(e["aliases"]) or None):
            err(f"usda:{fid}: thư viện ghi {row!r}, tệp tên ghi {(e['name'], e['usda'])!r}; chạy lại build_food_library.py")

    cases = json.loads(VI_SEARCH_CASES_PATH.read_text(encoding="utf-8"))
    for c in cases:
        ids = tiered_search(con, c["q"], TOP_N)
        if c["expect"] not in ids:
            err(f"tìm {c['q']!r}: {c['expect']} không nằm trong {TOP_N} kết quả đầu ({ids})")
    return len(entries), len(cases)


if __name__ == "__main__":
    sys.exit(main())
