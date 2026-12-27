#!/usr/bin/env python3
"""Đóng gói USDA FoodData Central + FPED + công thức món Việt thành tệp SQLite chỉ đọc có FTS5.

Chạy: python tools/build_food_library.py
Đầu ra:
  - app/assets/food_library.db
  - app/assets/food_library_manifest.json (sha256, library_version, thống kê dung lượng)
"""
import hashlib
import json
import pathlib
import re
import sqlite3
import sys
import unicodedata
import zipfile
import zlib

import xlrd

from food_coverage import nutrients_without_food_data

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE = pathlib.Path(__file__).resolve().parent / ".cache"
DATA = pathlib.Path(__file__).resolve().parent / "data"
PACK_PATH = ROOT / "packages/health_engine/assets/reference_pack.json"
RECIPES_PATH = DATA / "vn_recipes.json"
OUT_DB = ROOT / "app/assets/food_library.db"
OUT_MANIFEST = ROOT / "app/assets/food_library_manifest.json"

LIBRARY_VERSION = "2026.12.27-3"
BUILT_AT = "2026-12-27"
USDA_RELEASE = "FDC Foundation 2026-10 / SR Legacy 2018-04 / FNDDS 2021-2023"
FPED_RELEASE = "FPED 2021-2023"

VIET_MAP = str.maketrans(
    "àáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ"
    "ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬĐÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴ",
    "aaaaaaaaaaaaaaaaadeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyy"
    "AAAAAAAAAAAAAAAAADEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYY",
)

VI_NAMES_PATH = DATA / "vi_food_names.json"


def load_vi_names() -> dict[int, dict]:
    """Tên tiếng Việt và tên gọi khác theo fdcId (đặc tả docs/specs/food-names-vi.md).

    Mỗi mục giữ mô tả USDA lúc dịch (`usda`); build dừng nếu bản USDA đang dùng ghi khác, vì fdcId có thể đã chỉ sang
    món khác.
    """
    entries = json.loads(VI_NAMES_PATH.read_text(encoding="utf-8"))
    by_id: dict[int, dict] = {}
    for e in entries:
        if e["fdcId"] in by_id:
            raise SystemExit(f"vi_food_names.json: fdcId {e['fdcId']} lặp")
        by_id[e["fdcId"]] = e
    return by_id


VI_NAMES = load_vi_names()

# Các nhóm USDA được coi là nguyên liệu thô/tươi không pha trộn (Câu hỏi đã chốt 1).
RAW_SAFE_CATEGORIES = {
    "Beef Products",
    "Cereal Grains and Pasta",
    "Finfish and Shellfish Products",
    "Fruits and Fruit Juices",
    "Lamb, Veal, and Game Products",
    "Legumes and Legume Products",
    "Nut and Seed Products",
    "Pork Products",
    "Poultry Products",
    "Spices and Herbs",
    "Vegetables and Vegetable Products",
    "Fats and Oils",
    "Dairy and Egg Products",
}

# Nhóm USDA không thuộc loại thực phẩm được thêm axit folic. 21 CFR 172.345 chỉ cho thêm vào thực phẩm có tiêu chuẩn
# riêng cho phép (bột, bánh mì, mì, gạo, bột ngô tăng cường: 21 CFR 137.165, 136.115, 139.115, 137.350, 137.260), ngũ
# cốc ăn sáng, tấm ngô, bột ngô masa, sữa công thức và thực phẩm đặc biệt (tra ngày 27/12/2026). Nhóm không có ở đây thì
# giữ cách thận trọng: folate tổng coi là chưa tách.
NO_FOLIC_ACID_CATEGORIES = {
    "Dairy and Egg Products",
    "Finfish and Shellfish Products",
    "Fruits and Fruit Juices",
    "Legumes and Legume Products",
    "Nut and Seed Products",
    "Sausages and Luncheon Meats",
    "Spices and Herbs",
    "Vegetables and Vegetable Products",
}
# Món tẩm bột có thể dùng bột tăng cường, dù nằm trong nhóm rau hay cá.
BREADED_RE = re.compile(r"\b(breaded|battered)\b", re.I)
UNENRICHED_RE = re.compile(r"\bunenriched\b", re.I)


def may_have_added_folic_acid(desc: str, category: str) -> bool:
    """Món có thể được thêm axit folic: chỉ các món này mới bị ghi là chưa tách axit folic khi USDA chỉ cho folate tổng."""
    if UNENRICHED_RE.search(desc):
        return False
    return category not in NO_FOLIC_ACID_CATEGORIES or BREADED_RE.search(desc) is not None


