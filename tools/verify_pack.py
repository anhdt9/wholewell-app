#!/usr/bin/env python3
"""Kiểm tra gói dữ liệu: cấu trúc + đối chiếu ô mẫu với bảng gốc NASEM, FDA, PAG.

Các ô "GOLDEN" dưới đây được nhập lại độc lập từ nguồn gốc (lần nhập thứ hai),
để bắt lỗi gõ nhầm trong build_pack.py.
Chạy: python3 tools/verify_pack.py  (thoát mã 1 nếu có lỗi)
"""
import hashlib
import json
import pathlib
import re
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

PACK = pathlib.Path(__file__).resolve().parent.parent / "packages/health_engine/assets/reference_pack.json"
p = json.loads(PACK.read_text(encoding="utf-8"))
errors = []


def err(msg):
    errors.append(msg)


if p.get("schema") != 2:
    err(f"schema {p.get('schema')} != 2")
if not (isinstance(p.get("minProfileAge"), int) and p["minProfileAge"] >= 1):
    err(f"minProfileAge không hợp lệ: {p.get('minProfileAge')}")

N = {n["id"]: n for n in p["nutrients"]}
groups_meta = p["groups"]
groups = [g["id"] for g in groups_meta]
src_ids = {s["id"] for s in p["sources"]}
amdr_keys = {k for k in p["amdr"] if k != "source"}

# ---- cấu trúc nhóm tuổi
if len(groups) != len(set(groups)):
    err("trùng id nhóm")
by_ss = {}
for g in groups_meta:
    if g["sex"] not in ("male", "female", None):
        err(f"{g['id']}: sex lạ {g['sex']}")
    if g["stage"] not in ("none", "pregnant", "lactating"):
        err(f"{g['id']}: stage lạ {g['stage']}")
    if g["amdrKey"] not in amdr_keys:
        err(f"{g['id']}: amdrKey {g['amdrKey']} không có trong amdr")
    if g["eerType"] not in ("none", "adult", "pregnant", "lactating"):
        err(f"{g['id']}: eerType lạ {g['eerType']}")
    if g["proteinPerKg"] is not None and not (isinstance(g["proteinPerKg"], (int, float)) and g["proteinPerKg"] > 0):
        err(f"{g['id']}: proteinPerKg không hợp lệ")
    if not isinstance(g["minAge"], int) or g["minAge"] < 0:
        err(f"{g['id']}: minAge không hợp lệ")
    if g["maxAge"] is not None and (not isinstance(g["maxAge"], int) or g["maxAge"] < g["minAge"]):
        err(f"{g['id']}: maxAge < minAge")
    by_ss.setdefault((g["sex"], g["stage"]), []).append(g)

for key, lst in by_ss.items():
    lst.sort(key=lambda x: x["minAge"])
    for i in range(len(lst) - 1):
        cur, nxt = lst[i], lst[i + 1]
        if cur["maxAge"] is None or nxt["minAge"] != cur["maxAge"] + 1:
            err(f"nhóm {key}: khoảng tuổi hở hoặc chồng giữa {cur['id']} và {nxt['id']}")
    if lst[-1]["maxAge"] is not None:
        err(f"nhóm {key}: nhóm cuối {lst[-1]['id']} phải có maxAge = null")

# ---- cấu trúc chất dinh dưỡng
if len(N) != len(p["nutrients"]):
    err("trùng id chất")
for n in p["nutrients"]:
    if n["source"] not in src_ids:
        err(f"{n['id']}: nguồn không tồn tại")
    if n["kind"] in ("RDA", "AI"):
        missing = [g for g in groups if g not in n["target"]]
        if missing:
            err(f"{n['id']}: thiếu mục tiêu cho {missing}")
    for g, v in n["target"].items():
        if not (isinstance(v, (int, float)) and v > 0):
            err(f"{n['id']}/{g}: mục tiêu không hợp lệ {v}")
        ul = n["ul"].get(g)
        # UL so với dạng bổ sung (magie) hoặc khóa khác thì không so trực tiếp
        if ul is not None and n["ulScope"] == "total" and not n.get("ulKey") and ul < v:
            err(f"{n['id']}/{g}: UL {ul} < mục tiêu {v}")
    if n.get("ulKey") and n["ulKey"] not in N:
        err(f"{n['id']}: ulKey {n['ulKey']} không có")
    if n["ulScope"] not in ("total", "supplement", "synthetic"):
        err(f"{n['id']}: ulScope lạ")

# ---- quy đổi đơn vị & nguồn
uc = p["unitConversions"]
for sk in ("source", "ulSource", "ulCrossRefSource"):
    if uc.get(sk) not in src_ids:
        err(f"unitConversions.{sk} không có trong sources")
if uc.get("vitA_food_betacarotene_IU_to_ug_RAE") != 0.05:
    err(f"vitA_food_betacarotene_IU_to_ug_RAE sai: {uc.get('vitA_food_betacarotene_IU_to_ug_RAE')}")
# 21 CFR 101.9(c)(8)(iv), chú thích 3: 1 µg RAE = 2 µg beta-caroten bổ sung.
if uc.get("vitA_supplemental_betacarotene_ug_to_ug_RAE") != 0.5:
    err(f"vitA_supplemental_betacarotene_ug_to_ug_RAE sai: {uc.get('vitA_supplemental_betacarotene_ug_to_ug_RAE')}")
