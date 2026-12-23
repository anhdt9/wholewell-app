#!/usr/bin/env bash
# Kiểm tools/device_flows.sh bằng adb và flutter giả (kiểm toán S24 22/12/2026, mục 3):
#   - đích không phải máy ảo (máy thật, máy qua mạng, mất kết nối, nhiều thiết bị mà chưa chọn) thì dừng, chỉ có lệnh
#     đọc (get-serialno, get-state, getprop), không lệnh đổi trạng thái nào;
#   - máy ảo Android cũ thì bỏ qua mà không đụng khóa màn hình;
#   - lỗi giữa chừng trước khi đặt mã PIN thì không gỡ khóa; mọi lệnh tới thiết bị đều ghi rõ đích là máy ảo.
# Chạy từ bất kỳ đâu: bash tools/ci/device_flows_guard_test.sh
# Kịch bản khác cùng cách chọn đích: DEVICE_FLOWS_SCRIPT=tools/device_lock_flows.sh OLD_API_SKIPS=0 (kịch bản không bỏ
# qua máy ảo Android cũ).
set -euo pipefail
export MSYS_NO_PATHCONV=1

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCRIPT=${DEVICE_FLOWS_SCRIPT:-$ROOT/tools/device_flows.sh}
[[ "$SCRIPT" == /* ]] || SCRIPT=$ROOT/$SCRIPT
OLD_API_SKIPS=${OLD_API_SKIPS:-1}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# adb giả: ghi từng lệnh vào $FAKE_LOG; thiết bị trong $FAKE_DEVICES ("serial=trạng thái" cách nhau bởi dấu cách),
# chọn đích như adb thật (-s, ANDROID_SERIAL, hoặc thiết bị duy nhất); máy ảo là serial emulator-*.
cat >"$WORK/adb" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$FAKE_LOG"
target=${ANDROID_SERIAL:-}
if [ "${1:-}" = -s ]; then target=$2; shift 2; fi
read -r -a devs <<<"${FAKE_DEVICES:-}"
state_of() {
  local d
  for d in "${devs[@]}"; do
    if [ "${d%%=*}" = "$1" ]; then echo "${d#*=}"; return 0; fi
  done
  return 1
}
case "${1:-}" in
  devices) echo "List of devices attached"; for d in "${devs[@]}"; do printf '%s\t%s\n' "${d%%=*}" "${d#*=}"; done; exit 0 ;;
  reconnect | start-server) exit 0 ;;
esac
if [ -z "$target" ]; then
  case ${#devs[@]} in
    0) echo "error: no devices/emulators found" >&2; exit 1 ;;
    1) target=${devs[0]%%=*} ;;
    *) echo "error: more than one device/emulator" >&2; exit 1 ;;
  esac
fi
st=$(state_of "$target") || { echo "error: device '$target' not found" >&2; exit 1; }
case "$1" in
  get-serialno) echo "$target"; exit 0 ;;
  get-state)
    if [ "$st" = device ]; then echo device; exit 0; fi
    echo "error: device $st" >&2; exit 1 ;;
esac
if [ "$st" != device ]; then echo "error: device $st" >&2; exit 1; fi
if [ "$1" = shell ]; then
  shift
  case "$*" in
    "getprop ro.build.version.sdk") echo "${FAKE_API:-35}" ;;
    "getprop ro.boot.qemu" | "getprop ro.kernel.qemu") if [[ "$target" == emulator-* ]]; then echo 1; else echo; fi ;;
    "getprop sys.boot_completed") echo 1 ;;
  esac
fi
exit 0
EOF
# flutter giả: dựng bản dev hỏng, như lỗi giữa chừng trước khi đặt mã PIN.
cat >"$WORK/flutter" <<'EOF'
#!/usr/bin/env bash
echo "flutter $*" >>"$FAKE_LOG"
exit 1
EOF
chmod +x "$WORK/adb" "$WORK/flutter"

failures=0
fail_case() {
  echo "  SAI: $*" >&2
  failures=$((failures + 1))
}

# run_case <tên> <mã thoát mong đợi: 0 | khác 0> <FAKE_DEVICES> [ANDROID_SERIAL] [FAKE_API]
run_case() {
  local name=$1 want=$2 devices=$3 serial=${4:-} api=${5:-35}
  local dir="$WORK/case$RANDOM"
  mkdir -p "$dir"
  LOG="$dir/adb.log"
  : >"$LOG"
  local code=0
  (
    cd "$dir"
    env -u ANDROID_SERIAL -u CI FAKE_LOG="$LOG" FAKE_DEVICES="$devices" FAKE_API="$api" ADB="$WORK/adb" \
      FLUTTER="$WORK/flutter" ${serial:+ANDROID_SERIAL="$serial"} bash "$SCRIPT" >"$dir/out.log" 2>&1
  ) || code=$?
  echo "- $name (mã thoát $code)"
  if [ "$want" = 0 ] && [ "$code" != 0 ]; then fail_case "mong đợi thoát 0"; fi
  if [ "$want" != 0 ] && [ "$code" = 0 ]; then fail_case "mong đợi dừng với lỗi"; fi
}

# Đích bị từ chối: chỉ có lệnh đọc.
expect_read_only() {
  local bad
  bad=$(grep -Ev '^(-s [^ ]+ )?(get-serialno|get-state|devices|shell getprop [a-z0-9_.]+)$' "$LOG" || true)
  [ -z "$bad" ] || fail_case "có lệnh đổi trạng thái: $(echo "$bad" | tr '\n' ';')"
}

# Mọi lệnh tới thiết bị ghi rõ đích [1] (trừ get-serialno khi chưa chọn đích, devices).
expect_only_target() {
  local bad
  bad=$(grep -Ev "^(-s $1 .*|get-serialno|devices|flutter .*)$" "$LOG" || true)
  [ -z "$bad" ] || fail_case "lệnh không ghi rõ đích $1: $(echo "$bad" | tr '\n' ';')"
  if grep -E -- '-d [^ ]+' "$LOG" | grep -Ev -- "-d $1( |$)" >/dev/null; then fail_case "flutter chạy trên đích khác $1"; fi
}

expect_no_lock_change() {
  if grep -E 'locksettings' "$LOG" >/dev/null; then fail_case "có lệnh khóa màn hình: $(grep -E 'locksettings' "$LOG" | tr '\n' ';')"; fi
}

run_case "máy thật nối USB" 1 "R5CX4294SFK=device"
expect_read_only
run_case "máy thật qua gỡ lỗi không dây" 1 "adb-R5CX4294SFK-AbCdEf._adb-tls-connect._tcp=device"
expect_read_only
run_case "máy qua mạng (adb connect)" 1 "192.168.1.4:5555=device"
expect_read_only
run_case "không có thiết bị" 1 ""
expect_read_only
run_case "máy ảo mất kết nối" 1 "emulator-5554=offline"
expect_read_only
run_case "máy ảo và máy thật, chưa chọn đích" 1 "emulator-5554=device R5CX4294SFK=device"
expect_read_only
run_case "máy ảo và máy thật, chọn máy thật" 1 "emulator-5554=device R5CX4294SFK=device" R5CX4294SFK
expect_read_only
run_case "chọn máy ảo không còn nối" 1 "R5CX4294SFK=device" emulator-5556
expect_read_only

if [ "$OLD_API_SKIPS" = 1 ]; then
  run_case "máy ảo Android 11 (bỏ qua kịch bản)" 0 "emulator-5554=device R5CX4294SFK=device" emulator-5554 30
  expect_only_target emulator-5554
  expect_no_lock_change
fi
run_case "máy ảo Android 15, dựng bản dev lỗi trước khi đặt mã PIN" 1 "emulator-5554=device R5CX4294SFK=device" \
  emulator-5554 35
expect_only_target emulator-5554
expect_no_lock_change
grep -q 'flutter build apk' "$LOG" || fail_case "chưa tới bước dựng bản dev"

if [ "$failures" -gt 0 ]; then
  echo "device_flows_guard_test ($(basename "$SCRIPT")): $failures lỗi" >&2
  exit 1
fi
echo "device_flows_guard_test ($(basename "$SCRIPT")): qua"