# Niacin tăng cường (USDA không tách khỏi niacin tự nhiên). FDA cho thêm niacin vào mọi loại thực phẩm (21 CFR 184.1530)
# nên không có danh sách loại món theo luật như axit folic; suy từ số liệu USDA (tra ngày 27/12/2026):
#   - Bột, bánh mì, mì, gạo, ngô tăng cường phải có cả niacin lẫn axit folic (21 CFR 137.165, 136.115, 139.115, 137.350,
#     137.260, 137.305), nên USDA ghi axit folic thêm vào bằng 0 nghĩa là món không dùng bột hay gạo tăng cường.
#   - Món có axit folic, vitamin B12 hay vitamin E thêm vào là món tăng cường: có thể có cả niacin.
#   - Các nhóm và tên dưới đây hay được thêm niacin mà không kèm ba chất trên (vd. thanh ngũ cốc, đạm chay giả thịt): giữ.
#     Nhóm có lẫn món thường (đậu phụ, nước cốt dừa, nước mía) thì nhận theo tên.
#   - Thịt, cá, rau quả tươi: FDA coi việc tăng cường là không phù hợp (21 CFR 104.20(a)).
ADDED_NUTRIENT_IDS = (1186, 1246, 1242)  # Folic acid; Vitamin B-12, added; Vitamin E, added
NIACIN_FORTIFIED_CATEGORIES = {
    # FNDDS
    "Cereal bars",
    "Diet sport and energy drinks",
    "Enhanced water",
    "Grits and other cooked cereals",
    "Nutrition bars",
    "Nutritional beverages",
    "Other diet drinks",
    "Pretzels/snack mix",
    "Protein and nutritional powders",
    "Ready-to-eat cereal, higher sugar (>21.2g/100g)",
    "Ready-to-eat cereal, lower sugar (=<21.2g/100g)",
    "Sport and energy drinks",
    # SR Legacy
    "Beverages",
    "Breakfast Cereals",
}
NO_NIACIN_CATEGORIES = NO_FOLIC_ACID_CATEGORIES | {
    "Beef Products",
    "Lamb, Veal, and Game Products",
    "Pork Products",
    "Poultry Products",
}
# Rượu bia, cà phê, trà pha nằm chung nhóm "Beverages" của SR Legacy với đồ uống tăng cường.
PLAIN_DRINK_RE = re.compile(r"^(alcoholic beverage|malt beverage|beverages, (coffee, (brewed|instant)|tea|water)\b)", re.I)
# "unfortified", "vitamin D fortified", "fortified with vitamin C" không nói gì về niacin.
OTHER_FORTIFIED_RE = re.compile(r"\b(not fortified|(vitamin d|calcium) fortified|fortified with (vitamin|calcium))\b", re.I)
NO_ADDED_RE = re.compile(r"\b(unenriched|unfortified)\b", re.I)
FORTIFIED_RE = re.compile(r"\b(enriched|fortified|added nutrients)\b", re.I)
NIACIN_FORTIFIED_NAME_RE = re.compile(
    r"\b(beverage powder|flavou?red drink|(bacon|sausage|breakfast link)\b.*\bmeatless"
    r"|meat substitute|meat extender|textured vegetable protein)\b",
    re.I,
)


def may_have_added_niacin(desc: str, category: str, food_nutrients: list[dict]) -> bool:
    """Món có thể được thêm niacin: chỉ các món này mới bị ghi là chưa tách niacin tăng cường."""
    if NO_ADDED_RE.search(desc):
        return False
    added = {(fn.get("nutrient") or {}).get("id"): fn.get("amount") for fn in food_nutrients}
    if any((added.get(i) or 0) > 0 for i in ADDED_NUTRIENT_IDS):
        return True
    if FORTIFIED_RE.search(OTHER_FORTIFIED_RE.sub("", desc)) or NIACIN_FORTIFIED_NAME_RE.search(desc):
        return True
    if category in NIACIN_FORTIFIED_CATEGORIES:
        return PLAIN_DRINK_RE.search(desc) is None
    if added.get(1186) is not None:
        return False
    # USDA không cho số axit folic thêm vào: theo nhóm, thận trọng như folate.
    return category not in NO_NIACIN_CATEGORIES or BREADED_RE.search(desc) is not None


PROCESSED_WORDS_RE = re.compile(
    r"\b(sweetened|sugar|syrup|honey|glazed|candy|chocolate|flavored|vanilla|"
    r"strawberry|blueberry|teriyaki|barbecue|marinated|breaded|battered|ice cream|"
    r"pudding|yogurt|jam|jelly|pie|cookie|cake|cracker|sauce|dressing|cereal|"
    r"condensed|mix|beverage|drink|smoothie|juice drink|nectar|jam|preserves|"
    r"spread|frosting|dessert|pastry|donut|muffin|pancake|waffle)\b",
    re.I,
)


def norm_ascii(text: str) -> str:
    s = (text or "").translate(VIET_MAP).lower()
    s = unicodedata.normalize("NFKD", s)
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    return " ".join(re.findall(r"[a-z0-9]+", s))


def is_raw_zero_added_sugar(desc: str, category: str) -> bool:
    if category not in RAW_SAFE_CATEGORIES:
        return False
    if PROCESSED_WORDS_RE.search(desc):
        return False
    # Sữa có hương vị hoặc sữa đặc đã bị lọc bởi regex trên; riêng dairy chỉ nhận milk plain/egg/butter/cheese nguyên chất.
    if category == "Dairy and Egg Products":
        dl = desc.lower()
        if any(w in dl for w in ("with added sugar", "chocolate", "eggnog", "malted")):
            return False
    if category == "Fruits and Fruit Juices":
        dl = desc.lower()
        if any(w in dl for w in ("heavy syrup", "light syrup", "sweetened", "candied", "maraschino")):
            return False
    return True


def load_fped_map() -> dict[int, float]:
    wb = xlrd.open_workbook(str(CACHE / "FPED_2123.xls"))
    sh = wb.sheet_by_index(0)
    headers = [str(h).strip() for h in sh.row_values(0)]
    fc_idx = next(i for i, h in enumerate(headers) if h.upper().startswith("FOODCODE"))
    as_idx = next(i for i, h in enumerate(headers) if "ADD_SUGARS" in h.upper())
    out = {}
    for r in range(1, sh.nrows):
        fc = sh.cell_value(r, fc_idx)
        val = sh.cell_value(r, as_idx)
        if fc:
            out[int(float(fc))] = float(val or 0.0)
    return out


ENERGY_USDA_IDS = (1008, 2048, 2047)
MACRO_USDA_IDS = {"protein": (1003,), "fat": (1004, 1085), "carbohydrate": (1005, 1050)}

# Bản USDA không có số năng lượng, nhưng bản khác của đúng thực phẩm đó ghi rõ 0 kcal và 0 g đạm, béo, bột đường: dùng
# số 0 của bản kia (build dừng nếu bản kia không còn là 0). Chỉ có muối ăn i-ốt, bản duy nhất có số i-ốt; thiếu số 0 này
# thì mọi món nêm muối i-ốt bị coi là chưa rõ năng lượng.
ZERO_ENERGY_FROM = {746775: 173468}  # Salt, table, iodized <- Salt, table