if "2 micrograms supplemental β-carotene" not in (uc.get("vitA_supplemental_betacarotene_mass") or {}).get("quote", ""):
    err("vitA_supplemental_betacarotene_mass thiếu câu gốc của FDA")
if abs(uc.get("vitE_ul_natural_IU_to_mg", 0) - 1000 / 1500) > 1e-12:
    err(f"vitE_ul_natural_IU_to_mg sai: {uc.get('vitE_ul_natural_IU_to_mg')}")
if abs(uc.get("vitE_ul_synthetic_IU_to_mg", 0) - 1000 / 1100) > 1e-12:
    err(f"vitE_ul_synthetic_IU_to_mg sai: {uc.get('vitE_ul_synthetic_IU_to_mg')}")
# FDA, hướng dẫn đổi đơn vị 2019, Bảng 5: 1 mg vitamin E trên nhãn = 2 mg alpha-tocopherol tổng hợp (all-rac).
if uc.get("vitE_label_mg_to_allrac_mg") != 2:
    err(f"vitE_label_mg_to_allrac_mg sai: {uc.get('vitE_label_mg_to_allrac_mg')}")
if "2 mg all-rac-α-tocopherol" not in (uc.get("vitE_label_mg") or {}).get("quote", ""):
    err("vitE_label_mg thiếu câu gốc của FDA")
if not isinstance(uc.get("vitaminEEsters"), dict) or not isinstance(uc.get("compounds"), dict):
    err("vitaminEEsters và compounds phải là dict")

GOLDEN_COMPOUNDS = {
    ("calcium", "calcium_carbonate"): 0.40,
    ("calcium", "calcium_citrate"): 0.21,
    ("iron", "ferrous_fumarate"): 0.33,
    ("iron", "ferrous_sulfate"): 0.20,
    ("iron", "ferrous_gluconate"): 0.12,
}
compounds = uc.get("compounds", {})
c_meta = p.get("compoundMeta", {})
for (nid, fid), ratio in GOLDEN_COMPOUNDS.items():
    got = compounds.get(nid, {}).get(fid)
    if got != ratio:
        err(f"GOLDEN compound {nid}/{fid}: {got} != {ratio}")
    meta = c_meta.get(nid, {}).get(fid)
    if not isinstance(meta, dict) or meta.get("source") not in src_ids or not meta.get("nameVi"):
        err(f"compoundMeta thiếu hoặc sai nguồn cho {nid}/{fid}")

# ---- lượng trên bảng Supplement Facts là lượng nguyên tố (21 CFR 101.36)
sfe = p.get("supplementFactsElemental")
if not isinstance(sfe, dict):
    err("thiếu supplementFactsElemental")
else:
    if sfe.get("source") not in src_ids:
        err("supplementFactsElemental.source không có trong sources")
    for k in ("url", "quote", "accessedDate", "paragraph"):
        if not sfe.get(k):
            err(f"supplementFactsElemental thiếu {k}")
    if len(sfe.get("quote", "")) > 200:
        err("supplementFactsElemental.quote phải là câu gốc ngắn")
    if sfe.get("markers") != ["as", "from"]:
        err(f"supplementFactsElemental.markers sai: {sfe.get('markers')}")
    if not set(sfe.get("nutrients", [])) <= set(compounds):
        err("supplementFactsElemental.nutrients phải là chất có hợp chất trong gói")

# ---- Daily Value trên nhãn (21 CFR 101.9(c)(8)(iv), (c)(9)): chỉ để bắt lỗi đọc số trên nhãn
# Ô nhập lại độc lập từ eCFR (bản 20/11/2026) và CFR bản in 2015, tra 13/12/2026.
GOLDEN_DV = {
    ("2016", "vitD"): [20, "ug"], ("2016", "calcium"): [1300, "mg"], ("2016", "vitA"): [900, "ugRae"],
    ("2016", "folate"): [400, "ugDfe"], ("2016", "niacin"): [16, "mgNe"], ("2016", "biotin"): [30, "ug"],
    ("2016", "chromium"): [35, "ug"], ("2016", "copper"): [0.9, "mg"], ("2016", "sodium"): [2300, "mg"],
    ("2016", "vitB12"): [2.4, "ug"], ("2016", "zinc"): [11, "mg"], ("2016", "magnesium"): [420, "mg"],
    ("2016", "vitE"): [15, "mg"], ("2016", "molybdenum"): [45, "ug"],
    ("pre2016", "vitA"): [5000, "iu"], ("pre2016", "vitD"): [400, "iu"], ("pre2016", "vitE"): [30, "iu"],
    ("pre2016", "biotin"): [300, "ug"], ("pre2016", "chromium"): [120, "ug"], ("pre2016", "vitB12"): [6, "ug"],
    ("pre2016", "copper"): [2.0, "mg"], ("pre2016", "zinc"): [15, "mg"], ("pre2016", "selenium"): [70, "ug"],
    ("pre2016", "folate"): [400, "ug"], ("pre2016", "niacin"): [20, "mg"], ("pre2016", "pantothenic"): [10, "mg"],
}
LABEL_UNITS = {"g", "mg", "ug", "iu", "ugRae", "ugDfe", "mgNe"}
ldv = p.get("labelDailyValues")
if not isinstance(ldv, dict):
    err("thiếu labelDailyValues")
