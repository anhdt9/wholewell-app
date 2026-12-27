#!/usr/bin/env python3
"""Bản tham chiếu bằng Python của engine Dart, viết độc lập để kiểm chéo.

1. Tự kiểm tra với vài phép tính tay.
2. Sinh packages/health_engine/test/fixtures/cases.json: đầu vào + kết quả mong đợi.
   Bộ test Dart đọc file này, nên logic Dart phải cho đúng kết quả của bản Python.

Chạy: python3 tools/reference_engine.py
"""
from datetime import datetime
import itertools
import json
import pathlib
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

ROOT = pathlib.Path(__file__).resolve().parent.parent
PACK = json.loads((ROOT / "packages/health_engine/assets/reference_pack.json").read_text(encoding="utf-8"))

ESTER_ORIGINS = {
    "d_alpha_tocopheryl_acetate": "natural",
    "dl_alpha_tocopheryl_acetate": "synthetic",
    "d_alpha_tocopheryl_succinate": "natural",
    "dl_alpha_tocopheryl_succinate": "synthetic",
}

METRIC_FACTOR_TO_UG = {"g": 1_000_000.0, "mg": 1_000.0, "ug": 1.0}


def _nut_map(pack):
    return {n["id"]: n for n in pack["nutrients"]}


def _act_map(pack):
    return {a["code"]: a for a in pack["activities"]}


def group_def(p, pack=PACK):
    age = p["age"]
    stage = p.get("stage", "none")
    sex = p["sex"]
    for g in pack["groups"]:
        if g["stage"] != stage:
            continue
        if g["sex"] is not None and g["sex"] != sex:
            continue
        if age < g["minAge"]:
            continue
        if g["maxAge"] is not None and age > g["maxAge"]:
            continue
        return g
    raise ValueError("ageUnsupported")


def target(p, nid, pack=PACK):
    nuts = _nut_map(pack)
    d = nuts.get(nid)
    if d is None or d["kind"] == "NONE":
        return None
    g = group_def(p, pack)
    if nid == "protein" and g["proteinPerKg"] is not None:
        return round(g["proteinPerKg"] * p["weight"] * 10) / 10
    return d["target"].get(g["id"])


def ul_for(p, nid, pack=PACK):
    nuts = _nut_map(pack)
    d = nuts.get(nid)
    if d is None:
        return None
    g1 = group_def(p, pack)
    u1 = d["ul"].get(g1["id"])
    if u1 is None:  # nguồn chưa đặt giới hạn cho nhóm hiện tại: không mượn giới hạn của nhóm kế tiếp
        return None
    if g1["maxAge"] is not None and p["age"] == g1["maxAge"]:
        try:
            g2 = group_def({**p, "age": p["age"] + 1}, pack)
        except ValueError:
            g2 = None
        if g2 is not None and g2["id"] != g1["id"]:
            u2 = d["ul"].get(g2["id"])
            return u1 if u2 is None else min(u1, u2)
    return u1


def tee(c, p, week=0):
    return c["a"] + c["age"] * p["age"] + c["height"] * p["height"] + c["weight"] * p["weight"] + c.get("gestWeek", 0) * week


def eer(p, pack=PACK):
    e = pack["eer"]
    g = group_def(p, pack)
    mode = g["eerType"]
    if mode == "none":
        return None, "eerUnderAge19"
    lvl = p.get("level", "inactive")
    if mode == "adult":
        k = tee(e["adult"][p["sex"]][lvl], p)
    elif mode == "pregnant":
        w = p.get("gestWeek")
        if w is None:
            return None, "missingGestationWeek"
        if w <= e["pregnancyFirstTrimesterMaxWeek"]:
            k = tee(e["adult"]["female"][lvl], p)
        else:
            if p.get("bmi") is None:
                return None, "missingPrePregnancyBmi"
            k = tee(e["pregnancy"][lvl], p, w) + e["pregnancyDeposition"][p["bmi"]]
    else:
        base = tee(e["adult"]["female"][lvl], p)
        m = p.get("monthsPostpartum", 0)
        if m <= 6:
            k = base + e["lactation"]["0_6"]["milk"] - e["lactation"]["0_6"]["mobilization"]
        elif m <= 12:
            k = base + e["lactation"]["7_12"]["milk"] - e["lactation"]["7_12"]["mobilization"]
        else:
            k = base
    return (int(k + 0.5) if k >= 0 else -int(-k + 0.5)), None


def _item_ul_amount(it, key):
    ul_n = it.get("ulN")
    if ul_n is not None and key in ul_n:
        return ul_n[key]
    return it["n"].get(key, 0.0)


def amount_for_ul(d, items):
    key = d.get("ulKey") or d["id"]
    s = 0.0
    for it in items:
        src = it["source"]
        ok = {"total": True, "supplement": src == "supplement",
              "synthetic": src in ("supplement", "fortified")}[d["ulScope"]]
        if ok:
            s += _item_ul_amount(it, key)
    return s


# Sai số tương đối khi so với giới hạn: chỉ bỏ phần dư của phép cộng số thực (0,1 + 32,2 + 2,7 mg ra 35,00000000000001),
# nhỏ hơn rất nhiều lần chữ số cuối của mọi nhãn nên không bỏ lượng vượt thật nào.
LIMIT_TOLERANCE = 1e-9


def exceeds_limit(amount, limit):
    """Lượng có vượt giới hạn không. Bằng đúng giới hạn thì chưa vượt; không làm tròn lượng trước khi so."""
    return amount - limit > limit * LIMIT_TOLERANCE


def _in_ul_scope(scope, src):
    return {"total": True, "supplement": src == "supplement",
            "synthetic": src in ("supplement", "fortified")}[scope]


def item_from_lines(label, source, lines):
    """Gom các dòng cùng nguồn thành một mục (giống itemFromLines của Dart, PR 2).

    ulN chỉ có với khóa mà ít nhất một dòng ghi ulAmounts; mỗi khóa cộng ulAmounts của dòng có ghi
    và amounts của dòng không ghi (không bỏ sót dòng nào).
    """
    assert all(l["source"] == source for l in lines)
    n = {}
    ul_keys = []
    for l in lines:
        for k, v in l["amounts"].items():
            n[k] = n.get(k, 0.0) + v
        for k in (l.get("ulAmounts") or {}):
            if k not in ul_keys:
                ul_keys.append(k)
    ul_n = None
    if ul_keys:
        ul_n = {k: sum((l.get("ulAmounts") or {}).get(k, l["amounts"].get(k, 0.0)) for l in lines) for k in ul_keys}
    return {"label": label, "source": source, "n": n, "ulN": ul_n}


def lines_touch_ul(nid, lines, pack=PACK):
    """Các dòng có đổi lượng tính giới hạn của chất nid không (theo ulKey và phạm vi nguồn)."""
    d = _nut_map(pack).get(nid)
    if d is None:
        return False
    key = d.get("ulKey") or d["id"]
    for l in lines:
        if not _in_ul_scope(d["ulScope"], l["source"]):
            continue
        if (l.get("ulAmounts") or {}).get(key, l["amounts"].get(key, 0.0)) > 0:
            return True
    return False


def ul_flags(p, days, kind="daily", pack=PACK):
    if kind == "sevenDayAverage":
        days = [d for d in days if len(d) > 0]
    if not days:
        return []
    out = []
    for d in pack["nutrients"]:
        if d.get("ulKey"):
            continue
        ul = ul_for(p, d["id"], pack)
        if ul is None:
            continue
        a = sum(amount_for_ul(d, day) for day in days) / len(days)
        if exceeds_limit(a, ul):
            excess = a - ul
            out.append({
                "id": d["id"],
                "kind": kind,
                "amount": a,
                "ul": ul,
                "excess": excess,
                "percentOver": excess / ul * 100.0,
                "percentOfUl": a / ul * 100.0,
                "scope": d["ulScope"],
                "dayCount": len(days) if kind == "sevenDayAverage" else None,
            })
    kind_rank = {"daily": 0, "sevenDayAverage": 1, "schedule": 2}
    out.sort(key=lambda f: (-f["percentOver"], kind_rank[f["kind"]], f["id"]))
    return out


def nutrient_statuses(p, days, average=False, pack=PACK):
    nuts = _nut_map(pack)
    if average:
        days = [d for d in days if len(d) > 0]
    n_days = len(days)
    ul_target_keys = {n["ulKey"] for n in pack["nutrients"] if n.get("ulKey")}
    out = []
    for d in pack["nutrients"]:
        nid = d["id"]
        if nid in ul_target_keys:
            continue
        t = target(p, nid, pack)
        ul_def = nuts[d["ulKey"]] if d.get("ulKey") else d
        ul = ul_for(p, ul_def["id"], pack)
        if t is None and ul is None:
            continue
        food = fort = supp = ul_amt = 0.0
        for day in days:
            for it in day:
                val = it["n"].get(nid, 0.0)
                if it["source"] == "food":
                    food += val
                elif it["source"] == "fortified":
                    fort += val
                else:
                    supp += val
            ul_amt += amount_for_ul(ul_def, day)
        if average and n_days > 0:
            food /= n_days
            fort /= n_days
            supp /= n_days
            ul_amt /= n_days
        elif average and n_days == 0:
            food = fort = supp = ul_amt = 0.0
        total = food + fort + supp
        out.append({
            "id": nid,
            "total": total,
            "food": food,
            "fortified": fort,
            "supplement": supp,
            "target": t,
            "ul": ul,
            "ulAmount": ul_amt,
            "ulScope": ul_def["ulScope"],
            "ulNutrientId": None if ul is None else ul_def["id"],
        })
    return out


def count_entries_missing(day, flag):
    """Số lần ghi (theo entryId; mục không có entryId tính riêng) có mục đặt [flag] = False."""
    ids = set()
    anonymous = 0
    for it in day:
        if it.get(flag, True):
            continue
        eid = it.get("entryId")
        if eid is None:
            anonymous += 1
        else:
            ids.add(eid)
    return len(ids) + anonymous


def macro_ratio_days(days):
    """Ngày dùng để tính tỷ lệ: không có món thiếu đạm, béo, carb. None khi có ngày nhưng không ngày nào đủ."""
    clean = [d for d in days if count_entries_missing(d, "macrosKnown") == 0]
    if days and not clean:
        return None
    return clean


MACROS = ("protein", "fat", "carbohydrate")


def macro_ratio(days, pack=PACK):
    """(tỷ lệ % của từng chất, tỷ lệ % của cồn, lý do không đánh giá). Mẫu số là tổng năng lượng: đạm, béo, carb và cồn
    (đặc tả ruou-bia-nang-luong). Cả ba chất đều làm tròn ra 0% thì không đánh giá."""
    clean = macro_ratio_days(days)
    if clean is None:
        return None, None, "incompleteMacroData"
    kcal = {m: sum(it["n"].get(m, 0.0) for day in clean for it in day) * pack["energyPerGram"][m]
            for m in (*MACROS, "alcohol")}
    total = sum(kcal.values())
    pct = {m: 0.0 if total == 0 else kcal[m] / total * 100.0 for m in kcal}
    if any(len(day) > 0 for day in clean) and all(pct[m] < 0.5 for m in MACROS):
        return None, None, "noMacroEnergy"
    alcohol = pct.pop("alcohol")
    return pct, alcohol, None


def macros(p, days, average=False, pack=PACK):
    g = group_def(p, pack)
    amdr = pack["amdr"][g["amdrKey"]]
    if average:
        days = [d for d in days if len(d) > 0]
    n_days = len(days)
    totals = {m: sum(it["n"].get(m, 0.0) for day in days for it in day) for m in MACROS}
    ratio, _, _ = macro_ratio(days, pack)
    res = {}
    for m in MACROS:
        lo, hi = amdr[m]
        grams = totals[m] / n_days if (average and n_days > 0) else (0.0 if average else totals[m])
        pct = None if ratio is None else ratio[m]
        status = None if pct is None else ("below" if pct < lo else ("above" if pct > hi else "within"))
        res[m] = {"grams": grams, "pct": pct, "status": status}
    return res


