"""Chạy OCR ML Kit trên máy ảo cho bộ nhãn DSLD rồi chấm kết quả bộ đọc chữ so với đáp án.

Đặc tả: docs/specs/label-reading-accuracy.md. Cần máy ảo đã cài bản dev có công cụ đọc ảnh (probe) đang chạy.

    python tools/label_corpus/run_ocr_eval.py --adb <adb> [--serial emulator-5554] [--variant flat]

Mỗi nhãn được đẩy vào thư mục riêng của app trên máy ảo, app ghi <ảnh>.ocr.json (khối, dòng, tọa độ, góc, kết quả
đường đọc hiện tại), script kéo về tools/.cache/label_corpus/<id>/<variant>.ocr.json rồi chấm.

Chấm theo chất (chỉ các chất app theo dõi): một dòng đáp án là
- đúng: app ra đúng chất, đúng lượng (sai số 1%) và đúng đơn vị;
- sai lọt: app ra chất đó nhưng lượng hay đơn vị sai, hoặc ra chất khác mang lượng của dòng này;
- sót: app không ra chất đó.
Dòng app ra mà đáp án không có chất đó là "thừa" (thường là gán nhầm).
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORPUS = ROOT / "tools" / ".cache" / "label_corpus"
PKG = "vn.wholewell.app.dev"

# Nhóm chất của DSLD (ingredientGroup) -> id chất trong gói dữ liệu.
GROUP_TO_ID = {
    "Vitamin A": "vitA", "Vitamin C": "vitC", "Vitamin D": "vitD", "Vitamin E": "vitE", "Vitamin K": "vitK",
    "Thiamin": "thiamin", "Riboflavin": "riboflavin", "Niacin": "niacin", "Vitamin B6": "vitB6",
    "Folate": "folate", "Vitamin B12": "vitB12", "Pantothenic Acid": "pantothenic", "Biotin": "biotin",
    "Choline": "choline", "Calcium": "calcium", "Chromium": "chromium", "Copper": "copper", "Fluoride": "fluoride",
    "Iodine": "iodine", "Iron": "iron", "Magnesium": "magnesium", "Manganese": "manganese",
    "Molybdenum": "molybdenum", "Phosphorus": "phosphorus", "Selenium": "selenium", "Zinc": "zinc",
    "Potassium": "potassium", "Sodium": "sodium", "Chloride": "chloride", "Boron": "boron", "Nickel": "nickel",
    "Vanadium": "vanadium",
}

# Đơn vị của DSLD -> tên LabelUnit của app.
UNIT_TO_APP = {
    "mg": "mg", "mcg": "ug", "Gram(s)": "g", "IU": "iu", "mcg DFE": "ugDfe", "mcg RAE": "ugRae",
    "mg NE": "mgNe", "mg alpha-tocopherol": "mg", "mg ATE": "mg",
}


def _adb(adb: str, serial: str, *args: str, binary: bool = False):
    r = subprocess.run([adb, "-s", serial, *args], capture_output=True)
    return r.stdout if binary else r.stdout.decode("utf-8", "replace")


def run_ocr(adb: str, serial: str, ids: list[str], variant: str, timeout_s: int) -> None:
    pending = []
    for i in ids:
        src = CORPUS / i / f"{variant}.jpg"
        if not src.exists() and variant == "flat":
            src = CORPUS / i / "label.jpg"
        if not src.exists() or (CORPUS / i / f"{variant}.ocr.json").exists():
            continue
        name = f"{i}_{variant}.jpg"
        _adb(adb, serial, "push", str(src), f"/data/local/tmp/{name}")
        _adb(adb, serial, "shell", f"run-as {PKG} sh -c 'mkdir -p files/probe; cp /data/local/tmp/{name} files/probe/'")
        _adb(adb, serial, "shell", f"rm /data/local/tmp/{name}")
        pending.append((i, name))
    deadline = time.time() + timeout_s
    while pending and time.time() < deadline:
        left = []
        for i, name in pending:
            data = _adb(adb, serial, "exec-out", "run-as", PKG, "cat", f"files/probe/{name}.ocr.json", binary=True)
            if data.startswith(b"{"):
                (CORPUS / i / f"{variant}.ocr.json").write_bytes(data)
                _adb(adb, serial, "shell", f"run-as {PKG} rm files/probe/{name} files/probe/{name}.ocr.json")
            else:
                left.append((i, name))
        pending = left
        if pending:
            time.sleep(2)
    if pending:
        print(f"Hết giờ, còn {len(pending)} ảnh chưa đọc xong.")


def _truth_rows(truth: dict) -> list[dict]:
    out = []

    def walk(rows):
        for r in rows:
            nid = GROUP_TO_ID.get(r.get("ingredientGroup") or "")
            if nid and r.get("quantity") not in (None, 0):
                out.append({"id": nid, "q": r["quantity"], "unit": UNIT_TO_APP.get(r.get("unit") or "", r.get("unit")),
                            "name": r.get("name"), "forms": r.get("forms") or []})
            walk(r.get("nested") or [])

    walk(truth.get("rows") or [])
    return out


def score(variant: str, ids: list[str]) -> dict:
    tot = {"labels": 0, "rows": 0, "ok": 0, "wrong": 0, "missing": 0, "extra": 0, "labels_all_ok": 0}
    per_label = []
    for i in ids:
        ocr_f = CORPUS / i / f"{variant}.ocr.json"
        if not ocr_f.exists():
            continue
        truth = json.loads((CORPUS / i / "truth.json").read_text(encoding="utf-8"))
        want = _truth_rows(truth)
        if not want:
            continue
        got = [p for p in json.loads(ocr_f.read_text(encoding="utf-8"))["currentParsed"] if p.get("nutrientId")]
        used = [False] * len(got)
        ok = wrong = missing = 0
        for w in want:
            cands = [k for k, g in enumerate(got) if not used[k] and g["nutrientId"] == w["id"]]
            hit = next((k for k in cands if g_match(got[k], w)), None)
            if hit is not None:
                used[hit] = True
                ok += 1
            elif cands:
                used[cands[0]] = True
                wrong += 1
            else:
                missing += 1
        extra = used.count(False)
        tot["labels"] += 1
        tot["rows"] += len(want)
        tot["ok"] += ok
        tot["wrong"] += wrong
        tot["missing"] += missing
        tot["extra"] += extra
        if ok == len(want) and extra == 0:
            tot["labels_all_ok"] += 1
        per_label.append((i, len(want), ok, wrong, missing, extra))
    return {"total": tot, "per_label": per_label}


def g_match(g: dict, w: dict) -> bool:
    a = g.get("amount")
    if a is None or g.get("unit") != w["unit"]:
        return False
    return abs(a - w["q"]) <= 0.01 * max(1.0, abs(w["q"]))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--adb", required=True)
    ap.add_argument("--serial", default="emulator-5554")
    ap.add_argument("--variant", default="flat")
    ap.add_argument("--timeout", type=int, default=1800)
    ap.add_argument("--score-only", action="store_true")
    args = ap.parse_args()
    ids = sorted(p.name for p in CORPUS.iterdir() if (p / "truth.json").exists())
    if not args.score_only:
        run_ocr(args.adb, args.serial, ids, args.variant, args.timeout)
    res = score(args.variant, ids)
    t = res["total"]
    print(json.dumps(t, ensure_ascii=False))
    if t["rows"]:
        print(f"Dòng đúng {t['ok'] / t['rows']:.1%}, sai lọt {t['wrong'] / t['rows']:.1%}, "
              f"sót {t['missing'] / t['rows']:.1%}, thừa {t['extra']}, nhãn đúng hết {t['labels_all_ok']}/{t['labels']}")
    for row in res["per_label"]:
        print("  ", row)
    return 0


if __name__ == "__main__":
    sys.exit(main())
