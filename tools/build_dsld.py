#!/usr/bin/env python3
"""Đóng gói cơ sở dữ liệu NIH DSLD (chỉ On Market + có mã vạch hợp lệ) thành SQLite chỉ đọc nén gzip.

Chạy: python tools/build_dsld.py
  (hoặc python tools/build_dsld.py --forms-only: không cần CSV, lấy thư viện đang đóng gói, chuyển sang lược đồ gọn nếu
  còn lược đồ cũ, rồi điền lại mọi thứ lấy từ JSON)

Lược đồ gọn (đặc tả docs/specs/dsld-slim.md): `facts.category`, `facts.dv_group` lưu mã số trỏ tới bảng `categories`,
`dv_groups`; không có `facts.dv_percent` (app không đọc). Số lượng tịnh lưu gọn: `products.net_qty` (số) và
`products.net_unit_id` trỏ tới bảng `net_units` (đặc tả ux-thao-tac-2026-12-18, mục 6: điền sẵn số viên của hộp đầu).
Cấp của hàng (`facts.level`) và khẩu phần mà lượng tính theo (`facts.serving_id`, `products.amount_serving_id`, trỏ tới
bảng `servings`): đặc tả dsld-library, mục 1, 6. App cần hai thứ này để không cộng một chất hai lần, không lấy lượng của 3
viên làm lượng của 1 viên.
Dòng nhãn chỉ ghi % giá trị hằng ngày, không ghi lượng: bảng `fact_percents` giữ số % đó (đặc tả
dong-nhan-khong-ghi-luong), để app báo là chất này không được tính. Dòng có lượng thì không giữ %.
Đầu vào:
  - tools/.cache/dsld/csv/DSLD-full-database-CSV/*.csv
  - tools/.cache/dsld/json/DSLD-full-database-JSON.zip (bản JSON đầy đủ cùng đợt phát hành): những gì CSV không ghi.
    Dạng trên nhãn của từng dòng (`ingredientRows[].forms[].name`, kể cả dòng con), đặc tả label-reading-accuracy mục 3;
    dòng vitamin A, E lấy thêm phần nhãn ghi mà tên dạng bỏ mất (`forms[].percent`, `notes`, `description`), đặc tả
    dsld-library mục 5. Hàng con (`nestedRows`), cột khẩu phần (`servingSizes`, `quantity[].servingSize…`), số lượng
    tịnh (`netContents`), % giá trị hằng ngày của dòng không ghi lượng (`dailyValueTargetGroup[].percent`)
Đầu ra:
  - app/assets/dsld_library.db.gz
  - app/assets/dsld_library_manifest.json
"""
import csv
import gzip
import hashlib
import json
import pathlib
import re
import sqlite3
import sys
import zipfile
from decimal import Decimal
from typing import NamedTuple

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE_DSLD = pathlib.Path(__file__).resolve().parent / ".cache" / "dsld"
CSV_DIR = CACHE_DSLD / "csv" / "DSLD-full-database-CSV"
JSON_ZIP = CACHE_DSLD / "json" / "DSLD-full-database-JSON.zip"
TMP_DB = CACHE_DSLD / "dsld_library.db"
OUT_GZ = ROOT / "app/assets/dsld_library.db.gz"
OUT_MANIFEST = ROOT / "app/assets/dsld_library_manifest.json"

LIBRARY_VERSION = "2026.01.16-7"
DSLD_RELEASE = (
    "NIH DSLD Bulk CSV 2026-01-16 (On Market + Valid Barcode); "
    "forms, row levels, serving columns, net contents and percent-only rows from Bulk JSON 2026-01-16"
)
BUILT_AT = "2026-12-29"


def sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def normalize_barcode(raw: str) -> str:
    return re.sub(r"\D", "", raw.strip())


def _norm_name(name: str) -> str:
    """Tên dòng để ghép CSV với JSON: CSV đổi dấu phẩy thành ";" và nháy kép thành nháy đơn."""
    return re.sub(r"\s+", " ", name.replace(";", ",").replace('"', "'")).strip().lower()


def _flat_rows(rows: list, level: int = 0) -> list[tuple[dict, int]]:
    """Hàng của nhãn kèm cấp, hàng con ngay sau hàng cha như trên nhãn."""
    out = []
    for r in rows or []:
        out.append((r, level))
        out.extend(_flat_rows(r.get("nestedRows") or [], level + 1))
    return out


