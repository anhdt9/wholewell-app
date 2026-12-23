#!/usr/bin/env bash
# Thử CSDL mã hóa khi trạng thái khóa màn hình của máy đổi (đặc tả encrypted-db, mục "Thử máy thật"):
#   A. Máy có mã PIN trước khi có dữ liệu:
#      A1. khởi động lại máy, mở app trước lần mở khóa đầu tiên (BFU), rồi mở khóa;
#      A2. đổi mã PIN; A3. xóa khóa màn hình; A4. khởi động lại khi không có khóa màn hình.
#   B. Máy không có khóa màn hình lúc tạo dữ liệu: B1. đọc ngay; B2. đặt mã PIN; B3. khởi động lại rồi mở khóa.
# Sau mỗi bước, `integration_test/device_flows/lock_state_flow.dart` đọc khóa, mở CSDL của app và in kết quả; cuối kịch
# bản in bảng kết quả. Bước kiểm thất bại khi dữ liệu mất, app tự tạo khóa mới, hoặc trạng thái không có màn riêng.
#
# CHỈ chạy trên máy ảo: kịch bản gỡ bản dev (mất dữ liệu bản dev), đặt, đổi, xóa mã PIN (1111, 2222) và khởi động lại
# máy. Không chạy trên máy thật. Chạy từ thư mục app/:  bash ../tools/device_lock_flows.sh   (biến ADB, FLUTTER nếu cần;
# đang nối nhiều thiết bị thì ANDROID_SERIAL=emulator-…).
set -euo pipefail
export MSYS_NO_PATHCONV=1

ADB=${ADB:-adb}
FLUTTER=${FLUTTER:-flutter}
PKG=vn.wholewell.app.dev
ACTIVITY=vn.wholewell.app.MainActivity
BUILT=build/app/outputs/flutter-apk/app-dev-debug.apk
APK=build/device_flows/app-dev-real.apk
RESULTS=build/device_lock_flows_results.txt

log() { echo "== $(date +%H:%M:%S) $*"; }
fail() { echo "LỖI: $*" >&2; exit 1; }
SERIAL=
adb_() { "$ADB" -s "$SERIAL" "$@"; }
sh_() { adb_ shell "$@" | tr -d '\r'; }

wait_for() {
  local secs=$1; shift
  local end=$((SECONDS + secs))
  until "$@"; do
    [ "$SECONDS" -ge "$end" ] && return 1
    sleep 3
  done
}

booted() { [ "$(sh_ getprop sys.boot_completed 2>/dev/null)" = 1 ]; }
device_locked() { sh_ dumpsys trust | grep 'deviceLocked=1' >/dev/null; }
device_unlocked() { sh_ dumpsys trust | grep 'deviceLocked=0' >/dev/null; }
app_running() { [ -n "$(sh_ pidof "$PKG" || true)" ]; }
app_stopped() { ! app_running; }
# Bộ nhớ mã hóa theo thông tin đăng nhập của người dùng chính chưa mở (trước lần mở khóa đầu tiên).
user_locked() { sh_ dumpsys user | grep -E 'State: RUNNING_LOCKED' >/dev/null; }

record() { echo "$1" | tee -a "$RESULTS"; }

run_flow() {
  local flow=$1 label=$2 out=build/device_lock_flows_test.log
  for attempt in 1 2 3; do
    timeout 120 "$ADB" -s "$SERIAL" wait-for-device
    wait_for 120 booted || fail "máy ảo chưa khởi động xong"
    log "flutter test $flow ($label, lần $attempt)"
    if "$FLUTTER" test "integration_test/device_flows/$flow" --flavor dev --no-uninstall -d "$SERIAL" 2>&1 |
      tee "$out"; then
      [ "$flow" = lock_state_flow.dart ] &&
        record "$label: $(grep -o 'WW_FLOW [a-z]*=[A-Za-z]*' "$out" | sed 's/WW_FLOW //' | tr '\n' ' ')"
      return 0
    fi
    grep -E "Failed to start Dart Development Service|No supported devices found|Failed to load .*(Connecting to the VM Service timed out|Service connection disposed)" \
      "$out" >/dev/null || { record "$label: THẤT BẠI (xem $out)"; return 1; }
    sleep 10
  done
  record "$label: THẤT BẠI (không nạp được bài test)"
  return 1
}

install_dev() {
  log "cài bản dev thật"
  adb_ install -r -t "$APK" >/dev/null
}

# Mở app thật một lần rồi đóng, như người dùng vừa dùng xong.
open_then_close_app() {
  sh_ am start -W -n "$PKG/$ACTIVITY" >/dev/null
  sleep 8
  sh_ input keyevent KEYCODE_HOME
  sleep 2
  sh_ am kill "$PKG"
  wait_for 20 app_stopped || fail "tiến trình app chưa tắt"
}

wake() {
  sh_ svc power stayon true
  sh_ input keyevent KEYCODE_WAKEUP
  sleep 1
  sh_ wm dismiss-keyguard || true
  sleep 2
}

# Khóa máy rồi mở bằng [1] (rỗng: máy không có khóa màn hình).
lock_then_unlock() {
  sh_ svc power stayon false
  sh_ input keyevent KEYCODE_SLEEP
  sleep 3
  wake
  if [ -n "${1:-}" ]; then
    sh_ input text "$1"
    sh_ input keyevent KEYCODE_ENTER
  fi
  wait_for 30 device_unlocked || fail "chưa mở khóa được máy"
}