# Ánh xạ USDA nutrient.id -> (nutrient_id_trong_pack, unit, scale)
DIRECT_NUTRIENT_MAP = {
    1003: ("protein", "g", 1.0),
    1018: ("alcohol", "g", 1.0),  # Alcohol, ethyl: vào tổng năng lượng khi tính tỷ lệ đạm, béo, carb
    1079: ("fiber", "g", 1.0),
    1087: ("calcium", "mg", 1.0),
    1089: ("iron", "mg", 1.0),
    1090: ("magnesium", "mg", 1.0),
    1091: ("phosphorus", "mg", 1.0),
    1092: ("potassium", "mg", 1.0),
    1093: ("sodium", "mg", 1.0),
    1095: ("zinc", "mg", 1.0),
    1098: ("copper", "ug", 1000.0),  # USDA ghi mg; gói chuẩn WholeWell dùng ug!
    1100: ("iodine", "ug", 1.0),
    1101: ("manganese", "mg", 1.0),
    1102: ("molybdenum", "ug", 1.0),
    1103: ("selenium", "ug", 1.0),
    1105: ("retinol", "ug_RAE", 1.0),
    1106: ("vitA", "ug_RAE", 1.0),
    1114: ("vitD", "ug", 1.0),
    1162: ("vitC", "mg", 1.0),
    1165: ("thiamin", "mg", 1.0),
    1166: ("riboflavin", "mg", 1.0),
    1167: ("niacin", "mg_NE", 1.0),
    1170: ("pantothenic", "mg", 1.0),
    1175: ("vitB6", "mg", 1.0),
    1176: ("biotin", "ug", 1.0),
    1178: ("vitB12", "ug", 1.0),
    1180: ("choline", "mg", 1.0),
    1185: ("vitK", "ug", 1.0),
}


def has_rrr_footnote(food_obj: dict, nut_obj: dict | None = None) -> bool:
    texts = [food_obj.get("footnote") or ""]
    if nut_obj:
        texts.append(nut_obj.get("footnote") or "")
    for fn in food_obj.get("foodNutrients", []):
        if (fn.get("nutrient") or {}).get("id") in (1109, 1242):
            texts.append(fn.get("footnote") or "")
    joined = " ".join(str(t) for t in texts).lower()
    return ("rrr" in joined or "d-alpha" in joined) and "all rac" not in joined


def extract_nutrients(food_obj: dict, added_sugar_g: float | None) -> tuple[list[tuple], bool, bool]:
    """Trả ([(nutrient_id, source, form, amount, ul_amount, unit)], niacin_unsep, folate_unsep)."""
    by_id: dict[int, tuple[float, dict]] = {}
    for fn in food_obj.get("foodNutrients", []):
        n = fn.get("nutrient") or {}
        nid = n.get("id")
        amt = fn.get("amount")
        if nid is not None and amt is not None:
            by_id[int(nid)] = (float(amt), fn)

    rows = []
    energy_known = any(i in by_id for i in ENERGY_USDA_IDS)

    def add_first(ids, key, unit, keep_zero=False):
        for nid in ids:
            if nid in by_id:
                v = by_id[nid][0]
                if v > 0 or (keep_zero and v == 0):
                    rows.append((key, "food", None, v, None, unit))
                return

    # Năng lượng giữ cả số 0 nguồn ghi rõ (nước, trà, đồ uống ăn kiêng): không có dòng nào nghĩa là nguồn không có số,
    # app hiện "chưa rõ" thay vì 0 kcal (rà soát chất lượng 08/12/2026, mục 2).
    # Món có năng lượng thì tệp USDA luôn có đủ đạm, béo, bột đường (build kiểm), nên không có dòng nghĩa là 0. Món thiếu
    # năng lượng thì không chắc: giữ cả số 0 nguồn ghi rõ, không có dòng nghĩa là nguồn không có số.
    add_first(ENERGY_USDA_IDS, "energyKcal", "kcal", keep_zero=True)
    add_first(MACRO_USDA_IDS["fat"], "fat", "g", keep_zero=not energy_known)
    add_first(MACRO_USDA_IDS["carbohydrate"], "carbohydrate", "g", keep_zero=not energy_known)
    add_first((2000, 1063), "totalSugar", "g")
    add_first((1316, 1269), "linoleic", "g")
    add_first((1404, 1270), "ala", "g")

    if added_sugar_g is not None:
        rows.append(("addedSugar", "food", None, round(added_sugar_g, 4), None, "g"))

    niacin_unsep = False
    for usda_id, (pack_id, unit, scale) in DIRECT_NUTRIENT_MAP.items():
        if usda_id not in by_id:
            continue
        val = by_id[usda_id][0] * scale
        if pack_id == "protein" and val == 0 and not energy_known:
            rows.append((pack_id, "food", None, 0.0, None, unit))
        if val <= 0 and pack_id != "fiber":
            continue
        if pack_id == "niacin" and val > 0:
            niacin_unsep = True
        form = "retinol" if pack_id == "retinol" else None
        if val > 0:
            rows.append((pack_id, "food", form, val, None, unit))

    # Món có retinol mà USDA không ghi vitamin A tổng (Foundation: phô mai, kem, sữa chua…): 1 µg retinol = 1 µg RAE
    # (FDA, hướng dẫn đổi đơn vị 2019), nên tổng ít nhất bằng lượng retinol. Không có dòng tổng thì app hiện vitamin A
    # bằng 0 dù vẫn so retinol với giới hạn (kiểm toán 24/12/2026, D09). USDA có tổng thì giữ nguyên, không cộng thêm.
    retinol = by_id[1105][0] if 1105 in by_id else 0.0
    if retinol > 0 and 1106 not in by_id:
        rows.append(("vitA", "food", None, retinol, None, "ug_RAE"))

    # Folate: 1186/1187 (SR Legacy, FNDDS) hoặc fallback 1177 (Foundation & fallback SR Legacy)
    folate_unsep = False
    val_fa = by_id[1186][0] if 1186 in by_id else None
    val_ff = by_id[1187][0] if 1187 in by_id else None
    val_ftot = by_id[1177][0] if 1177 in by_id else None
    if val_fa is not None or val_ff is not None:
        if (val_fa or 0.0) > 0:
            rows.append(("folicAcid", "fortified", "folic_acid", val_fa, None, "ug"))
        if (val_ff or 0.0) > 0:
            rows.append(("folate", "food", "natural_folate", val_ff, None, "ug_DFE"))
    elif val_ftot is not None and val_ftot > 0:
        rows.append(("folate", "food", None, val_ftot, None, "ug_DFE"))
        folate_unsep = True

    # Vitamin E: 1242 (fortified, ul_amount * 2 trừ ngoại lệ RRR) & phần tự nhiên max(0, 1109 - 1242)
    val_e_tot = by_id[1109][0] if 1109 in by_id else 0.0
    val_e_add = by_id[1242][0] if 1242 in by_id else 0.0
    if val_e_add > 0:
        if has_rrr_footnote(food_obj, by_id.get(1242, (0, {}))[1]):
            rows.append(("vitE", "fortified", "natural_2r", val_e_add, None, "mg"))
        else:
            rows.append(("vitE", "fortified", "synthetic_2r", val_e_add, val_e_add * 2.0, "mg"))
        nat_e = max(0.0, val_e_tot - val_e_add)
        if nat_e > 0:
            rows.append(("vitE", "food", None, nat_e, None, "mg"))
    elif val_e_tot > 0:
        rows.append(("vitE", "food", None, val_e_tot, None, "mg"))

    return rows, niacin_unsep, folate_unsep