def _form_text(row: dict) -> str:
    """Các dạng của một dòng, đúng chữ DSLD, nối bằng dấu phẩy theo thứ tự trên nhãn; bỏ tên trùng.

    Vitamin A, E: app dùng chữ này để biết phần nào tính vào giới hạn an toàn, nên giữ cả phần nhãn ghi mà tên dạng bỏ
    mất (đặc tả dsld-library, mục 5)."""
    names: list[str] = []
    percents: list[float | None] = []
    for f in row.get("forms") or []:
        name = re.sub(r"\s+", " ", (f.get("name") or "")).strip()
        if name and name not in names:
            names.append(name)
            percents.append(f.get("percent"))
    label = re.sub(r"\s+", " ", f"{row.get('notes') or ''} {row.get('description') or ''}").strip()
    nutrient = _norm_name(row.get("name") or "")
    if re.match(r"vitamin a\b", nutrient):
        names = _vitamin_a_forms(names, percents, label)
    elif re.match(r"vitamin e\b", nutrient):
        names = _vitamin_e_forms(names, label)
    return ", ".join(names)


_CAROTENE_RE = re.compile(r"caroten|betatene", re.I)
_RETINOL_RE = re.compile(
    r"\b(?:retinyl|vitamin a) (?:palmitate|acetate)\b|\bretinol\b(?! activity)|\b(?:cod|fish) liver oil\b", re.I
)
_SHARE_RE = re.compile(r"(\d+(?:\.\d+)?) ?%")

# Dạng mở đầu bằng chữ nối, vd. "Vitamin A (Form: and Beta Carotene)": beta-caroten là phần thêm vào vitamin A.
_ADDED_FORM_RE = re.compile(r"^[^(]*\(Form: (?:and|plus|&|\+) ", re.I)


def _vitamin_a_forms(names: list[str], percents: list[float | None], label: str) -> list[str]:
    """Beta-caroten không tính vào giới hạn an toàn, còn retinol thì có. Tên dạng của DSLD chỉ nêu "Beta-Carotene" cả
    khi nhãn ghi "29% as Beta-Carotene" hay "Beta-Carotene (…, and Vitamin A Acetate)": giữ số phần trăm và nguồn
    retinol đó. Nhãn ghi 100% hay không ghi phần trăm thì giữ nguyên tên."""
    if not any(_CAROTENE_RE.search(n) for n in names) or any(_RETINOL_RE.search(n) for n in names):
        return names
    out = [f"{p:g}% {n}" if p is not None and p != 100 else n for n, p in zip(names, percents)]
    share = next((s for s in _SHARE_RE.findall(label) if float(s) != 100), None)
    if out == names and share is not None:
        at = next(i for i, n in enumerate(names) if _CAROTENE_RE.search(n))
        out[at] = f"{share}% {names[at]}"
    if _ADDED_FORM_RE.search(label):
        out[0] = f"Vitamin A and {out[0]}"
    retinol = _RETINOL_RE.search(label)
    if retinol:
        out.append(retinol[0])
    return out


_D_ALPHA_RE = re.compile(r"\bd[ -]?alpha", re.I)
_DL_ALPHA_RE = re.compile(r"\bdl[ -]?alpha[ -]tocopher(?:ol|yl(?: acetate| succinate)?)", re.I)


def _vitamin_e_forms(names: list[str], label: str) -> list[str]:
    """Vài dòng DSLD ghi tên dạng "D-Alpha" (tự nhiên) mà chữ chép từ nhãn là "DL-Alpha" (tổng hợp, tính vào giới hạn
    nhiều hơn): theo chữ trên nhãn."""
    synthetic = _DL_ALPHA_RE.search(label)
    if not synthetic or not any(_D_ALPHA_RE.search(n) for n in names) or any(re.match(r"dl\b", n, re.I) for n in names):
        return names
    return [synthetic[0]] + [n for n in names if not _D_ALPHA_RE.search(n)]


class LabelFact(NamedTuple):
    """Một dòng của CSV dựng lại từ JSON: một hàng của nhãn, một lượng (cột khẩu phần), một nhóm giá trị hằng ngày."""

    key: tuple[str, str, str, str]  # tên, lượng, đơn vị, nhóm: để ghép với dòng CSV
    form: str
    place: int  # thứ tự của hàng trên nhãn
    level: int  # cấp của hàng: 0 là hàng chính, từ 1 là hàng con
    serving: str  # khẩu phần của lượng này khi bảng có nhiều cột; rỗng khi chỉ có một
    percent: str  # % giá trị hằng ngày của dòng không ghi lượng, vd. "8", "<2"; rỗng khi có lượng hay ghi 0%


def _number(value: float) -> str:
    """Số như CSV ghi, không dạng mũ: 4.9e-05 thành "0.000049"."""
    return str(int(value)) if value == int(value) else format(Decimal(repr(float(value))), "f")


def _percent_only(quantity: dict, group: dict) -> str:
    """% giá trị hằng ngày mà nhãn ghi thay cho lượng ("Calcium 8%"). 0% là không có chất đó."""
    percent = group.get("percent")
    if quantity.get("quantity") or not percent or percent < 0:
        return ""
    return f"{(group.get('operator') or '').rstrip('=')}{_number(percent)}"


