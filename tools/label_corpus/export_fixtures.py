"""Xuất tập con bộ thử nhãn DSLD làm tệp mẫu cho test CI (đặc tả label-reading-accuracy, mục 6).

Mỗi nhãn: chữ OCR kèm tọa độ (định dạng gọn của `OcrPage.toJson` trong app) và các dòng đáp án của DSLD (CC0). Không có
ảnh. Ghi `app/test/fixtures/labels/labels_<bản>.json.gz`.

Chọn nhãn: có chữ (từ 5 dòng OCR) và có ít nhất một chất app theo dõi; lấy theo thứ tự băm id để tập con ổn định khi bộ
thử lớn thêm.

    python tools/label_corpus/export_fixtures.py [--count 300]
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORPUS = ROOT / "tools" / ".cache" / "label_corpus"
OUT = ROOT / "app" / "test" / "fixtures" / "labels"

# Phải trùng dsldGroupToId trong app/test/domain/label_ocr/label_corpus_scoring.dart.
TRACKED = {
    "Vitamin A", "Vitamin C", "Vitamin D", "Vitamin E", "Vitamin K", "Thiamin", "Riboflavin", "Niacin", "Vitamin B6",
    "Folate", "Vitamin B12", "Pantothenic Acid", "Biotin", "Choline", "Calcium", "Chromium", "Copper", "Fluoride",
    "Iodine", "Iron", "Magnesium", "Manganese", "Molybdenum", "Phosphorus", "Selenium", "Zinc", "Potassium", "Sodium",
    "Chloride", "Boron", "Nickel", "Vanadium", "Vitamin B1", "Vitamin B2", "Vitamin B3", "Vitamin B5", "Vitamin B7",
    "Vitamin B9", "Folic Acid",
}


def _r(v: float) -> float | int:
    return int(v) if float(v).is_integer() else round(v, 1)


def compact_page(probe: dict) -> dict:
    lines = []
    for b in probe.get("blocks", []):
        for ln in b.get("lines", []):
            item = {"t": ln["text"], "c": [_r(x) for pt in ln["corners"] for x in pt]}
            if ln.get("angle"):
                item["a"] = _r(ln["angle"])
            words = [[e["text"], _r(e["box"]["l"]), _r(e["box"]["t"]), _r(e["box"]["r"]), _r(e["box"]["b"])]
                     for e in ln.get("elements", [])]
            if len(words) > 1:
                item["w"] = words
            lines.append(item)
    return {"lines": lines}


def trim_rows(rows: list[dict]) -> list[dict]:
    out = []
    for r in rows:
        out.append({
            "name": r.get("name"), "ingredientGroup": r.get("ingredientGroup"), "quantity": r.get("quantity"),
            "unit": r.get("unit"), "forms": r.get("forms") or [], "dvPercent": r.get("dvPercent"),
            "nested": trim_rows(r.get("nested") or []),
        })
    return out


def _tracked(rows: list[dict]) -> bool:
    for r in rows:
        group = (r.get("ingredientGroup") or "").strip().split(" (")[0]
        if group in TRACKED and r.get("quantity"):
            return True
        if _tracked(r.get("nested") or []):
            return True
    return False


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--count", type=int, default=300)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    ids = sorted((p.name for p in CORPUS.iterdir() if (p / "truth.json").exists()),
                 key=lambda i: hashlib.sha1(i.encode()).hexdigest())
    chosen: list[str] = []
    for i in ids:
        d = CORPUS / i
        if not ((d / "flat.ocr.json").exists() and (d / "photo.ocr.json").exists()):
            continue
        truth = json.loads((d / "truth.json").read_text(encoding="utf-8"))
        flat = json.loads((d / "flat.ocr.json").read_text(encoding="utf-8"))
        if sum(len(b["lines"]) for b in flat["blocks"]) < 5 or not _tracked(truth.get("rows") or []):
            continue
        chosen.append(i)
        if len(chosen) >= args.count:
            break
    for variant in ("flat", "photo"):
        labels = []
        for i in chosen:
            d = CORPUS / i
            probe = json.loads((d / f"{variant}.ocr.json").read_text(encoding="utf-8"))
            truth = json.loads((d / "truth.json").read_text(encoding="utf-8"))
            labels.append({"id": i, "page": compact_page(probe), "rows": trim_rows(truth.get("rows") or [])})
        data = json.dumps({"source": "NIH DSLD (CC0), OCR ML Kit trên máy ảo", "labels": labels},
                          ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        target = OUT / f"labels_{variant}.json.gz"
        # mtime=0 để tệp nén giống hệt nhau khi xuất lại cùng dữ liệu.
        with gzip.GzipFile(target, "wb", mtime=0) as f:
            f.write(data)
        print(f"{target.relative_to(ROOT)}: {len(labels)} nhãn, {target.stat().st_size / 1e6:.2f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