def alcohol_energy_gap(rows: list[tuple], energy_per_gram: dict) -> str | None:
    """Món có cồn: năng lượng của đạm, béo, carb, cồn phải khớp calo USDA công bố (lệch không quá 10%), để chắc hệ số và
    đơn vị của cồn đúng (đặc tả ruou-bia-nang-luong). None khi khớp hoặc món không có cồn."""
    amount = {r[0]: r[3] for r in rows}
    if "alcohol" not in amount:
        return None
    total = sum(amount.get(k, 0.0) * energy_per_gram[k] for k in ("protein", "fat", "carbohydrate", "alcohol"))
    published = amount.get("energyKcal")
    if published is not None and abs(total - published) <= 0.1 * published:
        return None
    return f"cộng ra {total:.1f} kcal, USDA ghi {published}"


# Tên đơn vị khẩu phần USDA (tiếng Anh) đổi sang tiếng Việt: chỉ những từ chắc nghĩa (thiết kế audit-ux-2026-12-09, U4).
# Khóa là chữ thường, đúng cả cụm đầu tên; khớp bảng thì ghi "{số} {tên} ({gam} g)", không khớp thì "1 phần ({gam} g)".
PORTION_UNITS_VI = {
    "cup": "cốc",
    "tablespoon": "thìa canh",
    "tbsp": "thìa canh",
    "teaspoon": "thìa cà phê",
    "tsp": "thìa cà phê",
    "slice": "lát",
    "piece": "miếng",
    "large": "cỡ lớn",
    "medium": "cỡ vừa",
    "small": "cỡ nhỏ",
    "fl oz": "fl oz",
    "oz": "oz",
    "can": "lon",
    "bottle": "chai",
    "packet": "gói",
    "package": "gói",
    "bar": "thanh",
}

_QTY = re.compile(r"^\s*(\d+(?:\.\d+)?)(?:\s+|(?=\())(.*)$")


def _num_vi(v: float) -> str:
    """Số kiểu Việt: bỏ ,0 thừa, dấu phẩy thập phân."""
    s = f"{v:.1f}".rstrip("0").rstrip(".")
    return s.replace(".", ",")


def _grams_vi(g: float) -> str:
    return _num_vi(round(g)) if g >= 10 else _num_vi(round(g, 1))


# Khẩu phần mặc định là khẩu phần đầu tiên của USDA; riêng khi đó là thìa mà món có cỡ, miếng hay lát thì lấy
# đơn vị đó theo thứ tự này (trứng "1 cỡ lớn" thay vì "1 thìa canh"; chủ dự án yêu cầu 09/12/2026). Không đổi cốc,
# phần, gói vì thử thấy dễ sai hơn (trà sữa "1 cốc" thành "cỡ vừa 480 g", sốt "1 thìa" thành "1 gói").
SPOON_UNITS = {"tablespoon", "tbsp", "teaspoon", "tsp"}
NATURAL_DEFAULT_ORDER = ["medium", "large", "small", "piece", "slice"]


def _portion_qty_head(desc: str) -> tuple[str, str]:
    """"1 cup, chopped" → ("1", "cup"): số lượng kiểu Việt và đơn vị tiếng Anh viết thường."""
    qty = "1"
    rest = desc.strip()
    m = _QTY.match(rest)
    if m:
        qty = _num_vi(float(m.group(1)))
        rest = m.group(2).strip()
    # "(cup)" → "cup"; bỏ phần mô tả thêm sau dấu phẩy hay trong ngoặc ("cup, chopped", "fl oz (no ice)").
    rest = re.sub(r"^\((.*)\)$", r"\1", rest).strip().lower()
    return qty, re.split(r"[,(]", rest)[0].strip()