reboot_device() {
  log "khởi động lại máy ảo"
  adb_ reboot
  sleep 10
  timeout 300 "$ADB" -s "$SERIAL" wait-for-device
  wait_for 300 booted || fail "máy ảo chưa khởi động lại xong"
  sleep 10
}

# Khi máy vừa khởi động, chưa mở khóa lần nào: thử mở app, ghi lại app có chạy không, có lỗi crash không.
try_open_before_unlock() {
  local label=$1
  user_locked || fail "$label: bộ nhớ người dùng đã mở trước khi mở khóa (máy chưa có mã PIN?)"
  sh_ logcat -b crash -c || true
  local started
  started=$(sh_ am start -W -n "$PKG/$ACTIVITY" 2>&1 | grep -E '^(Status|Error|Warning)' | tr '\n' ' ' || true)
  sleep 8
  local running=không crash=không
  app_running && running=có
  sh_ logcat -b crash -d | grep -q "$PKG" && crash=có
  record "$label: mở app trước khi mở khóa: am start [$started] tiến trình chạy=$running crash=$crash"
  [ "$crash" = không ] || fail "$label: app crash trước khi mở khóa"
}

# --- Chọn đích: đúng một máy ảo (như tools/device_flows.sh). Tới hết bước này chỉ có lệnh đọc.
SERIAL=${ANDROID_SERIAL:-}
if [ -z "$SERIAL" ]; then
  SERIAL=$("$ADB" get-serialno 2>/dev/null | tr -d '\r') ||
    fail "không chọn được thiết bị: nối đúng một máy ảo, hoặc đặt ANDROID_SERIAL=emulator-…"
fi
[[ "$SERIAL" == emulator-* ]] || fail "chỉ chạy trên máy ảo (serial emulator-*), đích hiện tại: ${SERIAL:-không có}"
[ "$(adb_ get-state 2>/dev/null | tr -d '\r')" = device ] || fail "máy ảo $SERIAL chưa sẵn sàng (ngoại tuyến hay đã tắt)"
qemu=$(sh_ getprop ro.boot.qemu)
[ "$qemu" = 1 ] || qemu=$(sh_ getprop ro.kernel.qemu)
[ "$qemu" = 1 ] || fail "$SERIAL không báo là máy ảo (ro.boot.qemu, ro.kernel.qemu)"
export ANDROID_SERIAL=$SERIAL
log "đích: $SERIAL, Android API $(sh_ getprop ro.build.version.sdk)"

# Chỉ gỡ mã PIN do phiên này đặt; [PIN] là mã đang đặt.
PIN=
cleanup() {
  if [ -n "$PIN" ]; then sh_ locksettings clear --old "$PIN" >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT

set_pin() {
  if [ -n "$PIN" ]; then
    sh_ locksettings set-pin --old "$PIN" "$1" >/dev/null || fail "không đổi được mã PIN"
  else
    sh_ locksettings set-pin "$1" >/dev/null || fail "không đặt được mã PIN $1 (máy ảo đã có khóa màn hình? gỡ rồi chạy lại)"
  fi
  PIN=$1
}

clear_pin() {
  sh_ locksettings clear --old "$PIN" >/dev/null || fail "không xóa được mã PIN"
  PIN=
}

mkdir -p build "$(dirname "$APK")"
: >"$RESULTS"
sh_ settings put system screen_off_timeout 1800000
wake

log "dựng bản dev thật"
"$FLUTTER" build apk --debug --flavor dev --target-platform android-x64
cp "$BUILT" "$APK"

# --- A. Máy có mã PIN trước khi có dữ liệu ---
adb_ uninstall "$PKG" >/dev/null 2>&1 || true
set_pin 1111
run_flow seed_flow.dart "A0 tạo dữ liệu khi máy có mã PIN"
install_dev
open_then_close_app
run_flow lock_state_flow.dart "A0 đọc ngay"
reboot_device
try_open_before_unlock "A1"
wake
sh_ input text "$PIN"
sh_ input keyevent KEYCODE_ENTER
wait_for 30 device_unlocked || fail "A1: chưa mở khóa được máy"
run_flow lock_state_flow.dart "A1 khởi động lại, mở khóa"
set_pin 2222
lock_then_unlock "$PIN"
run_flow lock_state_flow.dart "A2 đổi mã PIN"
clear_pin
lock_then_unlock
run_flow lock_state_flow.dart "A3 xóa khóa màn hình"
reboot_device
wake
run_flow lock_state_flow.dart "A4 khởi động lại khi không có khóa màn hình"

# --- B. Máy không có khóa màn hình lúc tạo dữ liệu ---
adb_ uninstall "$PKG" >/dev/null 2>&1 || true
run_flow seed_flow.dart "B0 tạo dữ liệu khi máy không có khóa màn hình"
run_flow lock_state_flow.dart "B1 đọc ngay"
set_pin 1111
lock_then_unlock "$PIN"
run_flow lock_state_flow.dart "B2 đặt mã PIN"
reboot_device
try_open_before_unlock "B3"
wake
sh_ input text "$PIN"
sh_ input keyevent KEYCODE_ENTER
wait_for 30 device_unlocked || fail "B3: chưa mở khóa được máy"
run_flow lock_state_flow.dart "B3 khởi động lại, mở khóa"
clear_pin

adb_ uninstall "$PKG" >/dev/null 2>&1 || true
log "xong; kết quả:"
cat "$RESULTS"