else:
    if ldv.get("use") != "label_ocr_check_only":
        err("labelDailyValues chỉ dùng để bắt lỗi đọc số trên nhãn (use = label_ocr_check_only)")
    if ldv.get("mismatchFactor") != 3.0:
        err(f"labelDailyValues.mismatchFactor {ldv.get('mismatchFactor')} != 3.0 (đặc tả mục 4)")
    eds = {e.get("id"): e for e in ldv.get("editions", [])}
    if set(eds) != {"2016", "pre2016"}:
        err(f"labelDailyValues.editions sai: {sorted(eds)}")
    for eid, e in eds.items():
        if e.get("source") not in src_ids:
            err(f"labelDailyValues {eid}: nguồn lạ {e.get('source')}")
        for k in ("url", "quote", "accessedDate", "paragraph"):
            if not e.get(k):
                err(f"labelDailyValues {eid} thiếu {k}")
        for nid, v in (e.get("values") or {}).items():
            if nid not in N:
                err(f"labelDailyValues {eid}: chất lạ {nid}")
            if not (isinstance(v, list) and len(v) == 2 and isinstance(v[0], (int, float)) and v[0] > 0
                    and v[1] in LABEL_UNITS):
                err(f"labelDailyValues {eid}/{nid}: giá trị sai {v}")
    for (eid, nid), want in GOLDEN_DV.items():
        got = (eds.get(eid, {}).get("values") or {}).get(nid)
        if got != want:
            err(f"GOLDEN DV {eid}/{nid}: {got} != {want}")

# ---- vận động & PAG
pag = p["pag"]
if pag.get("source") not in src_ids:
    err("pag.source không có trong sources")
if pag.get("weeklyModerateMin") != [150, 300] or pag.get("weeklyVigorousMin") != [75, 150]:
    err(f"PAG weekly min sai: {pag}")
if pag.get("strengthDaysPerWeek") != 2:
    err(f"PAG strengthDaysPerWeek sai: {pag.get('strengthDaysPerWeek')}")
# PAG bản 2, tr. 58: 2 phút vừa tính bằng 1 phút mạnh.
v2m = pag.get("vigorousToModerate") or {}
if v2m.get("factor") != 2 or "counts the same as 1 minute of vigorous" not in v2m.get("quote", ""):
    err(f"PAG vigorousToModerate sai: {v2m}")
# Quy tắc của app (không phải chuẩn): ngưỡng gợi ý mức vận động (đặc tả audit-ux-2026-12-04, mục 17).
pal = p["palSuggestion"]
if pal.get("kind") != "app_heuristic" or pal.get("minLoggedDays") != 4:
    err(f"palSuggestion sai loại hoặc số ngày tối thiểu: {pal}")
if pal.get("moderateEquivalentMinPerDay") != {"lowActive": 30, "active": 60, "veryActive": 120}:
    err(f"palSuggestion sai ngưỡng phút: {pal}")

codes = [a["code"] for a in p["activities"]]
if len(codes) != len(set(codes)):
    err("trùng mã hoạt động")
for a in p["activities"]:
    if not (1.0 <= a["met"] <= 25):
        err(f"MET lạ {a}")
    if not isinstance(a.get("muscleStrengthening"), bool):
        err(f"hoạt động thiếu muscleStrengthening bool: {a}")
    if not isinstance(a.get("aerobic"), bool):
        err(f"hoạt động thiếu aerobic bool: {a}")
    if not a["aerobic"] and not a["muscleStrengthening"]:
        err(f"hoạt động không aerobic phải là tập tăng cơ: {a}")
    if a.get("source") not in src_ids:
        err(f"hoạt động nguồn lạ: {a}")