def portion_label_vi(desc: str, grams: float) -> str:
    """Tên khẩu phần USDA ("1 cup, chopped", "3 (oz)", "1 serving (NLEA)") thành tiếng Việt kèm số gam."""
    qty, head = _portion_qty_head(desc)
    unit = PORTION_UNITS_VI.get(head)
    if unit is None:
        return f"1 phần ({_grams_vi(grams)} g)"
    return f"{qty} {unit} ({_grams_vi(grams)} g)"


def extract_portions(food_id: str, food_obj: dict) -> tuple[list[tuple], str | None]:
    portions = []
    heads: list[str] = []
    seen_labels = set()
    for idx, fp in enumerate(food_obj.get("foodPortions", [])):
        grams = fp.get("gramWeight")
        if not grams or grams <= 0:
            continue
        desc = (fp.get("portionDescription") or "").strip()
        if not desc:
            amt = fp.get("amount") or fp.get("value")
            mu = (fp.get("measureUnit") or {}).get("name") or ""
            mod = (fp.get("modifier") or "").strip()
            parts = []
            if amt and float(amt) != 1.0:
                parts.append(f"{float(amt):g}")
            elif amt:
                parts.append("1")
            if mu and mu.lower() != "undetermined":
                parts.append(mu)
            if mod and mod != "90000":
                parts.append(f"({mod})")
            desc = " ".join(parts).strip()
        if not desc or "quantity not specified" in desc.lower():
            continue
        # Tên tiếng Việt kèm số gam; hai khẩu phần ra cùng tên (cùng đơn vị, cùng số gam) chỉ giữ một.
        label = portion_label_vi(desc, float(grams))
        if label in seen_labels:
            continue
        seen_labels.add(label)
        pid = f"{food_id}:p{idx}"
        portions.append((pid, food_id, label, float(grams)))
        heads.append(_portion_qty_head(desc)[1])
        if len(portions) >= 5:
            break
    default_id = portions[0][0] if portions else None
    if heads and heads[0] in SPOON_UNITS:
        for unit in NATURAL_DEFAULT_ORDER:
            if unit in heads:
                default_id = portions[heads.index(unit)][0]
                break
    return portions, default_id


def macro_gaps(food_obj: dict) -> list[str]:
    """Đạm, béo, bột đường mà món **có năng lượng** thiếu số trong tệp USDA; rỗng khi đủ hoặc khi món không có năng lượng."""
    have = {
        (fn.get("nutrient") or {}).get("id") for fn in food_obj.get("foodNutrients", []) if fn.get("amount") is not None
    }
    if have.isdisjoint(ENERGY_USDA_IDS):
        return []
    return [key for key, ids in MACRO_USDA_IDS.items() if have.isdisjoint(ids)]


def zero_energy_rows(source_obj: dict) -> list[tuple]:
    """Dòng 0 kcal lấy từ bản cùng loại [source_obj]; dừng build nếu bản đó không ghi đủ bốn số 0."""
    amounts = {(fn.get("nutrient") or {}).get("id"): fn.get("amount") for fn in source_obj.get("foodNutrients", [])}
    for ids in (ENERGY_USDA_IDS, *MACRO_USDA_IDS.values()):
        if next((amounts[i] for i in ids if amounts.get(i) is not None), None) != 0:
            raise SystemExit(f"ZERO_ENERGY_FROM: {source_obj['fdcId']} không ghi đủ 0 kcal, 0 g đạm, béo, bột đường")
    return [("energyKcal", "food", None, 0.0, None, "kcal")]


def build_recipe_record(rec: dict, by_fdc: dict[str, list[tuple]], by_fdc_meta: dict[str, tuple[bool, bool, bool]]):
    total_grams = sum(ing["grams"] for ing in rec["ingredients"])
    acc: dict[tuple, float] = {}  # (nutrient_id, source, form, unit) -> amount per 100g dish
    ul_acc: dict[tuple, float] = {}
    has_unsep_niacin = False
    has_unsep_folate = False
    # Công thức chỉ "đã biết đường bổ sung" khi mọi nguyên liệu có lượng đều đã biết (FPED hoặc nguyên liệu thô 0 g).
    sugar_known = True
    # Năng lượng chỉ biết khi mọi nguyên liệu có lượng đều có số năng lượng (kể cả 0 kcal nguồn ghi rõ).
    energy_known = True

    for ing in rec["ingredients"]:
        fid = f"usda:{ing['fdcId']}"
        if fid not in by_fdc:
            raise KeyError(f"Công thức {rec['slug']} thiếu nguyên liệu fdcId={ing['fdcId']}")
        if ing["grams"] > 0:
            n_unsep, f_unsep, s_known = by_fdc_meta.get(fid, (False, False, False))
            has_unsep_niacin |= n_unsep
            has_unsep_folate |= f_unsep
            sugar_known &= s_known
            energy_known &= any(row[0] == "energyKcal" for row in by_fdc[fid])
        weight = ing["grams"] / total_grams
        for nid, src, form, amt, ul_amt, unit in by_fdc[fid]:
            key = (nid, src, form, unit)
            acc[key] = acc.get(key, 0.0) + amt * weight
            if ul_amt is not None:
                ul_acc[key] = ul_acc.get(key, 0.0) + ul_amt * weight

    food_id = f"recipe:{rec['slug']}"
    portions = []
    default_pid = None
    for p in rec["portions"]:
        portions.append((p["id"], food_id, p["label_vi"], float(p["grams"])))
        if p.get("default"):
            default_pid = p["id"]
    if default_pid is None and portions:
        default_pid = portions[0][0]

    search_blob = norm_ascii(f"{rec['name_vi']} {rec.get('aliases_vi', '')} {rec.get('name_en', '')}")
    food_row = (
        food_id,
        "recipe",
        rec["name_vi"],
        rec.get("name_en"),
        rec.get("aliases_vi"),
        search_blob,
        1,  # is_estimate
        1 if sugar_known else 0,  # added_sugar_known: mọi nguyên liệu đều đã biết đường bổ sung
        1 if has_unsep_niacin else 0,
        1 if has_unsep_folate else 0,
        default_pid,
    )
    nut_rows = []
    if sugar_known:
        # Mọi nguyên liệu đã biết mà không có đường thêm: ghi rõ 0 g.
        if not any(k[0] == "addedSugar" for k in acc):
            acc[("addedSugar", "food", None, "g")] = 0.0
    else:
        # Có nguyên liệu chưa rõ: giữ phần đã biết (vd. đường trắng) để vẫn báo khi riêng phần này đã vượt mức mỗi bữa;
        # added_sugar_known = 0 nên app vẫn hiện "chưa rõ đường bổ sung" (kiểm toán 24/12/2026, D08). Phần đã biết bằng 0
        # thì không ghi dòng 0.
        acc = {k: v for k, v in acc.items() if k[0] != "addedSugar" or v > 0}
    if not energy_known:
        # Không ghi tổng dở: app hiện "chưa rõ năng lượng".
        acc = {k: v for k, v in acc.items() if k[0] != "energyKcal"}
    for (nid, src, form, unit), amt in acc.items():
        ul_v = ul_acc.get((nid, src, form, unit))
        nut_rows.append((food_id, nid, src, form, round(amt, 5), None if ul_v is None else round(ul_v, 5), unit))
    return food_row, portions, nut_rows


