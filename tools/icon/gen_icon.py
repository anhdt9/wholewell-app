"""Sinh icon app "W lá non" (chủ dự án chọn 22/12/2026, thay "Giọt lá") thành vector drawable Android.

Nguồn duy nhất là SVG của designer trong docs/design/icon-wholewell/:
- wholewell.svg: nền `<rect>` + nhóm `mark` (các path tô gradient tuyến tính, `transform="translate(x y)"`).
- wholewell-mono.svg: một path trắng (cùng `transform`), khoảng trống làm gân lá.
Khung SVG 1360 × 1360 là vùng nhìn thấy 72 dp của icon thích ứng.

Ghi ra app/android/app/src/main/res:
- drawable/ic_launcher_foreground.xml: chữ W và lá, giữ gradient (icon thích ứng, Android 8+).
- drawable/ic_launcher_monochrome.xml: bản một màu (Android 13+ tô theo màu hình nền).
- drawable/ic_stat_wholewell.xml: icon trên thanh thông báo (bản một màu, căn giữa khung 24 dp).
- mipmap-anydpi-v26/ic_launcher.xml: ghép nền + foreground + monochrome.
- values/icon_colors.xml: màu nền icon (lấy từ `<rect>` của SVG màu).

Chạy: python tools/icon/gen_icon.py (ghi đè các tệp trên). Designer đổi SVG thì chạy lại.
"""

import re
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'docs/design/icon-wholewell'
RES = ROOT / 'app/android/app/src/main/res'
SVG_NS = '{http://www.w3.org/2000/svg}'

VISIBLE = 1360  # cạnh khung SVG = 72 dp nhìn thấy
FG = VISIBLE * 108 // 72  # khung 108 dp của lớp foreground
PAD = (FG - VISIBLE) // 2  # lề 18 dp mỗi bên

HEADER = 'Sinh bằng tools/icon/gen_icon.py từ docs/design/icon-wholewell, không sửa tay.'


def _translate(el: ET.Element) -> tuple[float, float]:
    m = re.fullmatch(r'\s*translate\(\s*([-\d.]+)[ ,]+([-\d.]+)\s*\)\s*', el.get('transform', 'translate(0 0)'))
    if not m:
        raise SystemExit(f'Chỉ hỗ trợ transform="translate(x y)": {el.get("transform")}')
    return float(m.group(1)), float(m.group(2))


def _d(path: ET.Element) -> str:
    """Gộp khoảng trắng của pathData (Android đọc được M, L, C, Q, Z và cặp số nối tiếp sau M)."""
    return ' '.join(path.get('d', '').split())


def _argb(hex_color: str) -> str:
    c = hex_color.lstrip('#')
    if len(c) == 3:
        c = ''.join(ch * 2 for ch in c)
    if len(c) != 6:
        raise SystemExit(f'Màu không hỗ trợ: {hex_color}')
    return '#FF' + c.upper()


def _num(v: str) -> str:
    return f'{float(v):g}'


def _gradient_xml(grad: ET.Element, indent: str) -> str:
    stops = []
    for s in grad.findall(f'{SVG_NS}stop'):
        offset = s.get('offset', '0')
        off = float(offset[:-1]) / 100 if offset.endswith('%') else float(offset)
        stops.append(f'{indent}        <item android:offset="{off:g}" android:color="{_argb(s.get("stop-color", "#000"))}" />')
    if grad.get('gradientUnits') != 'userSpaceOnUse':
        raise SystemExit(f'Gradient {grad.get("id")} phải dùng gradientUnits="userSpaceOnUse".')
    return (
        f'{indent}<aapt:attr name="android:fillColor">\n'
        f'{indent}    <gradient\n'
        f'{indent}        android:type="linear"\n'
        f'{indent}        android:startX="{_num(grad.get("x1"))}"\n'
        f'{indent}        android:startY="{_num(grad.get("y1"))}"\n'
        f'{indent}        android:endX="{_num(grad.get("x2"))}"\n'
        f'{indent}        android:endY="{_num(grad.get("y2"))}">\n'
        + '\n'.join(stops)
        + f'\n{indent}    </gradient>\n{indent}</aapt:attr>'
    )


