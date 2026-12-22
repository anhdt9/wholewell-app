# Đặc tả: Đợt sửa lỗi 3 (quyền của máy, trình đọc màn hình)

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/ui-fixes-batch-3.md](../design/ui-fixes-batch-3.md)
Thứ tự MVP: mục 309 trong docs/status.md

## Mục tiêu

Bốn gợi ý mức nhẹ (P3) tìm được khi rà checklist review Flutter trên S24 ngày 22/12/2026 (mục VD04, UX04). Chủ dự án yêu cầu viết thiết kế cùng ngày.

- **A.** Tab Tôi nói đúng tình trạng nhắc giờ khi máy chưa cho app gửi thông báo.
- **B.** Từ chối quyền micro thì có đường mở Cài đặt để cấp lại.
- **C.** Người dùng trình đọc màn hình biết nút "Bỏ qua", "Đã uống"… ở danh sách lần uống thuộc dòng nào.
- **D.** Trình đọc màn hình đọc tiêu đề "Vi chất" trước, không đọc chú giải "Thực phẩm, Bổ sung" lên trước.

## Người dùng và tình huống

- A: người dùng đã bật nhắc giờ, sau đó tắt thông báo của app trong Cài đặt Android (hoặc cài lại, khôi phục máy). Tab Tôi vẫn ghi "Đang bật" trong khi không nhắc nào hiện ra.
- B: người dùng bấm micro ở Ghi món, từ chối quyền (hay đã chọn "Không hỏi lại"). Lần sau bấm micro, Android không hỏi nữa, app chỉ báo "Chưa có quyền micro…", không có cách nào cấp lại ngay trong app.
- C, D: người dùng TalkBack. Ở Lần uống hôm nay, mỗi dòng có hai, ba nút; TalkBack đọc từng nút là "Bỏ qua, nút", không biết bỏ qua sản phẩm nào, giờ nào. Ở Hôm nay, mục Vi chất được đọc "Thực phẩm, Bổ sung" trước "Vi chất".

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu, lược đồ CSDL.
- Không đổi bố cục, chữ nhìn thấy của C và D: chỉ đổi phần trình đọc màn hình đọc.
- Không xin lại quyền tự động. Chỉ mở Cài đặt khi người dùng bấm.

## Nguồn

Không có số hay quy tắc chuẩn mới. Đây là cách trình bày của app.

## Thiết kế kỹ thuật

### A. Dòng Nhắc giờ ở tab Tôi

- `MeViewModel` đọc thêm `NotificationService.hasPermission()` trong `refreshReminderAccess()`. Hàm này đã chạy khi mở tab và khi quay lại app (`AppLifecycleListener.onResume` ở `me_screen.dart`). Đọc lỗi thì coi như có quyền, như `LateReminderUseCase`.
- `MeViewModel.remindersNoPermission` = nhắc giờ đang bật (`notificationConsent != null`) và máy chưa cho gửi thông báo.
- Dòng phụ của "Nhắc giờ", theo thứ tự ưu tiên:
  1. chưa bật: "Chưa bật" (như cũ);
  2. bật mà chưa có quyền thông báo: **"Đang bật · chưa có quyền thông báo"** (mới);
  3. bật, có quyền, có thể trễ: "Đang bật · có thể trễ" (như cũ);
  4. còn lại: "Đang bật" (như cũ).
- Bấm dòng vẫn mở màn Nhắc giờ; màn này đã có thẻ "Chưa có quyền gửi thông báo trên máy này." kèm "Mở cài đặt".

### B. Micro bị từ chối

- `SpeechInputService` thêm `Future<void> openAppSettings()`: mở trang thông tin app trong Cài đặt Android (`SystemSettingsApi().openAppSettings()` của `platform_bridge`, như `OcrService.openAppSettings`). Bản giả đếm số lần gọi.
- `AddFoodViewModel.openVoiceSettings()` gọi hàm trên.
- Ghi món: `ensureVoicePermission()` trả false thì thông báo ngắn "Chưa có quyền micro. Bạn vẫn gõ tên món được." **kèm nút "Mở cài đặt"** (`SnackBarAction`, `AppFeedback.showSnack(..., action:)`).
- Hiện nút ở mọi lần từ chối, không phân biệt từ chối một lần hay từ chối hẳn. Android không cho biết chắc là đã "Không hỏi lại" (cần `shouldShowRequestPermissionRationale` qua Pigeon). Lần đầu vừa từ chối mà có nút cũng không hại gì. Không thêm mã Kotlin.