def load_dataset(zip_name: str) -> list[dict]:
    with zipfile.ZipFile(CACHE / zip_name) as zf:
        raw = json.loads(zf.read(zf.namelist()[0]).decode("utf-8"))
        return next(iter(raw.values()))


SR_DROP_CATEGORIES = {
    "American Indian/Alaska Native Foods",
    "Baby Foods",
    "Fast Foods",
    "Meals, Entrees, and Side Dishes",
    "Restaurant Foods",
    "Snacks",
    "Sweets",
}


def _short_stem(desc: str) -> str:
    parts = [p.strip() for p in desc.split(",")]
    return norm_ascii(" ".join(parts[:2]))


def is_brand_or_redundant_sr(desc: str, category: str, seen_stems: set[str]) -> bool:
    if category in SR_DROP_CATEGORIES:
        return True
    # Bỏ các món mang tên hãng/thương hiệu Mỹ viết hoa (vd. KELLOGG'S, CAMPBELL'S)
    if re.search(r"\b[A-Z]{4,}(?:'S)?\b", desc) and not re.search(r"\b(USDA|NLEA)\b", desc):
        return True
    dl = desc.lower()
    # Bỏ hàng trăm biến thể cắt thịt Mỹ trùng lặp (choice/select/prime/trimmed to...)
    if category in ("Beef Products", "Pork Products", "Lamb, Veal, and Game Products"):
        if any(k in dl for k in ("trimmed to", "choice,", "select,", "prime,", "separable lean only")):
            return True
    # Bỏ SR Legacy trùng nhóm 2 vế đầu với Foundation/FNDDS (ưu tiên Foundation/FNDDS vì có tách folate & FPED)
    if _short_stem(desc) in seen_stems:
        return True
    return False


