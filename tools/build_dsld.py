#!/usr/bin/env python3
"""Đóng gói cơ sở dữ liệu NIH DSLD (chỉ On Market + có mã vạch hợp lệ) thành SQLite chỉ đọc nén gzip.

Chạy: python tools/build_dsld.py
  (hoặc python tools/build_dsld.py --forms-only: không cần CSV, lấy thư viện đang đóng gói, chuyển sang lược đồ gọn nếu
  còn lược đồ cũ, rồi điền lại cột dạng)

Lược đồ gọn (đặc tả docs/specs/dsld-slim.md): `facts.category`, `facts.dv_group` lưu mã số trỏ tới bảng `categories`,
`dv_groups`; không có `facts.dv_percent` (app không đọc). Số lượng tịnh lưu gọn: `products.net_qty` (số) và
`products.net_unit_id` trỏ tới bảng `net_units` (đặc tả ux-thao-tac-2026-12-18, mục 6: điền sẵn số viên của hộp đầu).
Đầu vào:
  - tools/.cache/dsld/csv/DSLD-full-database-CSV/*.csv
  - tools/.cache/dsld/json/DSLD-full-database-JSON.zip (bản JSON đầy đủ cùng đợt phát hành): dạng trên nhãn của từng
    dòng (`ingredientRows[].forms[].name`, kể cả dòng con), đặc tả label-reading-accuracy mục 3. Dòng vitamin A, E lấy
    thêm phần nhãn ghi mà tên dạng bỏ mất (`forms[].percent`, `notes`, `description`), đặc tả dsld-library mục 5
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

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE_DSLD = pathlib.Path(__file__).resolve().parent / ".cache" / "dsld"
CSV_DIR = CACHE_DSLD / "csv" / "DSLD-full-database-CSV"
JSON_ZIP = CACHE_DSLD / "json" / "DSLD-full-database-JSON.zip"
TMP_DB = CACHE_DSLD / "dsld_library.db"
OUT_GZ = ROOT / "app/assets/dsld_library.db.gz"
OUT_MANIFEST = ROOT / "app/assets/dsld_library_manifest.json"

LIBRARY_VERSION = "2026.01.16-5"
DSLD_RELEASE = "NIH DSLD Bulk CSV 2026-01-16 (On Market + Valid Barcode); forms and net contents from Bulk JSON 2026-01-16"
BUILT_AT = "2026-12-24"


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


def _flat_rows(rows: list) -> list:
    out = []
    for r in rows or []:
        out.append(r)
        out.extend(_flat_rows(r.get("nestedRows") or []))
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


def add_forms(conn: sqlite3.Connection) -> tuple[int, int]:
    """Điền cột `facts.form` từ bản JSON: mỗi sản phẩm ghép dòng CSV với dòng JSON (dòng con trải phẳng) theo tên và
    thứ tự. CSV lặp một dòng cho mỗi khẩu phần hay nhóm %DV, nên dòng trùng tên liền nhau dùng cùng dòng JSON. Không
    ghép được thì để rỗng. Trả về (số dòng ghép được, số dòng có dạng)."""
    if not JSON_ZIP.exists():
        raise SystemExit(f"Không tìm thấy {JSON_ZIP}. Hãy tải bản JSON đầy đủ của DSLD trước.")
    cur = conn.cursor()
    cols = [r[1] for r in cur.execute("PRAGMA table_info(facts)")]
    if "form" not in cols:
        cur.execute("ALTER TABLE facts ADD COLUMN form TEXT NOT NULL DEFAULT ''")
    else:
        cur.execute("UPDATE facts SET form = ''")
    by_product: dict[int, list[tuple[int, str]]] = {}
    for fid, dsld_id, ingredient in cur.execute("SELECT id, dsld_id, ingredient FROM facts ORDER BY dsld_id, id"):
        by_product.setdefault(dsld_id, []).append((fid, ingredient))
    matched = 0
    updates: list[tuple[str, int]] = []
    with zipfile.ZipFile(JSON_ZIP) as z:
        for dsld_id, facts in by_product.items():
            try:
                label = json.loads(z.read(f"DSLD-full-database-JSON/{dsld_id}.json"))
            except KeyError:
                continue
            rows = _flat_rows(label.get("ingredientRows") or [])
            names = [_norm_name(r.get("name") or "") for r in rows]
            j = 0
            for fid, ingredient in facts:
                key = _norm_name(ingredient)
                k = j
                while k < len(rows) and names[k] != key:
                    k += 1
                if k == len(rows):
                    continue
                j = k
                matched += 1
                form = _form_text(rows[k])
                if form:
                    updates.append((form, fid))
    cur.executemany("UPDATE facts SET form = ? WHERE id = ?", updates)
    conn.commit()
    return matched, len(updates)


def add_net_contents(conn: sqlite3.Connection) -> int:
    """Điền số lượng tịnh từ bản JSON: dòng `netContents` đầu tiên có số dương (vd. 60 "Capsule(s)"). Đơn vị lưu một
    lần trong bảng `net_units`. Trả về số sản phẩm có số lượng tịnh."""
    if not JSON_ZIP.exists():
        raise SystemExit(f"Không tìm thấy {JSON_ZIP}. Hãy tải bản JSON đầy đủ của DSLD trước.")
    cur = conn.cursor()
    cur.execute("DROP TABLE IF EXISTS net_units")
    cur.execute("CREATE TABLE net_units (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE)")
    cols = [r[1] for r in cur.execute("PRAGMA table_info(products)")]
    if "net_qty" not in cols:
        cur.execute("ALTER TABLE products ADD COLUMN net_qty REAL")
        cur.execute("ALTER TABLE products ADD COLUMN net_unit_id INTEGER")
    else:
        cur.execute("UPDATE products SET net_qty = NULL, net_unit_id = NULL")
    units: dict[str, int] = {}
    updates: list[tuple[float, int, int]] = []
    ids = [r[0] for r in cur.execute("SELECT dsld_id FROM products")]
    with zipfile.ZipFile(JSON_ZIP) as z:
        for dsld_id in ids:
            try:
                label = json.loads(z.read(f"DSLD-full-database-JSON/{dsld_id}.json"))
            except KeyError:
                continue
            rows = sorted(label.get("netContents") or [], key=lambda r: r.get("order") or 0)
            for r in rows:
                qty = r.get("quantity")
                unit = (r.get("unit") or "").strip()
                if isinstance(qty, (int, float)) and qty > 0 and unit:
                    uid = units.setdefault(unit, len(units) + 1)
                    updates.append((float(qty), uid, dsld_id))
                    break
    cur.executemany("INSERT INTO net_units (id, name) VALUES (?, ?)", [(i, n) for n, i in units.items()])
    cur.executemany("UPDATE products SET net_qty = ?, net_unit_id = ? WHERE dsld_id = ?", updates)
    conn.commit()
    return len(updates)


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
    cur.execute(f"""
        CREATE TABLE {facts} (
            id INTEGER PRIMARY KEY,
            dsld_id INTEGER NOT NULL,
            ingredient TEXT NOT NULL,
            category_id INTEGER NOT NULL REFERENCES categories(id),
            amount TEXT NOT NULL,
            unit TEXT NOT NULL,
            dv_group_id INTEGER NOT NULL REFERENCES dv_groups(id),
            form TEXT NOT NULL DEFAULT ''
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
    """Không có CSV: giải nén thư viện đang đóng gói (kiểm mã băm theo manifest), điền lại cột dạng, đóng gói lại."""
    manifest = json.loads(OUT_MANIFEST.read_text(encoding="utf-8"))
    TMP_DB.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(OUT_GZ, "rb") as src, TMP_DB.open("wb") as dst:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            dst.write(chunk)
    if sha256_file(TMP_DB) != manifest["dbSha256"]:
        raise SystemExit("Thư viện đang đóng gói không khớp mã băm trong manifest.")
    conn = sqlite3.connect(TMP_DB)
    if slim_legacy(conn):
        print("Chuyển sang lược đồ gọn (docs/specs/dsld-slim.md)")
    matched, with_form = add_forms(conn)
    with_net = add_net_contents(conn)
    product_count, fact_count = conn.execute(
        "SELECT (SELECT COUNT(*) FROM products), (SELECT COUNT(*) FROM facts)"
    ).fetchone()
    conn.close()
    print(f"Forms: matched {matched:,} of {fact_count:,} facts, with form {with_form:,}")
    print(f"Net contents: {with_net:,} of {product_count:,} products")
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
    matched, with_form = add_forms(conn)
    print(f"Net contents: {add_net_contents(conn):,} products")
    conn.close()
    print(f"Forms: matched {matched:,} of {len(facts_rows):,} facts, with form {with_form:,}")
    _finish(len(facts_rows), len(products_rows))


if __name__ == "__main__":
    if "--forms-only" in sys.argv[1:]:
        forms_only()
    else:
        build()