def _amount_key(amount: str) -> str:
    """CSV ghi lẫn "0.5" và ".5"."""
    return re.sub(r"(?<!\d)0(?=\.)", "", amount.strip())


def _csv_text(text: str) -> str:
    """Chữ của JSON như CSV ghi: dấu phẩy thành ";", nháy kép thành nháy đơn."""
    return re.sub(r"\s+", " ", text.replace(",", ";").replace('"', "'")).strip()


def _serving_text(serving: dict) -> str:
    """Một khẩu phần như cột "Serving Size" của CSV, vd. "1 Scoop(s) [30 g]"."""
    unit = serving.get("unit") or ""
    if serving.get("minQuantity") is None or unit in ("", "Not Present"):
        return ""
    notes = (serving.get("notes") or "").strip()
    return _csv_text(f"{_number(serving['minQuantity'])} {unit}" + (f" [{notes}]" if notes else ""))


_UNIT_KINDS = [
    ("viên", re.compile(r"cap(?!ful)|tab|softgel|soft-gel|gumm|lozenge|pill|chew|wafer", re.I)),
    ("gói", re.compile(r"pack|stick|sachet", re.I)),
    ("g", re.compile(r"^g(?:ram)?s?(?:\(s\))?$", re.I)),
    ("ml", re.compile(r"^(?:ml|milliliter)", re.I)),
    ("mg", re.compile(r"^mc?g$", re.I)),
    ("giọt", re.compile(r"^drops?(?:\(s\))?$", re.I)),
]


def _unit_kind(unit: str | None) -> str | None:
    return next((kind for kind, pattern in _UNIT_KINDS if pattern.search(unit or "")), None)


def _serving_by_container(label: dict, unit: str) -> float | None:
    """Cỡ một khẩu phần tính từ hộp: số lượng tịnh chia số khẩu phần mỗi hộp. None khi không cùng loại đơn vị."""
    kind = _unit_kind(unit)
    try:
        servings = float(label.get("servingsPerContainer") or 0)
    except ValueError:
        return None
    if kind is None or servings <= 0:
        return None
    for net in label.get("netContents") or []:
        if net.get("quantity") and _unit_kind(net.get("unit")) == kind:
            return net["quantity"] / servings
    return None


def _is_other_count(label: dict, serving: dict, size: float) -> bool:
    """DSLD gõ vào ô cỡ một con số khác: số khẩu phần mỗi hộp, hay số muỗng, số viên của khẩu phần ghi theo gam."""
    printed = [s.get("minQuantity") for s in label.get("servingSizes") or [] if s.get("unit") == serving.get("unit")]
    if size in (*printed, serving.get("maxQuantity")):
        return False
    if _number(size) == label.get("servingsPerContainer"):
        return True
    pieces = rf"(?<![\d.,/]){re.escape(_number(size))} +(?!(?:g|grams?|m[lg]|mcg|milliliters?)\b)[a-z]"
    return _unit_kind(serving.get("unit")) in ("g", "ml", "mg") and (
        size == 1 or bool(re.search(pieces, serving.get("notes") or "", re.I))
    )


def _counted_sizes(label: dict, serving: dict, size: float | None) -> list[float | None]:
    """Cỡ khẩu phần mà các lượng trong bảng tính theo; hai số khi không biết là số nào.

    Nhãn ghi "uống 1-3 viên", bảng ghi lượng của 3 viên: cột "Serving Size" của CSV chỉ có "1 Tablet(s)" ([serving]),
    còn DSLD ghi 3 cạnh mỗi lượng ([size]). Trong khoảng 8.200 nhãn hai số khác nhau mà kiểm được bằng hộp (60 viên, 20
    khẩu phần thì mỗi khẩu phần 3 viên), 96% đúng theo [size]."""
    first, last = serving.get("minQuantity"), serving.get("maxQuantity")
    usable = size if size and not _is_other_count(label, serving, size) else None
    others = [s.get("minQuantity") for s in label.get("servingSizes") or [] if s.get("unit") == serving.get("unit")]
    container = _serving_by_container(label, serving.get("unit") or "")
    if container is not None:
        sizes = [s for s in (size, first, last, *others) if s]
        nearest = min(sizes, key=lambda s: abs(container - s) / s, default=None)
        if nearest and abs(container - nearest) <= 0.08 * nearest:
            return [nearest] if nearest in (size, first) else [usable or first, nearest]
    if usable == 1 and 1 not in (first, last):  # DSLD hay để 1 khi không ghi cỡ
        return [1, first]
    return [usable or first]


