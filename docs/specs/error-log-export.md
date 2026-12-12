# Đặc tả: Xuất nhật ký lỗi

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/error-log-export.md](../design/error-log-export.md)
Thứ tự MVP: [status.md](../status.md), bảng việc còn mở, dòng "Rà soát Flutter 08/12/2026", mục 1

## Mục tiêu

Người dùng lưu được nhật ký lỗi của app ra một tệp chữ, để tự gửi cho nhà phát triển khi app chạy sai. App đã ghi lỗi vào tệp trên máy từ mục 152 (`FileErrorLog`). Hiện chưa có cách lấy tệp đó ra nếu không có máy tính và adb.

## Người dùng và tình huống

- Người dùng gặp lỗi (một màn không hiện số, nút không phản hồi) và được nhờ gửi nhật ký. Họ mở Tôi → Quyền riêng tư → Xuất nhật ký lỗi, chọn chỗ lưu, rồi tự gửi tệp qua email hay Zalo.
- Chủ dự án dùng khi thử bản prod trên máy thật không cắm adb.

## Ràng buộc

- App không gửi gì đi: chỉ lưu tệp vào chỗ người dùng chọn qua hộp chọn tệp của hệ thống. Không có nút gửi, không có địa chỉ nhận.
- Không thêm SDK báo lỗi hay phân tích.
- Nhật ký chỉ chứa thứ `FileErrorLog` đã ghi: giờ, chỗ bắt, loại lỗi, khung ngăn xếp. Không có lời báo lỗi, tên chất, số lượng, hồ sơ. Xuất không thêm dữ liệu sức khỏe.
- Tệp không mã hóa (là chữ thường). Vì không chứa dữ liệu sức khỏe nên không cần hộp thoại cảnh báo như "Xuất dữ liệu".

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi CSDL. Đọc hai tệp đang có: `filesDir/logs/errors.log.1` (cũ hơn) rồi `errors.log`. Tổng tối đa khoảng 512 KB.
- **Tệp xuất:** `wholewell-nhat-ky-loi-YYYYMMDD-HHmm.txt`, `text/plain`, UTF-8. Đầu tệp có ba dòng:
  - phiên bản app (`0.1.0+1`) và bản (`prod`/`dev`);
  - phiên bản Android (`Android 15, API 35`);
  - giờ xuất.

  Sau một dòng trống là nội dung hai tệp log nối nhau. Không ghi tên máy, số máy, tài khoản.
- **Interface:**
  - `ErrorLogRepository` (mới, `data/repositories/`):
    - `Future<bool> hasEntries()`;
    - `Future<String?> export()`: trả đường dẫn hay tên chỗ đã lưu, `null` khi người dùng hủy.

    Repository dùng `FileErrorLog` (đọc tệp) và `BackupFileService.saveFile` có sẵn (hộp chọn tệp của hệ thống).
  - Phiên bản app và Android lấy qua kênh có sẵn của app (Pigeon) nếu đã có; chưa có thì thêm một hàm vào `app/pigeons/messages.dart`. Không thêm gói `package_info_plus`.
  - Bản giả `FakeErrorLogRepository` ở `app/testing/fakes/`.
  - `PrivacyViewModel` thêm `Command` `exportErrorLog`.
- **Luồng xử lý:**
  1. Người dùng chạm "Xuất nhật ký lỗi".
  2. Nhật ký trống: thông báo nhỏ "Chưa có lỗi nào được ghi." và không mở hộp chọn tệp.
  3. Có nội dung: mở hộp chọn chỗ lưu với tên gợi ý.
  4. Lưu xong: thông báo nhỏ "Đã lưu nhật ký lỗi." Người dùng hủy: không báo gì.
- **Lỗi và biên:**
  - Không đọc được tệp hoặc không ghi được: thông báo nhỏ "Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác."
  - Tệp log hỏng mã UTF-8: đọc với thay ký tự lỗi, không dừng.
  - Xuất không xóa nhật ký trên máy.
  - "Xóa toàn bộ dữ liệu" và "Rút đồng ý" xóa luôn hai tệp log. Nếu hiện nay chưa xóa thì sửa trong PR này.

## Tiêu chí đạt

- [ ] Tôi → Quyền riêng tư, nhóm "Dữ liệu của bạn" có dòng "Xuất nhật ký lỗi".
- [ ] Nhật ký trống: báo "Chưa có lỗi nào được ghi.", không mở hộp chọn tệp.
- [ ] Có nội dung: tệp lưu ra có ba dòng đầu (phiên bản app, Android, giờ xuất), rồi nội dung `errors.log.1` trước `errors.log`.
- [ ] Tệp xuất không chứa lời báo lỗi: test ghi một lỗi có lời báo chứa tên chất, xuất, kiểm tệp không có tên đó.
- [ ] Hủy hộp chọn: không báo gì. Lỗi ghi: báo lỗi, app không sập.
- [ ] Xóa toàn bộ dữ liệu: hai tệp log bị xóa.
- [ ] Màn 320 dp, chữ 200%: dòng mới không tràn; `pumpApp` kiểm trợ năng.

## Ngoài phạm vi

- Gửi nhật ký trong app (email, chia sẻ), tự gửi khi có lỗi.
- Xem nhật ký trong app.
- Ghi thêm loại thông tin mới vào nhật ký.
- Xuất nhật ký lỗi phía Kotlin (Android).

## Câu hỏi còn mở

- Có ghi phiên bản Android vào đầu tệp không? Có ích khi tìm lỗi theo đời máy; không định danh người dùng. Đề xuất: có.
