"""Lấy mẫu nhãn thật từ NIH DSLD (CC0) làm bộ thử đọc nhãn: ảnh nhãn và đáp án từng dòng.

Đặc tả: docs/specs/label-reading-accuracy.md. Ảnh chỉ để trong tools/.cache (không commit).

    python tools/label_corpus/fetch_dsld_labels.py --count 40 --seed 1

Đầu ra trong tools/.cache/label_corpus/<dsld_id>/:
    label.json   bản ghi nhãn của API DSLD v9 (nguyên văn)
    label.pdf    tệp PDF nhãn của DSLD (nguyên văn)
    label.jpg    ảnh nhãn lấy từ tệp PDF (JPEG nhúng lớn nhất, không vẽ lại)
    truth.json   đáp án gọn: khẩu phần, từng dòng (tên, dạng, lượng, đơn vị, %DV)

API DSLD cho tối đa 1.000 yêu cầu mỗi giờ mỗi IP; mỗi nhãn cần 2 yêu cầu, script nghỉ giữa các yêu cầu.
"""

from __future__ import annotations

import argparse
import gzip
import json
import random
import re
import sqlite3
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools" / ".cache" / "label_corpus"
DSLD_DB_GZ = ROOT / "app" / "assets" / "dsld_library.db.gz"
API = "https://api.ods.od.nih.gov/dsld"
UA = "label-corpus-fetch/1.0"
PAUSE_S = 4.0


def _get(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def _sample_ids(count: int, seed: int) -> list[int]:
    """Chọn ngẫu nhiên có phân tầng theo dạng bào chế, để đủ viên, bột, nước, kẹo dẻo…"""
    with tempfile.TemporaryDirectory() as tmp:
        db = Path(tmp) / "d.db"
        db.write_bytes(gzip.decompress(DSLD_DB_GZ.read_bytes()))
        con = sqlite3.connect(db)
        rows = con.execute(
            "SELECT p.dsld_id, p.supplement_form, COUNT(f.id) FROM products p JOIN facts f USING (dsld_id) "
            "GROUP BY p.dsld_id HAVING COUNT(f.id) BETWEEN 1 AND 60"
        ).fetchall()
        con.close()
    rng = random.Random(seed)
    by_form: dict[str, list[int]] = {}
    for dsld_id, form, _ in rows:
        by_form.setdefault(form or "", []).append(dsld_id)
    for ids in by_form.values():
        rng.shuffle(ids)
    # Lấy vòng qua các dạng bào chế, dạng nhiều sản phẩm được lấy nhiều hơn theo tỷ lệ.
    total = sum(len(v) for v in by_form.values())
    picked: list[int] = []
    for form, ids in sorted(by_form.items(), key=lambda kv: -len(kv[1])):
        share = max(1, round(count * len(ids) / total))
        picked.extend(ids[:share])
    rng.shuffle(picked)
    return picked[:count]


def _jpeg_from_pdf(pdf: bytes) -> bytes | None:
    """JPEG nhúng (DCTDecode) lớn nhất trong PDF; None nếu không có.

    Cắt theo `endstream` chứ không theo dấu kết thúc JPEG đầu tiên, vì JPEG có thể chứa ảnh nhỏ (EXIF) bên trong.
    """
    best: bytes | None = None
    for m in re.finditer(rb"/DCTDecode.*?>>\s*stream\r?\n", pdf, re.S):
        start = m.end()
        end = pdf.find(b"endstream", start)
        if end < 0 or pdf[start : start + 2] != b"\xff\xd8":
            continue
        data = pdf[start:end].rstrip(b"\r\n")
        if best is None or len(data) > len(best):
            best = data
    return best


def _truth(label: dict) -> dict:
    def row(r: dict) -> dict:
        q = (r.get("quantity") or [{}])[0]
        dv = [g.get("percent") for g in (q.get("dailyValueTargetGroup") or []) if g.get("percent") is not None]
        return {
            "name": r.get("name"),
            "ingredientGroup": r.get("ingredientGroup"),
            "category": r.get("category"),
            "forms": [f.get("name") for f in (r.get("forms") or [])],
            "quantity": q.get("quantity"),
            "unit": q.get("unit"),
            "dvPercent": dv[0] if dv else None,
            "nested": [row(n) for n in (r.get("nestedRows") or [])],
        }

    return {
        "dsldId": label.get("id"),
        "fullName": label.get("fullName"),
        "brandName": label.get("brandName"),
        "servingSizes": label.get("servingSizes"),
        "netContents": label.get("netContents"),
        "rows": [row(r) for r in (label.get("ingredientRows") or [])],
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--count", type=int, default=40)
    ap.add_argument("--seed", type=int, default=1)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    ids = _sample_ids(args.count, args.seed)
    ok = skipped = 0
    for i, dsld_id in enumerate(ids, 1):
        d = OUT / str(dsld_id)
        if (d / "truth.json").exists() and (d / "label.jpg").exists():
            ok += 1
            continue
        try:
            label = json.loads(_get(f"{API}/v9/label/{dsld_id}"))
            time.sleep(PAUSE_S)
            pdf = _get(f"{API}/s3/pdf/{dsld_id}.pdf")
            time.sleep(PAUSE_S)
        except Exception as e:  # noqa: BLE001 - ghi lại rồi bỏ qua nhãn này
            print(f"[{i}/{len(ids)}] {dsld_id}: lỗi tải {e}", flush=True)
            skipped += 1
            continue
        jpg = _jpeg_from_pdf(pdf)
        if jpg is None:
            print(f"[{i}/{len(ids)}] {dsld_id}: PDF không có JPEG nhúng", flush=True)
            skipped += 1
            continue
        d.mkdir(exist_ok=True)
        (d / "label.json").write_text(json.dumps(label, ensure_ascii=False), encoding="utf-8")
        (d / "label.pdf").write_bytes(pdf)
        (d / "label.jpg").write_bytes(jpg)
        (d / "truth.json").write_text(json.dumps(_truth(label), ensure_ascii=False, indent=1), encoding="utf-8")
        ok += 1
        print(f"[{i}/{len(ids)}] {dsld_id}: {len(jpg) // 1024} KB, {len(label.get('ingredientRows') or [])} dòng", flush=True)
    print(f"Xong: {ok} nhãn, bỏ qua {skipped}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