def _amount_servings(label: dict, rows: list[tuple[dict, int]]) -> tuple[str, dict[tuple, str]]:
    """Khẩu phần mà các lượng tính theo: (của cả bảng, theo cột). Bảng một cột thì dict rỗng; chữ rỗng là như cột
    "Serving Size" hoặc không biết."""
    servings = {s.get("order"): s for s in label.get("servingSizes") or [] if _serving_text(s)}
    columns = {
        (q.get("servingSizeOrder"), q.get("servingSizeQuantity") or None): q.get("servingSizeUnit") or ""
        for row, _ in rows
        for q in row.get("quantity") or []
    }
    if len(columns) > 1:
        return "", _column_servings(label, servings, columns)
    for (order, size), unit in columns.items():
        if serving := servings.get(order):
            sizes = _counted_sizes(label, serving, size)
            others = [s for o, s in servings.items() if o != order]
            # Các khẩu phần khác trên nhãn ghi cùng lượng đó theo đơn vị khác ("1 Tablespoon(s); 7 g"): giữ cả.
            if sizes == [serving["minQuantity"]] and all(s["unit"] != serving["unit"] for s in others):
                return "", {}
            texts = [_sized_serving(serving, s, unit) for s in sizes]
            # DSLD gộp hai cột làm một ("1 viên cho trẻ 2-3 tuổi; 2 viên từ 4 tuổi" mà mỗi hàng ghi hai lượng): không
            # biết lượng nào của khẩu phần nào.
            if any(len({(q.get("quantity"), q.get("unit")) for q in row.get("quantity") or []}) > 1 for row, _ in rows):
                texts += [_serving_text(s) for s in others if s["minQuantity"] not in sizes]
            printed = [_serving_text(s) for s in servings.values()]
            return "" if texts == printed else "; ".join(texts), {}
    return "", {}


def _sized_serving(serving: dict | None, size: float | None, unit: str) -> str:
    """Khẩu phần [serving] của nhãn, hay cỡ khác [size] [unit] mà các lượng tính theo."""
    if serving and size in (None, serving["minQuantity"]):
        return _serving_text(serving)
    return _csv_text(f"{_number(size)} {unit}") if size else ""


def _column_servings(label: dict, servings: dict[int, dict], columns: dict[tuple, str]) -> dict[tuple, str]:
    """Khẩu phần của từng cột: theo cỡ DSLD ghi cạnh lượng. Nhãn có khẩu phần riêng cho từng cột mà cỡ đó không phân
    biệt được các cột, hay là con số khác, thì theo khẩu phần cùng thứ tự."""
    own = {key: servings[key[0]] for key in columns if key[0] in servings}
    if len({order for order, _ in own}) < len(columns):  # các cột chung một khẩu phần trên nhãn, chỉ khác cỡ
        by_size = {s["minQuantity"]: s for s in reversed(servings.values())}
        sizes = {key: key[1] for key in columns}
        # Khẩu phần "12.5 Gram(s)" mà cỡ các cột là 1 và 2: số muỗng, mỗi muỗng 12,5 g.
        if all(key in own and key[1] and _is_other_count(label, own[key], key[1]) for key in columns):
            sizes = {key: key[1] * own[key]["minQuantity"] for key in columns}
        # Vài hàng thiếu cỡ không phải cột riêng.
        return {key: _sized_serving(by_size.get(s), s, columns[key]) if s else "" for key, s in sizes.items()}
    one_size = len({size for _, size in columns}) == 1
    by_order = any(
        (size and _is_other_count(label, serving, size))
        or (one_size and size not in (serving["minQuantity"], serving.get("maxQuantity")))
        for (_, size), serving in own.items()
    )
    return {key: _sized_serving(own[key], None if by_order else key[1], unit) for key, unit in columns.items()}


def _label_facts(label: dict) -> tuple[list[LabelFact], str]:
    """Các dòng mà CSV ghi cho nhãn này, đúng thứ tự, và khẩu phần chung của bảng."""
    rows = _flat_rows(label.get("ingredientRows") or [])
    of_table, by_column = _amount_servings(label, rows)
    facts = []
    for row, level in rows:
        name, form = _norm_name(row.get("name") or ""), _form_text(row)
        for q in row.get("quantity") or [{}]:
            unit = q.get("unit") or ""
            amount = q.get("quantity")
            sign = (q.get("operator") or "").rstrip("=")  # CSV ghi ">=" thành ">"
            amount_text = f"{sign}{_number(amount)}" if amount else ""
            serving = by_column.get((q.get("servingSizeOrder"), q.get("servingSizeQuantity") or None), "")
            for group in q.get("dailyValueTargetGroup") or [{}]:
                key = (
                    name,
                    _amount_key(amount_text),
                    "" if unit in ("NP", "Not Present") else unit,
                    group.get("name") or "",
                )
                facts.append(LabelFact(key, form, row["order"], level, serving, _percent_only(q, group)))
    return facts, of_table


