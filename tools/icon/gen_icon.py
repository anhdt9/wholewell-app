"""Sinh icon app "Giọt lá" (chủ dự án chọn 22/12/2026) thành vector drawable Android.

Một hình duy nhất cho mọi chỗ: giọt nước xanh lá, trong có chiếc lá (uống đủ, ăn đủ).
- drawable/ic_launcher_foreground.xml: giọt + lá màu (icon thích ứng, Android 8+).
- drawable/ic_launcher_monochrome.xml: một màu, lá khoét rỗng (icon theo màu hình nền, Android 13+).
- drawable/ic_stat_wholewell.xml: icon trên thanh thông báo (trắng, lá khoét rỗng).
- mipmap-anydpi-v26/ic_launcher.xml: ghép nền tối + foreground + monochrome.

Chạy: python tools/icon/gen_icon.py (ghi đè các tệp trên).
"""

import math
from pathlib import Path

RES = Path(__file__).resolve().parents[2] / 'app/android/app/src/main/res'

GREEN = '#FF059669'
MINT = '#FF34D399'
INK = '#FF0B0E0D'

# Hình gốc vẽ trên khung 2048 (cả khung là vùng icon nhìn thấy).
CX, TOP, R, CY = 1024.0, 330.0, 560.0, 1250.0  # giọt: đỉnh nhọn và đường tròn đáy
LEAF_LEN, LEAF_W, LEAF_ANGLE, LEAF_CY = 720.0, 400.0, -70.0, CY - 40


def fmt(v: float) -> str:
    return f'{v:.2f}'.rstrip('0').rstrip('.')


def drop_path(k: float, ox: float, oy: float) -> str:
    """Đỉnh nhọn, hai cạnh tiếp tuyến với đường tròn đáy, cung tròn lớn ở dưới."""
    d = CY - TOP
    half = math.acos(R / d)  # góc từ trục dọc tới điểm tiếp tuyến
    a_right = -math.pi / 2 + half
    a_left = math.pi * 3 / 2 - half
    p = lambda x, y: f'{fmt(ox + x * k)},{fmt(oy + y * k)}'
    rx, ry = CX + R * math.cos(a_right), CY + R * math.sin(a_right)
    lx, ly = CX + R * math.cos(a_left), CY + R * math.sin(a_left)
    return f'M{p(CX, TOP)}L{p(rx, ry)}A{fmt(R * k)},{fmt(R * k)} 0 1,1 {p(lx, ly)}Z'


def _rot(x: float, y: float) -> tuple[float, float]:
    a = math.radians(LEAF_ANGLE)
    return CX + x * math.cos(a) - y * math.sin(a), LEAF_CY + x * math.sin(a) + y * math.cos(a)


def leaf_path(k: float, ox: float, oy: float, n: int = 24) -> str:
    """Lá: hai cung hình sin đối xứng quanh gân, xoay theo LEAF_ANGLE."""
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(((t - 0.5) * LEAF_LEN, math.sin(math.pi * t) * LEAF_W / 2))
    for i in range(n - 1, 0, -1):
        t = i / n
        pts.append(((t - 0.5) * LEAF_LEN, -math.sin(math.pi * t) * LEAF_W / 2))
    out = []
    for j, (x, y) in enumerate(pts):
        X, Y = _rot(x, y)
        out.append(('M' if j == 0 else 'L') + f'{fmt(ox + X * k)},{fmt(oy + Y * k)}')
    return ''.join(out) + 'Z'


def vein_path(k: float, ox: float, oy: float) -> str:
    """Gân lá: hình chữ nhật mảnh dọc trục lá (vẽ bằng fill, không dùng stroke để icon thông báo tô đúng)."""
    half_len, half_w = LEAF_LEN * 0.42, LEAF_W * 0.035
    corners = [(-half_len, -half_w), (half_len, -half_w), (half_len, half_w), (-half_len, half_w)]
    out = []
    for j, (x, y) in enumerate(corners):
        X, Y = _rot(x, y)
        out.append(('M' if j == 0 else 'L') + f'{fmt(ox + X * k)},{fmt(oy + Y * k)}')
    return ''.join(out) + 'Z'


def vector(size: int, viewport: int, paths: list[str], comment: str) -> str:
    body = '\n'.join(paths)
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f'<!-- {comment} Sinh bằng tools/icon/gen_icon.py, không sửa tay. -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{size}dp"\n    android:height="{size}dp"\n'
        f'    android:viewportWidth="{viewport}"\n    android:viewportHeight="{viewport}">\n'
        f'{body}\n</vector>\n'
    )


def path(data: str, color: str, even_odd: bool = False) -> str:
    fill = '\n        android:fillType="evenOdd"' if even_odd else ''
    return f'    <path\n        android:fillColor="{color}"{fill}\n        android:pathData="{data}" />'


def main() -> None:
    # Icon thích ứng: khung 108 dp, vùng nhìn thấy 72 dp ở giữa (lề 18 dp); hình nằm trong vùng an toàn 66 dp.
    k, o = 72 / 2048, 18.0
    fg = vector(
        108,
        108,
        [path(drop_path(k, o, o), GREEN), path(leaf_path(k, o, o), MINT), path(vein_path(k, o, o), GREEN)],
        'Icon app (icon thích ứng): giọt lá.',
    )
    mono = vector(
        108,
        108,
        [
            path(drop_path(k, o, o) + leaf_path(k, o, o), '#FFFFFFFF', even_odd=True),
            path(vein_path(k, o, o), '#FFFFFFFF'),
        ],
        'Icon app một màu (Android 13+ tô theo màu hình nền): giọt, lá khoét rỗng.',
    )
    # Thanh thông báo: khung 24 dp, giọt cao 20 dp, căn giữa.
    ks = 20 / (CY + R - TOP)
    oxs, oys = 12 - CX * ks, 2 - TOP * ks
    stat = vector(
        24,
        24,
        [
            path(drop_path(ks, oxs, oys) + leaf_path(ks, oxs, oys), '#FFFFFFFF', even_odd=True),
            path(vein_path(ks, oxs, oys), '#FFFFFFFF'),
        ],
        'Icon nhỏ trên thanh thông báo: giọt lá, trắng (hệ thống tô màu).',
    )
    adaptive = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Icon app "Giọt lá" (chủ dự án chọn 22/12/2026). Sinh bằng tools/icon/gen_icon.py, không sửa tay. -->\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ww_icon_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n'
    )
    icon_colors = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Nền icon app "Giọt lá". Sinh bằng tools/icon/gen_icon.py, không sửa tay. -->\n'
        '<resources>\n'
        f'    <color name="ww_icon_background">{INK}</color>\n'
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
        print('ghi', f.relative_to(RES.parents[4]))


if __name__ == '__main__':
    main()
