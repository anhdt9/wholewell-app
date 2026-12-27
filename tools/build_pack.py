#!/usr/bin/env python3
"""Sinh gói dữ liệu tham chiếu (reference_pack.json) cho engine.

Chỉ lưu số liệu (sự kiện) theo cấu trúc riêng của dự án, kèm nguồn và link.
Không chép văn bản hay bố cục bảng của NASEM / LPI.

Chạy:  python3 tools/build_pack.py
Kết quả: packages/health_engine/assets/reference_pack.json và app/assets/reference_pack.json
"""
import json
import pathlib
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

# Tăng mỗi khi đổi nội dung gói hoặc cách tính của engine, kèm một dòng mới trong pack_history.json: báo cáo xuất ra ghi
# phiên bản này, hai báo cáo cùng phiên bản phải tính như nhau. verify_pack.py dừng nếu nội dung đổi mà phiên bản không đổi.
PACK_VERSION = "2026.12.27-1"
RETRIEVED = "2026-11-25"

# ---------------------------------------------------------------- nguồn
SOURCES = [
    {"id": "nasem_dri_summary", "label": "A",
     "title": "NASEM – bảng tóm tắt mức khuyến nghị (RDA, AI) và giới hạn an toàn (UL), cập nhật 2019",
     "url": "https://www.nationalacademies.org/read/25353/chapter/28",
     "via": "https://ods.od.nih.gov/healthinformation/nutrientrecommendations/",
     "retrieved": "2026-12-02",
     "quote": "Dietary Reference Intakes (DRIs): Recommended Dietary Allowances and Adequate Intakes, Vitamins",
     "quoteAt": "Phụ lục J, tiêu đề bảng"},
    {"id": "nasem_energy_2023", "label": "A",
     "title": "NASEM – Dietary Reference Intakes for Energy (2023), công thức mức năng lượng giữ cân (EER)",
     "url": "https://www.nationalacademies.org/read/26818/chapter/7",
     "retrieved": "2026-12-02",
     "quote": "Inactive TEE = 753.07 – (10.83 × age) + (6.50 × height) + (14.10 × weight)",
     "quoteAt": "Bảng 5-5"},
    # Năng lượng của cồn (đặc tả ruou-bia-nang-luong): cùng đoạn ghi 4 kcal/g đạm, carb và 9 kcal/g béo.
    {"id": "nasem_energy_factors", "label": "A",
     "title": "NASEM – Dietary Reference Intakes for Energy (2023), năng lượng của 1 gam đạm, béo, carb, cồn",
     "url": "https://www.nationalacademies.org/read/26818/chapter/3",
     "retrieved": "2026-12-27",
     "quote": "4 kcal/g for carbohydrate and protein, 9 kcal/g for fat, and 7 kcal/g for alcohol",
     "quoteAt": "Ch. 1, Introduction"},
    {"id": "nasem_amdr", "label": "A",
     "title": "NASEM – khoảng tỷ lệ năng lượng từ đạm, béo, carb (AMDR)",
     "url": "https://nap.nationalacademies.org/read/10490/chapter/13",
     "retrieved": "2026-12-02",
     "quote": "estimated to be 20 to 35 and 45 to 65 percent of energy for adults",
     "quoteAt": "Ch. 11, tr. 769"},
    {"id": "nasem_vit_e_2000", "label": "A",
     "title": "NASEM – Dietary Reference Intakes for Vitamin C, Vitamin E, Selenium, and Carotenoids (2000), Ch. 6 & Ch. 9",
     "url": "https://www.nationalacademies.org/read/9810/chapter/8",
     "retrieved": "2026-12-02",
     "quote": "1,000 mg (2,325 µmol)/day of any form of supplemental α-tocopherol",
     "quoteAt": "Ch. 6, tóm tắt"},
    {"id": "nih_ods_vit_e", "label": "A",
     "title": "NIH ODS – Vitamin E Fact Sheet for Health Professionals (cập nhật 19/10/2026)",
     "url": "https://ods.od.nih.gov/factsheets/VitaminE-HealthProfessional/",
     "retrieved": "2026-12-02",
     "quote": "Doses of up to 1,000 mg/day (1,500 IU/day of the natural form or 1,100 IU/day of the synthetic form)",
     "quoteAt": "mục Health Risks from Excessive Vitamin E"},
    {"id": "fda_21cfr_101_36", "label": "A",
     "title": "eCFR – 21 CFR 101.36 Nutrition labeling of dietary supplements",
     "url": "https://www.ecfr.gov/current/title-21/chapter-I/subchapter-B/part-101/subpart-C/section-101.36",
     "retrieved": "2026-11-28"},
    # Daily Value trên nhãn (đặc tả label-reading-accuracy, mục 4): tra bằng Claude in Chrome 13/12/2026 qua API chính
    # thức của eCFR (bản 20/11/2026) và CFR bản in 01/04/2015 trên govinfo (bảng trước sửa đổi 81 FR 33742, 27/05/2016).
    {"id": "fda_21cfr_101_9", "label": "A",
     "title": "eCFR – 21 CFR 101.9 Nutrition labeling of food, (c)(8)(iv) RDI và (c)(9) DRV",
     "url": "https://www.ecfr.gov/current/title-21/chapter-I/subchapter-B/part-101/subpart-A/section-101.9",
     "retrieved": "2026-12-13",
     "quote": "The following RDIs, nomenclature, and units of measure are established for the following vitamins and minerals",
     "quoteAt": "(c)(8)(iv)"},
    {"id": "fda_21cfr_101_9_2015", "label": "A",
     "title": "GPO – 21 CFR 101.9 (CFR bản in 01/04/2015), (c)(8)(iv): bảng RDI trước sửa đổi năm 2016",
     "url": "https://www.govinfo.gov/content/pkg/CFR-2015-title21-vol2/xml/CFR-2015-title21-vol2-sec101-9.xml",
     "retrieved": "2026-12-13",
     "quote": "The following RDIs and nomenclature are established for the following vitamins and minerals",
     "quoteAt": "(c)(8)(iv)"},
    {"id": "fda_unit_conversions", "label": "A",
     "title": "FDA – Guidance for Industry: Converting Units of Measure for Folate, Niacin, and Vitamins A, D, and E (2019); 21 CFR 101.9, 101.36",
     "url": "https://www.fda.gov/media/129863/download",
     "retrieved": "2026-12-02",
     "quote": "Table 3. Conversion factors from vitamin A (IU) to Vitamin A (mcg RAE)",
     "quoteAt": "tr. 19"},
    {"id": "dga_2025_2030", "label": "A",
     "title": "USDA, HHS – Dietary Guidelines for Americans 2025–2030",
     "url": "https://www.realfood.gov/documents/DGA.pdf",
     "retrieved": "2026-12-02",
     "quote": "one meal should contain no more than 10 grams of added sugars",
     "quoteAt": "trang in 4 (trang 5 của PDF)"},
    # Giới hạn natri (đặc tả nutrient-groups, chủ dự án duyệt thêm 07/12/2026); tra bằng Claude in Chrome 07/12/2026.
    {"id": "dga_2025_2030_sodium", "label": "A",
     "title": "USDA, HHS – Dietary Guidelines for Americans 2025–2030, mục Sodium (giới hạn natri)",
     "url": "https://www.realfood.gov/documents/DGA.pdf",
     "retrieved": "2026-12-07",
     "quote": "The general population, ages 14 and above, should consume less than 2,300 mg per day of sodium.",
     "quoteAt": "trang in 5 (trang 6 của PDF), mục Sodium"},
    {"id": "compendium_2024", "label": "A",
     "title": "2024 Adult Compendium of Physical Activities",
     "url": "https://pacompendium.com/adult-compendium/",
     "retrieved": "2026-12-02",
     "quote": "17152 2.8 Walking, 2.0 to 2.4 mph, level, slow pace, firm surface",
     "quoteAt": "trang Walking (17)"},
    {"id": "pag_2", "label": "A",
     "title": "HHS – Physical Activity Guidelines for Americans, bản 2 (2018)",
     "url": "https://odphp.health.gov/sites/default/files/2019-09/Physical_Activity_Guidelines_2nd_edition.pdf",
     "retrieved": "2026-12-02",
     "quote": "adults should do at least 150 minutes (2 hours and 30 minutes) to 300 minutes (5 hours) a week of moderate-intensity",
     "quoteAt": "Key Guidelines for Adults, tr. 8"},
    {"id": "nih_ods_calcium", "label": "A",
     "title": "NIH ODS – Calcium Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/",
     "retrieved": "2026-12-02",
     "quote": "calcium carbonate is 40% calcium by weight, whereas calcium citrate is 21% calcium",
     "quoteAt": "mục Dietary supplements"},
    {"id": "nih_ods_iron", "label": "A",
     "title": "NIH ODS – Iron Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Iron-HealthProfessional/",
     "retrieved": "2026-12-02",
     "quote": "ferrous fumarate is 33% elemental iron by weight, whereas ferrous sulfate is 20% and ferrous gluconate is 12% elemental iron",
     "quoteAt": "mục Dietary supplements"},
    {"id": "nih_ods_zinc", "label": "A",
     "title": "NIH ODS – Zinc Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Zinc-HealthProfessional/",
     "retrieved": "2026-11-23"},
    {"id": "nih_ods_vit_d", "label": "A",
     "title": "NIH ODS – Vitamin D Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/",
     "retrieved": "2026-11-23"},
    # Dạng chất trong viên bổ sung (đặc tả dang-chat-hap-thu): tra bằng Claude in Chrome 22–23/12/2026.
    {"id": "nih_ods_thiamin", "label": "A",
     "title": "NIH ODS – Thiamin Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Thiamin-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_riboflavin", "label": "A",
     "title": "NIH ODS – Riboflavin Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Riboflavin-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_niacin", "label": "A",
     "title": "NIH ODS – Niacin Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Niacin-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_pantothenic", "label": "A",
     "title": "NIH ODS – Pantothenic Acid Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/PantothenicAcid-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_vit_b6", "label": "A",
     "title": "NIH ODS – Vitamin B6 Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/VitaminB6-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_biotin", "label": "A",
     "title": "NIH ODS – Biotin Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Biotin-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_folate", "label": "A",
     "title": "NIH ODS – Folate Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_vit_b12", "label": "A",
     "title": "NIH ODS – Vitamin B12 Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_magnesium", "label": "A",
     "title": "NIH ODS – Magnesium Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Magnesium-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_vit_k", "label": "A",
     "title": "NIH ODS – Vitamin K Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/VitaminK-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_vit_c", "label": "A",
     "title": "NIH ODS – Vitamin C Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/VitaminC-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_selenium", "label": "A",
     "title": "NIH ODS – Selenium Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Selenium-HealthProfessional/",
     "retrieved": "2026-12-23"},
    {"id": "nih_ods_boron", "label": "A",
     "title": "NIH ODS – Boron Fact Sheet for Health Professionals",
     "url": "https://ods.od.nih.gov/factsheets/Boron-HealthProfessional/",
     "retrieved": "2026-12-23"},
]

