#!/usr/bin/env bash
# Test trên máy ảo cho hai luồng mà integration_test một mình không làm được (rà soát Flutter 08/12/2026, mục 6):
#   1. Bấm "Đã uống" trên thông báo khi app đã đóng (đặc tả notification-log-dose; Android 12 trở lên ghi ngay).
#   2. Chuông nhắc kêu khi máy đang khóa bằng mã PIN và app đã đóng: không đụng khóa CSDL; mở khóa rồi mở app thì dữ
#      liệu còn nguyên (đặc tả encrypted-db).
#
# Cách làm: bản test (integration_test/device_flows/*_flow.dart) tạo và kiểm nhật ký; bản dev thật (cùng gói, cùng khóa
# ký debug) đặt chuông và chạy phần ghi nền `reminderLogMain`, vì bản test không có điểm vào này. Cài đè qua lại giữ
# nguyên dữ liệu. Thông báo, khóa máy, tắt tiến trình điều khiển bằng adb.
#
# CHỈ chạy trên máy ảo: kịch bản gỡ bản dev (mất dữ liệu bản dev), đặt rồi xóa mã PIN 1111. Không chạy trên máy thật.
# Chạy từ thư mục app/:  bash ../tools/device_flows.sh   (biến ADB, FLUTTER, ANDROID_SERIAL nếu cần)
set -euo pipefail
export MSYS_NO_PATHCONV=1

ADB=${ADB:-adb}
FLUTTER=${FLUTTER:-flutter}
PKG=vn.wholewell.app.dev
ACTIVITY=vn.wholewell.app.MainActivity
PIN=1111
BUILT=build/app/outputs/flutter-apk/app-dev-debug.apk
# flutter test dựng bản test vào cùng tệp: chép bản dev thật ra chỗ riêng.
APK=build/device_flows/app-dev-real.apk
KEY_FILE=no_backup/wholewell_db_key.bin
# Windows: `python3` có thể là lối tắt Microsoft Store không chạy được, nên chọn bản chạy được thật.
PY=
for c in python3 python; do
  if command -v "$c" >/dev/null && "$c" -c '' 2>/dev/null; then PY=$(command -v "$c"); break; fi
done
[ -n "$PY" ] || { echo "LỖI: cần Python 3" >&2; exit 1; }

log() { echo "== $(date +%H:%M:%S) $*"; }
fail() { echo "LỖI: $*" >&2; exit 1; }
sh_() { "$ADB" shell "$@" | tr -d '\r'; }

# Chờ tới khi lệnh [2..] thành công, tối đa [1] giây.
wait_for() {
  local secs=$1; shift
  local end=$((SECONDS + secs))
  until "$@"; do
    [ "$SECONDS" -ge "$end" ] && return 1
    sleep 3
  done
}

serial_is_emulator() { [[ "$("$ADB" get-serialno | tr -d '\r')" == emulator-* ]]; }
app_running() { [ -n "$(sh_ pidof "$PKG" || true)" ]; }
app_stopped() { ! app_running; }
has_notification() { sh_ dumpsys notification --noredact | grep "pkg=$PKG" >/dev/null; }
no_notification() { ! has_notification; }
alarm_armed() { sh_ dumpsys alarm | grep "ACTION_REMINDER_TRIGGER" >/dev/null; }
device_locked() { sh_ dumpsys trust | grep 'deviceLocked=1' >/dev/null; }
device_unlocked() { sh_ dumpsys trust | grep 'deviceLocked=0' >/dev/null; }
app_resumed() { sh_ dumpsys activity activities | grep -E 'mResumedActivity|topResumedActivity' | grep "$PKG" >/dev/null; }
key_sum() { sh_ run-as "$PKG" md5sum "$KEY_FILE" | cut -d' ' -f1; }

# adb trên máy CI đôi khi mất máy ảo vài giây (flutter báo không khởi được DDS hay không thấy thiết bị): chờ thấy lại.
device_ready() {
  "$ADB" reconnect offline >/dev/null 2>&1 || true
  timeout 120 "$ADB" wait-for-device
  wait_for 120 booted
}
booted() { [ "$(sh_ getprop sys.boot_completed 2>/dev/null)" = 1 ]; }

run_flow() {
  local out=build/device_flows_test.log
  mkdir -p build
  for attempt in 1 2 3; do
    device_ready || fail "adb không thấy máy ảo"
    log "flutter test $1 (lần $attempt)"
    if "$FLUTTER" test "integration_test/device_flows/$1" --flavor dev --no-uninstall \
      ${ANDROID_SERIAL:+-d "$ANDROID_SERIAL"} 2>&1 | tee "$out"; then
      return 0
    fi
    # Chỉ thử lại khi lỗi xảy ra lúc nạp bài test (bài test chưa chạy nên dữ liệu chưa đổi).
    grep -E "Failed to start Dart Development Service|No supported devices found" "$out" >/dev/null || return 1
    sleep 10
  done
  return 1
}

