"""Tạo bản "giống ảnh chụp điện thoại" cho mỗi nhãn của bộ thử DSLD (đặc tả label-reading-accuracy, mục 6).

Nhãn DSLD phẳng và rõ; ảnh người dùng chụp thì nghiêng, cong theo lọ, mờ, chói. Mỗi nhãn có `label.jpg` và
`flat.ocr.json` (để biết vị trí bảng) sinh ra `photo.jpg`:

- cắt quanh khung Supplement Facts (như người dùng chỉ chụp phần bảng), lề ngẫu nhiên;
- cong như lọ tròn, phối cảnh nhẹ, nghiêng 3–10°;
- hạ độ phân giải (cạnh dài khoảng 1.000 px), mờ, một vệt chói.

Ngẫu nhiên theo id nhãn nên chạy lại ra cùng ảnh. Ảnh chỉ ở tools/.cache, không commit.

    python tools/label_corpus/make_photo_variants.py [--force]
"""

from __future__ import annotations

import argparse
import difflib
import json
import math
import random
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
CORPUS = ROOT / "tools" / ".cache" / "label_corpus"

END_RE = re.compile(r"not\s+established|values?\s+(are\s+)?based|other\s+ingred", re.I)


def is_header(text: str) -> bool:
    """Tiêu đề bảng, kể cả khi OCR tách chữ in giãn ("Sup p le m en t FactS") hay đọc sai vài chữ."""
    sq = re.sub("[^a-z]", "", text.lower())
    for h in ("supplementfacts", "nutritionfacts"):
        if len(sq) >= len(h) - 2 and difflib.SequenceMatcher(None, sq[: len(h)], h).ratio() >= 0.85:
            return True
    return False


def _like(text: str, words: tuple[str, ...]) -> bool:
    sq = re.sub("[^a-z]", "", text.lower())
    return any(difflib.SequenceMatcher(None, sq, w).ratio() >= 0.8 for w in words)


def _lines(ocr: dict) -> list[dict]:
    return [ln for b in ocr.get("blocks", []) for ln in b.get("lines", [])]


def table_box(ocr: dict, w: int, h: int) -> tuple[float, float, float, float] | None:
    """Hộp quanh bảng: từ tiêu đề tới chú thích cuối bảng, bề ngang theo tiêu đề nới 35%."""
    lines = _lines(ocr)
    headers = [ln for ln in lines if is_header(ln["text"])]
    # Tiêu đề bị OCR tách hai dòng: "Supplement" và "Facts" cùng hàng.
    for a in lines:
        if not _like(a["text"], ("supplement", "nutrition")):
            continue
        ab = a["box"]
        hh = ab["b"] - ab["t"]
        for c in lines:
            cb = c["box"]
            if c is not a and _like(c["text"], ("facts",)) and abs(cb["t"] - ab["t"]) < hh and 0 <= cb["l"] - ab["r"] < 3 * hh:
                box = {"l": ab["l"], "t": min(ab["t"], cb["t"]), "r": cb["r"], "b": max(ab["b"], cb["b"])}
                headers.append({"text": a["text"] + " " + c["text"], "box": box})
    if not headers:
        return None
    hd = min(headers, key=lambda ln: ln["box"]["t"])["box"]
    hw = hd["r"] - hd["l"]
    left, right = hd["l"] - 0.15 * hw, hd["r"] + 0.35 * hw
    bottom = None
    for ln in sorted(lines, key=lambda x: x["box"]["t"]):
        b = ln["box"]
        if b["t"] <= hd["b"] or min(right, b["r"]) - max(left, b["l"]) < 0.5 * (b["r"] - b["l"]):
            continue
        if END_RE.search(ln["text"]):
            bottom = b["b"]
            break
    if bottom is None:
        bottom = min(h, hd["t"] + 3.5 * hw)
    return max(0, left), max(0, hd["t"] - 0.3 * (hd["b"] - hd["t"])), min(w, right), min(h, bottom)