def _group_sugar_entries(day):
    grouped = []
    by_eid = {}
    for it in day:
        eid = it.get("entryId")
        if eid is not None and eid in by_eid:
            g = by_eid[eid]
            g["sugar"] += it["n"].get("addedSugar", 0.0)
            if not it.get("addedSugarKnown", True):
                g["known"] = False
        else:
            g = {
                "label": it["label"],
                "meal": it.get("meal"),
                "at": it.get("at"),
                "sugar": it["n"].get("addedSugar", 0.0),
                "known": it.get("addedSugarKnown", True),
            }
            grouped.append(g)
            if eid is not None:
                by_eid[eid] = g
    _assign_dose_meals(grouped)
    return grouped


def _assign_dose_meals(entries):
    """Mục không thuộc bữa (lần uống bổ sung) có đường bổ sung: vào bữa chính có món cách dưới 30 phút (gần nhất), không
    thì là bữa phụ (nối chuỗi 30 phút như món bữa phụ). Chủ dự án duyệt 17/12/2026 (docs/cho-quyet-2026-12-17.md, mục 7)."""
    mains = [g for g in entries if g["meal"] in ("breakfast", "lunch", "dinner") and g["at"] is not None]
    for g in entries:
        if g["meal"] is not None or g["sugar"] <= 0:
            continue
        if g["at"] is None:
            g["meal"] = "snack"
            continue
        t = datetime.fromisoformat(g["at"])
        best = None
        for m in mains:
            d = abs((datetime.fromisoformat(m["at"]) - t).total_seconds())
            if d < 30 * 60 and (best is None or d < best[0]):
                best = (d, m["meal"])
        g["meal"] = best[1] if best else "snack"


def sugar(day, pack=PACK):
    s = sum(it["n"].get("addedSugar", 0.0) for it in day)
    e = sum(it["n"].get("energyKcal", 0.0) for it in day)
    if e <= 0:
        e = sum(it["n"].get("protein", 0.0) * 4 + it["n"].get("carbohydrate", 0.0) * 4 + it["n"].get("fat", 0.0) * 9 for it in day)
    pct = 0.0 if e <= 0 else s * 4 / e * 100.0
    limit = pack["addedSugar"]["maxGramsPerMeal"]
    entries = _group_sugar_entries(day)
    alerts = []
    for meal in ("breakfast", "lunch", "dinner"):
        ms = [g for g in entries if g["meal"] == meal]
        total = sum(g["sugar"] for g in ms)
        if exceeds_limit(total, limit):
            alerts.append({"meal": meal, "grams": total, "startAt": None, "endAt": None,
                           "labels": [g["label"] for g in ms]})
    snacks = [g for g in entries if g["meal"] == "snack"]
    timed = sorted([g for g in snacks if g["at"] is not None], key=lambda g: datetime.fromisoformat(g["at"]))
    untimed = [g for g in snacks if g["at"] is None]
    clusters = []
    for g in timed:
        t = datetime.fromisoformat(g["at"])
        if not clusters or (t - clusters[-1]["last_t"]).total_seconds() >= 30 * 60:
            clusters.append({"start": g["at"], "end": g["at"], "last_t": t, "grams": g["sugar"], "labels": [g["label"]]})
        else:
            c = clusters[-1]
            c["end"] = g["at"]
            c["last_t"] = t
            c["grams"] += g["sugar"]
            c["labels"].append(g["label"])
    for g in untimed:
        clusters.append({"start": None, "end": None, "grams": g["sugar"], "labels": [g["label"]]})
    for c in clusters:
        if exceeds_limit(c["grams"], limit):
            alerts.append({"meal": "snack", "grams": c["grams"], "startAt": c["start"], "endAt": c["end"],
                           "labels": c["labels"]})
    unknown = [g["label"] for g in entries if not g["known"]]
    return {"addedSugarG": s, "pct": pct, "mealsOverLimit": alerts, "unknownSugarFoods": unknown}


def workout_kcal(p, code, minutes, pack=PACK, custom=None, weight=None):
    """Hoạt động tự thêm (đặc tả custom-activity): calo của 1 giờ người dùng nhập × số giờ, không theo cân nặng.

    [weight]: cân nặng lúc ghi buổi tập (đặc tả workout-weight); None thì dùng cân nặng của hồ sơ."""
    if custom is not None:
        if custom.get("kcalPerHour") is None:
            raise ValueError("customActivityNoKcal")
        return custom["kcalPerHour"] * minutes / 60.0
    acts = _act_map(pack)
    if code not in acts:
        raise ValueError("unknownActivity")
    return acts[code]["met"] * (p["weight"] if weight is None else weight) * minutes / 60.0


def _workout_intensity(w, pack):
    """(mức, tăng cơ, tính phút aerobic) của buổi tập; None khi mã lạ. Hoạt động tự thêm lấy mức người dùng chọn."""
    c = w.get("custom")
    if c is not None:
        return c["intensity"], bool(c.get("muscleStrengthening", False)), bool(c.get("aerobic", True))
    a = _act_map(pack).get(w["code"])
    if a is None:
        return None
    if a["met"] >= pack["pag"]["vigorousMinMet"]:
        lvl = "vigorous"
    elif a["met"] >= pack["pag"]["moderateMinMet"]:
        lvl = "moderate"
    else:
        lvl = "light"
    return lvl, a["muscleStrengthening"], a.get("aerobic", True)


def activity_summary(ws, pack=PACK, days=7):
    mod = vig = 0.0
    strength_keys = set()
    for i, w in enumerate(ws):
        got = _workout_intensity(w, pack)
        if got is None:
            continue
        lvl, strengthening, aerobic = got
        # Chỉ tập tăng cơ (tạ, chống đẩy): tính ngày tập tăng cơ, không tính phút aerobic (gói: activities[].aerobic).
        if aerobic and lvl == "vigorous":
            vig += w["minutes"]
        elif aerobic and lvl == "moderate":
            mod += w["minutes"]
        if strengthening:
            strength_keys.add(w.get("day") or f"__anon_{i}")
    eq = mod + pack["pag"]["vigorousToModerate"]["factor"] * vig
    per_day = eq / days
    t = pack["palSuggestion"]["moderateEquivalentMinPerDay"]
    if per_day >= t["veryActive"]:
        lvl = "veryActive"
    elif per_day >= t["active"]:
        lvl = "active"
    elif per_day >= t["lowActive"]:
        lvl = "lowActive"
    else:
        lvl = "inactive"
    return {
        "moderateMinutes": mod,
        "vigorousMinutes": vig,
        "moderateEquivalentMinutes": eq,
        "strengthDays": len(strength_keys),
        "suggestedLevel": lvl,
    }