def add_label_details(conn: sqlite3.Connection, *, csv_order: bool) -> dict[str, int]:
    """Điền những gì chỉ bản JSON có: dạng, cấp của hàng, khẩu phần của từng lượng, số lượng tịnh; xếp lại các dòng theo
    thứ tự trên nhãn. [csv_order]: các dòng đang theo thứ tự của CSV, không thì đã xếp theo nhãn.

    CSV ghi mỗi hàng của nhãn thành nhiều dòng (một dòng cho mỗi cột khẩu phần, mỗi nhóm giá trị hằng ngày), theo đúng
    thứ tự của JSON; chỉ vài dòng trống của JSON là CSV bỏ. Nên ghép từng dòng CSV với dòng kế tiếp cùng tên, lượng, đơn
    vị, nhóm. Dòng không ghép được dừng lại báo lỗi: thư viện sai dạng hay sai cấp thì cộng sai chất.

    Khoảng 620 nhãn có hàng con mà DSLD để dưới hàng khác, trước hàng tổng của nó (41511: "Pyridoxal 5-Phosphate 3,96
    mg" rồi mới tới "Vitamin B6 6,6 mg"); xếp theo số thứ tự của hàng thì hàng con về đúng dưới hàng tổng."""
    if not JSON_ZIP.exists():
        raise SystemExit(f"Không tìm thấy {JSON_ZIP}. Hãy tải bản JSON đầy đủ của DSLD trước.")
    cur = conn.cursor()
    by_product: dict[int, list[tuple[int, tuple[str, str, str, str]]]] = {}
    for fid, dsld_id, ingredient, amount, unit, group in cur.execute(
        "SELECT f.id, f.dsld_id, f.ingredient, f.amount, f.unit, g.name FROM facts f "
        "JOIN dv_groups g ON g.id = f.dv_group_id ORDER BY f.dsld_id, f.id"
    ):
        by_product.setdefault(dsld_id, []).append((fid, (_norm_name(ingredient), _amount_key(amount), unit, group)))

    servings: dict[str, int] = {}
    net_units: dict[str, int] = {}
    details: list[tuple[int, int, str, int | None, int | None]] = []
    percents: list[tuple[int, str]] = []
    moved = 0
    products: list[tuple[float | None, int | None, int | None, int]] = []
    with zipfile.ZipFile(JSON_ZIP) as z:
        for (dsld_id,) in cur.execute("SELECT dsld_id FROM products ORDER BY dsld_id").fetchall():
            label = json.loads(z.read(f"DSLD-full-database-JSON/{dsld_id}.json"))
            label_facts, of_table = _label_facts(label)
            if not csv_order:
                label_facts.sort(key=lambda f: f.place)
            rows = by_product.get(dsld_id, [])
            matched = []
            j = 0
            for fid, key in rows:
                while j < len(label_facts) and label_facts[j].key != key:
                    j += 1
                if j == len(label_facts):
                    raise SystemExit(f"DSLD {dsld_id}: không ghép được dòng {key} với bản JSON.")
                matched.append((fid, label_facts[j]))
                j += 1
            by_place = sorted(matched, key=lambda m: m[1].place)
            moved += by_place != matched
            above = None
            for (new_id, _), (fid, fact) in zip(rows, by_place):
                serving_id = servings.setdefault(fact.serving, len(servings) + 1) if fact.serving else None
                details.append((new_id, fid, fact.form, None if fact.place == above else fact.level, serving_id))
                if fact.percent:
                    percents.append((new_id, fact.percent))
                above = fact.place
            quantity, unit_id = _net_contents(label, net_units)
            table_id = servings.setdefault(of_table, len(servings) + 1) if of_table else None
            products.append((quantity, unit_id, table_id, dsld_id))

    # Dựng lại bảng thay vì sửa tại chỗ: cùng dữ liệu thì cùng nội dung, dù thư viện ban đầu là lược đồ nào (tệp chỉ có
    # thể khác bộ đếm lần ghi của SQLite ở đầu tệp).
    cur.execute(
        "CREATE TEMP TABLE details (id INTEGER PRIMARY KEY, old_id INTEGER, form TEXT, level INTEGER, serving_id INTEGER)"
    )
    cur.executemany("INSERT INTO details VALUES (?, ?, ?, ?, ?)", details)
    cur.execute("ALTER TABLE facts RENAME TO facts_old")
    _create_facts(cur)
    cur.execute(
        "INSERT INTO facts (id, dsld_id, ingredient, category_id, amount, unit, dv_group_id, form, level, serving_id) "
        "SELECT d.id, f.dsld_id, f.ingredient, f.category_id, f.amount, f.unit, f.dv_group_id, d.form, d.level, "
        "d.serving_id FROM details d JOIN facts_old f ON f.id = d.old_id ORDER BY d.id"
    )
    cur.execute("DROP TABLE facts_old")
    cur.execute("DROP TABLE details")
    for table, names in (("servings", servings), ("net_units", net_units)):
        cur.execute(f"DROP TABLE IF EXISTS {table}")
        cur.execute(f"CREATE TABLE {table} (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE)")
        cur.executemany(f"INSERT INTO {table} (id, name) VALUES (?, ?)", [(i, n) for n, i in names.items()])
    cur.execute("DROP TABLE IF EXISTS fact_percents")
    cur.execute("CREATE TABLE fact_percents (fact_id INTEGER PRIMARY KEY, percent TEXT NOT NULL)")
    cur.executemany("INSERT INTO fact_percents (fact_id, percent) VALUES (?, ?)", percents)
    have = [r[1] for r in cur.execute("PRAGMA table_info(products)")]
    for column, kind in (("net_qty", "REAL"), ("net_unit_id", "INTEGER"), ("amount_serving_id", "INTEGER")):
        if column not in have:
            cur.execute(f"ALTER TABLE products ADD COLUMN {column} {kind}")
    cur.executemany(
        "UPDATE products SET net_qty = ?, net_unit_id = ?, amount_serving_id = ? WHERE dsld_id = ?", products
    )
    _create_indexes(cur)
    conn.commit()
    return {
        "dòng có dạng": sum(1 for d in details if d[2]),
        "dòng là hàng con": sum(1 for d in details if d[3]),
        "dòng là lượng khác của cùng hàng": sum(1 for d in details if d[3] is None),
        "dòng ghi khẩu phần của cột": sum(1 for d in details if d[4]),
        "dòng chỉ ghi %, không ghi lượng": len(percents),
        "sản phẩm xếp lại hàng theo nhãn": moved,
        "sản phẩm có lượng tính theo khẩu phần khác khẩu phần đầu": sum(1 for p in products if p[2]),
        "sản phẩm có số lượng tịnh": sum(1 for p in products if p[1]),
    }