def _vector(size_dp: int, viewport: float, body: str, comment: str, aapt: bool = False) -> str:
    ns = '\n    xmlns:aapt="http://schemas.android.com/aapt"' if aapt else ''
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f'<!-- {comment} {HEADER} -->\n'
        f'<vector xmlns:android="http://schemas.android.com/apk/res/android"{ns}\n'
        f'    android:width="{size_dp}dp"\n    android:height="{size_dp}dp"\n'
        f'    android:viewportWidth="{viewport:g}"\n    android:viewportHeight="{viewport:g}">\n'
        f'{body}\n</vector>\n'
    )


def _group(tx: float, ty: float, paths: str) -> str:
    return f'    <group\n        android:translateX="{tx:g}"\n        android:translateY="{ty:g}">\n{paths}\n    </group>'


def colored() -> tuple[str, str]:
    """(vector foreground, màu nền) từ SVG màu."""
    root = ET.parse(SRC / 'wholewell.svg').getroot()
    grads = {g.get('id'): g for g in root.iter(f'{SVG_NS}linearGradient')}
    rect = root.find(f'{SVG_NS}rect')
    mark = next(g for g in root.iter(f'{SVG_NS}g') if g.get('id') == 'mark')
    tx, ty = _translate(mark)
    parts = []
    for p in mark.findall(f'{SVG_NS}path'):
        fill = p.get('fill', '')
        m = re.fullmatch(r'url\(#([\w-]+)\)', fill)
        if m:
            parts.append(
                f'        <path android:pathData="{_d(p)}">\n{_gradient_xml(grads[m.group(1)], "            ")}\n        </path>'
            )
        else:
            parts.append(f'        <path\n            android:fillColor="{_argb(fill)}"\n            android:pathData="{_d(p)}" />')
    body = _group(PAD + tx, PAD + ty, '\n'.join(parts))
    return _vector(108, FG, body, 'Icon app (icon thích ứng): W lá non.', aapt=True), _argb(rect.get('fill'))


def mono_path() -> tuple[str, float, float]:
    root = ET.parse(SRC / 'wholewell-mono.svg').getroot()
    p = root.find(f'{SVG_NS}path')
    tx, ty = _translate(p)
    return _d(p), tx, ty


def _bounds(d: str) -> tuple[float, float, float, float]:
    """Khung bao gần đúng (theo các điểm, kể cả điểm điều khiển) của path dùng tọa độ tuyệt đối."""
    nums = [float(n) for n in re.findall(r'-?\d+(?:\.\d+)?', d)]
    xs, ys = nums[0::2], nums[1::2]
    return min(xs), min(ys), max(xs), max(ys)


def main() -> None:
    fg, background = colored()
    d, tx, ty = mono_path()
    white = '#FFFFFFFF'
    mono = _vector(
        108,
        FG,
        _group(PAD + tx, PAD + ty, f'        <path\n            android:fillColor="{white}"\n            android:pathData="{d}" />'),
        'Icon app một màu (Android 13+ tô theo màu hình nền): W lá non.',
    )
    # Thanh thông báo: hình chiếm 22/24 dp theo cạnh dài, căn giữa khung vuông.
    x0, y0, x1, y1 = _bounds(d)
    side = max(x1 - x0, y1 - y0) * 24 / 22
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    stat = _vector(
        24,
        round(side),
        _group(
            round(side / 2 - cx, 1),
            round(side / 2 - cy, 1),
            f'        <path\n            android:fillColor="{white}"\n            android:pathData="{d}" />',
        ),
        'Icon nhỏ trên thanh thông báo: W lá non, trắng (hệ thống tô màu).',
    )
    adaptive = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f'<!-- Icon app "W lá non" (chủ dự án chọn 22/12/2026). {HEADER} -->\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ww_icon_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n'
    )
    icon_colors = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f'<!-- Nền icon app, cũng là nền tròn sau icon ở màn chờ Android 12+. {HEADER} -->\n'
        '<resources>\n'
        f'    <color name="ww_icon_background">{background}</color>\n'
        '</resources>\n'
    )
    files = {
        'drawable/ic_launcher_foreground.xml': fg,
        'drawable/ic_launcher_monochrome.xml': mono,
        'drawable/ic_stat_wholewell.xml': stat,
        'mipmap-anydpi-v26/ic_launcher.xml': adaptive,
        'values/icon_colors.xml': icon_colors,
    }
    for rel, text in files.items():
        f = RES / rel
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text, encoding='utf-8', newline='\n')
        print('ghi', f.relative_to(ROOT))


if __name__ == '__main__':
    main()