### C. Nhãn đọc của nút trên dòng lần uống, giờ uống nước

- `BusyLabel` (`packages/design_system`) thêm tham số tùy chọn `semanticsLabel`. Có thì chữ trong nút và vòng quay đọc theo nhãn này; chữ nhìn thấy giữ nguyên.
- Nhãn đọc là `"{chữ nút}, {tên dòng}, {giờ}"`. Áp dụng cho:
  - Lần uống hôm nay (`today_doses_screen.dart`): "Đã uống", "Bỏ qua", "Uống sớm?", "Đánh dấu", "Hủy bỏ qua". Tên dòng là tên sản phẩm, giờ là giờ của nhóm (bỏ phần giờ khi lần uống không có giờ cố định).
  - Lần uống chưa đánh dấu (`unmarked_doses_screen.dart`): "Đã uống", "Bỏ qua", "Sửa".
  - Giờ uống nước (`water_schedule_screen.dart`): "Đã uống", "Bỏ qua", "Uống sớm?", "Hủy bỏ qua". Tên dòng là lượng nước.
- Chuỗi mới một mẫu chung: `rowActionSemantics(action, row, time)` và bản không giờ `rowActionSemanticsNoTime(action, row)` trong `app_vi.arb`.

### D. Chú giải Thực phẩm, Bổ sung ở mục Vi chất

- Nguyên nhân (đo bằng cây ngữ nghĩa trong test): chữ của `TwoSegmentLegend` không có nút ngữ nghĩa riêng nên gộp vào nút cha của cả mục. TalkBack đọc nhãn nút cha trước các nút con, nên chú giải lên trước tiêu đề "Vi chất".
- Bọc `TwoSegmentLegend` trong `ExcludeSemantics`: chú giải chỉ nói màu nào là nguồn nào. Nhãn đọc của từng dòng chất ("Magie, 120/420 mg · 29%") không đọc theo màu, nên người dùng trình đọc màn hình không cần chú giải này. Lượng theo từng nguồn có ở Chi tiết chất.
- Chú giải ở Chi tiết chất không đổi (nằm trong thẻ biểu đồ, đọc đúng thứ tự).

### Lỗi và biên

- A: đọc quyền lỗi thì giữ dòng cũ (không báo thiếu quyền khi không chắc).
- B: không mở được Cài đặt thì không làm gì thêm (như Ghi nhãn ảnh).
- C: tên sản phẩm dài vẫn đọc đủ; nút đang ghi (vòng quay) đọc cùng nhãn.

## Tiêu chí đạt

- [ ] A: bật nhắc giờ, bản giả `hasPermission = false` → dòng Nhắc giờ ở Tôi ghi "Đang bật · chưa có quyền thông báo"; cấp quyền rồi quay lại app (`onResume`) → "Đang bật".
- [ ] A: thiếu quyền thông báo và thiếu báo thức chính xác cùng lúc → hiện "chưa có quyền thông báo", không hiện "có thể trễ".
- [ ] B: từ chối micro → thông báo ngắn có nút "Mở cài đặt"; bấm nút → `openAppSettings` được gọi một lần.
- [ ] C: Lần uống hôm nay, Lần uống chưa đánh dấu, Giờ uống nước: mỗi nút trên dòng có nhãn đọc gồm chữ nút và tên dòng (`find.bySemanticsLabel`); chữ nhìn thấy không đổi.
- [ ] D: cây ngữ nghĩa ở Hôm nay: "Vi chất" là nhãn đầu tiên của mục; không còn nhãn "Thực phẩm" hay "Bổ sung" trong mục Vi chất.
- [ ] `pumpApp` vẫn qua kiểm trợ năng ở các màn trên.

## Ngoài phạm vi

- Thẻ cảnh báo thiếu quyền thông báo ở Hôm nay (hiện chỉ có ở màn Nhắc giờ và Giờ uống nước).
- Đổi chữ, bố cục nút trên dòng lần uống.
- Kiểm hết mọi màn bằng TalkBack thật (việc của chủ dự án, mục UX04).

## Câu hỏi còn mở

- Không có.