MIN_PROFILE_AGE = 18


def _grp(id_, sex, stage, min_age, max_age, amdr_key, protein_per_kg, eer_type):
    return {
        "id": id_,
        "sex": sex,
        "stage": stage,
        "minAge": min_age,
        "maxAge": max_age,
        "amdrKey": amdr_key,
        "proteinPerKg": protein_per_kg,
        "eerType": eer_type,
    }


GROUPS_META = [
    _grp("m14_18", "male", "none", 14, 18, "age4_18", None, "none"),
    _grp("m19_30", "male", "none", 19, 30, "adult19", 0.8, "adult"),
    _grp("m31_50", "male", "none", 31, 50, "adult19", 0.8, "adult"),
    _grp("m51_70", "male", "none", 51, 70, "adult19", 0.8, "adult"),
    _grp("m71",    "male", "none", 71, None, "adult19", 0.8, "adult"),
    _grp("f14_18", "female", "none", 14, 18, "age4_18", None, "none"),
    _grp("f19_30", "female", "none", 19, 30, "adult19", 0.8, "adult"),
    _grp("f31_50", "female", "none", 31, 50, "adult19", 0.8, "adult"),
    _grp("f51_70", "female", "none", 51, 70, "adult19", 0.8, "adult"),
    _grp("f71",    "female", "none", 71, None, "adult19", 0.8, "adult"),
    _grp("p14_18", "female", "pregnant", 14, 18, "age4_18", None, "none"),
    _grp("p19_30", "female", "pregnant", 19, 30, "adult19", None, "pregnant"),
    _grp("p31_50", "female", "pregnant", 31, None, "adult19", None, "pregnant"),
    _grp("l14_18", "female", "lactating", 14, 18, "age4_18", None, "none"),
    _grp("l19_30", "female", "lactating", 19, 30, "adult19", None, "lactating"),
    _grp("l31_50", "female", "lactating", 31, None, "adult19", None, "lactating"),
]

GROUPS = [g["id"] for g in GROUPS_META]


def row(m14, m19, m31, m51, m71, f14, f19, f31, f51, f71, p14, p19, p31, l14, l19, l31):
    vals = [m14, m19, m31, m51, m71, f14, f19, f31, f51, f71, p14, p19, p31, l14, l19, l31]
    return {g: v for g, v in zip(GROUPS, vals) if v is not None}


def ul_adult(v14, v19_50, v51_70, v71, p14, p19, l14, l19):
    """UL theo nhóm; nam và nữ giống nhau ở mọi chất có UL cho người lớn."""
    d = {}
    for sex in ("m", "f"):
        d[f"{sex}14_18"] = v14
        d[f"{sex}19_30"] = v19_50
        d[f"{sex}31_50"] = v19_50
        d[f"{sex}51_70"] = v51_70
        d[f"{sex}71"] = v71
    d["p14_18"] = p14
    d["p19_30"] = p19
    d["p31_50"] = p19
    d["l14_18"] = l14
    d["l19_30"] = l19
    d["l31_50"] = l19
    return {k: v for k, v in d.items() if v is not None}


# ul_scope:
#   total        – mọi nguồn (thực phẩm + tăng cường + bổ sung)
#   supplement   – chỉ từ thuốc/bổ sung (magie)
#   synthetic    – dạng tổng hợp từ bổ sung + thực phẩm tăng cường (niacin, vitamin E)
#   ul_key       – UL so với một khóa khác (vitamin A: retinol; folate: folic acid)
NUTRIENTS = []


def nut(id_, name_vi, unit, kind, rda, ul=None, ul_scope="total", ul_key=None, group="vitamin", ul_source=None):
    n = {
        "id": id_, "nameVi": name_vi, "unit": unit, "group": group,
        "kind": kind, "target": rda, "ul": ul or {}, "ulScope": ul_scope,
        "ulKey": ul_key, "source": "nasem_dri_summary",
    }
    # Giới hạn lấy từ nguồn khác mức khuyến nghị (natri: Dietary Guidelines, NASEM không đặt UL cho natri).
    if ul_source is not None:
        n["ulSource"] = ul_source
    NUTRIENTS.append(n)


# ---------------------------------------------------------------- vitamin
nut("vitA", "Vitamin A", "ug_RAE", "RDA",
    row(900, 900, 900, 900, 900, 700, 700, 700, 700, 700, 750, 770, 770, 1200, 1300, 1300),
    ul_adult(2800, 3000, 3000, 3000, 2800, 3000, 2800, 3000), "total", ul_key="retinol")
nut("retinol", "Vitamin A dạng có sẵn (retinol)", "ug", "NONE", {},
    ul_adult(2800, 3000, 3000, 3000, 2800, 3000, 2800, 3000), "total")
nut("vitC", "Vitamin C", "mg", "RDA",
    row(75, 90, 90, 90, 90, 65, 75, 75, 75, 75, 80, 85, 85, 115, 120, 120),
    ul_adult(1800, 2000, 2000, 2000, 1800, 2000, 1800, 2000))
nut("vitD", "Vitamin D", "ug", "RDA",
    row(15, 15, 15, 15, 20, 15, 15, 15, 15, 20, 15, 15, 15, 15, 15, 15),
    ul_adult(100, 100, 100, 100, 100, 100, 100, 100))
nut("vitE", "Vitamin E (alpha-tocopherol)", "mg", "RDA",
    row(15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 19, 19, 19),
    ul_adult(800, 1000, 1000, 1000, 800, 1000, 800, 1000), "synthetic")
nut("vitK", "Vitamin K", "ug", "AI",
    row(75, 120, 120, 120, 120, 75, 90, 90, 90, 90, 75, 90, 90, 75, 90, 90))