def activity_suggestion(ws, logged_days, pack=PACK, days=7):
    """Gợi ý mức vận động (quy tắc của app): None khi ít ngày có ghi hoặc không có buổi tập."""
    acts = _act_map(pack)
    known = [w for w in ws if w.get("custom") is not None or w["code"] in acts]
    if logged_days < pack["palSuggestion"]["minLoggedDays"] or not known:
        return None
    s = activity_summary(known, pack, days)
    return {
        "level": s["suggestedLevel"],
        "workoutCount": len(known),
        "moderateEquivalentMinPerDay": int(s["moderateEquivalentMinutes"] // days),
    }


def daily_report(p, today, workouts=(), last7=(), workouts7=(), pack=PACK):
    k, why = eer(p, pack)
    non_empty = [d for d in last7 if len(d) > 0]
    flags = ul_flags(p, [today], "daily", pack) + ul_flags(p, non_empty, "sevenDayAverage", pack)
    kind_rank = {"daily": 0, "sevenDayAverage": 1, "schedule": 2}
    flags.sort(key=lambda f: (-f["percentOver"], kind_rank[f["kind"]], f["id"]))
    return {
        "energyInKcal": sum(it["n"].get("energyKcal", 0.0) for it in today),
        "eerKcal": k,
        "eerNotComputed": why,
        "energyOutWorkoutKcal": sum(
            workout_kcal(p, w["code"], w["minutes"], pack, w.get("custom"), w.get("weight")) for w in workouts
            if w.get("custom") is None or w["custom"].get("kcalPerHour") is not None
        ),
        "macros": macros(p, [today], False, pack),
        "macroRatioNotComputed": macro_ratio([today], pack)[2],
        "alcoholPercentEnergy": macro_ratio([today], pack)[1],
        "foodsMissingMacros": count_entries_missing(today, "macrosKnown"),
        "foodsMissingEnergy": count_entries_missing(today, "energyKnown"),
        "sugar": sugar(today, pack),
        "nutrients": nutrient_statuses(p, [today], False, pack),
        "ulFlags": flags,
        "loggedDaysCount": len(non_empty),
        "activity7Days": activity_summary(workouts7, pack),
    }


def average_report(p, logged_days, workouts7=(), pack=PACK):
    non_empty = [d for d in logged_days if len(d) > 0]
    n = len(non_empty)
    k, why = eer(p, pack)
    tot_energy_in = sum(it["n"].get("energyKcal", 0.0) for d in non_empty for it in d)
    tot_sugar = sum(it["n"].get("addedSugar", 0.0) for d in non_empty for it in d)
    tot_e = tot_energy_in
    if tot_e <= 0:
        tot_e = sum(it["n"].get("protein", 0.0) * 4 + it["n"].get("carbohydrate", 0.0) * 4 + it["n"].get("fat", 0.0) * 9
                    for d in non_empty for it in d)
    return {
        "loggedDaysCount": n,
        "averageEnergyInKcal": tot_energy_in / n if n > 0 else 0.0,
        "eerKcal": k,
        "eerNotComputed": why,
        "macros": macros(p, non_empty, True, pack),
        "macroRatioNotComputed": macro_ratio(non_empty, pack)[2],
        "alcoholPercentEnergy": macro_ratio(non_empty, pack)[1],
        "averageAddedSugarG": tot_sugar / n if n > 0 else 0.0,
        "addedSugarPercentEnergy": 0.0 if tot_e <= 0 else tot_sugar * 4 / tot_e * 100.0,
        "nutrients": nutrient_statuses(p, non_empty, True, pack),
        "ulFlags": ul_flags(p, non_empty, "sevenDayAverage", pack),
        "activity7Days": activity_summary(workouts7, pack),
    }


_UNIT_ALIAS = {"ugDfe": "ug_DFE", "ugRae": "ug_RAE", "mgNe": "mg_NE"}


def _to_target_unit(amount, from_unit, target_unit):
    from_unit = _UNIT_ALIAS.get(from_unit, from_unit)
    if from_unit == target_unit:
        return amount
    if from_unit == "mg" and target_unit == "mg_NE":
        return amount
    if from_unit == "ug" and target_unit == "ug_RAE":
        return amount
    if from_unit == "ug" and target_unit == "ug_DFE":
        return amount
    if from_unit in METRIC_FACTOR_TO_UG and target_unit in METRIC_FACTOR_TO_UG:
        return amount * METRIC_FACTOR_TO_UG[from_unit] / METRIC_FACTOR_TO_UG[target_unit]
    raise ValueError(f"unsupportedUnit:{from_unit}->{target_unit}")


def convert_intake_line(inp, pack=PACK):
    amt = inp["amount"]
    sec_fa = inp.get("secondaryFolicAcidUg")
    if amt < 0 or (sec_fa is not None and sec_fa < 0):
        raise ValueError("negativeAmount")
    nuts = _nut_map(pack)
    nid = inp.get("nutrientId")
    if nid is None or nid not in nuts:
        return {"amounts": {}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": "missingNutrientInPack"}
    uc = pack["unitConversions"]
    src = inp["source"]
    form = inp.get("form") or "unknown"
    unit = inp["unit"]
    ckind = inp.get("compoundKind", "elemental")

    # ---- Folate / Folic acid
    if nid == "folicAcid":
        ug = _to_target_unit(amt, unit, "ug")
        return {"amounts": {"folate": ug * uc["folicAcid_ug_to_ug_DFE"], "folicAcid": ug},
                "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
    if nid == "folate":
        if form == "folic_acid" and _UNIT_ALIAS.get(unit, unit) in METRIC_FACTOR_TO_UG:
            ug = _to_target_unit(amt, unit, "ug")
            return {"amounts": {"folate": ug * uc["folicAcid_ug_to_ug_DFE"], "folicAcid": ug},
                    "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        dfe = _to_target_unit(amt, unit, "ug_DFE")
        if sec_fa is not None:
            return {"amounts": {"folate": dfe, "folicAcid": sec_fa},
                    "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        if form == "natural_folate":
            return {"amounts": {"folate": dfe}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        # Dạng chưa rõ ghi theo khối lượng: giới hạn tính như thể toàn bộ là axit folic (cách thận trọng nhất).
        if form != "folic_acid" and _UNIT_ALIAS.get(unit, unit) in METRIC_FACTOR_TO_UG:
            ug = _to_target_unit(amt, unit, "ug")
            return {"amounts": {"folate": ug, "folicAcid": ug},
                    "ulAmounts": None, "uncertain": True, "amountsNotComputed": None}
        if form == "folic_acid":
            return {"amounts": {"folate": dfe, "folicAcid": dfe / uc["folicAcid_ug_to_ug_DFE"]},
                    "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        return {"amounts": {"folate": dfe, "folicAcid": dfe / uc["folicAcid_ug_to_ug_DFE"]},
                "ulAmounts": None, "uncertain": True, "amountsNotComputed": None}

    # ---- Vitamin A
    if nid == "vitA":
        if form == "retinol":
            rae = amt * uc["vitA_retinol_IU_to_ug_RAE"] if unit == "iu" else _to_target_unit(amt, unit, "ug_RAE")
            return {"amounts": {"vitA": rae, "retinol": rae}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        if form == "beta_carotene":
            if unit != "iu":
                rae = _to_target_unit(amt, unit, "ug_RAE")
                return {"amounts": {"vitA": rae}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
            if src == "supplement":
                rae = amt * uc["vitA_supplemental_betacarotene_IU_to_ug_RAE"]
                return {"amounts": {"vitA": rae}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
            food_f = uc.get("vitA_food_betacarotene_IU_to_ug_RAE")
            if food_f is None:
                return {"amounts": {}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": "missingFoodBetaCaroteneFactor"}
            return {"amounts": {"vitA": amt * food_f}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        # Khối lượng beta-caroten (không phải µg RAE): chỉ có hệ số cho thực phẩm bổ sung.
        if form == "beta_carotene_mass":
            ug = _to_target_unit(amt, unit, "ug")
            if src != "supplement":
                return {"amounts": {}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": "missingFoodBetaCaroteneFactor"}
            return {"amounts": {"vitA": ug * uc["vitA_supplemental_betacarotene_ug_to_ug_RAE"]},
                    "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        # unknown form
        if unit != "iu":
            rae = _to_target_unit(amt, unit, "ug_RAE")
            return {"amounts": {"vitA": rae, "retinol": rae}, "ulAmounts": None, "uncertain": True, "amountsNotComputed": None}
        if src == "supplement":
            rae = amt * uc["vitA_retinol_IU_to_ug_RAE"]
            return {"amounts": {"vitA": rae, "retinol": rae}, "ulAmounts": None, "uncertain": True, "amountsNotComputed": None}
        food_f = uc.get("vitA_food_betacarotene_IU_to_ug_RAE")
        ret = amt * uc["vitA_retinol_IU_to_ug_RAE"]
        if food_f is None:
            return {"amounts": {}, "ulAmounts": {"retinol": ret}, "uncertain": True, "amountsNotComputed": "missingFoodBetaCaroteneFactor"}
        return {"amounts": {"vitA": amt * food_f}, "ulAmounts": {"retinol": ret}, "uncertain": True, "amountsNotComputed": None}

    # ---- Vitamin E
    if nid == "vitE":
        esters = uc.get("vitaminEEsters", {})
        is_ester = form in ESTER_ORIGINS or form in esters
        e_rda_nat = uc["vitE_natural_IU_to_mg"]
        e_rda_syn = uc["vitE_synthetic_IU_to_mg"]
        e_ul_nat = uc["vitE_ul_natural_IU_to_mg"]
        e_ul_syn = uc["vitE_ul_synthetic_IU_to_mg"]
        # 1 mg vitamin E trên nhãn = 2 mg dạng tổng hợp (FDA, Bảng 5); chỉ cho dòng ghi theo khối lượng, IU dùng hệ số IU.
        allrac = uc["vitE_label_mg_to_allrac_mg"]

        if unit == "iu":
            origin = None
            if form == "natural_2r":
                origin = "natural"
            elif form in ("synthetic_2r", "synthetic_mass"):
                origin = "synthetic"
            elif is_ester:
                origin = esters[form]["origin"] if form in esters else ESTER_ORIGINS[form]
            if origin == "natural":
                rda = amt * e_rda_nat
                ul = amt * e_ul_nat
                return {"amounts": {"vitE": rda}, "ulAmounts": None if abs(ul - rda) < 1e-12 else {"vitE": ul},
                        "uncertain": False, "amountsNotComputed": None}
            if origin == "synthetic":
                return {"amounts": {"vitE": amt * e_rda_syn}, "ulAmounts": {"vitE": amt * e_ul_syn},
                        "uncertain": False, "amountsNotComputed": None}
            return {"amounts": {"vitE": amt * e_rda_syn}, "ulAmounts": {"vitE": amt * e_ul_syn},
                    "uncertain": True, "amountsNotComputed": None}

        mg = _to_target_unit(amt, unit, "mg")
        if is_ester:
            edef = esters.get(form)
            if edef is None:
                return {"amounts": {}, "ulAmounts": {"vitE": mg}, "uncertain": False, "amountsNotComputed": "missingEsterRatio"}
            tmg = mg * edef["tocopherolRatio"]
            if edef["origin"] == "natural":
                return {"amounts": {"vitE": tmg}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
            return {"amounts": {"vitE": tmg / allrac}, "ulAmounts": {"vitE": tmg},
                    "uncertain": False, "amountsNotComputed": None}
        if form == "natural_2r":
            return {"amounts": {"vitE": mg}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
        if form == "synthetic_2r":
            return {"amounts": {"vitE": mg}, "ulAmounts": {"vitE": mg * allrac},
                    "uncertain": False, "amountsNotComputed": None}
        if form == "synthetic_mass":
            return {"amounts": {"vitE": mg / allrac}, "ulAmounts": {"vitE": mg},
                    "uncertain": False, "amountsNotComputed": None}
        # unknown mg
        return {"amounts": {"vitE": mg / allrac},
                "ulAmounts": {"vitE": mg * allrac},
                "uncertain": True, "amountsNotComputed": None}

    # ---- Vitamin D
    if nid == "vitD" and unit == "iu":
        return {"amounts": {"vitD": amt * uc["vitD_IU_to_ug"]}, "ulAmounts": None,
                "uncertain": False, "amountsNotComputed": None}

    # ---- Hợp chất khoáng vs nguyên tố (hàng 15–17)
    std_val = _to_target_unit(amt, unit, nuts[nid]["unit"])
    compounds = uc.get("compounds", {})
    if ckind == "compound":
        ratio = compounds.get(nid, {}).get(form)
        if ratio is None:
            return {"amounts": {}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": "missingCompoundRatio"}
        return {"amounts": {nid: std_val * ratio}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}
    if ckind == "unknown":
        by_nut = compounds.get(nid, {})
        if not by_nut:
            # Chất không có mức khuyến nghị: con số chỉ để so giới hạn, ghi cả lượng trên nhãn, đánh dấu chưa chắc.
            if nuts[nid]["kind"] == "NONE":
                return {"amounts": {nid: std_val}, "ulAmounts": None, "uncertain": True, "amountsNotComputed": None}
            return {"amounts": {}, "ulAmounts": {nid: std_val}, "uncertain": True, "amountsNotComputed": "missingCompoundRatio"}
        min_r = min(by_nut.values())
        return {"amounts": {nid: std_val * min_r}, "ulAmounts": {nid: std_val}, "uncertain": True, "amountsNotComputed": None}
    # elemental (hàng 17)
    return {"amounts": {nid: std_val}, "ulAmounts": None, "uncertain": False, "amountsNotComputed": None}


# ------------------------------------------------------------ tự kiểm bằng tay
def self_check():
    man = {"age": 30, "sex": "male", "height": 170, "weight": 65, "level": "inactive"}
    assert eer(man) == (2450, None), eer(man)
    woman = {"age": 25, "sex": "female", "height": 158, "weight": 52, "level": "active"}
    assert eer(woman) == (2210, None), eer(woman)
    lac = dict(woman, stage="lactating", monthsPostpartum=3)
    assert eer(lac) == (2610, None)
    assert target(man, "protein") == 52.0
    assert target(man, "iron") == 8
    assert abs(workout_kcal({"weight": 60}, "12050", 30) - 279) < 1e-9
    # FDA: 1 µg RAE = 2 µg beta-caroten bổ sung, nên 6 mg là 3.000 µg RAE; không có retinol nên không tính giới hạn.
    beta = convert_intake_line({"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene_mass",
                                "amount": 6, "unit": "mg"})
    assert beta["amounts"] == {"vitA": 3000.0} and beta["ulAmounts"] is None and not beta["uncertain"], beta
    # Hoạt động tự thêm: 400 kcal/giờ × 90 phút = 600, cân nặng nào cũng vậy.
    for kg in (50, 90):
        assert workout_kcal({"weight": kg}, "custom:1", 90, custom={"kcalPerHour": 400.0, "intensity": "moderate"}) == 600
    # Cân nặng lúc ghi (đặc tả workout-weight) thay cân nặng của hồ sơ.
    assert abs(workout_kcal({"weight": 90}, "12050", 30, weight=60) - 279) < 1e-9
    s = activity_summary(WORKOUT_SETS["custom"])
    assert (s["moderateMinutes"], s["vigorousMinutes"], s["strengthDays"]) == (90, 30 + 40, 2), s
    assert group_def({"age": 18, "sex": "female"})["id"] == "f14_18"
    # kiểm mốc tuổi & vitE UL
    assert ul_for({"age": 18, "sex": "male"}, "calcium") == 2500
    assert ul_for({"age": 18, "sex": "male"}, "vanadium") is None
    assert ul_for({"age": 50, "sex": "female"}, "calcium") == 2000
    assert ul_for({"age": 70, "sex": "male"}, "phosphorus") == 3000
    ve_safe = convert_intake_line({"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 1100, "unit": "iu"})
    assert abs(ve_safe["amounts"]["vitE"] - 495.0) < 1e-9
    assert abs(ve_safe["ulAmounts"]["vitE"] - 1000.0) < 1e-9
    # FDA, Bảng 5: 1 mg trên nhãn = 2 mg dạng tổng hợp, nên 500 mg trên nhãn là đúng 1.000 mg (chưa vượt giới hạn).
    ve_mg = convert_intake_line({"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 500, "unit": "mg"})
    assert ve_mg["amounts"] == {"vitE": 500.0} and ve_mg["ulAmounts"] == {"vitE": 1000.0}, ve_mg
    # Bằng đúng giới hạn thì chưa vượt, kể cả khi phép cộng số thực để lại phần dư; vượt thật rất nhỏ thì vẫn là vượt.
    assert not exceeds_limit(35.0, 35) and not exceeds_limit(35.00000000000001, 35) and exceeds_limit(35.0001, 35)
    print("tự kiểm: OK")


# ------------------------------------------------------------ fixtures
def it(source, n, meal=None, at=None, added_sugar_known=True, entry_id=None, ul_n=None, label="x",
       macros_known=True, energy_known=True):
    d = {"label": label, "source": source, "n": n, "addedSugarKnown": added_sugar_known}
    if not macros_known:
        d["macrosKnown"] = False
    if not energy_known:
        d["energyKnown"] = False
    if meal is not None:
        d["meal"] = meal
    if at is not None:
        d["at"] = at
    if entry_id is not None:
        d["entryId"] = entry_id
    if ul_n is not None:
        d["ulN"] = ul_n
    return d


PROFILES = {
    "man30": {"age": 30, "sex": "male", "height": 170, "weight": 65, "level": "inactive"},
    "man45_active": {"age": 45, "sex": "male", "height": 175, "weight": 78, "level": "active"},
    "man50": {"age": 50, "sex": "male", "height": 168, "weight": 65, "level": "lowActive"},
    "man70": {"age": 70, "sex": "male", "height": 166, "weight": 62, "level": "inactive"},
    "man72_very": {"age": 72, "sex": "male", "height": 165, "weight": 60, "level": "veryActive"},
    "boy18": {"age": 18, "sex": "male", "height": 172, "weight": 60, "level": "inactive"},
    "woman25_low": {"age": 25, "sex": "female", "height": 158, "weight": 52, "level": "lowActive"},
    "woman55": {"age": 55, "sex": "female", "height": 155, "weight": 58, "level": "inactive"},
    "woman18": {"age": 18, "sex": "female", "height": 156, "weight": 48, "level": "inactive"},
    "preg_t1": {"age": 29, "sex": "female", "height": 160, "weight": 55, "level": "inactive",
                "stage": "pregnant", "gestWeek": 10},
    "preg_t2": {"age": 29, "sex": "female", "height": 160, "weight": 58, "level": "lowActive",
                "stage": "pregnant", "gestWeek": 24, "bmi": "normal"},
    "preg_t3_obese": {"age": 34, "sex": "female", "height": 162, "weight": 85, "level": "inactive",
                      "stage": "pregnant", "gestWeek": 32, "bmi": "obese"},
    "preg_nobmi": {"age": 29, "sex": "female", "height": 160, "weight": 58, "level": "inactive",
                   "stage": "pregnant", "gestWeek": 20},
    "lact_4m": {"age": 31, "sex": "female", "height": 157, "weight": 56, "level": "inactive",
                "stage": "lactating", "monthsPostpartum": 4},
    "lact_9m": {"age": 31, "sex": "female", "height": 157, "weight": 56, "level": "active",
                "stage": "lactating", "monthsPostpartum": 9},
}

DAYS = {
    "balanced": [
        it("food", {"energyKcal": 550, "protein": 25, "fat": 15, "carbohydrate": 78, "addedSugar": 4,
                    "vitC": 30, "iron": 3, "calcium": 200}, "breakfast", "2026-11-24T07:30:00", entry_id="f1", label="Phở"),
        it("food", {"energyKcal": 750, "protein": 35, "fat": 22, "carbohydrate": 100, "addedSugar": 6,
                    "vitC": 40, "iron": 5, "calcium": 300}, "lunch", "2026-11-24T12:00:00", entry_id="f2", label="Cơm"),
        it("food", {"energyKcal": 650, "protein": 30, "fat": 20, "carbohydrate": 88, "addedSugar": 3,
                    "vitC": 25, "iron": 4, "calcium": 250}, "dinner", "2026-11-24T19:00:00", entry_id="f3", label="Cá"),
    ],
    "sweet_fatty": [
        it("food", {"energyKcal": 900, "protein": 15, "fat": 50, "carbohydrate": 95, "addedSugar": 40},
           "snack", "2026-11-24T15:00:00", entry_id="s1", label="Trà sữa"),
        it("food", {"energyKcal": 800, "protein": 30, "fat": 40, "carbohydrate": 80, "addedSugar": 8},
           "lunch", "2026-11-24T12:00:00", entry_id="l1", label="Cơm sườn"),
    ],
    # natri: giới hạn 2.300 mg tính mọi nguồn (món ăn + bổ sung điện giải); đúng 2.300 thì chưa vượt
    "salty": [
        it("food", {"energyKcal": 900, "protein": 35, "fat": 30, "carbohydrate": 120, "sodium": 1800},
           "lunch", "2026-11-24T12:00:00", entry_id="na1", label="Bún bò"),
        it("supplement", {"sodium": 600}),
    ],
    "sodium_boundary": [
        it("food", {"energyKcal": 700, "protein": 25, "fat": 20, "carbohydrate": 100, "sodium": 2300},
           "dinner", "2026-11-24T19:00:00", entry_id="na2", label="Mì gói"),
    ],
    "supplements_heavy": [
        it("food", {"energyKcal": 1800, "protein": 70, "fat": 60, "carbohydrate": 240,
                    "magnesium": 300, "niacin": 20, "retinol": 400, "vitA": 700, "zinc": 9, "vitD": 3,
                    "boron": 22, "vanadium": 1.9}, "lunch", "2026-11-24T12:00:00", entry_id="fh"),
        it("supplement", {"magnesium": 400, "niacin": 50, "vitD": 125, "zinc": 30, "retinol": 3000, "vitA": 3000,
                          "vitE": 540}, ul_n={"vitE": 1200 * 1000 / 1100}),
        it("fortified", {"niacin": 5, "folicAcid": 200, "folate": 340}, "breakfast", "2026-11-24T07:00:00", entry_id="ff"),
    ],
    "fortified_folic": [
        it("food", {"energyKcal": 2000, "protein": 80, "fat": 65, "carbohydrate": 270, "folate": 300},
           "lunch", "2026-11-24T12:00:00", entry_id="ff1"),
        it("fortified", {"folicAcid": 600, "folate": 1020}, "breakfast", "2026-11-24T07:00:00", entry_id="ff2"),
        it("supplement", {"folicAcid": 500, "folate": 850}),
    ],
    "vitE_boundary": [
        it("supplement", {"vitE": 495}, ul_n={"vitE": 1100 * 1000 / 1100}, label="VitE 1100 IU syn"),
        it("food", {"energyKcal": 1800, "protein": 70, "fat": 60, "carbohydrate": 240, "calcium": 2400},
           "lunch", "2026-11-24T12:00:00", entry_id="vb1"),
    ],
    "snack_chain": [
        it("food", {"energyKcal": 150, "addedSugar": 4}, "snack", "2026-11-24T15:00:00", entry_id="sc1", label="Bánh 1"),
        it("food", {"energyKcal": 150, "addedSugar": 4}, "snack", "2026-11-24T15:25:00", entry_id="sc2", label="Kẹo 2"),
        it("food", {"energyKcal": 150, "addedSugar": 4}, "snack", "2026-11-24T15:50:00", entry_id="sc3", label="Nước 3"),
        it("food", {"energyKcal": 200, "addedSugar": 6}, "snack", "2026-11-24T17:00:00", entry_id="sc4", label="Sữa 4"),
        it("food", {"energyKcal": 200, "addedSugar": 6}, "snack", "2026-11-24T17:30:00", entry_id="sc5", label="Chè 5"),
        it("food", {"energyKcal": 250, "protein": 8, "addedSugar": 0}, "breakfast", "2026-11-24T08:00:00",
           added_sugar_known=False, entry_id="unk1", label="Bánh mì nhãn cũ"),
        it("fortified", {"vitD": 2, "addedSugar": 0}, "breakfast", "2026-11-24T08:00:00",
           added_sugar_known=False, entry_id="unk1", label="Bánh mì nhãn cũ"),
        it("food", {"energyKcal": 100, "addedSugar": 7}, "snack", None, entry_id="un1", label="Snack không giờ 1"),
        it("food", {"energyKcal": 100, "addedSugar": 7}, "snack", None, entry_id="un2", label="Snack không giờ 2"),
    ],
    # Đường bổ sung sát 10 g/bữa (kiểm toán dinh dưỡng D16): 0,4 + 8,3 + 1,3 g là đúng 10 g nhưng cộng số thực ra
    # 10,000000000000002; bữa sáng và chuỗi bữa phụ như vậy chưa vượt, bữa trưa 10,01 g thì vượt.
    "sugar_limit": [
        *(it("food", {"energyKcal": 100, "addedSugar": g}, "breakfast", f"2026-11-24T07:{i}0:00", entry_id=f"sl{i}",
             label=f"Món sáng {i}") for i, g in enumerate((0.4, 8.3, 1.3))),
        *(it("food", {"energyKcal": 100, "addedSugar": g}, "lunch", f"2026-11-24T12:{i}0:00", entry_id=f"sm{i}",
             label=f"Món trưa {i}") for i, g in enumerate((0.4, 8.3, 1.31))),
        *(it("food", {"energyKcal": 100, "addedSugar": g}, "snack", f"2026-11-24T15:{i}0:00", entry_id=f"sn{i}",
             label=f"Món phụ {i}") for i, g in enumerate((0.4, 8.3, 1.3))),
    ],
    # Đường bổ sung từ lần uống (kẹo dẻo bổ sung; chủ dự án duyệt 17/12/2026): cách món bữa sáng 20 phút thì vào bữa sáng
    # (6 + 5 > 10 g); 15:00 không gần bữa chính nên là bữa phụ, nối chuỗi với món bữa phụ 15:20 (6 + 5); lần uống không
    # có đường không tính.
    "dose_sugar": [
        it("food", {"energyKcal": 300, "addedSugar": 6}, "breakfast", "2026-11-24T07:30:00", entry_id="ds1",
           label="Bánh ngọt"),
        it("supplement", {"addedSugar": 5}, None, "2026-11-24T07:50:00", entry_id="dose:1", label="Kẹo dẻo vitamin"),
        it("food", {"energyKcal": 400}, "lunch", "2026-11-24T12:00:00", entry_id="ds2", label="Cơm"),
        it("supplement", {"addedSugar": 6}, None, "2026-11-24T15:00:00", entry_id="dose:2", label="Kẹo dẻo kẽm"),
        it("food", {"energyKcal": 150, "addedSugar": 5}, "snack", "2026-11-24T15:20:00", entry_id="ds3",
           label="Sữa chua"),
        it("supplement", {"vitC": 500, "addedSugar": 0}, None, "2026-11-24T21:00:00", entry_id="dose:3",
           label="Vitamin C"),
    ],
    # Rượu, bia (đặc tả ruou-bia-nang-luong): cồn vào tổng năng lượng. Bia, vang đỏ, rượu mạnh lấy số mỗi 100 g của USDA
    # 2710616, 2710688, 171919. Ngày vang đỏ: bỏ quên cồn thì béo và carb đều đổi kết luận.
    "beer": [
        it("food", {"energyKcal": 1800, "protein": 81, "fat": 54, "carbohydrate": 247.5}, "lunch",
           "2026-11-24T12:00:00", entry_id="b1", label="Cơm"),
        it("food", {"energyKcal": 425.7, "protein": 4.554, "carbohydrate": 35.145, "alcohol": 38.61}, "dinner",
           "2026-11-24T19:00:00", entry_id="b2", label="Bia"),
    ],
    "wine": [
        it("food", {"energyKcal": 1800, "protein": 67.5, "fat": 74, "carbohydrate": 216}, "lunch",
           "2026-11-24T12:00:00", entry_id="w1", label="Cơm"),
        it("food", {"energyKcal": 255, "protein": 0.21, "carbohydrate": 7.83, "alcohol": 31.8}, "dinner",
           "2026-11-24T19:00:00", entry_id="w2", label="Rượu vang đỏ"),
    ],
    # Không có gì để so với khoảng khuyến nghị: rượu mạnh chỉ có vết carb (làm tròn ra 0%), nước lọc không có gì.
    "spirits": [
        it("food", {"energyKcal": 125, "carbohydrate": 0.05, "alcohol": 18}, "dinner", "2026-11-24T19:00:00",
           entry_id="r1", label="Rượu mạnh"),
    ],
    "water": [
        it("food", {"energyKcal": 0}, "snack", "2026-11-24T10:00:00", entry_id="n1", label="Nước lọc"),
    ],
    # Món nhập theo nhãn thiếu số (rà soát UX 04/12/2026, mục 3). "p2" có hai nguồn nhưng chỉ là một món.
    "label_partial": [
        it("food", {"energyKcal": 550, "protein": 25, "fat": 15, "carbohydrate": 78}, "breakfast",
           "2026-11-24T07:30:00", entry_id="p1", label="Phở"),
        it("food", {"energyKcal": 120, "protein": 6}, "lunch", "2026-11-24T12:00:00", entry_id="p2",
           label="Sữa chua nhà làm", macros_known=False),
        it("fortified", {"vitD": 2}, "lunch", "2026-11-24T12:00:00", entry_id="p2", label="Sữa chua nhà làm",
           macros_known=False),
        it("food", {"calcium": 300}, "snack", "2026-11-24T15:00:00", entry_id="p3", label="Viên sữa",
           macros_known=False, energy_known=False),
        it("supplement", {"vitC": 500}, label="Vitamin C"),
    ],
    "label_unnamed": [
        it("food", {"calcium": 300}, "snack", None, label="Món 1", macros_known=False, energy_known=False),
        it("food", {"calcium": 100}, "snack", None, label="Món 2", macros_known=False, energy_known=False),
    ],
}

WORKOUT_SETS = {
    "none": [],
    "light": [
        {"code": "17190", "minutes": 20, "day": "2026-11-18"},
        {"code": "17190", "minutes": 20, "day": "2026-11-20"},
        {"code": "17190", "minutes": 20, "day": "2026-11-22"},
    ],
    "moderate": [{"code": "17200", "minutes": 45, "day": f"2026-11-{18 + i}"} for i in range(7)],
    "mixed": [
        {"code": "12050", "minutes": 40, "day": "2026-11-18"},
        {"code": "12050", "minutes": 40, "day": "2026-11-19"},
        {"code": "12050", "minutes": 40, "day": "2026-11-20"},
        {"code": "17200", "minutes": 60, "day": "2026-11-21"},
        {"code": "17200", "minutes": 60, "day": "2026-11-22"},
        {"code": "15030", "minutes": 60, "day": "2026-11-23"},
    ],
    # Hoạt động tự thêm (đặc tả custom-activity): mức người dùng chọn; một buổi không có số calo.
    "custom": [
        {"code": "custom:1", "minutes": 90, "day": "2026-11-18",
         "custom": {"kcalPerHour": 400.0, "intensity": "moderate", "muscleStrengthening": False}},
        {"code": "custom:2", "minutes": 30, "day": "2026-11-19",
         "custom": {"kcalPerHour": None, "intensity": "vigorous", "muscleStrengthening": True}},
        {"code": "custom:3", "minutes": 60, "day": "2026-11-20",
         "custom": {"kcalPerHour": 200.0, "intensity": "light", "muscleStrengthening": False}},
        # Chỉ tăng cơ: tính ngày tập tăng cơ, không tính 45 phút.
        {"code": "custom:4", "minutes": 45, "day": "2026-11-21",
         "custom": {"kcalPerHour": 300.0, "intensity": "moderate", "muscleStrengthening": True, "aerobic": False}},
        {"code": "12050", "minutes": 40, "day": "2026-11-20"},
    ],
    # Cân nặng lúc ghi (đặc tả workout-weight): buổi có cân nặng tính theo số đó, buổi không có theo hồ sơ.
    "recorded_weight": [
        {"code": "12050", "minutes": 30, "day": "2026-11-23", "weight": 72.5},
        {"code": "17200", "minutes": 45, "day": "2026-11-24"},
    ],
    "athlete": [
        {"code": "12090", "minutes": 60, "day": f"2026-11-{18 + i}"} for i in range(7)
    ] + [
        {"code": "02050", "minutes": 60, "day": "2026-11-18"},
        {"code": "02054", "minutes": 30, "day": "2026-11-18"},
        {"code": "02024", "minutes": 15, "day": "2026-11-20"},
        {"code": "02160", "minutes": 45, "day": "2026-11-21"},
    ],
}

EXTENDED_PACK = json.loads(json.dumps(PACK))
EXTENDED_PACK["unitConversions"]["vitA_food_betacarotene_IU_to_ug_RAE"] = 0.05
EXTENDED_PACK["unitConversions"]["vitaminEEsters"] = {
    "d_alpha_tocopheryl_acetate": {"tocopherolRatio": 430 / 472, "origin": "natural"},
    "dl_alpha_tocopheryl_acetate": {"tocopherolRatio": 430 / 472, "origin": "synthetic"},
    "d_alpha_tocopheryl_succinate": {"tocopherolRatio": 430 / 530, "origin": "natural"},
    "dl_alpha_tocopheryl_succinate": {"tocopherolRatio": 430 / 530, "origin": "synthetic"},
}
EXTENDED_PACK["unitConversions"]["compounds"] = {
    "calcium": {"calcium_carbonate": 0.40, "calcium_citrate": 0.21},
    "copper": {"copper_sulfate": 0.25},
}

LINE_CASES = [
    ("row1_folic_ug", False, {"nutrientId": "folicAcid", "source": "supplement", "form": "folic_acid", "amount": 400, "unit": "ug"}),
    ("row1_folate_folic_mg", False, {"nutrientId": "folate", "source": "supplement", "form": "folic_acid", "amount": 0.4, "unit": "mg"}),
    ("row2_dfe_with_folic", False, {"nutrientId": "folate", "source": "fortified", "form": "folic_acid", "amount": 500, "unit": "ugDfe", "secondaryFolicAcidUg": 200}),
    ("row2_natural_folate", False, {"nutrientId": "folate", "source": "food", "form": "natural_folate", "amount": 300, "unit": "ugDfe"}),
    ("row3b_folate_mass_unknown", False, {"nutrientId": "folate", "source": "supplement", "form": "unknown", "amount": 400, "unit": "ug"}),
    ("row3_dfe_unknown", False, {"nutrientId": "folate", "source": "supplement", "form": "unknown", "amount": 680, "unit": "ugDfe"}),
    ("row4_vitA_retinol_iu", False, {"nutrientId": "vitA", "source": "supplement", "form": "retinol", "amount": 5000, "unit": "iu"}),
    ("row5a_vitA_bc_supp_iu", False, {"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene", "amount": 5000, "unit": "iu"}),
    ("row5b_vitA_bc_food_iu_food", False, {"nutrientId": "vitA", "source": "food", "form": "beta_carotene", "amount": 5000, "unit": "iu"}),
    ("row5b_vitA_bc_food_iu_fort", False, {"nutrientId": "vitA", "source": "fortified", "form": "beta_carotene", "amount": 5000, "unit": "iu"}),
    ("row5c_vitA_bc_mass_mg", False, {"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene_mass", "amount": 6, "unit": "mg"}),
    ("row5c_vitA_bc_mass_ug", False, {"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene_mass", "amount": 4200, "unit": "ug"}),
    ("row5c_vitA_bc_mass_g", False, {"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene_mass", "amount": 0.015, "unit": "g"}),
    ("row5c_vitA_bc_mass_food", False, {"nutrientId": "vitA", "source": "food", "form": "beta_carotene_mass", "amount": 6, "unit": "mg"}),
    ("row5c_vitA_bc_mass_fort", False, {"nutrientId": "vitA", "source": "fortified", "form": "beta_carotene_mass", "amount": 6, "unit": "mg"}),
    ("row6_vitA_rae_unknown", False, {"nutrientId": "vitA", "source": "supplement", "form": "unknown", "amount": 750, "unit": "ugRae"}),
    ("row7_vitA_supp_iu_unknown", False, {"nutrientId": "vitA", "source": "supplement", "form": "unknown", "amount": 3000, "unit": "iu"}),
    ("row8_vitA_food_iu_unknown_food", False, {"nutrientId": "vitA", "source": "food", "form": "unknown", "amount": 3000, "unit": "iu"}),
    ("row8_vitA_food_iu_unknown_fort", False, {"nutrientId": "vitA", "source": "fortified", "form": "unknown", "amount": 3000, "unit": "iu"}),
    ("row9_vitE_iu_nat", False, {"nutrientId": "vitE", "source": "supplement", "form": "natural_2r", "amount": 400, "unit": "iu"}),
    ("row9_vitE_iu_syn", False, {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 1100, "unit": "iu"}),
    ("row9_vitE_iu_ester_d", False, {"nutrientId": "vitE", "source": "supplement", "form": "d_alpha_tocopheryl_acetate", "amount": 400, "unit": "iu"}),
    ("row9_vitE_iu_ester_dl", False, {"nutrientId": "vitE", "source": "supplement", "form": "dl_alpha_tocopheryl_succinate", "amount": 400, "unit": "iu"}),
    ("row10_vitE_iu_unknown", False, {"nutrientId": "vitE", "source": "supplement", "form": "unknown", "amount": 400, "unit": "iu"}),
    ("row11_vitE_mg_2r_nat", False, {"nutrientId": "vitE", "source": "supplement", "form": "natural_2r", "amount": 15, "unit": "mg"}),
    ("row11_vitE_mg_2r_syn", False, {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 15, "unit": "mg"}),
    ("row11_vitE_mg_2r_syn_limit", False, {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 500, "unit": "mg"}),
    ("row12_vitE_mg_syn_mass", False, {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_mass", "amount": 30, "unit": "mg"}),
    ("row12_vitE_mg_syn_mass_limit", False, {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_mass", "amount": 1000, "unit": "mg"}),
    ("row13_vitE_mg_ester_missing", False, {"nutrientId": "vitE", "source": "supplement", "form": "dl_alpha_tocopheryl_acetate", "amount": 30, "unit": "mg"}),
    ("row13_vitE_mg_ester_d_ext", True, {"nutrientId": "vitE", "source": "supplement", "form": "d_alpha_tocopheryl_acetate", "amount": 30, "unit": "mg"}),
    ("row13_vitE_mg_ester_dl_ext", True, {"nutrientId": "vitE", "source": "supplement", "form": "dl_alpha_tocopheryl_succinate", "amount": 30, "unit": "mg"}),
    ("row14_vitE_mg_unknown", False, {"nutrientId": "vitE", "source": "supplement", "form": "unknown", "amount": 15, "unit": "mg"}),
    ("row14_vitE_mg_unknown_limit", False, {"nutrientId": "vitE", "source": "supplement", "form": "unknown", "amount": 500, "unit": "mg"}),
    ("row15_compound_missing", False, {"nutrientId": "magnesium", "source": "supplement", "form": "magnesium_oxide", "amount": 400, "unit": "mg", "compoundKind": "compound"}),
    ("row15_compound_calcium_pack", False, {"nutrientId": "calcium", "source": "supplement", "form": "calcium_carbonate", "amount": 1.25, "unit": "g", "compoundKind": "compound"}),
    ("row15_compound_calcium_citrate_pack", False, {"nutrientId": "calcium", "source": "supplement", "form": "calcium_citrate", "amount": 1000, "unit": "mg", "compoundKind": "compound"}),
    ("row15_compound_iron_fumarate_pack", False, {"nutrientId": "iron", "source": "supplement", "form": "ferrous_fumarate", "amount": 100, "unit": "mg", "compoundKind": "compound"}),
    ("row15_compound_iron_sulfate_pack", False, {"nutrientId": "iron", "source": "supplement", "form": "ferrous_sulfate", "amount": 100, "unit": "mg", "compoundKind": "compound"}),
    ("row15_compound_iron_gluconate_pack", False, {"nutrientId": "iron", "source": "supplement", "form": "ferrous_gluconate", "amount": 100, "unit": "mg", "compoundKind": "compound"}),
    ("row15_compound_calcium_ext", True, {"nutrientId": "calcium", "source": "supplement", "form": "calcium_carbonate", "amount": 1.25, "unit": "g", "compoundKind": "compound"}),
    ("row15_compound_copper_ug_ext", True, {"nutrientId": "copper", "source": "supplement", "form": "copper_sulfate", "amount": 2, "unit": "mg", "compoundKind": "compound"}),
    ("row16_compound_unknown_missing", False, {"nutrientId": "magnesium", "source": "supplement", "form": "unknown", "amount": 250, "unit": "mg", "compoundKind": "unknown"}),
    ("row16_compound_unknown_pack", False, {"nutrientId": "calcium", "source": "supplement", "form": "unknown", "amount": 500, "unit": "mg", "compoundKind": "unknown"}),
    ("row16_compound_unknown_ext", True, {"nutrientId": "calcium", "source": "supplement", "form": "unknown", "amount": 500, "unit": "mg", "compoundKind": "unknown"}),
    ("row16_compound_unknown_no_target", False, {"nutrientId": "boron", "source": "supplement", "form": "unknown", "amount": 200, "unit": "mg", "compoundKind": "unknown"}),
    ("row17_elemental_with_form", False, {"nutrientId": "calcium", "source": "supplement", "form": "calcium_carbonate", "amount": 500, "unit": "mg", "compoundKind": "elemental"}),
    ("row17_vitD_iu", False, {"nutrientId": "vitD", "source": "supplement", "form": "unknown", "amount": 1000, "unit": "iu"}),
    ("row17_niacin_mg", False, {"nutrientId": "niacin", "source": "supplement", "form": "unknown", "amount": 20, "unit": "mg"}),
    ("row18_unknown_nutrient", False, {"nutrientId": None, "freeName": "Coenzyme Q10", "source": "supplement", "form": "unknown", "amount": 30, "unit": "mg"}),
]


def check_ingredient_sanity(p, inp, pack=PACK):
    nid = inp.get("nutrientId")
    nuts = _nut_map(pack)
    d = nuts.get(nid) if nid else None
    if d is None:
        return {"suspectedUnitMistake": False, "exceedsSingleServingUl": False}
    conv = convert_intake_line(inp, pack)
    ul_lim = ul_for(p, d["id"], pack)
    ul_key = d.get("ulKey") or d["id"]
    ul_val = (conv.get("ulAmounts") or {}).get(ul_key)
    if ul_val is None:
        ul_val = conv.get("amounts", {}).get(ul_key)
    exceeds = ul_lim is not None and ul_val is not None and exceeds_limit(ul_val, ul_lim)

    suspected = False
    if d["unit"] == "ug" and inp["unit"] in ("mg", "g"):
        val_cmp = ul_val if ul_val is not None else conv.get("amounts", {}).get(d["id"], 0.0)
        if ul_lim is not None:
            suspected = exceeds_limit(val_cmp, ul_lim * 10)
        else:
            t = target(p, d["id"], pack)
            if t is not None and t > 0:
                suspected = conv.get("amounts", {}).get(d["id"], 0.0) > t * 100
    return {"suspectedUnitMistake": suspected, "exceedsSingleServingUl": exceeds}


def _clock_diff_minutes(a: int, b: int) -> int:
    d = abs(a - b) % 1440
    return min(d, 1440 - d)


def _runs_on(d, day_offset):
    """Lịch của lần uống chạy vào ngày đang xét (0), ngày liền trước (-1), liền sau (1)."""
    if day_offset == 0:
        return True
    if day_offset == -1:
        return d.get("runsPreviousDay", True)
    return day_offset == 1 and d.get("runsNextDay", True)


def _doses_within(a, b, window):
    """Có hai lần thật (ngày trước, ngày đang xét, ngày sau) cách nhau không quá `window` phút, ít nhất một lần ở ngày đang
    xét."""
    return any(
        abs((day_a * 1440 + a["timeOfDay"]) - (day_b * 1440 + b["timeOfDay"])) <= window
        for day_a in (-1, 0, 1) for day_b in (-1, 0, 1)
        if (day_a == 0 or day_b == 0) and _runs_on(a, day_a) and _runs_on(b, day_b)
    )


def evaluate_schedule_rules(meal_times, scheduled_doses, pack=PACK):
    """Đánh giá toàn bộ scheduleRules trong pack thuần bằng dữ liệu."""
    rules = pack.get("scheduleRules", [])
    meals = [
        m
        for m in (meal_times.get("breakfast"), meal_times.get("lunch"), meal_times.get("dinner"))
        if m is not None
    ]
    out = []

    for r in rules:
        rtype = r["type"]
        req_nuts = r["nutrients"]
        req_forms = set(r.get("forms") or [])
        window = r.get("windowMinutes") or 0

        if rtype == "single_dose_max":
            target_nid = req_nuts[0]
            threshold = r["threshold"]
            by_time = {}
            for d in scheduled_doses:
                t = d["timeOfDay"]
                total = sum(
                    item["amount"]
                    for item in d["nutrients"]
                    if item["nutrientId"] == target_nid
                    and (not req_forms or item.get("form") in req_forms)
                )
                if total > 0:
                    entry = by_time.setdefault(t, {"amount": 0.0, "productIds": set()})
                    entry["amount"] += total
                    entry["productIds"].add(d["productId"])
            for t in sorted(by_time):
                entry = by_time[t]
                if exceeds_limit(entry["amount"], threshold):
                    out.append({
                        "ruleId": r["id"],
                        "severity": r["severity"],
                        "timeOfDay": t,
                        "productIds": sorted(entry["productIds"]),
                        "uncertain": r["uncertain"],
                    })

        elif rtype == "take_with_meal":
            target_nid = req_nuts[0]
            for d in scheduled_doses:
                matched = any(
                    item["nutrientId"] == target_nid
                    and item["amount"] > 0
                    and (not req_forms or item.get("form") in req_forms)
                    for item in d["nutrients"]
                )
                if not matched:
                    continue
                if not any(_clock_diff_minutes(d["timeOfDay"], m) <= window for m in meals):
                    out.append({
                        "ruleId": r["id"],
                        "severity": r["severity"],
                        "timeOfDay": d["timeOfDay"],
                        "productIds": [d["productId"]],
                        "uncertain": r["uncertain"],
                    })

        elif rtype == "co_timing_caution":
            n_a, n_b = req_nuts[0], req_nuts[1]
            list_a = [
                d for d in scheduled_doses
                if any(it["nutrientId"] == n_a and it["amount"] > 0 for it in d["nutrients"])
            ]
            list_b = [
                d for d in scheduled_doses
                if any(it["nutrientId"] == n_b and it["amount"] > 0 for it in d["nutrients"])
            ]
            seen_clusters = set()
            for da in list_a:
                for db in list_b:
                    # Cùng một sản phẩm thì không tách giờ được (rà soát dinh dưỡng thể thao 11/12/2026, mục 5).
                    if da["productId"] == db["productId"]:
                        continue
                    if _doses_within(da, db, window):
                        # Mỗi cặp sản phẩm ở cùng cặp giờ một lưu ý (rà soát logic các luồng 17/12/2026, mục 9).
                        pids = sorted({da["productId"], db["productId"]})
                        t_key = (
                            min(da["timeOfDay"], db["timeOfDay"]),
                            max(da["timeOfDay"], db["timeOfDay"]),
                            tuple(pids),
                        )
                        if t_key in seen_clusters:
                            continue
                        seen_clusters.add(t_key)
                        out.append({
                            "ruleId": r["id"],
                            "severity": r["severity"],
                            "timeOfDay": da["timeOfDay"],
                            "productIds": pids,
                            "uncertain": r["uncertain"],
                        })

        elif rtype == "co_timing_threshold":
            n_trigger, n_affected = req_nuts[0], req_nuts[1]
            threshold = r["threshold"]
            list_aff = [
                d for d in scheduled_doses
                if any(it["nutrientId"] == n_affected and it["amount"] > 0 for it in d["nutrients"])
            ]
            list_trig = [
                d for d in scheduled_doses
                if any(it["nutrientId"] == n_trigger and it["amount"] > 0 for it in d["nutrients"])
            ]
            seen = set()
            for da in list_aff:
                # Lần này của ngày đang xét, rồi của ngày liền trước, liền sau (gần một lần của ngày đang xét qua nửa đêm).
                found = []
                for day in (0, -1, 1):
                    if not _runs_on(da, day):
                        continue
                    at = day * 1440 + da["timeOfDay"]
                    # Các lần có chất gây ảnh hưởng quanh lần này: lệch bao nhiêu phút, lượng, sản phẩm, có ở ngày đang xét.
                    near = [
                        (dose_day * 1440 + dt["timeOfDay"] - at,
                         sum(it["amount"] for it in dt["nutrients"] if it["nutrientId"] == n_trigger),
                         dt["productId"], dose_day == 0)
                        for dt in list_trig for dose_day in (-1, 0, 1)
                        if _runs_on(dt, dose_day) and abs(dose_day * 1440 + dt["timeOfDay"] - at) <= window
                    ]
                    # Chỉ cộng các lần nằm gọn trong một khung `window` phút có lần này: sắt lúc 8 giờ và 10 giờ không cộng
                    # với nhau dù cùng cách kẽm lúc 9 giờ 60 phút (kiểm toán dinh dưỡng D17).
                    pids = {da["productId"]}
                    touches_day = day == 0
                    for start in {0, *(n[0] for n in near if n[0] < 0)}:
                        frame = [n for n in near if start <= n[0] <= start + window]
                        if not exceeds_limit(threshold, sum(n[1] for n in frame)):
                            pids.update(n[2] for n in frame)
                            touches_day = touches_day or any(n[3] for n in frame)
                    # Cả hai chất chỉ nằm trong một sản phẩm thì không tách giờ được: bỏ qua, như canxi và sắt.
                    if touches_day and len(pids) > 1 and pids not in found:
                        found.append(pids)
                for pids in found:
                    # Nhóm nằm gọn trong nhóm khác của cùng lần này thì không nêu riêng.
                    if any(pids < other for other in found):
                        continue
                    key = (da["timeOfDay"], tuple(sorted(pids)))
                    if key in seen:
                        continue
                    seen.add(key)
                    out.append({
                        "ruleId": r["id"],
                        "severity": r["severity"],
                        "timeOfDay": da["timeOfDay"],
                        "productIds": sorted(pids),
                        "uncertain": r["uncertain"],
                    })

    return out


def match_dose_to_schedule_window(dose_at_iso, product_id, candidates):
    """Khớp lần uống trong khung ±2 giờ quanh giờ lịch (chỉ xét unmarked).
    `candidates`: danh sách {scheduleId, productId, day, timeOfDay}.
    """
    dose_dt = datetime.fromisoformat(dose_at_iso)
    best = None
    for c in candidates:
        if c["productId"] != product_id:
            continue
        base = datetime.strptime(c["day"], "%Y-%m-%d")
        sched_minutes = c["timeOfDay"]
        sched_dt = base.replace(hour=sched_minutes // 60, minute=sched_minutes % 60, second=0, microsecond=0)
        diff_min = abs((dose_dt - sched_dt).total_seconds()) / 60.0
        if diff_min <= 120.0 + 1e-9:
            key = (diff_min, sched_dt, c["scheduleId"])
            if best is None or key < best[0]:
                best = (key, {"scheduleId": c["scheduleId"], "day": c["day"]})
    return None if best is None else best[1]


SCHEDULE_RULE_CASES = [
    (
        "ca_over_500_with_meal_ok_and_ca_iron_zinc",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 1, "productId": 10, "timeOfDay": 480,  # 08:00 (trong ±1h bữa sáng 07:00)
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_carbonate", "amount": 500.0},
                    {"nutrientId": "vitD", "form": "unknown", "amount": 10.0},
                ],
            },
            {
                "scheduleId": 2, "productId": 11, "timeOfDay": 480,
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_citrate", "amount": 100.0},
                    {"nutrientId": "iron", "form": "ferrous_fumarate", "amount": 25.0},
                ],
            },
            {
                "scheduleId": 3, "productId": 12, "timeOfDay": 510,  # 08:30 (cách 08:00 30p <= 60p)
                "nutrients": [
                    {"nutrientId": "zinc", "form": "unknown", "amount": 15.0},
                ],
            },
        ],
    ),
    (
        "vitd_and_ca_carb_outside_meal_safe_iron_zinc",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 4, "productId": 20, "timeOfDay": 540,  # 09:00 (cách bữa sáng 120p > 60p)
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_carbonate", "amount": 300.0},
                    {"nutrientId": "vitD", "form": "unknown", "amount": 25.0},
                    {"nutrientId": "iron", "form": "ferrous_sulfate", "amount": 18.0},
                ],
            },
            {
                "scheduleId": 5, "productId": 21, "timeOfDay": 1200,  # 20:00 (cùng bữa tối 19:00)
                "nutrients": [
                    {"nutrientId": "zinc", "form": "unknown", "amount": 15.0},
                ],
            },
        ],
    ),
    (
        "skipped_breakfast_and_all_meals_off",
        {"breakfast": None, "lunch": 720, "dinner": None},
        [
            {
                "scheduleId": 6, "productId": 30, "timeOfDay": 420,  # 07:00 — bữa sáng đã tắt, phải cảnh báo take_with_meal
                "nutrients": [
                    {"nutrientId": "vitD", "form": "unknown", "amount": 25.0},
                ],
            },
            {
                "scheduleId": 7, "productId": 31, "timeOfDay": 720,  # 12:00 — đúng bữa trưa đang bật
                "nutrients": [
                    {"nutrientId": "vitD", "form": "unknown", "amount": 25.0},
                ],
            },
        ],
    ),
    (
        "all_main_meals_off_triggers_take_with_meal",
        {"breakfast": None, "lunch": None, "dinner": None},
        [
            {
                "scheduleId": 8, "productId": 32, "timeOfDay": 720,
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_carbonate", "amount": 300.0},
                ],
            },
        ],
    ),
    (
        # Viên tổng hợp có cả canxi và sắt, uống hai lần cách 30 phút: cùng sản phẩm, không nhắc tách giờ.
        "multi_with_ca_and_iron_no_self_co_timing",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 9, "productId": 40, "timeOfDay": 480,
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_carbonate", "amount": 200.0},
                    {"nutrientId": "iron", "form": "ferrous_fumarate", "amount": 18.0},
                ],
            },
            {
                "scheduleId": 10, "productId": 40, "timeOfDay": 510,
                "nutrients": [
                    {"nutrientId": "calcium", "form": "calcium_carbonate", "amount": 200.0},
                    {"nutrientId": "iron", "form": "ferrous_fumarate", "amount": 18.0},
                ],
            },
        ],
    ),
    (
        # Viên tổng hợp có 25 mg sắt và kẽm: cùng một viên, không nhắc tách giờ.
        "multi_with_iron_and_zinc_no_self_threshold",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 11, "productId": 41, "timeOfDay": 480,
                "nutrients": [
                    {"nutrientId": "iron", "form": "ferrous_fumarate", "amount": 25.0},
                    {"nutrientId": "zinc", "form": "unknown", "amount": 11.0},
                ],
            },
        ],
    ),
    (
        # Viên có 18 mg sắt và kẽm, thêm viên sắt 10 mg cùng giờ: tổng 28 mg, tách được viên sắt nên vẫn nhắc.
        "multi_with_iron_and_zinc_plus_iron_product",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 12, "productId": 42, "timeOfDay": 480,
                "nutrients": [
                    {"nutrientId": "iron", "form": "ferrous_fumarate", "amount": 18.0},
                    {"nutrientId": "zinc", "form": "unknown", "amount": 11.0},
                ],
            },
            {
                "scheduleId": 13, "productId": 43, "timeOfDay": 480,
                "nutrients": [
                    {"nutrientId": "iron", "form": "ferrous_sulfate", "amount": 10.0},
                ],
            },
        ],
    ),
    (
        # Hai viên canxi, hai viên sắt, hai viên kẽm cùng giờ: nêu đủ mọi cặp sản phẩm, không lặp.
        "two_calcium_two_iron_two_zinc_same_time",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 20 + i, "productId": 50 + i, "timeOfDay": 420,
                "nutrients": [{"nutrientId": nid, "form": form, "amount": amount}],
            }
            for i, (nid, form, amount) in enumerate([
                ("calcium", "calcium_citrate", 200.0),
                ("calcium", "calcium_citrate", 300.0),
                ("iron", "ferrous_sulfate", 20.0),
                ("iron", "ferrous_fumarate", 10.0),
                ("zinc", "unknown", 10.0),
                ("zinc", "unknown", 15.0),
            ])
        ],
    ),
    # Sắt quanh một lần kẽm (kiểm toán dinh dưỡng D17): chỉ cộng các lần nằm gọn trong một khung 60 phút có lần kẽm.
    *(
        (name, {"breakfast": 420, "lunch": 720, "dinner": 1140}, [
            {
                "scheduleId": 30 + i, "productId": 60 + i, "timeOfDay": t,
                "nutrients": [{"nutrientId": nid, "form": "unknown", "amount": amount}],
            }
            for i, (nid, t, amount) in enumerate(doses)
        ])
        for name, doses in [
            # 08:00 và 10:00 cùng cách kẽm lúc 09:00 60 phút nhưng cách nhau 120 phút: không cộng thành 25 mg.
            ("iron_two_hours_apart_around_zinc", [("iron", 480, 13.0), ("zinc", 540, 8.0), ("iron", 600, 12.0)]),
            # Cả ba lần trong đúng 60 phút: 25 mg, nhắc.
            ("iron_split_within_the_hour", [("iron", 480, 13.0), ("zinc", 510, 8.0), ("iron", 540, 12.0)]),
            # Lần sắt 5 mg bên kia không cùng khung với lần 25 mg: chỉ nêu lần 25 mg.
            ("iron_25_before_and_5_after_zinc", [("iron", 480, 25.0), ("zinc", 540, 8.0), ("iron", 600, 5.0)]),
            # Hai bên đều đủ 25 mg: một lưu ý nêu cả hai.
            ("iron_25_on_both_sides_of_zinc", [("iron", 480, 25.0), ("zinc", 540, 8.0), ("iron", 600, 25.0)]),
            # Qua nửa đêm: 23:35 và 00:05 cách nhau 30 phút, kẽm 23:50 ở giữa.
            ("iron_split_across_midnight", [("iron", 1415, 13.0), ("zinc", 1430, 8.0), ("iron", 5, 12.0)]),
            # 23:20 và 00:40 cách nhau 80 phút.
            ("iron_80_minutes_apart_across_midnight", [("iron", 1400, 13.0), ("zinc", 0, 8.0), ("iron", 40, 12.0)]),
            # Tổng thật đúng 25 mg, cộng số thực ra 24,999999999999996: vẫn là "từ 25 mg".
            ("iron_exactly_25_with_float_residue",
             [("iron", 480, 5.1), ("iron", 480, 14.7), ("iron", 480, 5.2), ("zinc", 480, 8.0)]),
        ]
    ),
    # Hai bên nửa đêm (kiểm toán dinh dưỡng D17): chỉ gần nhau khi hai lần ở hai ngày liền nhau. `runs` là (chạy ngày liền
    # trước, chạy ngày liền sau) của từng lần.
    *(
        (name, {"breakfast": 420, "lunch": 720, "dinner": 1140}, [
            {
                "scheduleId": 50 + i, "productId": 80 + i, "timeOfDay": t,
                "nutrients": [{"nutrientId": nid, "form": "unknown", "amount": amount}],
                "runsPreviousDay": prev, "runsNextDay": nxt,
            }
            for i, (nid, t, amount, (prev, nxt)) in enumerate(doses)
        ])
        for name, doses in [
            # Canxi 23:55 và sắt 00:05 cùng chỉ thứ hai: cách nhau gần 24 giờ.
            ("midnight_same_weekday_only",
             [("calcium", 1435, 300.0, (False, False)), ("iron", 5, 10.0, (False, False))]),
            # Sắt chạy cả ngày mai, hoặc canxi chạy cả hôm qua: gần nhau thật.
            ("midnight_early_dose_runs_tomorrow",
             [("calcium", 1435, 300.0, (False, False)), ("iron", 5, 10.0, (False, True))]),
            ("midnight_late_dose_ran_yesterday",
             [("calcium", 1435, 300.0, (True, False)), ("iron", 5, 10.0, (False, False))]),
            # Canxi chạy từ hôm nay, sắt hết sau hôm nay: không có đêm nào có cả hai.
            ("midnight_late_starts_early_ends",
             [("calcium", 1435, 300.0, (False, True)), ("iron", 5, 10.0, (True, False))]),
            ("midnight_iron_zinc_same_weekday_only",
             [("iron", 1435, 25.0, (False, False)), ("zinc", 5, 8.0, (False, False))]),
            ("midnight_zinc_runs_tomorrow",
             [("iron", 1435, 25.0, (False, False)), ("zinc", 5, 8.0, (False, True))]),
            # Kẽm 00:05 mỗi ngày; sắt 23:55 mỗi ngày, sắt 00:30 chỉ hôm nay: một lưu ý nêu cả ba.
            ("midnight_zinc_daily_iron_mixed",
             [("iron", 1435, 25.0, (True, True)), ("zinc", 5, 8.0, (True, True)), ("iron", 30, 25.0, (False, False))]),
            # Sắt 13 mg tối nay và 12 mg 00:10 chỉ hôm nay: không cộng quanh kẽm 00:05 của ngày mai.
            ("midnight_iron_split_not_same_night",
             [("iron", 1435, 13.0, (False, False)), ("zinc", 5, 8.0, (True, True)), ("iron", 10, 12.0, (False, False))]),
        ]
    ),
    (
        # Tổng thật đúng 500 mg, cộng số thực ra 500,00000000000006: chưa quá 500 mg mỗi lần.
        "ca_exactly_500_with_float_residue",
        {"breakfast": 420, "lunch": 720, "dinner": 1140},
        [
            {
                "scheduleId": 40 + i, "productId": 70 + i, "timeOfDay": 480,
                "nutrients": [{"nutrientId": "calcium", "form": "calcium_citrate", "amount": amount}],
            }
            for i, amount in enumerate((270.1, 114.6, 115.3))
        ],
    ),
]

WINDOW_MATCH_CASES = [
    (
        "midnight_prev_day_match",
        "2026-11-26T00:30:00",
        10,
        [
            {"scheduleId": 1, "productId": 10, "day": "2026-11-25", "timeOfDay": 1380},  # 23:00 hôm qua (+90p)
            {"scheduleId": 2, "productId": 10, "day": "2026-11-26", "timeOfDay": 480},   # 08:00 hôm nay
        ],
    ),
    (
        "overlapping_windows_nearest",
        "2026-11-26T08:40:00",
        10,
        [
            {"scheduleId": 1, "productId": 10, "day": "2026-11-26", "timeOfDay": 480},  # 08:00 (40p)
            {"scheduleId": 2, "productId": 10, "day": "2026-11-26", "timeOfDay": 540},  # 09:00 (20p)
        ],
    ),
    (
        "outside_2h_window",
        "2026-11-26T14:05:00",
        10,
        [
            {"scheduleId": 1, "productId": 10, "day": "2026-11-26", "timeOfDay": 1200},  # 20:00
        ],
    ),
]


def _ln(source, amounts, ul=None):
    return {"source": source, "amounts": amounts, "ulAmounts": ul}


# Gom dòng thành mục (PR 2). "mixed_ul_vitE": cách gom cũ của cờ theo lịch chỉ cộng ulAmounts (ra 15, tính thiếu).
ITEM_CASES = [
    ("mixed_ul_vitE", "supplement", [_ln("supplement", {"vitE": 10.0}, {"vitE": 15.0}), _ln("supplement", {"vitE": 20.0})]),
    ("no_ul", "supplement", [_ln("supplement", {"calcium": 500.0}), _ln("supplement", {"calcium": 100.0, "vitD": 10.0})]),
    ("folic_two_lines", "fortified", [_ln("fortified", {"folate": 680.0, "folicAcid": 400.0}), _ln("fortified", {"folate": 100.0})]),
    ("ul_only_key", "supplement", [_ln("supplement", {}, {"magnesium": 50.0}), _ln("supplement", {"magnesium": 100.0})]),
    ("empty", "food", []),
]

# Dòng vừa ghi có đổi lượng tính giới hạn của chất không (thay chỗ viết cứng retinol/folicAcid ở app).
TOUCH_CASES = [
    ("vitA_food_betacarotene_only", "vitA", [_ln("food", {"vitA": 300.0})]),
    ("vitA_supplement_retinol", "vitA", [_ln("supplement", {"vitA": 300.0, "retinol": 300.0})]),
    ("magnesium_food", "magnesium", [_ln("food", {"magnesium": 120.0})]),
    ("magnesium_supplement", "magnesium", [_ln("supplement", {"magnesium": 120.0})]),
    ("folate_natural_food", "folate", [_ln("food", {"folate": 200.0})]),
    ("folate_fortified_folic", "folate", [_ln("fortified", {"folate": 340.0, "folicAcid": 200.0})]),
    ("vitE_food", "vitE", [_ln("food", {"vitE": 5.0})]),
    ("vitE_supplement_ul_only", "vitE", [_ln("supplement", {}, {"vitE": 15.0})]),
    ("calcium_food", "calcium", [_ln("food", {"calcium": 300.0})]),
    ("unknown_nutrient", "khong_co", [_ln("supplement", {"calcium": 1.0})]),
]

def _doses(nid, *amounts):
    return [it("supplement", {nid: a}) for a in amounts]


# Sát giới hạn (kiểm toán dinh dưỡng D16), tính cho man30: tổng thật bằng đúng giới hạn thì không có cờ dù phép cộng số
# thực để lại phần dư, ở mọi thứ tự cộng, cách chia khẩu phần, cách lấy trung bình; vượt thật thì luôn có cờ.
LIMIT_CASES = [
    *((f"niacin_dung_35_thu_tu_{i}", "daily", [_doses("niacin", *order)])
      for i, order in enumerate(itertools.permutations((0.1, 32.2, 2.7)), 1)),
    ("niacin_vuot_0_0001", "daily", [_doses("niacin", 0.1, 32.2, 2.7001)]),
    ("niacin_lich_dung_35", "schedule", [_doses("niacin", 0.1, 32.2, 2.7)]),
    ("niacin_lich_vuot_0_0001", "schedule", [_doses("niacin", 0.1, 32.2, 2.7001)]),
    ("folic_hai_dong_dfe_dung_1000", "daily", [_doses("folicAcid", 100 / 1.7, 1600 / 1.7)]),
    ("vanadi_5_phan_bang_nhau", "daily", [_doses("vanadium", *[1.8 * 0.2] * 5)]),
    ("trung_binh_3_ngay_dung_35", "sevenDayAverage", [_doses("niacin", a) for a in (34.6, 35.2, 35.2)]),
    ("trung_binh_3_ngay_vuot", "sevenDayAverage", [_doses("niacin", a) for a in (34.6, 35.2, 35.3)]),
]

SANITY_CASES = [
    ("vitD_normal_ug", "man30", {"nutrientId": "vitD", "source": "supplement", "form": "unknown", "amount": 25, "unit": "ug"}),
    ("vitD_mistake_mg", "man30", {"nutrientId": "vitD", "source": "supplement", "form": "unknown", "amount": 25, "unit": "mg"}),
    ("vitB12_mistake_mg_no_ul", "man30", {"nutrientId": "vitB12", "source": "supplement", "form": "unknown", "amount": 10, "unit": "mg"}),
    ("magnesium_exceed_ul", "man30", {"nutrientId": "magnesium", "source": "supplement", "form": "unknown", "amount": 400, "unit": "mg"}),
    # Beta-caroten theo khối lượng: mg là đơn vị thường gặp, không có giới hạn an toàn; retinol cùng lượng đó thì vượt.
    ("vitA_bc_mass_mg", "man30", {"nutrientId": "vitA", "source": "supplement", "form": "beta_carotene_mass", "amount": 25, "unit": "mg"}),
    ("vitA_retinol_exceed_ul", "man30", {"nutrientId": "vitA", "source": "supplement", "form": "retinol", "amount": 12500, "unit": "ugRae"}),
    # Vitamin E tổng hợp: 500 mg trên nhãn = 1.000 mg, 1.100 IU = 1.000 mg, đều đúng bằng giới hạn; hơn một chút là vượt.
    ("vitE_syn_mg_at_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 500, "unit": "mg"}),
    ("vitE_syn_mg_over_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 500.1, "unit": "mg"}),
    ("vitE_unknown_mg_at_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "unknown", "amount": 500, "unit": "mg"}),
    ("vitE_unknown_mg_over_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "unknown", "amount": 500.1, "unit": "mg"}),
    ("vitE_syn_iu_at_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 1100, "unit": "iu"}),
    ("vitE_syn_iu_over_ul", "man30", {"nutrientId": "vitE", "source": "supplement", "form": "synthetic_2r", "amount": 1101, "unit": "iu"}),
    ("free_nutrient", "man30", {"nutrientId": None, "freeName": "Coenzyme Q10", "source": "supplement", "form": "unknown", "amount": 100, "unit": "mg"}),
]


def _walks(minutes, n=7):
    return [{"code": "17200", "minutes": minutes, "day": f"2026-11-{18 + i}"} for i in range(n)]


# (tên, buổi tập 7 ngày, số ngày có mục nhật ký)
SUGGESTION_CASES = [
    ("khong_buoi_tap", [], 7),
    ("ghi_3_ngay", _walks(45), 3),
    ("ghi_4_ngay_mot_buoi", _walks(45, 1), 4),
    ("dung_30_phut", _walks(30), 7),
    ("duoi_30_phut", _walks(30, 6) + _walks(29, 1), 7),
    ("dung_60_phut", _walks(60), 5),
    ("van_dong_vien", WORKOUT_SETS["athlete"], 7),
    ("tap_nhe", WORKOUT_SETS["light"], 4),
    ("ma_la", [{"code": "99999", "minutes": 60, "day": "2026-11-18"}], 7),
    ("tu_them", WORKOUT_SETS["custom"], 7),
]


def main():
    self_check()
    cases = {
        "profiles": PROFILES,
        "days": DAYS,
        "workoutSets": WORKOUT_SETS,
        "extendedUnitConversions": EXTENDED_PACK["unitConversions"],
        "lineCases": [{"name": n, "extended": ext, "input": inp} for n, ext, inp in LINE_CASES],
        "itemCases": [{"name": n, "source": src, "lines": ls} for n, src, ls in ITEM_CASES],
        "touchCases": [{"name": n, "nutrientId": nid, "lines": ls} for n, nid, ls in TOUCH_CASES],
        "limitCases": [{"name": n, "kind": k, "days": ds} for n, k, ds in LIMIT_CASES],
        "expect": {
            "eer": {}, "group": {}, "targets": {}, "uls": {}, "ulDay": {}, "macros": {},
            "sugar": {}, "ulAvg": {}, "activity": {}, "workoutKcal": {},
            "dailyReport": {}, "averageReport": {}, "convertLine": {}, "sanityCheck": {},
            "scheduleRules": {}, "windowMatch": {}, "itemFromLines": {}, "linesTouchUl": {},
            "activitySuggestion": {}, "limitFlags": {},
        },
        "sanityCases": [{"name": n, "profile": p, "input": inp} for n, p, inp in SANITY_CASES],
        "scheduleRuleCases": [{"name": n, "mealTimes": m, "doses": d} for n, m, d in SCHEDULE_RULE_CASES],
        "windowMatchCases": [{"name": n, "doseAt": dt, "productId": pid, "candidates": c} for n, dt, pid, c in WINDOW_MATCH_CASES],
        "suggestionCases": [{"name": n, "workouts": ws, "loggedDays": d} for n, ws, d in SUGGESTION_CASES],
    }
    ex = cases["expect"]
    for name, p in PROFILES.items():
        k, why = eer(p)
        ex["eer"][name] = {"kcal": k, "reason": why}
        ex["group"][name] = group_def(p)["id"]
        ex["targets"][name] = {nid: target(p, nid) for nid in
                               ("protein", "iron", "calcium", "vitD", "folate", "fiber", "potassium", "vitK", "magnesium")}
        ex["uls"][name] = {nid: ul_for(p, nid) for nid in
                           ("calcium", "phosphorus", "vitA", "retinol", "vitE", "vanadium", "sodium")}
        for dname, day in DAYS.items():
            ex["ulDay"][f"{name}|{dname}"] = ul_flags(p, [day])
            ex["macros"][f"{name}|{dname}"] = macros(p, [day])
        ex["workoutKcal"][name] = workout_kcal(p, "12050", 30)
    for dname, day in DAYS.items():
        ex["sugar"][dname] = sugar(day)
    # trung bình 7 ngày: 1 ngày nhiều bổ sung + 6 ngày cân bằng; và 2 ngày có ghi + 5 ngày []
    week = [DAYS["supplements_heavy"]] + [DAYS["balanced"]] * 6
    ex["ulAvg"]["man30|1heavy6balanced"] = ul_flags(PROFILES["man30"], week, "sevenDayAverage")
    sparse_week = [DAYS["supplements_heavy"], DAYS["balanced"], [], [], [], [], []]
    both_week = [DAYS["supplements_heavy"], DAYS["vitE_boundary"], [], [], [], [], []]
    ex["ulAvg"]["man30|sparse2of7"] = ul_flags(PROFILES["man30"], sparse_week, "sevenDayAverage")
    ex["ulAvg"]["man30|both2of7"] = ul_flags(PROFILES["man30"], both_week, "sevenDayAverage")
    for wname, ws in WORKOUT_SETS.items():
        ex["activity"][wname] = activity_summary(ws)
    ex["dailyReport"]["man30|heavy_sparse"] = daily_report(
        PROFILES["man30"], DAYS["supplements_heavy"],
        workouts=[{"code": "17200", "minutes": 30, "day": "2026-11-24"}],
        last7=sparse_week,
        workouts7=WORKOUT_SETS["athlete"],
    )
    ex["dailyReport"]["man30|heavy_both_flags"] = daily_report(
        PROFILES["man30"], DAYS["supplements_heavy"],
        workouts=[{"code": "17200", "minutes": 30, "day": "2026-11-24"}],
        last7=both_week,
        workouts7=WORKOUT_SETS["athlete"],
    )
    # Hoạt động tự thêm: calo theo số người dùng nhập, không theo cân nặng; buổi không có số calo không cộng.
    for name in ("man30", "man45_active"):
        ex["dailyReport"][f"{name}|custom_workouts"] = daily_report(
            PROFILES[name], DAYS["balanced"], workouts=WORKOUT_SETS["custom"], last7=[DAYS["balanced"]],
            workouts7=WORKOUT_SETS["custom"],
        )
    # Cân nặng lúc ghi: man30 nặng 65 kg, buổi 12050 ghi lúc 72,5 kg.
    ex["dailyReport"]["man30|recorded_weight"] = daily_report(
        PROFILES["man30"], DAYS["balanced"], workouts=WORKOUT_SETS["recorded_weight"], last7=[DAYS["balanced"]],
        workouts7=WORKOUT_SETS["recorded_weight"],
    )
    ex["averageReport"]["man30|sparse2of7"] = average_report(
        PROFILES["man30"], sparse_week, workouts7=WORKOUT_SETS["athlete"],
    )
    ex["averageReport"]["man30|both2of7"] = average_report(
        PROFILES["man30"], both_week, workouts7=WORKOUT_SETS["athlete"],
    )
    ex["averageReport"]["man30|empty"] = average_report(PROFILES["man30"], [])
    ex["dailyReport"]["man30|label_partial"] = daily_report(
        PROFILES["man30"], DAYS["label_partial"], last7=[DAYS["label_partial"]])
    ex["dailyReport"]["man30|label_unnamed"] = daily_report(
        PROFILES["man30"], DAYS["label_unnamed"], last7=[DAYS["label_unnamed"]])
    ex["averageReport"]["man30|partial_mix"] = average_report(
        PROFILES["man30"], [DAYS["balanced"], DAYS["label_partial"], DAYS["sweet_fatty"]])
    ex["averageReport"]["man30|partial_only"] = average_report(
        PROFILES["man30"], [DAYS["label_partial"], DAYS["label_unnamed"]])
    for dname in ("beer", "wine", "spirits", "water"):
        ex["dailyReport"][f"man30|{dname}"] = daily_report(PROFILES["man30"], DAYS[dname], last7=[DAYS[dname]])
    ex["averageReport"]["man30|beer_mix"] = average_report(
        PROFILES["man30"], [DAYS["beer"], DAYS["balanced"], DAYS["water"]])
    ex["averageReport"]["man30|no_macros"] = average_report(PROFILES["man30"], [DAYS["spirits"], DAYS["water"]])
    for sname, ws, logged in SUGGESTION_CASES:
        ex["activitySuggestion"][sname] = activity_suggestion(ws, logged)
    for cname, ext, inp in LINE_CASES:
        ex["convertLine"][cname] = convert_intake_line(inp, EXTENDED_PACK if ext else PACK)
    for sname, pname, inp in SANITY_CASES:
        ex["sanityCheck"][sname] = check_ingredient_sanity(PROFILES[pname], inp, PACK)
    for rname, meal_t, doses in SCHEDULE_RULE_CASES:
        ex["scheduleRules"][rname] = evaluate_schedule_rules(meal_t, doses, PACK)
    for iname, src, ls in ITEM_CASES:
        ex["itemFromLines"][iname] = item_from_lines(iname, src, ls)
    for tname, nid, ls in TOUCH_CASES:
        ex["linesTouchUl"][tname] = lines_touch_ul(nid, ls)
    for lname, kind, ds in LIMIT_CASES:
        ex["limitFlags"][lname] = ul_flags(PROFILES["man30"], ds, kind)
    for wname, dt, pid, cands in WINDOW_MATCH_CASES:
        ex["windowMatch"][wname] = match_dose_to_schedule_window(dt, pid, cands)

    out = ROOT / "packages/health_engine/test/fixtures/cases.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(cases, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"wrote {out} ({len(LINE_CASES)} ca chuyển đổi dòng)")


if __name__ == "__main__":
    main()