def cylinder(img: Image.Image, strength: float) -> Image.Image:
    """Cong như nhãn dán quanh lọ: hai mép ngang co lại, giữa phồng (lưới tứ giác cho Image.MESH)."""
    w, h = img.size
    n = 24
    mesh = []
    for i in range(n):
        x0, x1 = w * i / n, w * (i + 1) / n
        # Vị trí trên ảnh gốc của cột đích theo phép chiếu trụ.
        def src(x: float) -> float:
            u = (x / w) * 2 - 1  # -1..1
            return (math.asin(max(-1.0, min(1.0, u * math.sin(strength)))) / strength + 1) / 2 * w

        def sag(x: float) -> float:
            u = (x / w) * 2 - 1
            return strength * 0.04 * h * (1 - u * u)

        s0, s1 = src(x0), src(x1)
        mesh.append(((int(x0), 0, int(x1), h), (s0, -sag(x0), s0, h + sag(x0), s1, h + sag(x1), s1, -sag(x1))))
    return img.transform(img.size, Image.MESH, mesh, Image.BICUBIC, fillcolor=(235, 235, 235))


def perspective(img: Image.Image, rnd: random.Random) -> Image.Image:
    w, h = img.size
    d = 0.06
    pts = [
        (rnd.uniform(0, d) * w, rnd.uniform(0, d) * h),
        (w - rnd.uniform(0, d) * w, rnd.uniform(0, d) * h),
        (w - rnd.uniform(0, d) * w, h - rnd.uniform(0, d) * h),
        (rnd.uniform(0, d) * w, h - rnd.uniform(0, d) * h),
    ]
    # Image.QUAD: tứ giác nguồn (trên trái, dưới trái, dưới phải, trên phải) kéo về hình chữ nhật.
    quad = (*pts[0], *pts[3], *pts[2], *pts[1])
    return img.transform(img.size, Image.QUAD, quad, Image.BICUBIC, fillcolor=(235, 235, 235))


def glare(img: Image.Image, rnd: random.Random) -> Image.Image:
    w, h = img.size
    mask = Image.new("L", img.size, 0)
    cx, cy = rnd.uniform(0.2, 0.8) * w, rnd.uniform(0.2, 0.8) * h
    rx, ry = rnd.uniform(0.08, 0.2) * w, rnd.uniform(0.15, 0.4) * h
    ImageDraw.Draw(mask).ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=rnd.randint(70, 140))
    mask = mask.filter(ImageFilter.GaussianBlur(min(rx, ry) / 2))
    return Image.composite(Image.new("RGB", img.size, (255, 255, 255)), img, mask)


def make(label_dir: Path) -> bool:
    src = label_dir / "label.jpg"
    ocr_f = label_dir / "flat.ocr.json"
    if not src.exists() or not ocr_f.exists():
        return False
    rnd = random.Random(int(label_dir.name) if label_dir.name.isdigit() else label_dir.name)
    img = Image.open(src).convert("RGB")
    ocr = json.loads(ocr_f.read_text(encoding="utf-8"))
    box = table_box(ocr, *img.size)
    if box and box[2] - box[0] > 50 and box[3] - box[1] > 50:
        l, t, r, b = box
        pad = rnd.uniform(0.03, 0.12) * (r - l)
        img = img.crop((max(0, l - pad), max(0, t - pad), min(img.width, r + pad), min(img.height, b + pad)))
    img = cylinder(img, rnd.uniform(0.4, 0.9))
    img = perspective(img, rnd)
    angle = rnd.uniform(3, 10) * rnd.choice((-1, 1))
    img = img.rotate(angle, resample=Image.BICUBIC, expand=True, fillcolor=(235, 235, 235))
    scale = 1000 / max(img.size)
    if scale < 1:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    img = img.filter(ImageFilter.GaussianBlur(rnd.uniform(0.4, 1.0)))
    if rnd.random() < 0.6:
        img = glare(img, rnd)
    img.save(label_dir / "photo.jpg", quality=rnd.randint(70, 88))
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true", help="tạo lại cả ảnh đã có")
    args = ap.parse_args()
    made = 0
    for d in sorted(p for p in CORPUS.iterdir() if p.is_dir()):
        if (d / "photo.jpg").exists() and not args.force:
            continue
        made += make(d)
    print(f"Đã tạo {made} ảnh giống chụp.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