nut("thiamin", "Vitamin B1 (thiamin)", "mg", "RDA",
    row(1.2, 1.2, 1.2, 1.2, 1.2, 1.0, 1.1, 1.1, 1.1, 1.1, 1.4, 1.4, 1.4, 1.4, 1.4, 1.4))
nut("riboflavin", "Vitamin B2 (riboflavin)", "mg", "RDA",
    row(1.3, 1.3, 1.3, 1.3, 1.3, 1.0, 1.1, 1.1, 1.1, 1.1, 1.4, 1.4, 1.4, 1.6, 1.6, 1.6))
nut("niacin", "Vitamin B3 (niacin)", "mg_NE", "RDA",
    row(16, 16, 16, 16, 16, 14, 14, 14, 14, 14, 18, 18, 18, 17, 17, 17),
    ul_adult(30, 35, 35, 35, 30, 35, 30, 35), "synthetic")
nut("vitB6", "Vitamin B6", "mg", "RDA",
    row(1.3, 1.3, 1.3, 1.7, 1.7, 1.2, 1.3, 1.3, 1.5, 1.5, 1.9, 1.9, 1.9, 2.0, 2.0, 2.0),
    ul_adult(80, 100, 100, 100, 80, 100, 80, 100))
nut("folate", "Folate", "ug_DFE", "RDA",
    row(400, 400, 400, 400, 400, 400, 400, 400, 400, 400, 600, 600, 600, 500, 500, 500),
    ul_adult(800, 1000, 1000, 1000, 800, 1000, 800, 1000), "total", ul_key="folicAcid")
nut("folicAcid", "Axit folic (dạng tổng hợp)", "ug", "NONE", {},
    ul_adult(800, 1000, 1000, 1000, 800, 1000, 800, 1000), "total")
nut("vitB12", "Vitamin B12", "ug", "RDA",
    row(2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.6, 2.6, 2.6, 2.8, 2.8, 2.8))
nut("pantothenic", "Vitamin B5 (axit pantothenic)", "mg", "AI",
    row(5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6, 6, 6, 7, 7, 7))
nut("biotin", "Biotin", "ug", "AI",
    row(25, 30, 30, 30, 30, 25, 30, 30, 30, 30, 30, 30, 30, 35, 35, 35))
nut("choline", "Choline", "mg", "AI",
    row(550, 550, 550, 550, 550, 400, 425, 425, 425, 425, 450, 450, 450, 550, 550, 550),
    ul_adult(3000, 3500, 3500, 3500, 3000, 3500, 3000, 3500))

# ---------------------------------------------------------------- khoáng
G = "mineral"
nut("calcium", "Canxi", "mg", "RDA",
    row(1300, 1000, 1000, 1000, 1200, 1300, 1000, 1000, 1200, 1200, 1300, 1000, 1000, 1300, 1000, 1000),
    ul_adult(3000, 2500, 2000, 2000, 3000, 2500, 3000, 2500), group=G)
nut("chromium", "Crom", "ug", "AI",
    row(35, 35, 35, 30, 30, 24, 25, 25, 20, 20, 29, 30, 30, 44, 45, 45), group=G)
nut("copper", "Đồng", "ug", "RDA",
    row(890, 900, 900, 900, 900, 890, 900, 900, 900, 900, 1000, 1000, 1000, 1300, 1300, 1300),
    ul_adult(8000, 10000, 10000, 10000, 8000, 10000, 8000, 10000), group=G)
nut("fluoride", "Florua", "mg", "AI",
    row(3, 4, 4, 4, 4, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3),
    ul_adult(10, 10, 10, 10, 10, 10, 10, 10), group=G)
nut("iodine", "Iốt", "ug", "RDA",
    row(150, 150, 150, 150, 150, 150, 150, 150, 150, 150, 220, 220, 220, 290, 290, 290),
    ul_adult(900, 1100, 1100, 1100, 900, 1100, 900, 1100), group=G)
nut("iron", "Sắt", "mg", "RDA",
    row(11, 8, 8, 8, 8, 15, 18, 18, 8, 8, 27, 27, 27, 10, 9, 9),
    ul_adult(45, 45, 45, 45, 45, 45, 45, 45), group=G)
nut("magnesium", "Magie", "mg", "RDA",
    row(410, 400, 420, 420, 420, 360, 310, 320, 320, 320, 400, 350, 360, 360, 310, 320),
    ul_adult(350, 350, 350, 350, 350, 350, 350, 350), "supplement", group=G)
nut("manganese", "Mangan", "mg", "AI",
    row(2.2, 2.3, 2.3, 2.3, 2.3, 1.6, 1.8, 1.8, 1.8, 1.8, 2.0, 2.0, 2.0, 2.6, 2.6, 2.6),
    ul_adult(9, 11, 11, 11, 9, 11, 9, 11), group=G)
nut("molybdenum", "Molypden", "ug", "RDA",
    row(43, 45, 45, 45, 45, 43, 45, 45, 45, 45, 50, 50, 50, 50, 50, 50),
    ul_adult(1700, 2000, 2000, 2000, 1700, 2000, 1700, 2000), group=G)
nut("phosphorus", "Phốt pho", "mg", "RDA",
    row(1250, 700, 700, 700, 700, 1250, 700, 700, 700, 700, 1250, 700, 700, 1250, 700, 700),
    ul_adult(4000, 4000, 4000, 3000, 3500, 3500, 4000, 4000), group=G)
nut("selenium", "Selen", "ug", "RDA",
    row(55, 55, 55, 55, 55, 55, 55, 55, 55, 55, 60, 60, 60, 70, 70, 70),
    ul_adult(400, 400, 400, 400, 400, 400, 400, 400), group=G)
nut("zinc", "Kẽm", "mg", "RDA",
    row(11, 11, 11, 11, 11, 9, 8, 8, 8, 8, 12, 11, 11, 13, 12, 12),
    ul_adult(34, 40, 40, 40, 34, 40, 34, 40), group=G)
nut("potassium", "Kali", "mg", "AI",
    row(3000, 3400, 3400, 3400, 3400, 2300, 2600, 2600, 2600, 2600, 2600, 2900, 2900, 2500, 2800, 2800), group=G)
# Mức khuyến nghị (AI) 1.500 mg: NASEM. Giới hạn 2.300 mg/ngày cho mọi nhóm từ 14 tuổi (gồm mang thai, cho con bú):
# Dietary Guidelines 2025–2030, mục Sodium ("ages 14 and above ... less than 2,300 mg per day"), tính mọi nguồn.
nut("sodium", "Natri", "mg", "AI",
    row(*([1500] * 16)),
    ul_adult(2300, 2300, 2300, 2300, 2300, 2300, 2300, 2300), "total", group=G, ul_source="dga_2025_2030_sodium")
nut("chloride", "Clorua", "mg", "AI",
    row(2300, 2300, 2300, 2000, 1800, 2300, 2300, 2300, 2000, 1800, 2300, 2300, 2300, 2300, 2300, 2300),
    ul_adult(3600, 3600, 3600, 3600, 3600, 3600, 3600, 3600), group=G)
nut("boron", "Bo", "mg", "NONE", {},
    ul_adult(17, 20, 20, 20, 17, 20, 17, 20), group=G)
nut("nickel", "Niken", "mg", "NONE", {},
    ul_adult(1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0), group=G)
nut("vanadium", "Vanadi", "mg", "NONE", {},
    ul_adult(None, 1.8, 1.8, 1.8, None, None, None, None), group=G)

# ---------------------------------------------------------------- đa lượng
M = "macro"
nut("water", "Tổng nước (gồm nước trong thức ăn)", "L", "AI",
    row(3.3, 3.7, 3.7, 3.7, 3.7, 2.3, 2.7, 2.7, 2.7, 2.7, 3.0, 3.0, 3.0, 3.8, 3.8, 3.8), group=M)
nut("carbohydrate", "Carb (carbohydrate)", "g", "RDA",
    row(130, 130, 130, 130, 130, 130, 130, 130, 130, 130, 175, 175, 175, 210, 210, 210), group=M)
nut("fiber", "Chất xơ", "g", "AI",
    row(38, 38, 38, 30, 30, 26, 25, 25, 21, 21, 28, 28, 28, 29, 29, 29), group=M)
nut("protein", "Đạm (protein)", "g", "RDA",
    row(52, 56, 56, 56, 56, 46, 46, 46, 46, 46, 71, 71, 71, 71, 71, 71), group=M)