def _net_contents(label: dict, units: dict[str, int]) -> tuple[float | None, int | None]:
    """Số lượng tịnh: dòng `netContents` đầu tiên có số dương (vd. 60 "Capsule(s)"), đơn vị lưu mã."""
    for row in sorted(label.get("netContents") or [], key=lambda r: r.get("order") or 0):
        quantity, unit = row.get("quantity"), (row.get("unit") or "").strip()
        if isinstance(quantity, (int, float)) and quantity > 0 and unit:
            return float(quantity), units.setdefault(unit, len(units) + 1)
    return None, None


def _finish(fact_count: int, product_count: int) -> None:
    """Ghi meta, nén gzip, ghi manifest."""
    conn = sqlite3.connect(TMP_DB)
    conn.execute(
        "UPDATE meta SET library_version = ?, dsld_release = ?, built_at = ?",
        (LIBRARY_VERSION, DSLD_RELEASE, BUILT_AT),
    )
    conn.commit()
    conn.execute("VACUUM;")
    conn.close()

    OUT_GZ.parent.mkdir(parents=True, exist_ok=True)
    with TMP_DB.open("rb") as src, OUT_GZ.open("wb") as raw_out:
        with gzip.GzipFile(filename="", mode="wb", compresslevel=9, fileobj=raw_out, mtime=0) as dst:
            for chunk in iter(lambda: src.read(1024 * 1024), b""):
                dst.write(chunk)

    db_sha = sha256_file(TMP_DB)
    gz_sha = sha256_file(OUT_GZ)
    db_bytes = TMP_DB.stat().st_size
    gz_bytes = OUT_GZ.stat().st_size

    manifest = {
        "libraryVersion": LIBRARY_VERSION,
        "dsldRelease": DSLD_RELEASE,
        "builtAt": BUILT_AT,
        "productCount": product_count,
        "factCount": fact_count,
        "dbSha256": db_sha,
        "gzSha256": gz_sha,
        "dbBytes": db_bytes,
        "gzBytes": gz_bytes,
    }
    OUT_MANIFEST.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Built {TMP_DB} ({db_bytes:,} bytes, sha256={db_sha})")
    print(f"Compressed {OUT_GZ} ({gz_bytes:,} bytes, sha256={gz_sha})")
    print(f"Products: {product_count:,}, Facts: {fact_count:,}")


def _create_schema(cur: sqlite3.Cursor) -> None:
    cur.execute("""
        CREATE TABLE meta (
            library_version TEXT NOT NULL,
            dsld_release TEXT NOT NULL,
            built_at TEXT NOT NULL,
            product_count INTEGER NOT NULL,
            fact_count INTEGER NOT NULL
        );
    """)
    cur.execute("""
        CREATE TABLE products (
            dsld_id INTEGER PRIMARY KEY,
            barcode TEXT NOT NULL,
            product_name TEXT NOT NULL,
            brand_name TEXT NOT NULL,
            serving_size TEXT NOT NULL,
            supplement_form TEXT NOT NULL,
            suggested_use TEXT NOT NULL,
            other_ingredients TEXT NOT NULL DEFAULT ''
        );
    """)
    _create_fact_tables(cur)