# ---- GOLDEN: nhập lại từ bảng NASEM (tóm tắt DRI, 25353 ch.28)
GOLDEN_TARGET = {
    ("vitA", "m19_30"): 900, ("vitA", "f31_50"): 700, ("vitA", "p19_30"): 770, ("vitA", "l31_50"): 1300,
    ("vitA", "p14_18"): 750, ("vitA", "l14_18"): 1200,
    ("vitC", "m51_70"): 90, ("vitC", "f71"): 75, ("vitC", "p31_50"): 85, ("vitC", "l19_30"): 120, ("vitC", "f14_18"): 65,
    ("vitD", "m71"): 20, ("vitD", "f51_70"): 15,
    ("vitE", "l19_30"): 19, ("vitK", "m31_50"): 120, ("vitK", "f19_30"): 90, ("vitK", "m14_18"): 75,
    ("thiamin", "f51_70"): 1.1, ("riboflavin", "l31_50"): 1.6, ("niacin", "p19_30"): 18, ("niacin", "l19_30"): 17,
    ("vitB6", "m51_70"): 1.7, ("vitB6", "f71"): 1.5, ("vitB6", "l19_30"): 2.0,
    ("folate", "p31_50"): 600, ("folate", "l19_30"): 500, ("vitB12", "l31_50"): 2.8,
    ("pantothenic", "l19_30"): 7, ("biotin", "l31_50"): 35, ("choline", "f19_30"): 425, ("choline", "f14_18"): 400,
    ("calcium", "m71"): 1200, ("calcium", "f51_70"): 1200, ("calcium", "m51_70"): 1000, ("calcium", "m14_18"): 1300,
    ("chromium", "f51_70"): 20, ("chromium", "l19_30"): 45, ("copper", "l19_30"): 1300,
    ("iodine", "l31_50"): 290, ("iron", "f19_30"): 18, ("iron", "f51_70"): 8, ("iron", "p31_50"): 27, ("iron", "l19_30"): 9,
    ("iron", "f14_18"): 15, ("iron", "l14_18"): 10,
    ("magnesium", "m19_30"): 400, ("magnesium", "m31_50"): 420, ("magnesium", "f19_30"): 310, ("magnesium", "p31_50"): 360,
    ("manganese", "l31_50"): 2.6, ("molybdenum", "p19_30"): 50, ("phosphorus", "f14_18"): 1250,
    ("selenium", "l19_30"): 70, ("zinc", "f31_50"): 8, ("zinc", "l19_30"): 12, ("zinc", "l14_18"): 13,
    ("potassium", "m19_30"): 3400, ("potassium", "f19_30"): 2600, ("potassium", "p19_30"): 2900, ("potassium", "l31_50"): 2800,
    ("sodium", "f71"): 1500, ("chloride", "m71"): 1800, ("chloride", "f51_70"): 2000,
    ("water", "m19_30"): 3.7, ("water", "l19_30"): 3.8, ("fiber", "m51_70"): 30, ("fiber", "f51_70"): 21,
    ("carbohydrate", "l19_30"): 210, ("protein", "m19_30"): 56, ("protein", "p31_50"): 71,
    ("linoleic", "m51_70"): 14, ("ala", "p19_30"): 1.4,
}
GOLDEN_UL = {
    ("vitA", "m19_30"): 3000, ("vitA", "f14_18"): 2800, ("vitC", "l31_50"): 2000, ("vitD", "f71"): 100,
    ("vitE", "m31_50"): 1000, ("niacin", "p19_30"): 35, ("vitB6", "m71"): 100, ("folate", "l19_30"): 1000,
    ("choline", "m19_30"): 3500, ("calcium", "f31_50"): 2500, ("calcium", "m51_70"): 2000, ("calcium", "f14_18"): 3000,
    ("copper", "m19_30"): 10000, ("iodine", "f19_30"): 1100, ("iron", "p19_30"): 45, ("magnesium", "m71"): 350,
    ("manganese", "f31_50"): 11, ("molybdenum", "m51_70"): 2000, ("phosphorus", "m71"): 3000,
    ("phosphorus", "p31_50"): 3500, ("phosphorus", "l19_30"): 4000, ("selenium", "f19_30"): 400, ("zinc", "m19_30"): 40,
    ("zinc", "m14_18"): 34, ("chloride", "f71"): 3600, ("boron", "m19_30"): 20, ("nickel", "f19_30"): 1.0,
    ("vanadium", "m19_30"): 1.8, ("retinol", "p19_30"): 3000, ("folicAcid", "m19_30"): 1000,
    # natri: Dietary Guidelines 2025–2030, mục Sodium (tra 07/12/2026)
    ("sodium", "m14_18"): 2300, ("sodium", "f19_30"): 2300, ("sodium", "m71"): 2300, ("sodium", "p14_18"): 2300,
    ("sodium", "l31_50"): 2300,
}
for (nid, g), v in GOLDEN_TARGET.items():
    got = N[nid]["target"].get(g)
    if got != v:
        err(f"GOLDEN mục tiêu {nid}/{g}: {got} != {v}")
for (nid, g), v in GOLDEN_UL.items():
    got = N[nid]["ul"].get(g)
    if got != v:
        err(f"GOLDEN UL {nid}/{g}: {got} != {v}")
for nid in ("vitK", "thiamin", "riboflavin", "vitB12", "pantothenic", "biotin", "potassium", "chromium"):
    if N[nid]["ul"]:
        err(f"{nid} không có UL theo NASEM nhưng gói lại có")
# Natri: NASEM không đặt UL; giới hạn 2.300 mg lấy từ Dietary Guidelines 2025–2030, mọi nhóm từ 14 tuổi, mọi nguồn.
na = N["sodium"]
if na.get("ulSource") != "dga_2025_2030_sodium" or na["ulScope"] != "total" or na.get("ulKey"):
    err("giới hạn natri phải theo Dietary Guidelines 2025–2030 và tính mọi nguồn")
if set(na["ul"]) != set(groups) or set(na["ul"].values()) != {2300}:
    err(f"giới hạn natri phải là 2300 mg cho mọi nhóm: {na['ul']}")
for n in p["nutrients"]:
    if n.get("ulSource") is not None and not n["ul"]:
        err(f"{n['id']}: có ulSource nhưng không có giới hạn")
for nid in ("vanadium",):
    if "p19_30" in N[nid]["ul"] or "l19_30" in N[nid]["ul"] or "m14_18" in N[nid]["ul"]:
        err("vanadi không có UL ở 14-18, mang thai, cho con bú")
if N["magnesium"]["ulScope"] != "supplement":
    err("UL magie phải chỉ tính nguồn bổ sung")