def build_db(include_all_sr: bool = True) -> tuple[int, int, int]:
    pack = json.loads(PACK_PATH.read_text(encoding="utf-8"))
    fped = load_fped_map()
    recipes = json.loads(RECIPES_PATH.read_text(encoding="utf-8"))
    recipe_fdc_ids = {ing["fdcId"] for r in recipes for ing in r["ingredients"]}

    foundation = load_dataset("foundation.zip")
    sr_legacy = load_dataset("sr_legacy.zip")
    fndds = load_dataset("fndds.zip")

    seen_norm_names = set()
    seen_stems = set()
    foods_rows = []
    portions_rows = []
    nutrient_rows = []
    by_fdc_nuts: dict[str, list[tuple]] = {}
    by_fdc_meta: dict[str, tuple[bool, bool]] = {}
    vi_seen: set[int] = set()
    vi_mismatch: list[str] = []
    missing_macros: list[str] = []
    alcohol_gaps: list[str] = []
    zero_energy = {int(o["fdcId"]): o for o in sr_legacy if int(o["fdcId"]) in ZERO_ENERGY_FROM.values()}

    def process_item(kind: str, obj: dict, force_keep: bool = False):
        fdc_id = int(obj["fdcId"])
        if kind == "usda_fndds" and int(obj.get("foodCode") or 0) == 11000000:
            return
        desc = (obj.get("description") or "").strip()
        if not desc or not obj.get("foodNutrients"):
            return

        if kind == "usda_sr" and not include_all_sr and not force_keep:
            cat_sr = (obj.get("foodCategory") or {}).get("description", "")
            if is_brand_or_redundant_sr(desc, cat_sr, seen_stems) or norm_ascii(desc) in seen_norm_names:
                return

        if kind == "usda_fndds":
            fc = int(obj["foodCode"])
            tsp = fped.get(fc)
            added_sugar_g = tsp * 4.2 if tsp is not None else None
            added_sugar_known = 1 if tsp is not None else 0
            cat = (obj.get("wweiaFoodCategory") or {}).get("wweiaFoodCategoryDescription", "")
        else:
            cat = (obj.get("foodCategory") or {}).get("description", "")
            if is_raw_zero_added_sugar(desc, cat):
                added_sugar_g = 0.0
                added_sugar_known = 1
            else:
                added_sugar_g = None
                added_sugar_known = 0

        nuts, niacin_unsep, folate_unsep = extract_nutrients(obj, added_sugar_g)
        niacin_unsep = niacin_unsep and may_have_added_niacin(desc, cat, obj["foodNutrients"])
        folate_unsep = folate_unsep and may_have_added_folic_acid(desc, cat)
        if not nuts:
            return
        if gap := alcohol_energy_gap(nuts, pack["energyPerGram"]):
            alcohol_gaps.append(f"{fdc_id} {desc!r}: {gap}")
        if fdc_id in ZERO_ENERGY_FROM:
            nuts = zero_energy_rows(zero_energy[ZERO_ENERGY_FROM[fdc_id]]) + nuts
        if gaps := macro_gaps(obj):
            missing_macros.append(f"{fdc_id} {desc!r}: có năng lượng nhưng thiếu {', '.join(gaps)}")

        food_id = f"usda:{fdc_id}"
        by_fdc_nuts[food_id] = nuts
        by_fdc_meta[food_id] = (niacin_unsep, folate_unsep, bool(added_sugar_known))
        vi = VI_NAMES.get(fdc_id)
        if vi is not None:
            if vi["usda"] != desc:
                vi_mismatch.append(f"{fdc_id}: tệp tên ghi {vi['usda']!r}, USDA ghi {desc!r}")
            vi_seen.add(fdc_id)
            vi_name, aliases_vi = vi["name"], "; ".join(vi["aliases"]) or None
        else:
            vi_name, aliases_vi = desc, None
        # Chỉ đưa tên tiếng Việt không dấu vào search_ascii; name_en đã được FTS5 đánh chỉ mục riêng.
        search_ascii = norm_ascii(f"{vi_name} {aliases_vi or ''}")
        # Bản thiếu năng lượng không hiện khi tìm, nên không được loại bản SR Legacy đủ số cùng tên.
        if any(row[0] == "energyKcal" for row in nuts):
            seen_norm_names.add(norm_ascii(desc))
            seen_stems.add(_short_stem(desc))

        p_rows, def_pid = extract_portions(food_id, obj)
        foods_rows.append((
            food_id,
            kind,
            vi_name,
            desc,
            aliases_vi,
            search_ascii,
            0,  # is_estimate
            added_sugar_known,
            1 if niacin_unsep else 0,
            1 if folate_unsep else 0,
            def_pid,
        ))
        portions_rows.extend(p_rows)
        for nid, src, form, amt, ul_amt, unit in nuts:
            nutrient_rows.append((food_id, nid, src, form, round(amt, 5), None if ul_amt is None else round(ul_amt, 5), unit))

    # Ưu tiên Foundation + FNDDS (có tách 1186/1187 và FPED), rồi SR Legacy
    for obj in foundation:
        process_item("usda_foundation", obj, force_keep=True)
    for obj in fndds:
        process_item("usda_fndds", obj, force_keep=True)
    for obj in sr_legacy:
        fid = int(obj["fdcId"])
        process_item("usda_sr", obj, force_keep=(fid in recipe_fdc_ids or fid in VI_NAMES))

    missing_vi = sorted(set(VI_NAMES) - vi_seen)
    if vi_mismatch or missing_vi:
        raise SystemExit(
            "vi_food_names.json không khớp bản USDA đang dùng:\n  "
            + "\n  ".join(vi_mismatch + [f"{i}: không có trong bản USDA đang dùng" for i in missing_vi])
        )
    if missing_macros:
        raise SystemExit(
            "App coi món có năng lượng là đủ đạm, béo, bột đường (không có dòng = 0 g), nhưng USDA thiếu số:\n  "
            + "\n  ".join(missing_macros)
        )

    if alcohol_gaps:
        raise SystemExit("Đạm, béo, carb và cồn cộng lại lệch quá 10% so với calo USDA công bố:\n  " + "\n  ".join(alcohol_gaps))

    # Công thức món Việt
    for rec in recipes:
        f_row, p_rows, n_rows = build_recipe_record(rec, by_fdc_nuts, by_fdc_meta)
        foods_rows.append(f_row)
        portions_rows.extend(p_rows)
        nutrient_rows.extend(n_rows)

    OUT_DB.parent.mkdir(parents=True, exist_ok=True)
    if OUT_DB.exists():
        OUT_DB.unlink()

    conn = sqlite3.connect(str(OUT_DB))
    cur = conn.cursor()
    cur.executescript(
        """
        CREATE TABLE meta (
          library_version TEXT NOT NULL,
          usda_release TEXT NOT NULL,
          fped_release TEXT NOT NULL,
          built_at TEXT NOT NULL,
          pack_version TEXT NOT NULL
        );
        CREATE TABLE foods (
          id TEXT PRIMARY KEY,
          kind TEXT NOT NULL,
          name_vi TEXT NOT NULL,
          name_en TEXT,
          aliases_vi TEXT,
          search_ascii TEXT NOT NULL,
          is_estimate INTEGER NOT NULL,
          added_sugar_known INTEGER NOT NULL,
          niacin_fortified_unseparated INTEGER NOT NULL,
          folate_unseparated INTEGER NOT NULL,
          default_portion_id TEXT
        );
        CREATE TABLE food_portions (
          id TEXT PRIMARY KEY,
          food_id TEXT NOT NULL,
          label_vi TEXT NOT NULL,
          grams REAL NOT NULL
        );
        CREATE TABLE food_nutrients_per_100g (
          food_id TEXT NOT NULL,
          nutrient_id TEXT NOT NULL,
          source TEXT NOT NULL,
          form TEXT,
          amount REAL NOT NULL,
          ul_amount REAL,
          unit TEXT NOT NULL
        );
        -- Nguyên liệu của món mẫu theo thứ tự trong vn_recipes.json, để chép sang Món nhà nấu
        -- (đặc tả docs/specs/home-recipe-from-template.md). Chỉ món kind = 'recipe' có dòng.
        CREATE TABLE recipe_ingredients (
          food_id TEXT NOT NULL,
          position INTEGER NOT NULL,
          ingredient_id TEXT NOT NULL,
          grams REAL NOT NULL,
          PRIMARY KEY (food_id, position)
        );
        CREATE INDEX idx_portions_food ON food_portions (food_id);
        CREATE INDEX idx_nutrients_food ON food_nutrients_per_100g (food_id);
        CREATE VIRTUAL TABLE foods_fts USING fts5(
          name_vi,
          aliases_vi,
          search_ascii,
          name_en,
          content='foods',
          content_rowid='rowid'
        );
        -- Chỉ mục giữ dấu: tìm khớp trọn từ đúng dấu ("bơ" khác "bò"), đặc tả docs/specs/food-search-exact-word.md.
        CREATE VIRTUAL TABLE foods_fts_vi USING fts5(
          name_vi,
          aliases_vi,
          content='foods',
          content_rowid='rowid',
          tokenize='unicode61 remove_diacritics 0'
        );
        """
    )
    cur.execute(
        "INSERT INTO meta VALUES (?, ?, ?, ?, ?)",
        (LIBRARY_VERSION, USDA_RELEASE, FPED_RELEASE, BUILT_AT, pack["version"]),
    )
    cur.executemany("INSERT INTO foods VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", foods_rows)
    cur.executemany("INSERT INTO food_portions VALUES (?, ?, ?, ?)", portions_rows)
    cur.executemany("INSERT INTO food_nutrients_per_100g VALUES (?, ?, ?, ?, ?, ?, ?)", nutrient_rows)
    cur.executemany(
        "INSERT INTO recipe_ingredients VALUES (?, ?, ?, ?)",
        [
            (f"recipe:{rec['slug']}", pos, f"usda:{ing['fdcId']}", float(ing["grams"]))
            for rec in recipes
            for pos, ing in enumerate(rec["ingredients"])
        ],
    )
    # Chỉ đưa món có số năng lượng vào chỉ mục tìm (kiểm toán 24/12/2026, D10): món thiếu vẫn nằm trong `foods` để món nhà
    # nấu đã lưu và lần ghi cũ đọc được theo mã.
    for table, columns in (("foods_fts", "name_vi, aliases_vi, search_ascii, name_en"), ("foods_fts_vi", "name_vi, aliases_vi")):
        cur.execute(
            f"INSERT INTO {table}(rowid, {columns}) SELECT rowid, {columns} FROM foods WHERE id IN "
            "(SELECT food_id FROM food_nutrients_per_100g WHERE nutrient_id = 'energyKcal') ORDER BY rowid"
        )
        cur.execute(f"INSERT INTO {table}({table}) VALUES ('optimize')")
    conn.commit()
    cur.execute("VACUUM")
    conn.close()
    return len(foods_rows), len(portions_rows), len(nutrient_rows)