def _create_fact_tables(cur: sqlite3.Cursor, facts: str = "facts") -> None:
    """Bảng dòng thành phần và hai bảng mã: chữ của loại và nhóm %DV lặp ở mỗi dòng nên lưu một lần."""
    cur.execute("CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);")
    cur.execute("CREATE TABLE dv_groups (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);")
    _create_facts(cur, facts)


def _create_facts(cur: sqlite3.Cursor, name: str = "facts") -> None:
    """`level`: 0 là hàng chính, từ 1 là hàng con của hàng gần nhất phía trên có cấp nhỏ hơn; NULL là lượng khác (cột
    khẩu phần, nhóm giá trị hằng ngày) của cùng hàng với dòng đứng trước. `serving_id`: khẩu phần của lượng này, chỉ có
    khi bảng ghi nhiều cột khẩu phần."""
    cur.execute(f"""
        CREATE TABLE {name} (
            id INTEGER PRIMARY KEY,
            dsld_id INTEGER NOT NULL,
            ingredient TEXT NOT NULL,
            category_id INTEGER NOT NULL REFERENCES categories(id),
            amount TEXT NOT NULL,
            unit TEXT NOT NULL,
            dv_group_id INTEGER NOT NULL REFERENCES dv_groups(id),
            form TEXT NOT NULL DEFAULT '',
            level INTEGER DEFAULT 0,
            serving_id INTEGER
        );
    """)


def _create_indexes(cur: sqlite3.Cursor) -> None:
    cur.execute("CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode);")
    cur.execute("CREATE INDEX IF NOT EXISTS idx_facts_dsld_id ON facts(dsld_id);")


def slim_legacy(conn: sqlite3.Connection) -> bool:
    """Chuyển thư viện lược đồ cũ (chữ loại, nhóm %DV ở mỗi dòng; có `net_contents`, `dv_percent`) sang lược đồ gọn,
    giữ nguyên mã dòng, thứ tự và mọi chữ app đọc. Mã của loại, nhóm theo thứ tự xuất hiện đầu tiên, như khi dựng từ
    CSV. Đã là lược đồ gọn thì không làm gì; trả về có chuyển hay không."""
    cur = conn.cursor()
    fact_cols = [r[1] for r in cur.execute("PRAGMA table_info(facts)")]
    if "dv_group" not in fact_cols:
        return False
    _create_fact_tables(cur, facts="facts_slim")
    cur.execute("INSERT INTO categories(name) SELECT category FROM facts GROUP BY category ORDER BY MIN(id)")
    cur.execute("INSERT INTO dv_groups(name) SELECT dv_group FROM facts GROUP BY dv_group ORDER BY MIN(id)")
    cur.execute("""
        INSERT INTO facts_slim (id, dsld_id, ingredient, category_id, amount, unit, dv_group_id, form)
        SELECT f.id, f.dsld_id, f.ingredient, c.id, f.amount, f.unit, g.id, f.form
        FROM facts f JOIN categories c ON c.name = f.category JOIN dv_groups g ON g.name = f.dv_group
        ORDER BY f.id
    """)
    cur.execute("DROP TABLE facts")
    cur.execute("ALTER TABLE facts_slim RENAME TO facts")
    if cur.execute("SELECT 1 FROM sqlite_master WHERE name = 'sqlite_sequence'").fetchone():
        cur.execute("DELETE FROM sqlite_sequence WHERE name = 'facts'")
    if "net_contents" in [r[1] for r in cur.execute("PRAGMA table_info(products)")]:
        cur.execute("ALTER TABLE products DROP COLUMN net_contents")
    _create_indexes(cur)
    conn.commit()
    return True


def forms_only() -> None:
    """Không có CSV: giải nén thư viện đang đóng gói (kiểm mã băm theo manifest), điền lại phần lấy từ JSON, đóng gói
    lại."""
    manifest = json.loads(OUT_MANIFEST.read_text(encoding="utf-8"))
    TMP_DB.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(OUT_GZ, "rb") as src, TMP_DB.open("wb") as dst:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            dst.write(chunk)
    if sha256_file(TMP_DB) != manifest["dbSha256"]:
        raise SystemExit("Thư viện đang đóng gói không khớp mã băm trong manifest.")
    conn = sqlite3.connect(TMP_DB)
    # Thư viện chưa có cột `level` thì các dòng còn theo thứ tự của CSV.
    csv_order = "level" not in [r[1] for r in conn.execute("PRAGMA table_info(facts)")]
    if slim_legacy(conn):
        print("Chuyển sang lược đồ gọn (docs/specs/dsld-slim.md)")
    details = add_label_details(conn, csv_order=csv_order)
    product_count, fact_count = conn.execute(
        "SELECT (SELECT COUNT(*) FROM products), (SELECT COUNT(*) FROM facts)"
    ).fetchone()
    conn.close()
    print("\n".join(f"{name}: {count:,}" for name, count in details.items()))
    _finish(fact_count, product_count)


