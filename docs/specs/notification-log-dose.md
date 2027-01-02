# Đặc tả: "Đã uống" trên thông báo ghi ngay, không mở app

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/notification-log-dose.md](../design/notification-log-dose.md)
Thứ tự MVP: mục 104 trong [docs/status.md](../status.md)

## Mục tiêu
Chạm "Đã uống" trên thông báo nhắc giờ thì lần uống được ghi ngay như "Ghi đã chọn", thông báo báo đã ghi rồi tự mất, app không mở lên (chủ dự án yêu cầu 04/12/2026; thêm xác nhận 05/12/2026).

## Người dùng và tình huống
- Đang làm việc khác, thấy thông báo ở thanh thông báo hay màn hình khóa, chạm "Đã uống" một lần là xong.
- Muốn bỏ bớt loại hoặc đổi giờ uống: chạm thân thông báo hoặc "Mở app" để vào "Lần uống hôm nay" như hiện nay, ghi từng loại ở đó.

## Ràng buộc
- Thay ràng buộc "Nút Đã uống mở app, không ghi trong nền" của [đặc tả lịch uống](schedule-reminders.md).
- Vẫn bắt mở khóa máy trước khi ghi: Android 12 trở lên đặt `setAuthenticationRequired` cho nút. Khóa CSDL giữ nguyên (Keystore `setUnlockedDeviceRequired`).
- Chữ trên thông báo và màn hình khóa không thêm tên chất, liều lượng.
- Ghi bằng đúng đường ghi của app (repository và engine): khớp lịch, trừ kho, kiểm giới hạn an toàn. Phần Android không tự ghi CSDL.
- Không thêm thư viện ngoài, không dịch vụ chạy liên tục. Dữ liệu vẫn chỉ ở máy.

## Nguồn
Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật
- **Dữ liệu:** không đổi lược đồ CSDL.
- **Một thông báo cho mỗi giờ nhắc** (đúng đến phút), như hiện nay: các lịch cùng giờ gom chung, khác giờ thì mỗi giờ một thông báo. "Đã uống" chỉ ghi các lịch của thông báo đó.
- **Nút "Đã uống":** thành lệnh phát tới `ReminderReceiver` (không exported) thay vì mở `MainActivity`. Giờ nhắc có từ hai loại thì nhãn là "Đã uống cả {n}".
- **Ngày của lần nhắc:** thông báo mang theo ngày của lần nhắc (chuông tới trễ qua nửa đêm vẫn tính cho hôm trước); use case và bảng "Đến giờ uống" ghi đúng ngày đó. Việc này sửa luôn một lỗi đang có (test tạm xác nhận 04/12/2026): lúc 00:30 bấm "Đã uống" trên thông báo 23:00 tối qua thì bảng ghi vào lần của tối nay, vì nó ưu tiên lịch hôm nay. Thông báo hiện trước khi cập nhật app (chưa mang ngày): giờ nhắc chưa tới trong hôm nay thì tính cho hôm qua.
- **Chạy phần Dart:**
  - App đang có giao diện (đang mở hoặc ở nền): gửi lệnh sang app qua Pigeon, ghi bằng repository đang chạy nên màn đang mở tự cập nhật.
  - App đã tắt: Android mở một Flutter engine không giao diện, chạy điểm vào Dart riêng: mở CSDL, ghi, trả kết quả, đóng engine. Đây là phần "chạy nền" mà AGENTS.md đang để giai đoạn sau; ghi quyết định thành một ADR.