for nid in ("niacin", "vitE"):
    if N[nid]["ulScope"] != "synthetic":
        err(f"UL {nid} phải tính dạng tổng hợp")
if N["vitA"]["ulKey"] != "retinol" or N["folate"]["ulKey"] != "folicAcid":
    err("UL vitamin A/folate phải so với retinol/axit folic")

# ---- EER (NASEM 2023, bảng 5-5, 5-17)
e = p["eer"]
if e["adult"]["male"]["veryActive"] != {"a": -517.88, "age": -10.83, "height": 15.61, "weight": 19.11}:
    err("EER nam rất năng động sai")
if e["adult"]["female"]["active"] != {"a": 710.25, "age": -7.01, "height": 6.54, "weight": 12.34}:
    err("EER nữ năng động sai")
if e["pregnancy"]["lowActive"]["a"] != 693.35 or e["pregnancy"]["active"]["gestWeek"] != 9.16:
    err("EER mang thai sai")
if e["lactation"]["0_6"] != {"milk": 540, "mobilization": 140}:
    err("EER cho con bú sai")
if {k: p["energyPerGram"].get(k) for k in ("protein", "carbohydrate", "fat", "alcohol")} != {
        "protein": 4, "carbohydrate": 4, "fat": 9, "alcohol": 7}:  # NASEM 2023, Ch. 1
    err("Năng lượng mỗi gam đạm, béo, carb, cồn sai")
if p["amdr"]["adult19"] != {"protein": [10, 35], "fat": [20, 35], "carbohydrate": [45, 65]}:
    err("AMDR sai")
if p["addedSugar"] != {"source": "dga_2025_2030", "maxGramsPerMeal": 10}:
    err("giới hạn đường bổ sung sai")

acts = {a["code"]: a for a in p["activities"]}
for code, met in {"12050": 9.3, "17200": 4.8, "01030": 8.0, "15030": 5.5, "18240": 5.8, "02214": 11.0}.items():
    if acts.get(code, {}).get("met") != met:
        err(f"MET {code} sai")

GOLDEN_STRENGTH = {
    "02054": True, "02050": True, "02024": True, "02022": True,
    "02020": True, "02035": True, "02040": True,
    "02160": False, "02105": False, "02150": False, "02101": False,
    "12050": False, "17200": False,
}
for code, want in GOLDEN_STRENGTH.items():
    if acts.get(code, {}).get("muscleStrengthening") is not want:
        err(f"muscleStrengthening {code} sai")

# Chỉ tập tăng cơ: không tính phút aerobic (tạ, chống đẩy, plank); circuit, burpee vẫn tính.
GOLDEN_AEROBIC = {
    "02054": False, "02050": False, "02024": False, "02022": False,
    "02020": True, "02035": True, "02040": True, "12050": True, "02160": True,
}
for code, want in GOLDEN_AEROBIC.items():
    if acts.get(code, {}).get("aerobic") is not want:
        err(f"aerobic {code} sai")
so = p["pag"].get("strengthOnly", {})
if "lifting weights or doing push-ups" not in so.get("quote", "") or not so.get("url") or not so.get("accessedDate"):
    err("pag.strengthOnly thiếu câu gốc, link hay ngày tra")

# ---- quy tắc lịch (scheduleRules)
s_rules = p.get("scheduleRules", [])
if len(s_rules) != 5:
    err(f"scheduleRules phải có 5 quy tắc, thấy {len(s_rules)}")
for sr in s_rules:
    if sr.get("source") not in src_ids:
        err(f"scheduleRule {sr.get('id')}: nguồn không tồn tại {sr.get('source')}")
    for req in ("id", "type", "severity", "url", "accessedDate", "quote", "messageVi", "tipVi"):
        if not sr.get(req):
            err(f"scheduleRule {sr.get('id')}: thiếu {req}")
    if sr.get("type") not in ("single_dose_max", "take_with_meal", "co_timing_caution", "co_timing_threshold"):
        err(f"scheduleRule {sr.get('id')}: type lạ {sr.get('type')}")
    for nid in sr.get("nutrients", []):
        if nid not in N:
            err(f"scheduleRule {sr.get('id')}: chất lạ {nid}")
# Ngưỡng và một đoạn nguyên văn của NIH ODS cho từng quy tắc (đối chiếu 26/12/2026).
RULE_GOLDEN = {
    "ca_single_dose_500": (500, "highest with doses of 500 mg or less"),
    "ca_carbonate_with_meal": (None, "absorption of calcium supplements is greater when they are taken with food"),
    "ca_iron_co_timing": (None, "Calcium might interfere with the absorption of iron, although this effect has not been"),
    "iron_zinc_co_timing": (25, "25 mg elemental iron or more at the same time as zinc supplements"),
    "vitd_with_meal": (None, "fat in the gut enhances vitamin D absorption, but some vitamin D is absorbed even without"),
}
if {sr.get("id") for sr in s_rules} != set(RULE_GOLDEN):
    err("scheduleRules: danh sách quy tắc khác bảng đối chiếu")
