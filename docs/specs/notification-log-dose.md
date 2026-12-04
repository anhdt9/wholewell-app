# Đặc tả: "Đã uống" trên thông báo ghi ngay, không mở app

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/notification-log-dose.md](../design/notification-log-dose.md) (viết sau khi duyệt đặc tả)
Thứ tự MVP: mục 104 trong [docs/status.md](../status.md)

## Mục tiêu
Chạm "Đã uống" trên thông báo nhắc giờ thì lần uống được ghi ngay như "Ghi đã chọn", thông báo tự đóng, app không mở lên (chủ dự án yêu cầu 04/12/2026).

## Người dùng và tình huống
- Đang làm việc khác, thấy thông báo ở thanh thông báo hay màn hình khóa, chạm "Đã uống" một lần là xong.
- Muốn bỏ bớt loại hoặc đổi giờ uống: chạm thân thông báo hoặc "Mở app" như hiện nay.

## Ràng buộc
- Thay ràng buộc "Nút Đã uống mở app, không ghi trong nền" của [đặc tả lịch uống](schedule-reminders.md).
- Vẫn bắt mở khóa máy trước khi ghi: Android 12 trở lên đặt `setAuthenticationRequired` cho nút. Khóa CSDL giữ nguyên (Keystore `setUnlockedDeviceRequired`).
- Chữ trên thông báo và màn hình khóa không đổi (không thêm tên chất, liều lượng).
- Ghi bằng đúng đường ghi của app (repository và engine): khớp lịch, trừ kho, kiểm giới hạn an toàn. Phần Android không tự ghi CSDL.
- Không thêm thư viện ngoài, không dịch vụ chạy liên tục. Dữ liệu vẫn chỉ ở máy.

## Nguồn
Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật
- **Dữ liệu:** không đổi lược đồ CSDL.
- **Nút "Đã uống":** thành lệnh phát tới `ReminderReceiver` (không exported) thay vì mở `MainActivity`. Khung nhiều loại thì nhãn là "Đã uống cả {n}".
- **Chạy phần Dart:**
  - App đang có giao diện (đang mở hoặc ở nền): gửi lệnh sang app qua Pigeon, ghi bằng repository đang chạy nên màn đang mở tự cập nhật.
  - App đã tắt: Android mở một Flutter engine không giao diện, chạy điểm vào Dart riêng: mở CSDL, ghi, trả kết quả, đóng engine. Đây là phần "chạy nền" mà AGENTS.md đang để giai đoạn sau; ghi quyết định thành một ADR.
- **Use case mới** `LogReminderDosesUseCase`: lấy các lần chưa đánh dấu như bảng "Đến giờ uống" (lịch trên thông báo của hôm nay, không có thì của hôm qua; bảng và use case dùng chung phần này), ghi cả nhóm trong một giao dịch với giờ là lúc bấm (`recordScheduledDoses`, chưa chọn cách trừ hộp hết hạn). Kết quả: đã ghi (kèm có chất mới vượt giới hạn hay không), không còn gì để ghi, cần chọn cách trừ kho, hoặc lỗi.
- **Sau khi ghi:** đóng thông báo nhắc, báo phần Android các lịch đã đánh dấu hôm nay. Có chất mới vượt giới hạn an toàn thì gửi thông báo chung "Có thông tin mới cần xem trong WholeWell" như hiện nay.
- **Lỗi và biên:**
  - Chỉ còn hộp hết hạn: không ghi gì (cả nhóm); thay thông báo nhắc bằng thông báo mời mở app, chạm thì mở bảng "Đến giờ uống" và hỏi trừ hộp như hiện nay.
  - Không mở được CSDL, bộ nhớ đầy, ghi lỗi, hoặc quá 8 giây (Android giới hạn thời gian xử lý nền): thay bằng thông báo "Chưa ghi được lần uống. Chạm để ghi trong app." Không bao giờ đóng thông báo mà vừa không ghi vừa không báo.
  - Đã đánh dấu từ trước (trong app, hoặc bấm hai lần): chỉ đóng thông báo, không ghi thêm.
  - Hết kho: vẫn ghi như trong app.
  - Khung qua nửa đêm: ghi vào lịch của hôm qua, giờ uống là lúc bấm.
  - Android 9 tới 11 không có cờ bắt mở khóa: nút "Đã uống" giữ cách cũ (mở app).

## Tiêu chí đạt
- [ ] App đã tắt, máy đã mở khóa: bấm "Đã uống" thì lần uống được ghi đúng giờ bấm, trừ kho, thông báo đóng, app không hiện lên (test use case; thử trên máy ảo Android 15).
- [ ] Khung 2 sản phẩm: ghi cả 2 trong một giao dịch.
- [ ] Lịch đã đánh dấu từ trước: không ghi thêm.
- [ ] Chỉ còn hộp hết hạn: CSDL không đổi, có thông báo mời mở app, mở thì hỏi trừ hộp.
- [ ] Lần ghi làm vượt giới hạn an toàn: có thông báo chung "Có thông tin mới cần xem".
- [ ] Ghi lỗi hoặc quá hạn: CSDL không đổi, có thông báo "Chưa ghi được".
- [ ] App đang ở nền: ghi trong app, mở lại thấy ngay lần đã uống.
- [ ] Máy đang khóa (Android 12 trở lên): phải mở khóa rồi mới ghi.
- [ ] Android 9 tới 11: nút "Đã uống" vẫn mở app như cũ.

## Ngoài phạm vi
- "Hoàn tác" hoặc "Bỏ qua" ngay trên thông báo; iOS.

## Câu hỏi còn mở (kèm đề xuất)
1. Khung nhiều loại: "Đã uống cả {n}" ghi hết; muốn bớt loại thì chạm "Mở app". Đề xuất: đồng ý.
2. Ghi xong có hiện thông báo xác nhận kèm "Hoàn tác" không? Đề xuất: không, đóng hẳn như bạn tả; bấm nhầm thì vuốt xóa trong Nhật ký (kho được trả lại).
3. Android 9 tới 11 giữ cách mở app. Đề xuất: đồng ý.
4. Đưa chạy nền vào MVP, riêng cho việc này. Đề xuất: đồng ý.