- **Use case mới** `LogReminderDosesUseCase`: lấy các lần chưa đánh dấu của các lịch trên thông báo, đúng ngày của lần nhắc (bảng "Đến giờ uống" và use case dùng chung phần này), ghi cả nhóm trong một giao dịch với giờ là giờ lịch, bấm trễ hay sau nửa đêm cũng vậy (chủ dự án yêu cầu 02/01/2027, trước đó là lúc bấm) (`recordScheduledDoses`, chưa chọn cách trừ hộp hết hạn). Kết quả: đã ghi (kèm có chất mới vượt giới hạn hay không), không còn gì để ghi, cần chọn cách trừ kho, hoặc lỗi.
- **Sau khi ghi:** thông báo nhắc đổi thành xác nhận "Đã ghi lần uống lúc {giờ uống}" (từ hai loại: "Đã ghi {n} loại lúc {giờ uống}", {n} là số lần vừa ghi), không kêu, không nêu tên, tự mất sau 5 giây, chạm thì mở "Lần uống hôm nay". Báo phần Android các lịch đã đánh dấu hôm nay. Có chất mới vượt giới hạn an toàn thì gửi thông báo chung "Có thông tin mới cần xem" như hiện nay, thêm dòng "Đã ghi lần uống." khi ghi từ nút này, và đóng thông báo nhắc thay vì xác nhận riêng; không gửi được thông báo đó thì vẫn hiện xác nhận. Không có bảng phản hồi nên chất đó vẫn là chưa đọc: thẻ và huy hiệu chuông ở Hôm nay còn, theo [alerts-improve-1](alerts-improve-1.md) mục D (làm rõ 05/12/2026 khi thử trên S24).
- **Lỗi và biên:**
  - Có sản phẩm chỉ còn hộp hết hạn: không ghi gì (cả nhóm); thay thông báo nhắc bằng thông báo mời mở app, chạm thì mở bảng "Đến giờ uống" và hỏi trừ hộp như hiện nay.
  - Không mở được CSDL, bộ nhớ đầy, ghi lỗi, hoặc quá 8 giây (Android giới hạn thời gian xử lý nền): thay bằng thông báo "Chưa ghi được lần uống. Chạm để ghi trong app." Không bao giờ đóng thông báo mà vừa không ghi vừa không báo.
  - Đã đánh dấu từ trước (trong app, hoặc bấm hai lần): chỉ đóng thông báo, không ghi thêm.
  - Hết kho: vẫn ghi như trong app.
  - Bấm sau nửa đêm: ghi vào lần của hôm qua, đúng giờ lịch của hôm qua.
  - Android 9 tới 11 không có cờ bắt mở khóa: nút giữ nhãn "Đã uống" và cách cũ (mở app, bảng "Đến giờ uống").

## Tiêu chí đạt
- [ ] App đã tắt, máy đã mở khóa: bấm "Đã uống" thì lần uống được ghi đúng giờ lịch, trừ kho, thông báo đóng, app không hiện lên (test use case; thử trên máy ảo Android 15).
- [ ] Hai sản phẩm cùng giờ nhắc: ghi cả 2 trong một giao dịch.
- [ ] Lịch đã đánh dấu từ trước: không ghi thêm.
- [ ] Thông báo 23:00, bấm lúc 00:30: ghi vào lần của hôm qua (cả qua bảng "Đến giờ uống"); lần tối nay vẫn được nhắc.
- [ ] Chỉ còn hộp hết hạn: CSDL không đổi, có thông báo mời mở app, mở thì hỏi trừ hộp.
- [ ] Lần ghi làm vượt giới hạn an toàn: có thông báo chung "Có thông tin mới cần xem", chất đó chưa bị tính là đã đọc.
- [ ] Ghi xong: thông báo nhắc đóng ngay và hiện Toast "Đã đánh dấu đã uống" (từ hai loại: "Đã đánh dấu đã uống {n} loại"); đã đánh dấu từ trước thì chỉ đóng.
- [ ] Ghi từ nút này mà có chất mới vượt giới hạn: thông báo chung có dòng "Đã ghi lần uống.", vẫn có Toast như trên.
- [ ] Ghi lỗi hoặc quá hạn: CSDL không đổi, có thông báo "Chưa ghi được".
- [ ] App đang ở nền: ghi trong app, mở lại thấy ngay lần đã uống.
- [ ] Máy đang khóa (Android 12 trở lên): phải mở khóa rồi mới ghi.
- [ ] Android 9 tới 11: nút "Đã uống" vẫn mở app như cũ.

## Ngoài phạm vi
- "Hoàn tác" hoặc "Bỏ qua" ngay trên thông báo; iOS.

## Câu hỏi đã chốt (chủ dự án duyệt cả 4 đề xuất, 04/12/2026)
1. Giờ nhắc có từ hai loại: "Đã uống cả {n}" ghi hết; muốn bớt loại thì chạm "Mở app".
2. Ghi xong không hiện thông báo xác nhận hay "Hoàn tác"; bấm nhầm thì vuốt xóa trong Nhật ký (kho được trả lại). **Đổi 05/12/2026:** chủ dự án bấm "Đã uống" trên S24 mà không thấy phản hồi nào, duyệt đề xuất thêm xác nhận tự mất sau 5 giây; vẫn không có "Hoàn tác" trên thông báo. **Đổi 07/12/2026:** chủ dự án thấy thông báo ẩn chậm và không có Toast; thay thông báo xác nhận bằng Toast "Đã đánh dấu đã uống" và đóng thông báo nhắc ngay khi ghi xong (cả khi có thông báo cảnh báo vượt giới hạn kèm theo).
3. Android 9 tới 11 giữ cách mở app.
4. Đưa chạy nền vào MVP, riêng cho việc này.