for sr in s_rules:
    threshold, quote = RULE_GOLDEN.get(sr.get("id"), (sr.get("threshold"), ""))
    if sr.get("threshold") != threshold:
        err(f"scheduleRule {sr.get('id')}: ngưỡng {sr.get('threshold')}, nguồn ghi {threshold}")
    if quote not in sr.get("quote", ""):
        err(f"scheduleRule {sr.get('id')}: câu gốc không phải nguyên văn của nguồn")

# ---- dạng chất trong viên bổ sung (đặc tả dang-chat-hap-thu)
BANNED_WORDS = ("nên chọn", "nên tránh", "chuẩn", "tốt nhất", "ưu tiên", "bắt buộc", "bác sĩ", "video", "Phúc")


def form_errors(pack):
    out = []
    nids = {n["id"] for n in pack["nutrients"]}
    srcs = {s["id"] for s in pack["sources"]}
    date_re = __import__("re").compile(r"^\d{4}-\d{2}-\d{2}$")

    def has_evidence(it, where):
        for k in ("source", "url", "accessedDate", "quote"):
            if not it.get(k):
                out.append(f"{where}: thiếu {k}")
        if it.get("source") and it["source"] not in srcs:
            out.append(f"{where}: nguồn lạ {it['source']}")
        if it.get("accessedDate") and not date_re.match(it["accessedDate"]):
            out.append(f"{where}: ngày tra sai dạng")
        for k in ("quote", "quote2"):
            if len(it.get(k) or "") > 200:
                out.append(f"{where}: {k} phải ngắn (≤ 200 ký tự)")

    def banned(text, where):
        for w in BANNED_WORDS:
            if w.lower() in (text or "").lower():
                out.append(f"{where}: chứa chữ cấm \"{w}\"")

    hl = pack.get("highlightForms") or []
    conv = pack.get("formConversions") or []
    notes = pack.get("formNotes") or []
    if not hl:
        out.append("highlightForms trống")
    hl_patterns = set()
    for h in hl:
        where = f"highlightForms[{h.get('id')}]"
        if not h.get("selectedBy"):
            out.append(f"{where}: thiếu selectedBy")
        if not h.get("patterns"):
            out.append(f"{where}: thiếu mẫu")
        if h.get("nutrient") not in nids and h.get("nutrient") != "inositol":
            out.append(f"{where}: chất lạ {h.get('nutrient')}")
        if not isinstance(h.get("active"), bool):
            out.append(f"{where}: active phải là true/false")
        if h.get("active") or h.get("noteVi"):
            has_evidence(h, where)
        elif any(h.get(k) for k in ("source", "url", "quote")):
            out.append(f"{where}: mục không có câu NIH ODS thì không có trường nguồn")
        for w in h.get("wholeWord", []) + h.get("exclude", []):
            if w not in h["patterns"] and w not in h.get("exclude", []):
                out.append(f"{where}: wholeWord {w} không nằm trong patterns")
        hl_patterns.update(h.get("patterns", []))
        banned(h.get("nameVi"), where)
        banned(h.get("noteVi"), where)
    for c in conv:
        where = f"formConversions[{c.get('id')}]"
        has_evidence(c, where)
        if c.get("nutrient") not in nids:
            out.append(f"{where}: chất lạ {c.get('nutrient')}")
        if not c.get("patterns") or not c.get("textVi"):
            out.append(f"{where}: thiếu mẫu hay textVi")
        for ptn in c.get("patterns", []):
            if ptn in hl_patterns:
                out.append(f"{where}: mẫu {ptn} trùng với highlightForms")
        banned(c.get("textVi"), where)
    seen = set()
    for n in notes:
        where = f"formNotes[{n.get('id')}]"
        has_evidence(n, where)
        if n.get("nutrient") not in nids:
            out.append(f"{where}: chất lạ {n.get('nutrient')}")
        kind = n.get("kind")
        if kind not in ("absorption", "activity", "same", "no_data"):
            out.append(f"{where}: kind lạ {kind}")
        if kind in ("absorption", "activity") and (not n.get("higher") or not n.get("lower")):
            out.append(f"{where}: {kind} phải có cả higher và lower")
        if kind in ("same", "no_data") and (n.get("higher") or n.get("lower")):
            out.append(f"{where}: {kind} không có higher, lower")
        if (n.get("nutrient"), kind) in seen:
            out.append(f"{where}: mỗi chất tối đa một mục mỗi loại")
        seen.add((n.get("nutrient"), kind))
        if not n.get("textVi"):
            out.append(f"{where}: thiếu textVi")
        banned(n.get("textVi"), where)
    return out


errors.extend(form_errors(p))

# ---- bằng chứng nguồn (kiểm toán 02/12/2026, phần E)
DATE_RE = __import__("re").compile(r"^\d{4}-\d{2}-\d{2}$")
SOURCE_KEYS = ("source", "ulSource", "ulCrossRefSource")