nut("linoleic", "Axit linoleic (omega-6)", "g", "AI",
    row(16, 17, 17, 14, 14, 11, 12, 12, 11, 11, 13, 13, 13, 13, 13, 13), group=M)
nut("ala", "Axit alpha-linolenic (omega-3)", "g", "AI",
    row(1.6, 1.6, 1.6, 1.6, 1.6, 1.1, 1.1, 1.1, 1.1, 1.1, 1.4, 1.4, 1.4, 1.3, 1.3, 1.3), group=M)

# ---------------------------------------------------------------- năng lượng
# TEE = a + b*tuổi + c*cao(cm) + d*nặng(kg) [+ e*tuần thai]
EER = {
    "source": "nasem_energy_2023",
    "palRanges19": {"inactive": [1.00, 1.53], "lowActive": [1.53, 1.68],
                    "active": [1.68, 1.85], "veryActive": [1.85, 2.50]},
    "adult": {
        "male": {
            "inactive":   {"a": 753.07, "age": -10.83, "height": 6.50, "weight": 14.10},
            "lowActive":  {"a": 581.47, "age": -10.83, "height": 8.30, "weight": 14.94},
            "active":     {"a": 1004.82, "age": -10.83, "height": 6.52, "weight": 15.91},
            "veryActive": {"a": -517.88, "age": -10.83, "height": 15.61, "weight": 19.11},
        },
        "female": {
            "inactive":   {"a": 584.90, "age": -7.01, "height": 5.72, "weight": 11.71},
            "lowActive":  {"a": 575.77, "age": -7.01, "height": 6.60, "weight": 12.14},
            "active":     {"a": 710.25, "age": -7.01, "height": 6.54, "weight": 12.34},
            "veryActive": {"a": 511.83, "age": -7.01, "height": 9.07, "weight": 12.56},
        },
    },
    # quý 2 và 3; quý 1 dùng phương trình nữ không mang thai
    "pregnancy": {
        "inactive":   {"a": 1131.20, "age": -2.04, "height": 0.34, "weight": 12.15, "gestWeek": 9.16},
        "lowActive":  {"a": 693.35, "age": -2.04, "height": 5.73, "weight": 10.20, "gestWeek": 9.16},
        "active":     {"a": -223.84, "age": -2.04, "height": 13.23, "weight": 8.15, "gestWeek": 9.16},
        "veryActive": {"a": -779.72, "age": -2.04, "height": 18.45, "weight": 8.73, "gestWeek": 9.16},
    },
    "pregnancyFirstTrimesterMaxWeek": 13,
    # năng lượng tích lũy theo BMI trước khi mang thai (kcal/ngày)
    "pregnancyDeposition": {"underweight": 300, "normal": 200, "overweight": 150, "obese": -50},
    # cho con bú: cộng chi phí tạo sữa, trừ năng lượng huy động từ mô
    "lactation": {"0_6": {"milk": 540, "mobilization": 140}, "7_12": {"milk": 380, "mobilization": 0}},
    "note": "EER là mức giữ cân; không thiết kế cho mục tiêu tăng hoặc giảm cân",
}

AMDR = {"source": "nasem_amdr",
        "adult19": {"protein": [10, 35], "fat": [20, 35], "carbohydrate": [45, 65]},
        "age4_18": {"protein": [10, 30], "fat": [25, 35], "carbohydrate": [45, 65]}}

# DGA 2025–2030, trang in 4 (tra lại 02/12/2026): "no amount of added sugars ... is recommended",
# "one meal should contain no more than 10 grams of added sugars". Không có giới hạn theo %
# năng lượng/ngày (mức 10% của bản 2020–2025; 10% ở bản mới là của chất béo bão hòa).
ADDED_SUGAR = {"source": "dga_2025_2030", "maxGramsPerMeal": 10}

ENERGY_PER_GRAM = {"source": "nasem_energy_factors",
                   "protein": 4, "carbohydrate": 4, "fat": 9, "alcohol": 7,
                   "note": "hệ số Atwater chung"}

# ---------------------------------------------------------------- vận động
ACTIVITIES = [
    # code, MET, tên tiếng Việt, muscleStrengthening (theo PAG bản 2, 2018)
    ("17152", 2.8, "Đi bộ chậm (3,2–3,9 km/h)", False),
    ("17170", 3.0, "Đi bộ 4 km/h", False),
    ("17190", 3.8, "Đi bộ vừa (4,5–5,5 km/h)", False),
    ("17200", 4.8, "Đi bộ nhanh (5,6–6,3 km/h)", False),
    ("17220", 5.5, "Đi bộ rất nhanh (6,4–7,1 km/h)", False),
    ("17230", 7.0, "Đi bộ rất nhanh (7,2–7,9 km/h)", False),
    ("17160", 3.5, "Đi dạo", False),
    ("17080", 6.0, "Leo núi, đi bộ đường dài", False),
    ("17131", 6.8, "Leo cầu thang", False),
    ("12020", 7.5, "Chạy bộ nhẹ (tự chọn tốc độ)", False),
    ("12028", 6.5, "Chạy 6,4–6,8 km/h", False),
    ("12030", 8.5, "Chạy 8,0–8,4 km/h", False),
    ("12050", 9.3, "Chạy 9,7–10,1 km/h", False),
    ("12060", 10.5, "Chạy 10,8 km/h", False),
    ("12070", 11.0, "Chạy 11,3 km/h", False),
    ("12090", 12.0, "Chạy 12,9 km/h", False),
    ("12110", 13.0, "Chạy 14,5 km/h", False),
    ("12120", 14.8, "Chạy 16,1 km/h", False),
    ("01010", 4.0, "Đạp xe nhẹ (dưới 16 km/h)", False),
    ("01011", 6.8, "Đạp xe đi làm", False),
    ("01020", 6.8, "Đạp xe 16–19 km/h", False),
    ("01030", 8.0, "Đạp xe 19–22 km/h", False),
    ("01040", 10.0, "Đạp xe 22–25 km/h", False),
    ("01214", 4.0, "Xe đạp tập, nhẹ", False),
    ("01220", 6.0, "Xe đạp tập, vừa", False),
    ("01236", 10.8, "Xe đạp tập, mạnh", False),
    ("02054", 3.5, "Tập tạ nhiều bài, 8–15 lần", True),
    ("02050", 6.0, "Tập tạ nặng, thể hình", True),
    ("02024", 2.8, "Bài tập thể lực nhẹ (plank, gập bụng)", True),
    ("02022", 3.8, "Bài tập thể lực vừa (chống đẩy, lunge)", True),
    ("02020", 7.5, "Bài tập thể lực mạnh (burpee, nhảy)", True),
    ("02150", 2.3, "Yoga Hatha", False),
    ("02160", 4.0, "Power yoga", False),
    ("02105", 2.8, "Pilates", False),
    ("02048", 5.0, "Máy elliptical, vừa", False),
    ("02071", 5.0, "Máy chèo thuyền, vừa", False),
    ("02035", 5.0, "Circuit training, vừa", True),
    ("02040", 7.5, "Circuit training, mạnh", True),
    ("02210", 7.0, "HIIT, vừa", False),
    ("02214", 11.0, "HIIT, mạnh", False),
    ("02068", 11.0, "Nhảy dây", False),
    ("02101", 2.3, "Giãn cơ nhẹ", False),
    ("15030", 5.5, "Cầu lông phong trào", False),
    ("15020", 7.0, "Cầu lông thi đấu", False),
    ("15610", 7.0, "Bóng đá phong trào", False),
    ("15605", 9.5, "Bóng đá thi đấu", False),
    ("15055", 7.5, "Bóng rổ", False),
    ("15720", 3.0, "Bóng chuyền phong trào", False),
    ("15675", 6.8, "Quần vợt, vừa", False),
    ("15660", 4.0, "Bóng bàn", False),
    ("15670", 3.3, "Thái cực quyền, khí công", False),
    ("18240", 5.8, "Bơi sải chậm", False),
    ("18230", 9.8, "Bơi sải nhanh", False),
    ("18310", 6.0, "Bơi thư giãn", False),
    ("18265", 5.3, "Bơi ếch", False),
    ("18255", 4.8, "Bơi ngửa", False),
    ("18355", 5.5, "Thể dục dưới nước", False),
]

