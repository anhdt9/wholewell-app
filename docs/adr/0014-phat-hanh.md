# ADR 0014: Phát hành

Trạng thái: Đã duyệt (28/11/2026). Nguồn: [refactor-plan.md](../refactor-plan.md), mục 2, dòng 14.

## Quyết định

Ký bằng keystore lấy từ CI secrets; `--obfuscate --split-debug-info`, lưu symbol vào artifact

## Không chọn

Ký bằng khóa debug

## Lý do và hệ quả

Play chấp nhận; đọc được stack trace từ Play Console. Đổi khóa ký thì phải thêm Android OAuth client cho SHA-1 mới, nếu không đăng nhập Drive lỗi (PR 0f)

## Thực hiện

PR 0f; chủ dự án tạo keystore và các Android OAuth client (plan, mục 7.4).

## Kiến trúc CPU (ghi thêm 08/12/2026, rà soát Flutter mục 9; chờ chủ dự án quyết)

- **Hiện trạng:** `build.gradle.kts` chỉ đóng gói `arm64-v8a` (`abiFilters`), `release.yml` kiểm ngân sách kích thước của APK prod arm64. Đặt từ khi thử trên Galaxy S24 Ultra để build nhanh, APK nhẹ.
- **Hệ quả:** máy chỉ chạy 32 bit (`armeabi-v7a`, nhiều máy Android Go giá rẻ) không cài được. Play Console sẽ báo các máy này "không tương thích".
- **Hai hướng:** (1) giữ arm64, ghi rõ máy 32 bit ngoài phạm vi MVP; (2) thêm `armeabi-v7a` khi phát hành bằng App Bundle (Play chia APK theo ABI, người dùng chỉ tải phần của máy mình; kích thước tải về của máy arm64 không đổi), cần chạy thử trên một máy 32 bit (SQLite3MultipleCiphers, ML Kit, AICore không có trên máy 32 bit).
- **Lỗi trong nhật ký lỗi trên máy:** bản phát hành build với `--obfuscate`, nên khung ngăn xếp trong tệp log (rà soát Flutter mục 1) cần symbol trong artifact của bản đó để đọc (`flutter symbolize`).