def required_source_refs(pack):
    """(đường dẫn, giá trị khóa nguồn) của mọi nhóm số bắt buộc khai nguồn, kể cả khi nhóm hay khóa bị bỏ."""
    refs = []
    for top in ("eer", "amdr", "energyPerGram", "addedSugar", "pag", "unitConversions", "supplementFactsElemental"):
        refs.append((f"pack.{top}.source", (pack.get(top) or {}).get("source")))
    editions = (pack.get("labelDailyValues") or {}).get("editions") or []
    if not editions:
        refs.append(("pack.labelDailyValues.editions", None))
    for e in editions:
        refs.append((f"pack.labelDailyValues.editions[{e.get('id')}].source", e.get("source")))
    refs.append(("pack.unitConversions.ulSource", (pack.get("unitConversions") or {}).get("ulSource")))
    for own in ("vitA_supplemental_betacarotene_mass", "vitE_label_mg"):
        factor = (pack.get("unitConversions") or {}).get(own) or {}
        refs.append((f"pack.unitConversions.{own}.source", factor.get("source")))
    for name in ("nutrients", "activities", "scheduleRules"):
        items = pack.get(name) or []
        if not items:
            refs.append((f"pack.{name}", None))
        for i, it in enumerate(items):
            refs.append((f"pack.{name}[{it.get('id', it.get('code', i))}].source", it.get("source")))
    meta = pack.get("compoundMeta") or {}
    if not meta:
        refs.append(("pack.compoundMeta", None))
    for nid, forms in meta.items():
        for fid, form in forms.items():
            refs.append((f"pack.compoundMeta.{nid}.{fid}.source", form.get("source")))
    return refs


def evidence_errors(pack):
    """Mọi nguồn có url và ngày tra; mọi nhóm số trỏ tới nguồn có câu gốc ngắn và ngày tra (hoặc tự có `quote`,
    `accessedDate`, `url` như quy tắc lịch)."""
    out = []
    sources = {s["id"]: s for s in pack["sources"]}
    for s in pack["sources"]:
        if not s.get("url"):
            out.append(f"nguồn {s['id']}: thiếu url")
        if not DATE_RE.match(str(s.get("retrieved", ""))):
            out.append(f"nguồn {s['id']}: thiếu ngày tra (retrieved)")
        q = s.get("quote")
        if q is not None and len(q) > 200:
            out.append(f"nguồn {s['id']}: câu gốc phải ngắn (≤ 200 ký tự)")

    def walk(o, path):
        if isinstance(o, dict):
            own = bool(o.get("quote")) and DATE_RE.match(str(o.get("accessedDate", ""))) and bool(o.get("url"))
            for k in SOURCE_KEYS:
                sid = o.get(k)
                if not isinstance(sid, str):
                    continue
                if sid not in sources:
                    out.append(f"{path}.{k}: nguồn lạ {sid}")
                elif not own and not sources[sid].get("quote"):
                    missing_quote.setdefault(sid, []).append(f"{path}.{k}")
            for k, v in o.items():
                if k != "sources":
                    walk(v, f"{path}.{k}")
        elif isinstance(o, list):
            for i, v in enumerate(o):
                walk(v, f"{path}[{v.get('id', v.get('code', i)) if isinstance(v, dict) else i}]")

    missing_quote = {}
    walk(pack, "pack")
    # Khóa nguồn bị bỏ thì bộ duyệt trên không thấy gì để kiểm: mọi nhóm số phải tự khai nguồn.
    for path, key in required_source_refs(pack):
        if not isinstance(key, str) or not key:
            out.append(f"{path}: thiếu tham chiếu nguồn")
    for sid, paths in missing_quote.items():
        more = f" và {len(paths) - 1} chỗ khác" if len(paths) > 1 else ""
        out.append(f"nguồn {sid} chưa có câu gốc ngắn (dùng ở {paths[0]}{more})")
    return out


HISTORY = json.loads((pathlib.Path(__file__).resolve().parent / "pack_history.json").read_text(encoding="utf-8"))


def content_hash(pack):
    """Mã SHA-256 của nội dung gói, không tính chính số phiên bản."""
    body = {k: v for k, v in pack.items() if k != "version"}
    return hashlib.sha256(json.dumps(body, ensure_ascii=False, sort_keys=True).encode("utf-8")).hexdigest()


def version_errors(pack, history):
    """Phiên bản của gói là dòng cuối lịch sử, đúng nội dung đã ghi; phiên bản chỉ tăng (kiểm toán dinh dưỡng Q4)."""
    out = []

    def order(version):
        day, _, n = version.partition("-")
        return day, int(n)

    versions = [h["version"] for h in history]
    if any(not re.fullmatch(r"\d{4}\.\d{2}\.\d{2}-\d+", v) for v in versions):
        return ["pack_history.json: phiên bản phải có dạng YYYY.MM.DD-n"]
    if any(order(a) >= order(b) for a, b in zip(versions, versions[1:])):
        out.append("pack_history.json: phiên bản phải tăng dần, không trùng")
    if any(not h.get("changeVi") for h in history):
        out.append("pack_history.json: mỗi phiên bản cần changeVi")
    last = history[-1]
    if pack["version"] != last["version"]:
        out.append(f"phiên bản gói {pack['version']} khác dòng cuối pack_history.json ({last['version']})")
    elif last.get("sha256") != content_hash(pack):
        out.append(f"nội dung gói đã đổi mà phiên bản vẫn là {pack['version']}: tăng PACK_VERSION và thêm dòng mới vào "
                   f"pack_history.json với sha256 {content_hash(pack)}")
    return out