# Chỉ tập tăng cơ (tạ, chống đẩy, plank): tính ngày tập tăng cơ, không tính phút vào 150–300 phút hoạt động aerobic
# (chủ dự án duyệt 17/12/2026 theo docs/cho-quyet-2026-12-17.md, mục 3). Circuit training, bài thể lực mạnh (burpee,
# nhảy) vẫn tính cả hai.
STRENGTH_ONLY = {"02054", "02050", "02024", "02022"}

PAG = {"source": "pag_2", "moderateMinMet": 3.0, "vigorousMinMet": 6.0,
       "weeklyModerateMin": [150, 300], "weeklyVigorousMin": [75, 150],
       "strengthDaysPerWeek": 2,
       # Phút tương đương vừa = phút vừa + hệ số × phút mạnh (đối chiếu bản PDF đầy đủ bằng Claude in Chrome).
       "vigorousToModerate": {
           "factor": 2,
           "url": "https://odphp.health.gov/sites/default/files/2019-09/Physical_Activity_Guidelines_2nd_edition.pdf",
           "accessedDate": "2026-12-12",
           "quote": "2 minutes of moderate-intensity activity counts the same as 1 minute of vigorous-intensity activity",
           "quoteAt": "Chapter 4. Active Adults, How Intense?, tr. 58"},
       # Phút 150–300 là hoạt động aerobic; tập tăng cơ là phần riêng (đối chiếu bằng Claude in Chrome).
       "strengthOnly": {
           "url": "https://odphp.health.gov/our-work/nutrition-physical-activity/physical-activity-guidelines/"
                  "current-guidelines/top-10-things-know",
           "accessedDate": "2026-12-17",
           "quote": "Adults also need muscle-strengthening activity, like lifting weights or doing push-ups",
           "quoteAt": "Top 10 Things to Know About the Second Edition, mục 3"}}

# Gợi ý mức vận động cho EER từ nhật ký (heuristic của app, KHÔNG phải chuẩn):
# phút tương đương vừa mỗi ngày (phút mạnh nhân PAG.vigorousToModerate.factor) trung bình 7 ngày.
# Chỉ gợi ý khi ít nhất minLoggedDays trong 7 ngày có mục nhật ký và có buổi tập (chốt 04/12/2026).
PAL_SUGGESTION = {"kind": "app_heuristic",
                  "minLoggedDays": 4,
                  "moderateEquivalentMinPerDay": {"lowActive": 30, "active": 60, "veryActive": 120},
                  "note": "Chỉ là gợi ý; người dùng tự xác nhận mức vận động"}

UNIT_CONVERSIONS = {
    "vitD_IU_to_ug": 0.025,
    "vitA_retinol_IU_to_ug_RAE": 0.3,
    "vitA_supplemental_betacarotene_IU_to_ug_RAE": 0.3,
    "vitA_food_betacarotene_IU_to_ug_RAE": 0.05,
    # Beta-caroten bổ sung ghi theo khối lượng ("Beta-Carotene 6 mg"): 2 µg beta-caroten bằng 1 µg RAE. Chỉ cho thực
    # phẩm bổ sung (FDA dùng hệ số khác cho beta-caroten trong thức ăn; app không có món nào ghi theo khối lượng này).
    "vitA_supplemental_betacarotene_ug_to_ug_RAE": 1 / 2,
    # Đối chiếu nguyên văn 25/12/2026 qua API chính thức của eCFR (bản 22/12/2026), vì trang eCFR cho người đọc chặn
    # trình duyệt tự động: https://www.ecfr.gov/api/versioner/v1/full/2026-12-22/title-21.xml?part=101&section=101.9
    "vitA_supplemental_betacarotene_mass": {
        "source": "fda_21cfr_101_9",
        "paragraph": "(c)(8)(iv), chú thích 3",
        "url": "https://www.ecfr.gov/current/title-21/chapter-I/subchapter-B/part-101/subpart-A/section-101.9",
        "accessedDate": "2026-12-25",
        "quote": "1 microgram RAE = 1 microgram retinol, 2 micrograms supplemental β-carotene",
    },
    "vitE_natural_IU_to_mg": 0.67,
    "vitE_synthetic_IU_to_mg": 0.45,
    "vitE_ul_natural_IU_to_mg": 0.67,
    "vitE_ul_synthetic_IU_to_mg": 1000 / 1100,
    # Vitamin E ghi theo mg: FDA quy đổi thẳng giữa mg trên nhãn và mg dạng tổng hợp (all-rac). Không đi vòng qua hai hệ
    # số IU ở trên: chúng đã làm tròn, ghép lại ra 2,0202 nên 500 mg trên nhãn thành 1.010 mg.
    "vitE_label_mg_to_allrac_mg": 2,
    # Đối chiếu nguyên văn 26/12/2026 bằng Claude in Chrome; NIH ODS ghi cùng quan hệ ("One mg vitamin E
    # (alpha-tocopherol) is equivalent to 1 mg RRR-alpha-tocopherol or 2 mg all rac-alpha-tocopherol").
    "vitE_label_mg": {
        "source": "fda_unit_conversions",
        "paragraph": "tr. 4, chú thích 6; tr. 25, Bảng 5; 21 CFR 101.9(c)(8)(iv), chú thích 4",
        "url": "https://www.fda.gov/media/129863/download",
        "accessedDate": "2026-12-26",
        "quote": "1 mg α-tocopherol (label claim) = 1 mg α-tocopherol = 1 mg RRR-α-tocopherol = 2 mg all-rac-α-tocopherol",
    },
    "folicAcid_ug_to_ug_DFE": 1.7,
    "vitaminEEsters": {},
    "compounds": {
        # NIH ODS Calcium Fact Sheet (tra 25/11/2026):
        # "calcium carbonate is 40% calcium by weight, whereas calcium citrate is 21% calcium"
        "calcium": {
            "calcium_carbonate": 0.40,
            "calcium_citrate": 0.21,
        },
        # NIH ODS Iron Fact Sheet (tra 25/11/2026):
        # "ferrous fumarate is 33% elemental iron by weight, whereas ferrous sulfate is 20% and ferrous gluconate is 12% elemental iron"
        "iron": {
            "ferrous_fumarate": 0.33,
            "ferrous_sulfate": 0.20,
            "ferrous_gluconate": 0.12,
        },
    },
    "source": "fda_unit_conversions",
    "ulSource": "nih_ods_vit_e",
    "ulCrossRefSource": "nasem_vit_e_2000",
    "note": "Hệ số RDA/IU theo FDA 2019 Bảng 3 (FDA-2016-D-4484, tr. 19; 21 CFR 101.9/101.36); vitamin E ghi theo mg đổi thẳng 1 mg trên nhãn = 2 mg dạng tổng hợp (FDA 2019 Bảng 5); hệ số UL/IU vitamin E theo NASEM 2000 Bảng 9-1 và NIH ODS (tra 25/11/2026); tỷ lệ nguyên tố hợp chất theo NIH ODS (tra 25/11/2026)",
}

COMPOUND_META = {
    "calcium": {
        "calcium_carbonate": {"nameVi": "Canxi carbonat (40%)", "source": "nih_ods_calcium"},
        "calcium_citrate": {"nameVi": "Canxi citrat (21%)", "source": "nih_ods_calcium"},
    },
    "iron": {
        "ferrous_fumarate": {"nameVi": "Sắt fumarat (33%)", "source": "nih_ods_iron"},
        "ferrous_sulfate": {"nameVi": "Sắt sulfat (20%)", "source": "nih_ods_iron"},
        "ferrous_gluconate": {"nameVi": "Sắt gluconat (12%)", "source": "nih_ods_iron"},
    },
}

# Lượng ghi trên bảng Supplement Facts là lượng nguyên tố, kể cả khi ghi nguồn trong ngoặc
# ("Calcium (as calcium carbonate)"). Đặc tả label-scan-inventory, Bổ sung 1, mục B1.8.
# Đối chiếu nguyên văn ngày 28/11/2026 bằng Claude in Chrome qua API chính thức của eCFR
# (https://www.ecfr.gov/api/versioner/v1/full/2026-11-20/title-21.xml?part=101&section=101.36;
# trang eCFR cho người đọc đòi CAPTCHA). Bản hiện hành: sửa đổi gần nhất 83 FR 65502, 21/12/2018.
SUPPLEMENT_FACTS_ELEMENTAL = {
    "source": "fda_21cfr_101_36",
    "paragraph": "(b)(2)(ii), (d)",
    "url": "https://www.ecfr.gov/current/title-21/chapter-I/subchapter-B/part-101/subpart-C/section-101.36",
    "accessedDate": "2026-11-28",
    "quote": "The quantitative amounts by weight shall represent the weight of the dietary ingredient rather than the weight of the source of the dietary ingredient",
    "markers": ["as", "from"],
    "nutrients": ["calcium", "iron"],
}

