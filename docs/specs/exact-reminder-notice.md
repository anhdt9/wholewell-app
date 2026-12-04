# Đặc tả: Báo khi nhắc giờ có thể trễ

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/exact-reminder-notice.md](../design/exact-reminder-notice.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: mục 105 trong [docs/status.md](../status.md)

## Mục tiêu
Người đã bật nhắc giờ mà máy chưa cho nhắc đúng giờ được báo ngay ở Hôm nay và tab Tôi, kèm nút cấp quyền (chủ dự án duyệt đề xuất 05/12/2026). Hiện chỉ ai tự vào Tôi → Nhắc giờ mới thấy.

## Người dùng và tình huống
- Đã bật nhắc giờ từ trước, hoặc bấm "Để sau" lúc bật lần đầu. Android 14 trở lên mặc định chưa cấp "Báo thức và lời nhắc", nên thông báo đến trễ mà người dùng không biết vì sao (trên S24 05/12/2026: lịch 00:26 tới lúc 00:27, lịch đặt trước nhiều giờ được hoãn tới 1 giờ).

## Ràng buộc
- Chỉ báo và mở đúng màn cài đặt khi người dùng chạm; không tự mở, không chặn việc gì. Chưa cấp thì vẫn nhắc gần đúng giờ như hiện nay.
- Không thêm quyền (không dùng `USE_EXACT_ALARM`, xem [đặc tả lịch uống](schedule-reminders.md)), không thêm thư viện, không đổi lược đồ CSDL.
- Lời lẽ thường ngày, không nêu tên sản phẩm hay chất.

## Nguồn
Không có số liệu hay quy tắc mới. Quyền báo thức chính xác trên Android 14: [Android](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms), như đặc tả lịch uống.

## Thiết kế kỹ thuật
- **Điều kiện "nhắc giờ có thể trễ":** đã bật nhắc giờ, đã có quyền gửi thông báo, có ít nhất một lịch uống hôm nay, và máy chưa cho đặt báo thức chính xác. Android 11 trở xuống luôn đúng giờ nên không bao giờ thỏa.
- **Interface:** dùng `NotificationService.hasPermission`, `canScheduleExactAlarms`, `openExactAlarmSettings` đã có. Phần xét điều kiện đặt trong một use case dùng chung cho Hôm nay và tab Tôi. Không thêm mã Android.
- **Đọc lại quyền:** khi mở màn và khi quay lại app (vừa cấp xong trong cài đặt thì thẻ biến mất ngay).
- **Hôm nay:** thẻ báo kèm "Cho phép nhắc đúng giờ" và "Để sau", chỉ khi đang xem hôm nay. Vị trí và chữ chốt ở thiết kế UX.
- **Tab Tôi:** dòng phụ của hàng "Nhắc giờ" đổi từ "Đang bật" thành "Đang bật · có thể trễ". "Để sau" không ẩn dòng này.
- **"Để sau":** ẩn hẳn thẻ ở Hôm nay, ghi vào `ui_state` (khóa mới), còn sau khi mở lại app. Khi thấy quyền đã được cấp thì xóa ghi nhớ này, để lúc quyền bị thu hồi thẻ hiện lại.
- **Lỗi và biên:** đọc quyền lỗi thì coi như đã cấp (không báo nhầm). Thiếu quyền gửi thông báo: không hiện thẻ này; màn Nhắc giờ đã có cảnh báo riêng.

## Tiêu chí đạt
- [ ] Đủ bốn điều kiện: Hôm nay có thẻ; tab Tôi ghi "Đang bật · có thể trễ".
- [ ] Thiếu một điều kiện (chưa bật, chưa có quyền thông báo, không có lịch hôm nay, đã được cấp): không có thẻ, tab Tôi như hiện nay.
- [ ] Xem ngày khác hôm nay: không có thẻ.
- [ ] "Cho phép nhắc đúng giờ" mở màn "Báo thức và lời nhắc" của app; cấp rồi quay lại thì thẻ mất, tab Tôi về "Đang bật".
- [ ] "Để sau": thẻ mất, mở lại app vẫn ẩn; tab Tôi vẫn ghi "có thể trễ".
- [ ] Đã cấp rồi bị thu hồi: thẻ hiện lại dù trước đó đã bấm "Để sau".

## Ngoài phạm vi
- Báo thiếu quyền gửi thông báo ở Hôm nay.
- Hướng dẫn cài đặt tiết kiệm pin riêng của từng hãng; iOS.

## Câu hỏi còn mở
1. Thẻ chỉ hiện khi có lịch uống hôm nay: bật nhắc giờ mà không có lịch thì không có gì để trễ. Đề xuất: **đúng như vậy**.
2. Đã cấp rồi bị thu hồi thì thẻ hiện lại dù từng bấm "Để sau". Đề xuất: **có**.