def self_test():
    """Ca âm: thiếu ngày tra, thiếu câu gốc của nguồn, câu gốc quá dài, quy tắc lịch thiếu câu gốc, bỏ khóa nguồn."""
    import copy

    base = evidence_errors(p)
    assert not base, base
    cases = []
    q = copy.deepcopy(p)
    next(s for s in q["sources"] if s["id"] == "nasem_amdr").pop("retrieved", None)
    cases.append(("thiếu ngày tra AMDR", q, "nasem_amdr: thiếu ngày tra"))
    q = copy.deepcopy(p)
    next(s for s in q["sources"] if s["id"] == "compendium_2024").pop("quote", None)
    cases.append(("thiếu câu gốc Compendium", q, "nguồn compendium_2024 chưa có câu gốc"))
    q = copy.deepcopy(p)
    next(s for s in q["sources"] if s["id"] == "nasem_energy_2023")["quote"] = "x" * 201
    cases.append(("câu gốc quá dài", q, "nasem_energy_2023: câu gốc phải ngắn"))
    q = copy.deepcopy(p)
    q["scheduleRules"][0].pop("quote")
    next(s for s in q["sources"] if s["id"] == q["scheduleRules"][0]["source"]).pop("quote", None)
    cases.append(("quy tắc lịch thiếu câu gốc", q, "chưa có câu gốc"))
    for top in ("eer", "amdr", "energyPerGram"):
        q = copy.deepcopy(p)
        q[top].pop("source")
        cases.append((f"bỏ {top}.source", q, f"pack.{top}.source: thiếu tham chiếu nguồn"))
    q = copy.deepcopy(p)
    q["nutrients"][0].pop("source")
    cases.append(("chất thiếu nguồn", q, "thiếu tham chiếu nguồn"))
    q = copy.deepcopy(p)
    q["unitConversions"].pop("ulSource")
    cases.append(("bỏ ulSource", q, "pack.unitConversions.ulSource: thiếu tham chiếu nguồn"))
    for own, name in (("vitA_supplemental_betacarotene_mass", "khối lượng beta-caroten"), ("vitE_label_mg", "mg vitamin E")):
        q = copy.deepcopy(p)
        q["unitConversions"].pop(own)
        cases.append((f"bỏ nguồn hệ số {name}", q, f"pack.unitConversions.{own}.source: thiếu tham chiếu nguồn"))
    q = copy.deepcopy(p)
    next(s for s in q["sources"] if s["id"] == "dga_2025_2030_sodium").pop("quote")
    cases.append(("giới hạn natri thiếu câu gốc", q, "nguồn dga_2025_2030_sodium chưa có câu gốc"))
    form_cases = []
    q = copy.deepcopy(p)
    q["formNotes"][0].pop("url")
    form_cases.append(("so sánh dạng thiếu link", q, "thiếu url"))
    q = copy.deepcopy(p)
    q["formNotes"][0].pop("quote")
    form_cases.append(("so sánh dạng thiếu câu gốc", q, "thiếu quote"))
    q = copy.deepcopy(p)
    q["formNotes"][0].pop("accessedDate")
    form_cases.append(("so sánh dạng thiếu ngày tra", q, "thiếu accessedDate"))
    q = copy.deepcopy(p)
    q["formNotes"][0]["kind"] = "better"
    form_cases.append(("kind sai", q, "kind lạ"))
    q = copy.deepcopy(p)
    next(h for h in q["highlightForms"] if h["active"]).pop("quote")
    form_cases.append(("dạng hoạt động thiếu câu gốc", q, "thiếu quote"))
    q = copy.deepcopy(p)
    q["formNotes"][0]["textVi"] = "Dạng này tốt nhất"
    form_cases.append(("chữ cấm", q, "chữ cấm"))
    q = copy.deepcopy(p)
    q["nutrients"][0]["target"][next(iter(q["nutrients"][0]["target"]))] += 1
    assert any("nội dung gói đã đổi" in e for e in version_errors(q, HISTORY)), "đổi số mà không tăng phiên bản"
    q["version"] = "2099.01.01-1"
    assert any("khác dòng cuối" in e for e in version_errors(q, HISTORY)), "tăng phiên bản mà không ghi lịch sử"
    repeated = [*HISTORY, HISTORY[-1]]
    assert any("tăng dần" in e for e in version_errors(p, repeated)), "phiên bản trùng"
    assert not version_errors(p, HISTORY), version_errors(p, HISTORY)
    print("self-test OK: phiên bản gói theo nội dung")
    for name, pack, want in form_cases:
        got = form_errors(pack)
        assert any(want in e for e in got), (name, got)
        print(f"self-test OK: {name}")
    for name, pack, want in cases:
        got = evidence_errors(pack)
        assert any(want in e for e in got), (name, got)
        print(f"self-test OK: {name}")


if "--self-test" in sys.argv:
    self_test()

errors.extend(evidence_errors(p))
errors.extend(version_errors(p, HISTORY))

if errors:
    print("LỖI:")
    for x in errors:
        print(" -", x)
    sys.exit(1)
print(f"OK: schema {p['schema']}, {len(N)} chất, {len(groups)} nhóm, {len(acts)} hoạt động; "
      f"{len(GOLDEN_TARGET)} ô mục tiêu, {len(GOLDEN_UL)} ô UL, {len(GOLDEN_DV)} ô DV trên nhãn và "
      f"{len(GOLDEN_STRENGTH)} cờ tăng cơ khớp")