# Daily Value của FDA trên nhãn: CHỈ để bắt lỗi đọc số (đặc tả label-reading-accuracy, mục 4; chủ dự án duyệt
# 12/12/2026). Không hiện cho người dùng, không so với mức khuyến nghị. Lượng đọc được lệch từ 3 lần trở lên với lượng
# mà % in trên nhãn ngụ ý theo mọi bảng cùng loại đơn vị thì dòng là "cần kiểm"; app không tự sửa số.
# Hai bảng vì nhãn cũ còn trên thị trường in % theo bảng trước năm 2016. Cột "Adults and children ≥ 4 years".
# Đơn vị là tên LabelUnit của engine (ug, mg, ugRae, ugDfe, mgNe, iu).
LABEL_DAILY_VALUES = {
    "use": "label_ocr_check_only",
    "mismatchFactor": 3.0,
    "editions": [
        {
            "id": "2016",
            "source": "fda_21cfr_101_9",
            "paragraph": "(c)(8)(iv), (c)(9)",
            "url": "https://www.ecfr.gov/current/title-21/chapter-I/subchapter-B/part-101/subpart-A/section-101.9",
            "accessedDate": "2026-12-13",
            "quote": "The following RDIs, nomenclature, and units of measure are established for the following vitamins and minerals",
            "values": {
                "vitD": [20, "ug"], "calcium": [1300, "mg"], "iron": [18, "mg"], "potassium": [4700, "mg"],
                "vitA": [900, "ugRae"], "vitC": [90, "mg"], "vitE": [15, "mg"], "vitK": [120, "ug"],
                "thiamin": [1.2, "mg"], "riboflavin": [1.3, "mg"], "niacin": [16, "mgNe"], "vitB6": [1.7, "mg"],
                "folate": [400, "ugDfe"], "vitB12": [2.4, "ug"], "biotin": [30, "ug"], "pantothenic": [5, "mg"],
                "phosphorus": [1250, "mg"], "iodine": [150, "ug"], "magnesium": [420, "mg"], "zinc": [11, "mg"],
                "selenium": [55, "ug"], "copper": [0.9, "mg"], "manganese": [2.3, "mg"], "chromium": [35, "ug"],
                "molybdenum": [45, "ug"], "chloride": [2300, "mg"], "choline": [550, "mg"],
                # (c)(9), DRV
                "sodium": [2300, "mg"],
            },
        },
        {
            "id": "pre2016",
            "source": "fda_21cfr_101_9_2015",
            "paragraph": "(c)(8)(iv)",
            "url": "https://www.govinfo.gov/content/pkg/CFR-2015-title21-vol2/xml/CFR-2015-title21-vol2-sec101-9.xml",
            "accessedDate": "2026-12-13",
            "quote": "The following RDIs and nomenclature are established for the following vitamins and minerals",
            "values": {
                "vitA": [5000, "iu"], "vitC": [60, "mg"], "calcium": [1000, "mg"], "iron": [18, "mg"],
                "vitD": [400, "iu"], "vitE": [30, "iu"], "vitK": [80, "ug"], "thiamin": [1.5, "mg"],
                "riboflavin": [1.7, "mg"], "niacin": [20, "mg"], "vitB6": [2.0, "mg"], "folate": [400, "ug"],
                "vitB12": [6, "ug"], "biotin": [300, "ug"], "pantothenic": [10, "mg"], "phosphorus": [1000, "mg"],
                "iodine": [150, "ug"], "magnesium": [400, "mg"], "zinc": [15, "mg"], "selenium": [70, "ug"],
                "copper": [2.0, "mg"], "manganese": [2.0, "mg"], "chromium": [120, "ug"], "molybdenum": [75, "ug"],
                "chloride": [3400, "mg"],
            },
        },
    ],
}

# Quy tắc lịch (tra NIH ODS Health Professional fact sheets ngày 23/11/2026, docs/plan.md mục 4).
# Mọi quy tắc đều chạy bằng dữ liệu ở cả Python reference_engine và Dart health_engine.
# Câu gốc là nguyên văn trang NIH ODS (đối chiếu lại bằng Claude in Chrome 26/12/2026); màn Nguồn số liệu hiện câu này sau
# chữ "Trích".
SCHEDULE_RULES = [
    {
        "id": "ca_single_dose_500",
        "type": "single_dose_max",
        "severity": "notice",
        "nutrients": ["calcium"],
        "forms": [],
        "threshold": 500.0,
        "unit": "mg",
        "windowMinutes": 0,
        "uncertain": False,
        "messageVi": "Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.",
        "tipVi": "Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.",
        "source": "nih_ods_calcium",
        "url": "https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/",
        "accessedDate": "2026-12-26",
        "quote": "Absorption from supplements is highest with doses of 500 mg or less",
    },
    {
        "id": "ca_carbonate_with_meal",
        "type": "take_with_meal",
        "severity": "suggestion",
        "nutrients": ["calcium"],
        "forms": ["calcium_carbonate"],
        "threshold": None,
        "unit": None,
        "windowMinutes": 60,
        "uncertain": False,
        "messageVi": "Canxi carbonat hấp thu tốt hơn khi uống cùng bữa ăn.",
        "tipVi": "Canxi carbonat hấp thu tốt hơn khi uống cùng bữa ăn.",
        "source": "nih_ods_calcium",
        "url": "https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/",
        "accessedDate": "2026-12-26",
        "quote": "In general, however, absorption of calcium supplements is greater when they are taken with food, regardless of whether the user’s gastric acid is low",
    },
    {
        "id": "ca_iron_co_timing",
        "type": "co_timing_caution",
        "severity": "notice",
        "nutrients": ["calcium", "iron"],
        "forms": [],
        "threshold": None,
        "unit": None,
        "windowMinutes": 60,
        "uncertain": True,
        "messageVi": "Canxi có thể làm giảm hấp thu sắt (chưa chắc chắn); có thể xếp hai loại vào giờ khác nhau.",
        "tipVi": "Canxi có thể làm giảm hấp thu sắt (chưa chắc chắn); có thể xếp hai loại vào giờ khác nhau.",
        "source": "nih_ods_iron",
        "url": "https://ods.od.nih.gov/factsheets/Iron-HealthProfessional/",
        "accessedDate": "2026-12-26",
        "quote": "Calcium might interfere with the absorption of iron, although this effect has not been definitively established … experts suggest that people take individual calcium and iron supplements at different times of the day",
    },
    {
        "id": "iron_zinc_co_timing",
        "type": "co_timing_threshold",
        "severity": "notice",
        "nutrients": ["iron", "zinc"],
        "forms": [],
        "threshold": 25.0,
        "unit": "mg",
        "windowMinutes": 60,
        "uncertain": False,
        "messageVi": "Sắt từ 25 mg trở lên uống cùng lúc với kẽm làm giảm hấp thu kẽm.",
        "tipVi": "Sắt từ 25 mg trở lên uống cùng lúc với kẽm làm giảm hấp thu kẽm.",
        "source": "nih_ods_zinc",
        "url": "https://ods.od.nih.gov/factsheets/Zinc-HealthProfessional/",
        "accessedDate": "2026-12-26",
        "quote": "Taking supplements containing 25 mg elemental iron or more at the same time as zinc supplements can reduce zinc absorption and plasma zinc concentrations",
    },
    {
        "id": "vitd_with_meal",
        "type": "take_with_meal",
        "severity": "suggestion",
        "nutrients": ["vitD"],
        "forms": [],
        "threshold": None,
        "unit": None,
        "windowMinutes": 60,
        "uncertain": False,
        "messageVi": "Chất béo trong bữa giúp hấp thu vitamin D; không có vẫn hấp thu một phần.",
        "tipVi": "Chất béo trong bữa giúp hấp thu vitamin D; không có vẫn hấp thu một phần.",
        "source": "nih_ods_vit_d",
        "url": "https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/",
        "accessedDate": "2026-12-26",
        "quote": "The concurrent presence of fat in the gut enhances vitamin D absorption, but some vitamin D is absorbed even without dietary fat.",
    },
]