def build() -> None:
    if not CSV_DIR.exists():
        raise SystemExit(
            f"Không tìm thấy thư mục CSV tại {CSV_DIR}. "
            "Hãy tải và giải nén DSLD-full-database-CSV.zip trước."
        )

    overview_files = sorted(CSV_DIR.glob("ProductOverview_*.csv"))
    facts_files = sorted(CSV_DIR.glob("DietarySupplementFacts_*.csv"))
    other_files = sorted(CSV_DIR.glob("OtherIngredients_*.csv"))
    if not overview_files or not facts_files or not other_files:
        raise SystemExit(f"Thiếu tệp CSV trong {CSV_DIR}")

    valid_ids: set[str] = set()
    products_rows: list[tuple[int, str, str, str, str, str, str, str]] = []

    for p in overview_files:
        with p.open("r", encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                if row["Market Status"].strip().lower() != "on market":
                    continue
                digits = normalize_barcode(row["Bar Code"])
                if not (8 <= len(digits) <= 14):
                    continue
                dsld_id_str = row["DSLD ID"].strip()
                valid_ids.add(dsld_id_str)
                products_rows.append((
                    int(dsld_id_str),
                    digits,
                    row["Product Name"].strip(),
                    row["Brand Name"].strip(),
                    row["Serving Size"].strip(),
                    row["Supplement Form [LanguaL]"].strip(),
                    row["Suggested Use"].strip(),
                    "",
                ))

    other_map: dict[int, str] = {}
    for p in other_files:
        with p.open("r", encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                dsld_id_str = row["DSLD ID"].strip()
                if dsld_id_str in valid_ids:
                    txt = row["Other Ingredients"].strip()
                    if txt:
                        other_map[int(dsld_id_str)] = txt

    products_rows = [
        r[:7] + (other_map.get(r[0], ""),)
        for r in products_rows
    ]

    # Mã của loại, nhóm %DV theo thứ tự xuất hiện đầu tiên.
    categories: dict[str, int] = {}
    dv_groups: dict[str, int] = {}
    facts_rows: list[tuple[int, str, int, str, str, int]] = []
    for p in facts_files:
        with p.open("r", encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                dsld_id_str = row["DSLD ID"].strip()
                if dsld_id_str not in valid_ids:
                    continue
                category = row["DSLD Ingredient Categories"].strip()
                dv_group = row["Daily Value Target Group"].strip()
                facts_rows.append((
                    int(dsld_id_str),
                    row["Ingredient"].strip(),
                    categories.setdefault(category, len(categories) + 1),
                    row["Amount Per Serving"].strip(),
                    row["Amount Per Serving Unit"].strip(),
                    dv_groups.setdefault(dv_group, len(dv_groups) + 1),
                ))

    if TMP_DB.exists():
        TMP_DB.unlink()
    TMP_DB.parent.mkdir(parents=True, exist_ok=True)

    conn = sqlite3.connect(TMP_DB)
    cur = conn.cursor()
    cur.execute("PRAGMA journal_mode=OFF;")
    cur.execute("PRAGMA synchronous=OFF;")

    _create_schema(cur)
    cur.execute(
        "INSERT INTO meta VALUES (?,?,?,?,?)",
        (LIBRARY_VERSION, DSLD_RELEASE, BUILT_AT, len(products_rows), len(facts_rows)),
    )
    cur.executemany("INSERT INTO products VALUES (?,?,?,?,?,?,?,?)", products_rows)
    cur.executemany("INSERT INTO categories (id, name) VALUES (?, ?)", [(i, n) for n, i in categories.items()])
    cur.executemany("INSERT INTO dv_groups (id, name) VALUES (?, ?)", [(i, n) for n, i in dv_groups.items()])
    cur.executemany(
        "INSERT INTO facts (dsld_id, ingredient, category_id, amount, unit, dv_group_id) VALUES (?,?,?,?,?,?)",
        facts_rows,
    )
    _create_indexes(cur)
    cur.execute(
        "CREATE VIRTUAL TABLE products_fts USING fts5("
        "product_name, brand_name, content='products', content_rowid='dsld_id');"
    )
    cur.execute("INSERT INTO products_fts(products_fts) VALUES('rebuild');")
    conn.commit()
    details = add_label_details(conn, csv_order=True)
    conn.close()
    print("\n".join(f"{name}: {count:,}" for name, count in details.items()))
    _finish(len(facts_rows), len(products_rows))


if __name__ == "__main__":
    if "--forms-only" in sys.argv[1:]:
        forms_only()
    else:
        build()
