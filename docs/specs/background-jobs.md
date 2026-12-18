# Đặc tả: Việc nền định kỳ

Trạng thái: Nháp
Thiết kế UX: không cần nếu chọn phương án đề xuất (không có màn mới)
Thứ tự MVP: giai đoạn sau theo [ADR 0016](../adr/0016-ghi-nen-tu-thong-bao.md) ("Việc chạy nền khác (`BackgroundJobs`) … cần quyết định riêng"); chủ dự án giao làm 18/12/2026

## Mục tiêu

Quyết định app có cần chạy việc định kỳ khi chưa mở hay không, và nếu có thì việc nào.

## Hiện trạng (đã rà code 18/12/2026)

Những việc thường cần việc nền định kỳ thì app đã làm bằng báo thức đặt trước, không cần chạy Dart định kỳ:

| Việc | Cách hiện nay |
|---|---|
| Nhắc uống bổ sung, uống nước, nhắc tập | Báo thức Android đặt theo lịch, tự đặt lại sau khi khởi động máy (`BOOT_COMPLETED`) |
| "Đã uống" trên thông báo | Engine nền chạy một lần mỗi lần bấm (ADR 0016) |
| Báo sắp hết | App tính sẵn ngày sắp hết theo lịch (`syncLowStock`), đặt báo thức tới ngày đó |
| Báo hộp tới tháng hết hạn | Tính sẵn (`syncExpiry`), báo 9 giờ sáng ngày 1 của tháng hết hạn |
| Tăng tuổi mỗi 12 tháng | Kiểm khi mở app |

## Các việc có thể thêm và đánh giá

| Việc | Lợi | Hại, rủi ro | Đề xuất |
|---|---|---|---|
| Tự sao lưu định kỳ (tệp hoặc Google Drive) | Không mất dữ liệu khi quên sao lưu | Phải lưu mật khẩu sao lưu trên máy để chạy không người, trái nguyên tắc "khóa chỉ người dùng giữ"; Drive cần mạng và token chạy nền | **Không làm.** Thay bằng nhắc trong app "Đã lâu chưa sao lưu" (cần đặc tả riêng nếu muốn) |
| Làm mới widget | Widget đúng giờ | Widget tự làm mới bằng báo thức không chính xác, không cần Dart (xem [home-widget](home-widget.md)) | Không cần việc nền |
| Tính lại ngày sắp hết khi người dùng không ghi | Ngày sắp hết sát thực tế hơn | Ngày đã tính theo lịch; không ghi thì cũng không có dữ liệu mới để tính lại | Không cần |
| Dọn tệp tạm | Gọn bộ nhớ | Tệp tạm của sao lưu, khôi phục đã dọn khi mở CSDL | Không cần |

## Đề xuất

**Không thêm việc nền định kỳ** ở bản này: không thêm `workmanager`, không thêm dịch vụ chạy nền. Giữ ADR 0016 nguyên văn ("chạy nền chỉ cho việc ghi từ thông báo"). Interface `BackgroundJobs` trong AGENTS.md vẫn để giai đoạn sau, khi có việc cụ thể cần nó.

## Tiêu chí đạt

- [ ] Chủ dự án chọn phương án ở câu 1. Nếu chọn "không thêm": cập nhật ADR 0016 và `docs/status.md` ghi đã rà và quyết không thêm; không có code.

## Ngoài phạm vi

- Đồng bộ nhiều máy, máy chủ.

## Câu hỏi còn mở

1. Đồng ý **không thêm việc nền định kỳ** (đề xuất)? Hay có việc cụ thể anh muốn chạy định kỳ mà bảng trên chưa có?
2. Có muốn đặc tả riêng cho dòng nhắc trong app "Đã {n} ngày chưa sao lưu" (chạy khi mở app, không chạy nền)?
