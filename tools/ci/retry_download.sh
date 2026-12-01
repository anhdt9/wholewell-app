#!/usr/bin/env bash
# Chạy lệnh test; nếu hỏng vì build hook của package sqlite3 không tải được thư viện dựng sẵn từ GitHub Releases
# (lỗi tạm phía GitHub, vd. "Unexpected response code: 618 jwt:expired") thì thử lại, tối đa 3 lần.
# Lỗi khác (test hỏng, analyze hỏng) trả về ngay, không thử lại.
#
# Dùng trong CI: bash tools/ci/retry_download.sh dart test
set -o pipefail

log=$(mktemp)
status=1
for attempt in 1 2 3; do
  "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  if [ "$status" -eq 0 ]; then
    exit 0
  fi
  # Thông báo của package sqlite3 viết "attepted" (sai chính tả gốc); bắt cả hai cách viết.
  if ! grep -Eq "(attepted|attempted) to download" "$log"; then
    exit "$status"
  fi
  if [ "$attempt" -lt 3 ]; then
    wait_s=$((attempt * 20))
    echo "::warning::Tải thư viện SQLite dựng sẵn lỗi (lần $attempt), thử lại sau ${wait_s} giây"
    sleep "$wait_s"
  fi
done
exit "$status"
