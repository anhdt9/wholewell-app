"""Đo hiệu năng WholeWell trên máy Android thật (docs/refactor-plan.md, mục 3.5).

Cách dùng (từ gốc repo, máy đã kết nối adb):

    python tools/perf/run_perf.py --flutter <đường dẫn flutter> [--device <serial>] [--runs 10] [--skip-build]
        [--flavor dev|prod] [--target-platform android-arm64|android-x64] [--write-rounds N]

Mặc định đo flavor dev (`vn.wholewell.app.dev`, dữ liệu riêng, không đụng bản thật; AGENTS.md). Cần hồ sơ đã xong
onboarding để tới màn Hôm nay. Đo bản prod phải ghi rõ `--flavor prod`.

Kết quả ghi vào docs/perf/<ngày>-<nhánh>.json.

Máy ảo x86_64 (`--target-platform android-x64`): số đo chỉ để so trước và sau trên cùng máy ảo, không thay số
đo trên S24 Ultra (refactor-plan mục 3.5). Tệp kết quả ghi rõ `emulator: true`.

AN TOÀN DỮ LIỆU: script chỉ cài bằng `adb install -r --user 0` (giữ dữ liệu, chỉ user chính). Cài không được thì dừng,
**không bao giờ gỡ app**: gỡ là mất khóa Keystore và CSDL. Không dùng `flutter run` / `flutter drive`,
vì hai lệnh này tự gỡ bản cũ khi cài đè thất bại. Mặc định app không ghi gì thêm khi đo (chỉ mở, cuộn, vào nền).

Phần đo khi ghi (`--write-rounds N`, chủ dự án chọn 15/12/2026) ghi vào nhật ký nên **chỉ chạy trên máy ảo, bản dev**
(script dừng nếu không phải): trước khi cài bản profile, `flutter test integration_test/perf/perf_seed_flow.dart`
(bản test cùng gói, cùng khóa debug; `--no-uninstall`) đưa nhật ký tới Hôm nay và thêm N lịch đã tới giờ. Mỗi lượt:
bấm "+50 ml" ba lần ở thẻ Nước, rồi bấm "Đã uống" ở thẻ lần uống kế tiếp; khung hình của từng việc ghi riêng.
Có `WW_KEYSTORE_*` hoặc `key.properties` thì bản profile ký khóa khác bản test: cài đè lỗi và script dừng.

Đo:
- Khởi động nguội: `am start -W` (TotalTime, tới khung hình Android đầu tiên, lúc app còn màn chờ) và
  "tới Hôm nay": từ lúc Android tạo tiến trình (`Start proc` trong logcat) tới mốc `today_ready` của app
  (màn Hôm nay đã có dữ liệu). Không dùng "Fully drawn" của Android: FlutterActivity tự báo ở khung hình đầu.
  Cần hồ sơ đã xong onboarding.
- Từng bước khởi động: log `WW_PERF step/mark` của bản profile.
- Độ trễ isolate giao diện 6 s đầu (`WW_PERF uilag`): lúc bị chặn, chạm và cuộn không phản hồi.
- Khung hình 5 giây đầu sau khởi động nguội (gồm lúc chuẩn bị thư viện DSLD) và khi cuộn Hôm nay:
  log `WW_PERF frames` in lúc app vào nền.
- Khung hình khi gõ tìm ở màn Ghi món (`--typing-rounds`, mặc định 3 lượt): gõ từng chữ, xóa bớt, gõ tiếp; chỉ
  đọc thư viện, không ghi món. Tìm nút bằng `uiautomator dump` theo chữ hoặc nhãn trợ năng trên màn (nút tròn "Ghi",
  "Món ăn", nút "Tìm món" mở ô nhập).
- Chờ theo điều kiện (tiến trình đã tắt, mốc trong logcat, chữ đã hiện trên màn), không chờ cố định; chỉ giữ khoảng nghỉ
  cố ý giữa các lần vuốt, lần gõ (nhịp thao tác được đo).
- Khung hình khi ghi ở Hôm nay (`--write-rounds`, chỉ máy ảo bản dev): ghi nước nhanh, bấm "Đã uống".
- Kích thước APK arm64 (bản profile và, nếu có, bản release đã build).
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'app'
PKG = 'vn.wholewell.app'
ACTIVITY = f'{PKG}/vn.wholewell.app.MainActivity'
PROFILE_APK = APP / 'build/app/outputs/flutter-apk/app-prod-profile.apk'
RELEASE_APK = APP / 'build/app/outputs/flutter-apk/app-prod-release.apk'


def use_flavor(flavor: str) -> None:
    global PKG, ACTIVITY, PROFILE_APK, RELEASE_APK
    PKG = 'vn.wholewell.app' + ('.dev' if flavor == 'dev' else '')
    ACTIVITY = f'{PKG}/vn.wholewell.app.MainActivity'
    PROFILE_APK = APP / f'build/app/outputs/flutter-apk/app-{flavor}-profile.apk'
    RELEASE_APK = APP / f'build/app/outputs/flutter-apk/app-{flavor}-release.apk'


def run(cmd: list[str], check: bool = True, timeout: int = 600, cwd: Path | None = None) -> str:
    res = subprocess.run(
        cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout, cwd=cwd
    )
    if check and res.returncode != 0:
        sys.exit(f'Lỗi: {" ".join(cmd)}\n{res.stdout}\n{res.stderr}')
    return res.stdout + res.stderr


class Adb:
    def __init__(self, adb: str, serial: str | None):
        self.base = [adb] + (['-s', serial] if serial else [])

    def __call__(self, *args: str, check: bool = True, timeout: int = 120) -> str:
        return run(self.base + list(args), check=check, timeout=timeout)

    def shell(self, cmd: str, check: bool = True) -> str:
        return self(*['shell', cmd], check=check)


def wait_until(what: str, check, timeout: float = 20.0, interval: float = 0.3):
    """Gọi [check] tới khi trả giá trị khác None/False; quá [timeout] giây thì dừng đo và báo [what]."""
    deadline = time.monotonic() + timeout
    while True:
        value = check()
        if value:
            return value
        if time.monotonic() > deadline:
            sys.exit(f'Quá {timeout:.0f} s chờ {what}, dừng đo.')
        time.sleep(interval)


def force_stop(adb: Adb) -> None:
    adb.shell(f'am force-stop {PKG}')
    wait_until('app tắt hẳn', lambda: not adb.shell(f'pidof {PKG}', check=False).strip())


def wait_log(adb: Adb, pattern: str, what: str, timeout: float = 20.0) -> str:
    """Chờ logcat (từ lần xóa gần nhất) có dòng khớp [pattern]; trả cả log."""
    def check():
        log = adb('logcat', '-d', '-v', 'time', check=False)
        return log if re.search(pattern, log) else None
    return wait_until(what, check, timeout=timeout)


def _logged_frames(adb: Adb) -> list[dict]:
    return parse_perf(adb('logcat', '-d', '-v', 'time', check=False))['frames']


def in_front(adb: Adb) -> bool:
    return PKG in adb.shell('dumpsys window | grep mCurrentFocus', check=False)


def to_background(adb: Adb) -> list[dict]:
    """Vào nền, chờ app in thêm một nhóm khung hình (`WW_PERF frames` in lúc vào nền, rồi app xóa danh sách) và trả các
    nhóm trong log, nhóm mới nhất ở cuối. Đếm số nhóm trước khi bấm, không dựa vào `logcat -c` (dòng cũ có thể còn)."""
    before = len(_logged_frames(adb))
    adb.shell('input keyevent KEYCODE_HOME')

    def check():
        frames = _logged_frames(adb)
        return frames if len(frames) > before else None

    return wait_until('khung hình lúc vào nền', check)


def bring_to_front(adb: Adb) -> None:
    adb.shell(f'am start -n {ACTIVITY}')
    wait_until('app lên trước', lambda: in_front(adb))


def _ts(line: str) -> float:
    # logcat -v time: "11-29 01:06:23.817 I/..."
    m = re.match(r'\d\d-\d\d (\d\d):(\d\d):(\d\d)\.(\d{3})', line)
    if not m:
        raise ValueError(line)
    h, mi, se, ms = (int(x) for x in m.groups())
    return ((h * 60 + mi) * 60 + se) * 1000 + ms


def parse_to_today(log: str) -> int | None:
    """Từ lần tạo tiến trình gần nhất trước mốc `today_ready` tới mốc đó; None khi thiếu mốc hoặc thứ tự sai (logcat
    còn sót dòng của lần trước: trước đây lấy dòng `Start proc` đầu tiên nên có lần ra số âm)."""
    start = None
    for ln in log.splitlines():
        if 'Start proc' in ln and f':{PKG}/' in ln:
            start = ln
        elif 'WW_PERF mark today_ready' in ln:
            if start is None:
                return None
            ms = int(_ts(ln) - _ts(start))
            return ms if ms >= 0 else None
    return None


def parse_perf(log: str) -> dict:
    marks = {m[0]: int(m[1]) for m in re.findall(r'WW_PERF mark (\w+) (\d+)', log)}
    steps = {m[0]: int(m[1]) for m in re.findall(r'WW_PERF step (\w+) (\d+)', log)}
    frames = [
        {'label': m[0], **{k: int(v) for k, v in re.findall(r'(\w+)=(\d+)', m[1])}}
        for m in re.findall(r'WW_PERF frames (\w+) (.+)', log)
    ]
    return {'marks': marks, 'steps': steps, 'frames': frames}


def summary(values: list[int]) -> dict:
    if not values:
        return {}
    v = sorted(values)
    return {
        'n': len(v),
        'min': v[0],
        'median': statistics.median(v),
        'p90': v[min(len(v) - 1, round((len(v) - 1) * 0.9))],
        'max': v[-1],
    }


def cold_start(adb: Adb, runs: int) -> dict:
    total, to_today, steps_all, marks_all, lag_max, lag_blocked = [], [], {}, {}, [], []
    for i in range(runs):
        force_stop(adb)
        adb('logcat', '-c')
        out = adb.shell(f'am start -W -n {ACTIVITY}')
        m = re.search(r'TotalTime: (\d+)', out)
        if m:
            total.append(int(m.group(1)))
        tt = None
        log = ''
        for _ in range(30):  # chờ tối đa ~15 s cho mốc Hôm nay và bước thư viện DSLD
            time.sleep(0.5)
            log = adb('logcat', '-d', '-v', 'time', check=False)
            tt = parse_to_today(log)
            if tt is not None and 'WW_PERF uilag' in log:
                break
        if tt is not None:
            to_today.append(tt)
        perf = parse_perf(log)
        lag = re.search(r'WW_PERF uilag max=(\d+) blocked_over50=(\d+)', log)
        if lag:
            lag_max.append(int(lag.group(1)))
            lag_blocked.append(int(lag.group(2)))
        for k, v in perf['steps'].items():
            steps_all.setdefault(k, []).append(v)
        for k, v in perf['marks'].items():
            marks_all.setdefault(k, []).append(v)
        print(f'  lần {i + 1}: TotalTime={total[-1] if m else "?"} ms, tới Hôm nay={tt} ms, '
              f'trễ giao diện tối đa={lag.group(1) if lag else "?"} ms, bước={perf["steps"]}')
    return {
        'total_time_ms': summary(total),
        'to_today_ms': summary(to_today),
        'ui_lag_max_ms': summary(lag_max),
        'ui_blocked_over_50ms_total_ms': summary(lag_blocked),
        'steps_ms': {k: summary(v) for k, v in steps_all.items()},
        'marks_ms': {k: summary(v) for k, v in marks_all.items()},
        'raw': {'total_time_ms': total, 'to_today_ms': to_today, 'ui_lag_max_ms': lag_max},
    }


def startup_frames(adb: Adb) -> dict:
    """Khởi động nguội, chờ 5 s (thư viện DSLD chuẩn bị xong), vào nền: khung hình của 5 s đầu."""
    force_stop(adb)
    adb('logcat', '-c')
    adb.shell(f'am start -W -n {ACTIVITY}')
    wait_log(adb, r'WW_PERF mark today_ready', 'màn Hôm nay')
    # Giữ đủ 5 s từ lúc mở: khung hình lúc thư viện DSLD chuẩn bị (cùng khoảng đo với số cũ trong docs/perf/).
    time.sleep(5.0)
    frames = to_background(adb)
    return frames[-1] if frames else {}


def scroll_today(adb: Adb, swipes: int = 8) -> dict:
    size = re.search(r'(\d+)x(\d+)', adb.shell('wm size'))
    w, h = (int(size.group(1)), int(size.group(2))) if size else (1080, 2340)
    x = w // 2
    y_top, y_bottom = int(h * 0.3), int(h * 0.75)
    # App đang mở sau lần đo cuối: vào nền để xóa khung hình lúc khởi động, rồi quay lại.
    # Lần đo trước để app ở nền (đã in và xóa khung hình); còn ở trước thì vào nền để bỏ khung hình cũ.
    if in_front(adb):
        to_background(adb)
    bring_to_front(adb)
    for i in range(swipes):
        if i % 2 == 0:
            adb.shell(f'input swipe {x} {y_bottom} {x} {y_top} 250')
        else:
            adb.shell(f'input swipe {x} {y_top} {x} {y_bottom} 250')
        time.sleep(0.6)  # nhịp vuốt (được đo)
    frames = to_background(adb)
    return frames[-1] if frames else {}


def _ui_center(
    adb: Adb, *, text: str | None = None, hint: str | None = None, prefix: str | None = None
) -> tuple[int, int] | None:
    """Tâm của nút có chữ (hoặc mô tả) đúng bằng [text] hay bắt đầu bằng [prefix], hoặc ô nhập có gợi ý [hint], theo
    `uiautomator dump`.

    Android 11 trở về trước không ghi thuộc tính `hint` trong bản dump: khi không ô nào có gợi ý, lấy ô nhập đầu tiên.
    """
    adb.shell('uiautomator dump /sdcard/ww_perf_ui.xml', check=False)
    xml = adb.shell('cat /sdcard/ww_perf_ui.xml', check=False)
    first_edit = None
    for node in re.findall(r'<node [^>]*>', xml):
        attrs = dict(re.findall(r'([\w-]+)="([^"]*)"', node))
        b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', attrs.get('bounds', ''))
        if not b:
            continue
        x1, y1, x2, y2 = map(int, b.groups())
        center = (x1 + x2) // 2, (y1 + y2) // 2
        labels = (attrs.get('text') or '', attrs.get('content-desc') or '')
        if (
            (text is not None and text in labels)
            or (prefix is not None and any(lab.startswith(prefix) for lab in labels))
            or (hint is not None and attrs.get('hint') == hint)
        ):
            return center
        if hint is not None and first_edit is None and attrs.get('class') == 'android.widget.EditText':
            first_edit = center
    return first_edit


def _tap(adb: Adb, what: str, **kw: str) -> None:
    """Chờ [what] hiện trên màn (theo chữ hoặc nhãn trợ năng) rồi chạm."""
    pos = wait_until(what, lambda: _ui_center(adb, **kw), timeout=15.0, interval=0.5)
    adb.shell(f'input tap {pos[0]} {pos[1]}')


def _has_focused_edit(adb: Adb) -> bool:
    adb.shell('uiautomator dump /sdcard/ww_perf_ui.xml', check=False)
    xml = adb.shell('cat /sdcard/ww_perf_ui.xml', check=False)
    return any(
        'class="android.widget.EditText"' in n and 'focused="true"' in n for n in re.findall(r'<node [^>]*>', xml)
    )


SEARCH_TYPED = 'ca kho to sua chua'
SEARCH_RETYPED = 'pho bo'


def type_search(adb: Adb, rounds: int) -> dict:
    """Gõ từng chữ trong ô tìm của màn Ghi món, xóa bớt rồi gõ tiếp: khung hình lúc gõ (chỉ đọc, không ghi gì)."""
    per_round = []
    for _ in range(rounds):
        force_stop(adb)
        adb('logcat', '-c')
        adb.shell(f'am start -W -n {ACTIVITY}')
        wait_log(adb, r'WW_PERF step dsld_library ', 'thư viện DSLD chuẩn bị xong', timeout=30.0)
        # Nút tròn "+" của màn Hôm nay: nhãn trợ năng (tooltip) là "Ghi".
        _tap(adb, 'nút Ghi', text='Ghi')
        _tap(adb, 'mục Món ăn', text='Món ăn')
        # Ô tìm tại chỗ (từ PR #318) là ô nhập có gợi ý "Tìm món"; bản cũ là nút "Tìm món" mở màn tìm. Nhận cả hai để
        # đo được bản cũ khi so sánh.
        wait_until('màn Ghi món', lambda: _ui_center(adb, text='Tìm món', hint='Tìm món'), timeout=15.0, interval=0.5)
        # Vào nền để xóa khung hình lúc khởi động và chuyển màn, rồi quay lại màn Ghi món.
        to_background(adb)
        bring_to_front(adb)
        _tap(adb, 'ô Tìm món', text='Tìm món', hint='Tìm món')
        wait_until('ô tìm món nhận chữ', lambda: _has_focused_edit(adb), timeout=10.0, interval=0.5)
        for ch in SEARCH_TYPED:
            adb.shell(f'input text {"%s" if ch == " " else ch}')
        time.sleep(0.8)  # nghỉ giữa hai lượt gõ (được đo)
        for _ in range(len('sua chua')):
            adb.shell('input keyevent KEYCODE_DEL')
        for ch in SEARCH_RETYPED:
            adb.shell(f'input text {"%s" if ch == " " else ch}')
        time.sleep(1.5)  # chờ kết quả tìm của chữ cuối vẽ xong (được đo)
        frames = to_background(adb)
        if frames:
            per_round.append(frames[-1])
            print(f'  lượt {len(per_round)}: {frames[-1]}')
    keys = ['n', 'build_p50', 'build_p90', 'build_p99', 'raster_p50', 'raster_p90', 'raster_p99']
    return {
        'rounds': per_round,
        'median': {k: statistics.median(r[k] for r in per_round) for k in keys} if per_round else {},
    }


PERF_SEED = 'integration_test/perf/perf_seed_flow.dart'
WATER_QUICK = 'Thêm 50 mililit nước'  # nhãn trợ năng của nút "+50 ml" ở thẻ Nước (waterQuickAddSemantics)
DOSE_TAKEN = 'Đã uống'  # nút ở thẻ lần uống kế tiếp: "Đã uống" hoặc "Đã uống cả N"
FRAME_KEYS = ['n', 'build_p50', 'build_p90', 'build_p99', 'raster_p50', 'raster_p90', 'raster_p99']


def is_emulator(adb: Adb) -> bool:
    return adb.shell('getprop ro.kernel.qemu').strip() == '1' or adb.shell('getprop ro.boot.qemu').strip() == '1'


def seed_write_data(flutter: str, serial: str, rounds: int) -> None:
    """Đưa nhật ký bản dev tới Hôm nay và thêm [rounds] lịch đã tới giờ (perf_seed_flow.dart)."""
    out = run(
        [flutter, 'test', PERF_SEED, '--flavor', 'dev', '--no-uninstall', '-d', serial,
         f'--dart-define=WW_PERF_SLOTS={rounds}'],
        check=False, timeout=1800, cwd=APP,
    )
    if f'WW_FLOW perf_slots={rounds}' not in out:
        sys.exit(f'Không tạo được dữ liệu đo khi ghi:\n{out[-3000:]}')


def _on_screen(adb: Adb, what: str, **kw: str) -> tuple[int, int]:
    """Chờ [what] hiện; nằm ngoài khung nhìn (Hôm nay dài hơn màn) thì dừng, vì chạm vào đó không ăn."""
    pos = wait_until(what, lambda: _ui_center(adb, **kw), timeout=15.0, interval=0.5)
    size = re.search(r'(\d+)x(\d+)', adb.shell('wm size'))
    if size and not 0 < pos[1] < int(size.group(2)):
        sys.exit(f'{what} nằm ngoài màn (y={pos[1]}), dừng đo.')
    return pos


def write_today(adb: Adb, rounds: int) -> dict:
    """Mỗi lượt: ba lần "+50 ml" rồi một lần "Đã uống" ở Hôm nay; khung hình của từng việc (vào nền để in rồi xóa).
    Tìm vị trí nút trước khi xóa khung hình, để lần `uiautomator dump` không lẫn vào số đo."""
    water, dose = [], []
    force_stop(adb)
    adb('logcat', '-c')
    adb.shell(f'am start -W -n {ACTIVITY}')
    wait_log(adb, r'WW_PERF mark today_ready', 'màn Hôm nay')
    for i in range(rounds):
        pos = _on_screen(adb, 'nút +50 ml', text=WATER_QUICK)
        to_background(adb)
        bring_to_front(adb)
        for _ in range(3):
            adb.shell(f'input tap {pos[0]} {pos[1]}')
            time.sleep(0.8)  # nhịp chạm (được đo)
        frames = to_background(adb)
        if frames:
            water.append(frames[-1])
        bring_to_front(adb)
        pos = _on_screen(adb, 'nút Đã uống', prefix=DOSE_TAKEN)
        to_background(adb)
        bring_to_front(adb)
        adb.shell(f'input tap {pos[0]} {pos[1]}')
        time.sleep(1.5)  # chờ ghi xong và thẻ chuyển sang lần kế tiếp (được đo)
        frames = to_background(adb)
        if frames:
            dose.append(frames[-1])
        print(f'  lượt {i + 1}: nước {water[-1] if water else "?"}; đã uống {dose[-1] if dose else "?"}')
        bring_to_front(adb)
    to_background(adb)

    def median(rows: list[dict]) -> dict:
        return {k: statistics.median(r[k] for r in rows) for k in FRAME_KEYS} if rows else {}

    return {'water_rounds': water, 'dose_rounds': dose, 'water_median': median(water), 'dose_median': median(dose)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--flutter', default='flutter')
    ap.add_argument('--adb', default='adb')
    ap.add_argument('--device')
    ap.add_argument('--runs', type=int, default=10)
    ap.add_argument('--skip-build', action='store_true')
    ap.add_argument('--out')
    ap.add_argument('--flavor', choices=['dev', 'prod'], default='dev')
    ap.add_argument('--target-platform', choices=['android-arm64', 'android-x64'], default='android-arm64')
    ap.add_argument('--typing-rounds', type=int, default=3, help='số lượt đo gõ tìm món (0: bỏ qua)')
    ap.add_argument(
        '--write-rounds', type=int, default=0,
        help='số lượt đo ghi nước, bấm "Đã uống" ở Hôm nay (ghi vào nhật ký: chỉ máy ảo bản dev; 0: bỏ qua)',
    )
    args = ap.parse_args()
    abi = args.target_platform.removeprefix('android-')
    use_flavor(args.flavor)

    adb = Adb(args.adb, args.device)
    devices = adb('devices')
    if '\tdevice' not in devices:
        sys.exit('Không thấy máy Android nào qua adb.')
    emulator = is_emulator(adb)
    if args.write_rounds > 0:
        if args.flavor != 'dev' or not emulator or not args.device:
            sys.exit('--write-rounds ghi vào nhật ký: chỉ chạy trên máy ảo, bản dev, có --device. Dừng.')
        if not 1 <= args.write_rounds <= 20:
            sys.exit('--write-rounds từ 1 tới 20.')

    if not args.skip_build:
        print(f'Build APK profile {abi}...')
        run(
            [args.flutter, 'build', 'apk', '--profile', '--flavor', args.flavor, '--target-platform', args.target_platform],
            timeout=1800,
            cwd=APP,
        )
    if args.write_rounds > 0:
        print(f'Tạo dữ liệu đo khi ghi ({args.write_rounds} lịch đã tới giờ) bằng bản test...')
        seed_write_data(args.flutter, args.device, args.write_rounds)
    print('Cài đè (adb install -r, giữ dữ liệu)...')
    # Chỉ cài cho user 0: máy có thể có user phụ (Dual Messenger, Secure Folder) mà không nên cài vào.
    out = adb('install', '-r', '--user', '0', str(PROFILE_APK), check=False, timeout=600)
    if 'Success' not in out:
        sys.exit(f'Cài đè không được, dừng (KHÔNG gỡ app):\n{out}')

    model = adb.shell('getprop ro.product.model').strip()
    sdk = adb.shell('getprop ro.build.version.sdk').strip()
    branch = run(['git', '-C', str(ROOT), 'rev-parse', '--abbrev-ref', 'HEAD']).strip()
    sha = run(['git', '-C', str(ROOT), 'rev-parse', '--short', 'HEAD']).strip()

    print(f'Khởi động nguội x{args.runs} trên {model} (API {sdk})...')
    cold = cold_start(adb, args.runs)
    print('Khung hình 5 s đầu sau khởi động...')
    startup = startup_frames(adb)
    print('Cuộn màn Hôm nay...')
    scroll = scroll_today(adb)
    typing = {}
    if args.typing_rounds > 0:
        print(f'Gõ tìm món x{args.typing_rounds}...')
        typing = type_search(adb, args.typing_rounds)
    writes = {}
    if args.write_rounds > 0:
        print(f'Ghi ở Hôm nay x{args.write_rounds}...')
        writes = write_today(adb, args.write_rounds)

    result = {
        'date': dt.date.today().isoformat(),
        'branch': branch,
        'commit': sha,
        'device': {'model': model, 'sdk': sdk, 'emulator': emulator},
        'build': f'profile {abi}, flavor {args.flavor}',
        'cold_start': cold,
        'startup_5s_frames_us': startup,
        'scroll_today_frames_us': scroll,
        'type_search_frames_us': typing,
        'write_today_frames_us': writes,
        'apk_bytes': {
            f'profile_{abi}': PROFILE_APK.stat().st_size if PROFILE_APK.exists() else None,
            'release_arm64': RELEASE_APK.stat().st_size if RELEASE_APK.exists() else None,
        },
    }
    out_path = Path(args.out).resolve() if args.out else ROOT / 'docs/perf' / f'{result["date"]}-{branch.replace("/", "_")}.json'
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Đã ghi {out_path}')
    print(json.dumps({'total_time_ms': cold['total_time_ms'], 'to_today_ms': cold['to_today_ms'],
                      'ui_lag_max_ms': cold['ui_lag_max_ms'],
                      'steps_ms': cold['steps_ms'], 'startup_5s': startup, 'scroll': scroll,
                      'typing': typing.get('median'), 'water': writes.get('water_median'),
                      'dose': writes.get('dose_median')}, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