# Dạng được làm nổi bật ở Hôm nay (nhóm "Vitamin tổng hợp") và Chi tiết chất (đặc tả dang-chat-hap-thu, chủ dự án duyệt
# 23/12/2026). Ngoại lệ ghi ở AGENTS.md: danh sách do chủ dự án chọn theo video (tên người, video chỉ ghi ở đặc tả, không
# vào gói hay app). Chỉ mục `active` mới được gọi "dạng hoạt động"; câu kèm theo (`noteVi`) chỉ lấy từ NIH ODS, mục
# không có câu NIH ODS thì không có trường nguồn.
# Mẫu so với chữ dạng trên nhãn sau khi chuẩn hóa (chữ thường, bỏ dấu, bỏ ' ’, đổi "-" thành khoảng trắng); mẫu phải
# bắt đầu ở đầu một từ, mẫu trong `wholeWord` phải là cả từ, mẫu trong `exclude` thắng.
HIGHLIGHT_SELECTED_BY = "chủ dự án 23/12/2026"
HIGHLIGHT_FORMS = [
    {
        "id": "thiamin_pyrophosphate", "nutrient": "thiamin", "nameVi": "Thiamin pyrophosphat",
        "patterns": ["thiamine pyrophosphate", "thiamin pyrophosphate", "thiamine diphosphate", "thiamin diphosphate",
                     "cocarboxylase"],
        "active": True,
        "source": "nih_ods_thiamin", "url": "https://ods.od.nih.gov/factsheets/Thiamin-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "thiamin diphosphate (TDP; also known as thiamin pyrophosphate), the main metabolically active form of thiamin",
    },
    {
        "id": "benfotiamine", "nutrient": "thiamin", "nameVi": "Benfotiamin",
        "patterns": ["benfotiamin"],
        "active": False,
        "noteVi": "Dạng tổng hợp, cơ thể chuyển thành thiamin.",
        "source": "nih_ods_thiamin", "url": "https://ods.od.nih.gov/factsheets/Thiamin-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "Benfotiamine is a synthetic thiamin derivative that is used in some dietary supplements. Benfotiamine is not water soluble and is converted to thiamin in the body",
    },
    {
        "id": "riboflavin_5_phosphate", "nutrient": "riboflavin", "nameVi": "Riboflavin 5'-phosphat (FMN)",
        "patterns": ["riboflavin 5", "riboflavin5", "flavin mononucleotide"],
        "active": True,
        "source": "nih_ods_riboflavin", "url": "https://ods.od.nih.gov/factsheets/Riboflavin-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "two major coenzymes, flavin mononucleotide (FMN; also known as riboflavin-5’-phosphate) and flavin adenine dinucleotide (FAD)",
    },
    {
        "id": "fad", "nutrient": "riboflavin", "nameVi": "Flavin adenin dinucleotit (FAD)",
        "patterns": ["flavin adenine dinucleotide", "fad"], "wholeWord": ["fad"],
        "active": True,
        "source": "nih_ods_riboflavin", "url": "https://ods.od.nih.gov/factsheets/Riboflavin-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "two major coenzymes, flavin mononucleotide (FMN; also known as riboflavin-5’-phosphate) and flavin adenine dinucleotide (FAD)",
    },
    {
        "id": "nicotinamide", "nutrient": "niacin", "nameVi": "Nicotinamid",
        "patterns": ["nicotinamide", "niacinamide"],
        "exclude": ["nicotinamide riboside", "nicotinamide mononucleotide", "nicotinamide adenine"],
        "active": False,
        "noteVi": "Không gây đỏ bừng da.",
        "source": "nih_ods_niacin", "url": "https://ods.od.nih.gov/factsheets/Niacin-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "Nicotinamide does not produce skin flushing because of its slightly different chemical structure",
    },
    {
        "id": "pantothenic_d", "nutrient": "pantothenic", "nameVi": "Đồng phân D (D-pantothenat, D-panthenol)",
        "patterns": ["d pantothen", "dpantothen", "d calcium pantothen", "dcalcium pantothen", "d panthenol",
                     "dpanthenol", "dexpanthenol"],
        "active": False,
    },
    {
        "id": "pyridoxal_5_phosphate", "nutrient": "vitB6", "nameVi": "Pyridoxal 5'-phosphat (P5P, PLP)",
        "patterns": ["pyridoxal 5", "pyridoxal5", "pyridoxal phosphate", "p5p", "p 5 p", "plp"], "wholeWord": ["plp"],
        "active": True,
        "source": "nih_ods_vit_b6", "url": "https://ods.od.nih.gov/factsheets/VitaminB6-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "Pyridoxal 5’ phosphate (PLP) and pyridoxamine 5’ phosphate (PMP) are the active coenzyme forms of vitamin B6",
    },
    {
        "id": "biotin_d", "nutrient": "biotin", "nameVi": "D-biotin",
        "patterns": ["d biotin", "dbiotin"],
        "active": False,
    },
    {
        "id": "inositol_myo_chiro", "nutrient": "inositol", "nameVi": "Myo-inositol, chiro-inositol",
        "patterns": ["myo inositol", "myoinositol", "chiro inositol", "chiroinositol"],
        "active": False,
    },
    {
        "id": "methylfolate", "nutrient": "folate", "nameVi": "5-MTHF (L-methylfolat)",
        "patterns": ["methyltetrahydrofol", "methylfolate", "levomefol", "5 mthf", "5mthf", "mthf"], "wholeWord": ["mthf"],
        "active": True,
        "source": "nih_ods_folate", "url": "https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "a reduced ability to convert folate to one of its active forms, 5-MTHF",
    },
    {
        "id": "methylcobalamin", "nutrient": "vitB12", "nameVi": "Methylcobalamin",
        "patterns": ["methylcobalamin", "mecobalamin"],
        "active": True,
        "source": "nih_ods_vit_b12", "url": "https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "Methylcobalamin and 5-deoxyadenosylcobalamin are the metabolically active forms of vitamin B12.",
    },
    {
        "id": "adenosylcobalamin", "nutrient": "vitB12", "nameVi": "Adenosylcobalamin",
        "patterns": ["adenosylcobalamin", "deoxyadenosylcobalamin", "dibencozide", "cobamamide"],
        "active": True,
        "source": "nih_ods_vit_b12", "url": "https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "Methylcobalamin and 5-deoxyadenosylcobalamin are the metabolically active forms of vitamin B12.",
    },
]
for _h in HIGHLIGHT_FORMS:
    _h["selectedBy"] = HIGHLIGHT_SELECTED_BY

# Dạng cơ thể chuyển sang dạng hoạt động (NIH ODS); dòng đóng góp ở Chi tiết chất có dòng phụ, không làm nổi bật.
FORM_CONVERSIONS = [
    {
        "id": "cobalamin_conversion", "nutrient": "vitB12",
        "patterns": ["cyanocobalamin", "hydroxocobalamin", "hydroxycobalamin"],
        "textVi": "Cyanocobalamin, hydroxocobalamin: cơ thể chuyển sang dạng hoạt động.",
        "source": "nih_ods_vit_b12", "url": "https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/", "accessedDate": "2026-12-23",
        "quote": "hydroxycobalamin and cyanocobalamin, become biologically active after they are converted to methylcobalamin or 5-deoxyadenosylcobalamin",
    },
]