install_dev() {
  log "cài bản dev thật"
  "$ADB" install -r -t "$APK" >/dev/null
  local api; api=$(sh_ getprop ro.build.version.sdk)
  [ "$api" -ge 33 ] && sh_ pm grant "$PKG" android.permission.POST_NOTIFICATIONS
  sh_ appops set "$PKG" SCHEDULE_EXACT_ALARM allow
}

# Mở app thật để app đặt chuông theo lịch (flutter test dừng app bằng force-stop, xóa chuông), rồi về màn chính và để
# Android tắt tiến trình như khi app chạy nền lâu.
open_then_close_app() {
  sh_ am start -W -n "$PKG/$ACTIVITY" >/dev/null
  wait_for 90 alarm_armed || fail "app chưa đặt chuông nhắc"
  sleep 5
  sh_ input keyevent KEYCODE_HOME
  sleep 2
  sh_ am kill "$PKG"
  wait_for 20 app_stopped || fail "tiến trình app chưa tắt"
}

tap_text() {
  sh_ uiautomator dump /sdcard/ww_ui.xml >/dev/null
  local xy
  xy=$("$ADB" exec-out cat /sdcard/ww_ui.xml | "$PY" -c '
import re, sys
want = sys.argv[1].casefold()
xml = sys.stdin.buffer.read().decode("utf-8")
for m in re.finditer(r"<node [^>]*>", xml):
    node = m.group(0)
    t = re.search(r" text=\"([^\"]*)\"", node)
    b = re.search(r" bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"", node)
    if t and b and t.group(1).casefold().startswith(want):
        x1, y1, x2, y2 = map(int, b.groups())
        print((x1 + x2) // 2, (y1 + y2) // 2)
        break
' "$1")
  [ -n "$xy" ] || return 1
  # shellcheck disable=SC2086
  sh_ input tap $xy
}

cleanup() {
  sh_ locksettings clear --old "$PIN" >/dev/null 2>&1 || true
  sh_ cmd statusbar collapse >/dev/null 2>&1 || true
}
trap cleanup EXIT

serial_is_emulator || fail "chỉ chạy trên máy ảo (serial emulator-*)"
API=$(sh_ getprop ro.build.version.sdk)
if [ "$API" -lt 31 ]; then
  log "Android API $API: nút \"Đã uống\" mở app (không ghi nền), bỏ qua kịch bản này"
  exit 0
fi
sh_ locksettings clear --old "$PIN" >/dev/null 2>&1 || true
sh_ settings put system screen_off_timeout 1800000
sh_ svc power stayon true
sh_ input keyevent KEYCODE_WAKEUP
sh_ wm dismiss-keyguard || true

log "dựng bản dev thật"
"$FLUTTER" build apk --debug --flavor dev --target-platform android-x64
mkdir -p "$(dirname "$APK")"
cp "$BUILT" "$APK"
"$ADB" uninstall "$PKG" >/dev/null 2>&1 || true

# --- Luồng 1: "Đã uống" khi app đã đóng ---
run_flow seed_flow.dart
install_dev
open_then_close_app
log "chờ thông báo nhắc"
wait_for 300 has_notification || fail "không thấy thông báo nhắc"
app_stopped || log "(tiến trình đã được Android dựng lại để hiện thông báo)"
sh_ cmd statusbar expand-notifications
sleep 2
wait_for 20 tap_text "Đã uống" || fail "không thấy nút \"Đã uống\" trên thông báo"
log "đã bấm \"Đã uống\""
wait_for 60 no_notification || fail "thông báo không đóng sau khi ghi"
sh_ cmd statusbar collapse
app_resumed && fail "app hiện lên sau khi bấm \"Đã uống\""
run_flow after_closed_app_flow.dart

# --- Luồng 2: chuông nhắc khi máy đang khóa ---
install_dev
open_then_close_app
before=$(key_sum)
sh_ locksettings set-pin "$PIN" >/dev/null
sh_ svc power stayon false
sh_ input keyevent KEYCODE_SLEEP
wait_for 20 device_locked || fail "máy chưa khóa"
log "máy đã khóa, chờ thông báo nhắc"
wait_for 300 has_notification || fail "không thấy thông báo nhắc khi máy khóa"
sleep 5
device_locked || fail "máy tự mở khóa trong lúc chờ"
[ "$(key_sum)" = "$before" ] || fail "tệp khóa CSDL đổi khi máy đang khóa"
log "mở khóa máy"
sh_ svc power stayon true
sh_ input keyevent KEYCODE_WAKEUP
sleep 1
sh_ wm dismiss-keyguard || true
sleep 2
sh_ input text "$PIN"
sh_ input keyevent KEYCODE_ENTER
wait_for 20 device_unlocked || fail "chưa mở khóa được máy"
[ "$(key_sum)" = "$before" ] || fail "tệp khóa CSDL đổi"
sh_ locksettings clear --old "$PIN" >/dev/null
run_flow after_unlock_flow.dart

"$ADB" uninstall "$PKG" >/dev/null 2>&1 || true
log "xong: cả hai luồng qua"