def sparse_nutrients() -> list[str]:
    pack = json.loads(PACK_PATH.read_text(encoding="utf-8"))
    con = sqlite3.connect(f"file:{OUT_DB}?mode=ro", uri=True)
    try:
        return nutrients_without_food_data(con, pack)
    finally:
        con.close()


def update_manifest_only():
    """Chỉ tính lại các trường suy từ thư viện đã có (không dựng lại, SHA-256 không đổi)."""
    manifest = json.loads(OUT_MANIFEST.read_text(encoding="utf-8"))
    sha = hashlib.sha256(OUT_DB.read_bytes()).hexdigest()
    if sha != manifest["sha256"]:
        raise SystemExit(f"food_library.db không khớp manifest ({sha} != {manifest['sha256']})")
    manifest["nutrientsWithoutFoodData"] = sparse_nutrients()
    OUT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Manifest updated: nutrientsWithoutFoodData={manifest['nutrientsWithoutFoodData']}")


def main():
    if "--manifest-only" in sys.argv[1:]:
        update_manifest_only()
        return
    n_foods, n_portions, n_nuts = build_db(include_all_sr=True)
    raw_bytes = OUT_DB.read_bytes()
    zlib_bytes = len(zlib.compress(raw_bytes, level=9))
    print(f"Full build: {n_foods} món, {n_portions} khẩu phần, {n_nuts} dòng chất | "
          f"raw={len(raw_bytes)/1048576:.2f} MB, zlib={zlib_bytes/1048576:.2f} MB")

    if zlib_bytes > 4 * 1024 * 1024:
        print("Vượt ngưỡng nén 4 MB → lọc SR Legacy trùng tên chuẩn với Foundation/FNDDS...")
        n_foods, n_portions, n_nuts = build_db(include_all_sr=False)
        raw_bytes = OUT_DB.read_bytes()
        zlib_bytes = len(zlib.compress(raw_bytes, level=9))
        print(f"Filtered build: {n_foods} món, {n_portions} khẩu phần, {n_nuts} dòng chất | "
              f"raw={len(raw_bytes)/1048576:.2f} MB, zlib={zlib_bytes/1048576:.2f} MB")

    sha = hashlib.sha256(raw_bytes).hexdigest()
    manifest = {
        "libraryVersion": LIBRARY_VERSION,
        "sha256": sha,
        "usdaRelease": USDA_RELEASE,
        "fpedRelease": FPED_RELEASE,
        "builtAt": BUILT_AT,
        "foodCount": n_foods,
        "portionCount": n_portions,
        "nutrientRowCount": n_nuts,
        "rawBytes": len(raw_bytes),
        "compressedApproxBytes": zlib_bytes,
        "nutrientsWithoutFoodData": sparse_nutrients(),
    }
    OUT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Manifest written: sha256={sha}")


if __name__ == "__main__":
    main()