# Câu NIH ODS so sánh các dạng trong viên bổ sung (đặc tả dang-chat-hap-thu, bảng "So sánh dạng"); chỉ hiện ở mục
# "Dạng trong viên bổ sung" của Chi tiết chất. `kind`: absorption, activity (có higher, lower), same, no_data.
# `sameAmount`: dòng "Lượng app tính không đổi theo dạng." (false với vitamin E vì app đã tính theo dạng).
FORM_NOTES = [
    {
        "id": "magnesium_absorption", "nutrient": "magnesium", "kind": "absorption",
        "higher": ["aspartate", "citrate", "lactate", "chloride"], "lower": ["oxide", "sulfate"],
        "textVi": "Magie aspartat, citrat, lactat, clorid hấp thu tốt hơn magie oxid và magie sulfat.",
        "source": "nih_ods_magnesium", "url": "https://ods.od.nih.gov/factsheets/Magnesium-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "the aspartate, citrate, lactate, and chloride forms of magnesium tend to have higher bioavailability than magnesium oxide and magnesium sulfate",
    },
    {
        "id": "vitd_activity", "nutrient": "vitD", "kind": "activity",
        "higher": ["cholecalciferol", "d3"], "lower": ["ergocalciferol", "d2"],
        "textVi": "Vitamin D3 làm tăng nồng độ vitamin D trong máu nhiều hơn và lâu hơn D2; cả hai đều hấp thu tốt.",
        "source": "nih_ods_vit_d", "url": "https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/",
        "accessedDate": "2026-12-22",
        "quote": "vitamin D3 increases serum 25(OH)D levels to a greater extent and maintains these higher levels longer than vitamin D2, even though both forms are well absorbed",
    },
    {
        "id": "vite_activity", "nutrient": "vitE", "kind": "activity",
        "higher": ["d alpha", "rrr"], "lower": ["dl alpha", "all rac"],
        "textVi": "Vitamin E tổng hợp (dl-, all-rac-) có hoạt tính khoảng một nửa dạng tự nhiên (d-, RRR-) cùng số mg.",
        "sameAmount": False,
        "source": "nih_ods_vit_e", "url": "https://ods.od.nih.gov/factsheets/VitaminE-HealthProfessional/",
        "accessedDate": "2026-12-22",
        "quote": "the synthetic form, designated as all-rac, dl, or DL, is about half as active as the natural form, designated as RRR, d, or D",
    },
    {
        "id": "niacin_absorption", "nutrient": "niacin", "kind": "absorption",
        "higher": ["nicotinic acid", "nicotinamide", "niacinamide"], "lower": ["inositol hexanicotinate", "inositol hexaniacinate"],
        "textVi": "Niacin từ inositol hexanicotinat hấp thu trung bình kém hơn khoảng 30% so với axit nicotinic và nicotinamid.",
        "source": "nih_ods_niacin", "url": "https://ods.od.nih.gov/factsheets/Niacin-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "The absorption of niacin from inositol hexanicotinate varies widely but on average is 30% lower than from nicotinic acid or nicotinamide",
    },
    {
        "id": "iron_absorption", "nutrient": "iron", "kind": "absorption",
        "higher": ["ferrous"], "lower": ["ferric"],
        "textVi": "Sắt hai (ferrous) trong viên bổ sung hấp thu tốt hơn sắt ba (ferric).",
        "source": "nih_ods_iron", "url": "https://ods.od.nih.gov/factsheets/Iron-HealthProfessional/",
        "accessedDate": "2026-12-22",
        "quote": "Because of its higher solubility, ferrous iron in dietary supplements is more bioavailable than ferric iron",
    },
    {
        "id": "vitk_same", "nutrient": "vitK", "kind": "same",
        "textVi": "Vitamin K1 (phytonadion) và MK-7 đều hấp thu tốt; MK-7 lưu trong máu lâu hơn.",
        "source": "nih_ods_vit_k", "url": "https://ods.od.nih.gov/factsheets/VitaminK-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "both phytonadione and MK-7 supplements are well absorbed, but MK-7 has a longer half-life",
    },
    {
        "id": "calcium_same", "nutrient": "calcium", "kind": "same",
        "textVi": "Canxi citrat uống không cần bữa ăn; nhìn chung viên canxi hấp thu tốt hơn khi uống cùng bữa.",
        "source": "nih_ods_calcium", "url": "https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/",
        "accessedDate": "2026-12-22",
        "quote": "In general, however, absorption of calcium supplements is greater when they are taken with food",
        "quote2": "than calcium carbonate, so it can be taken without food",
    },
    {
        "id": "vitc_same", "nutrient": "vitC", "kind": "same",
        "textVi": "Axit ascorbic trong viên bổ sung hấp thu như vitamin C có sẵn trong thực phẩm.",
        "source": "nih_ods_vit_c", "url": "https://ods.od.nih.gov/factsheets/VitaminC-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "ascorbic acid, which has equivalent bioavailability to that of naturally occurring ascorbic acid in foods",
    },
    {
        "id": "selenium_same", "nutrient": "selenium", "kind": "same",
        "textVi": "Selenomethionin, men giàu selen, natri selenit, natri selenat: cơ thể hấp thu tới khoảng 90%.",
        "source": "nih_ods_selenium", "url": "https://ods.od.nih.gov/factsheets/Selenium-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "The body is able to absorb up to about 90% of the selenium from these forms.",
    },
    {
        "id": "vitb6_same", "nutrient": "vitB6", "kind": "same",
        "textVi": "Vitamin B6 trong viên bổ sung hấp thu tương tự từ thực phẩm, không khác nhiều giữa các dạng.",
        "source": "nih_ods_vit_b6", "url": "https://ods.od.nih.gov/factsheets/VitaminB6-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "Absorption of vitamin B6 from supplements is similar to that from food sources",
    },
    {
        "id": "biotin_same", "nutrient": "biotin", "kind": "same",
        "textVi": "Biotin tự do uống vào được hấp thu gần như hoàn toàn.",
        "source": "nih_ods_biotin", "url": "https://ods.od.nih.gov/factsheets/Biotin-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "The absorption rate of oral, free biotin is 100%, even when people consume pharmacologic doses of up to 20 mg/day biotin",
    },
    {
        "id": "folate_same", "nutrient": "folate", "kind": "same",
        "textVi": "5-MTHF trong viên bổ sung hấp thu bằng hoặc hơn axit folic. Tuy vậy, người có thể mang thai vẫn được khuyên dùng 400 µg axit folic mỗi ngày (CDC), kể cả khi có đột biến MTHFR.",
        "source": "nih_ods_folate", "url": "https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "The bioavailability of 5-MTHF in supplements is the same as or greater than that of folic acid",
        "quote2": "Consuming 400 mcg/day folic acid helps prevent NTDs, even in women with the 677C>T MTHFR polymorphism",
    },
    {
        "id": "pantothenic_no_data", "nutrient": "pantothenic", "kind": "no_data",
        "textVi": "Chưa có nghiên cứu so sánh các dạng.",
        "source": "nih_ods_pantothenic", "url": "https://ods.od.nih.gov/factsheets/PantothenicAcid-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "No studies have compared the relative bioavailability of pantothenic acid from these different forms.",
    },
    {
        "id": "boron_no_data", "nutrient": "boron", "kind": "no_data",
        "textVi": "Chưa có dữ liệu so sánh các dạng.",
        "source": "nih_ods_boron", "url": "https://ods.od.nih.gov/factsheets/Boron-HealthProfessional/", "accessedDate": "2026-12-22",
        "quote": "no data are available on the relative bioavailability of different forms",
    },
]


def main():
    pack = {
        "schema": 2,
        "version": PACK_VERSION,
        "retrieved": RETRIEVED,
        "minProfileAge": MIN_PROFILE_AGE,
        "groups": GROUPS_META,
        "sources": SOURCES,
        "nutrients": NUTRIENTS,
        "eer": EER,
        "amdr": AMDR,
        "addedSugar": ADDED_SUGAR,
        "energyPerGram": ENERGY_PER_GRAM,
        "activities": [
            {"code": c, "met": m, "nameVi": n, "muscleStrengthening": s, "aerobic": c not in STRENGTH_ONLY,
             "source": "compendium_2024"}
            for c, m, n, s in ACTIVITIES
        ],
        "pag": PAG,
        "palSuggestion": PAL_SUGGESTION,
        "unitConversions": UNIT_CONVERSIONS,
        "compoundMeta": COMPOUND_META,
        "supplementFactsElemental": SUPPLEMENT_FACTS_ELEMENTAL,
        "labelDailyValues": LABEL_DAILY_VALUES,
        "scheduleRules": SCHEDULE_RULES,
        "highlightForms": HIGHLIGHT_FORMS,
        "formConversions": FORM_CONVERSIONS,
        "formNotes": FORM_NOTES,
    }
    out = pathlib.Path(__file__).resolve().parent.parent / "packages/health_engine/assets/reference_pack.json"
    text = json.dumps(pack, ensure_ascii=False, indent=1)
    out.write_text(text, encoding="utf-8")
    # bản sao cho app Flutter (đóng gói cùng bản cài)
    app_asset = out.parents[3] / "app/assets/reference_pack.json"
    app_asset.parent.mkdir(parents=True, exist_ok=True)
    app_asset.write_text(text, encoding="utf-8")
    print(f"wrote {out} và {app_asset} ({len(NUTRIENTS)} chất, {len(ACTIVITIES)} hoạt động)")


if __name__ == "__main__":
    main()
