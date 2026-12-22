# Đặc tả: Widget màn hình chính

Trạng thái: Đã duyệt
Thiết kế UX: [Widget màn hình chính](../design/home-widget.md)
Thứ tự MVP: làm ngay theo yêu cầu ngày 18/12/2026 (mục 278 trong [status.md](../status.md), mở rộng sau rà soát S24).

## Mục tiêu

Người dùng nhìn thấy ngay trên màn hình chính Android lần uống kế tiếp gồm **giờ, tên sản phẩm, số lượng uống và các thành phần chất** trong bố cục 4×1 gọn, cân đối, đồng thời đánh dấu "Đã uống" mà không mở app.

## Người dùng và tình huống

- Người có lịch uống một sản phẩm chứa 1–3 chất (vd. D3 + K2): mở màn hình chính thấy ngay chip giờ `07:00`, tên & liều dùng `Vitamin D3 + K2 · 1 viên`, bên dưới là `Vitamin D 2.000 IU · Vitamin K2 100 µg`, kèm nút `Đã uống`.
- Người uống viên tổng hợp nhiều chất hoặc nhiều sản phẩm cùng giờ (vd. 07:00 gồm Sắt và Vitamin C): widget tóm tắt các sản phẩm và các chất chính kèm phần dư (`+N chất` / `+N loại`) vừa khít 4×1; chạm vùng chữ mở màn Lần uống hôm nay để xem chi tiết từng sản phẩm và mọi cảnh báo.
- Người đang quá giờ (`Chưa đánh dấu`), đã hết khung trong ngày (`Đã xong hôm nay`), chỉ có lịch không giờ cố định / hôm nay nghỉ, hoặc chưa có lịch nào: vẫn giữ trạng thái rõ ràng như hiện tại.

## Ràng buộc

- Quy tắc AGENTS.md: dữ liệu ở máy, **không AI tạo sinh**, **không bao giờ có quảng cáo trên widget**, không gợi ý liều dùng ngoài lịch người dùng tự đặt, không gợi ý nhãn hàng.
- Phần Android **không đọc, ghi CSDL** và **không tính toán quy đổi đơn vị dinh dưỡng**: toàn bộ chuỗi tên sản phẩm, số lượng (`viên`, `ml`…) và danh sách chất kèm hàm lượng đã được tầng Dart tạo sẵn từ thành phần đã xác nhận (`confirmed == true`) và gói dữ liệu tiếng Việt (`ReferencePack`).
- Khi máy đã mở khóa, nút ghi trên Android 12 trở lên dùng hàng chờ và đường ghi của ADR 0016; luôn kiểm tra trạng thái khóa trước khi ghi. Khi máy khóa hoặc trên Android 9–11, mở app để người dùng xác nhận.
- Không thêm chạy nền định kỳ (xem [background-jobs](background-jobs.md)).
- Chỉ Android (MVP chỉ Android).
- **Quyền riêng tư (thay đổi so với bản đã duyệt ngày 18/12/2026):** vì dữ liệu hiển thị tên sản phẩm, lượng dùng và chất nằm trong bản chụp `SharedPreferences` (`wholewell_dose_widget`, không mã hóa) và hiện trực tiếp trên màn hình chính, phải cập nhật [privacy-policy.md](../privacy-policy.md), [privacy_policy_text.dart](../../app/lib/ui/privacy_policy_text.dart) và kiểm toán [privacy_rules_test.dart](../../app/test/app_wide/privacy_rules_test.dart) trước khi phát hành. Vẫn không lưu tên sản phẩm hay chất vào nhật ký hệ thống (`Log`), không gửi ra mạng.

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới. Hành vi nền tảng: [App widgets overview](https://developer.android.com/develop/ui/views/appwidgets/overview), [`updatePeriodMillis` tối thiểu 30 phút](https://developer.android.com/develop/ui/views/appwidgets#AppWidgetProviderInfo).

## Thiết kế kỹ thuật

- **Dữ liệu & Bản chụp (`wholewell_dose_widget`):**
  - Ngoài `day`, `has_schedule`, `handled` và các khung giờ `slots`, bản chụp lưu thêm thông tin hiển thị theo từng `scheduleId` trong ngày (dưới dạng JSON nhẹ) để Android luôn ghép đúng phần còn lại khi một khung có nhiều sản phẩm:
    - Tên sản phẩm + số đơn vị của lần uống đó (vd. `Vitamin D3 + K2 · 1 viên`, dùng `doseUnits(servings, unitsPerServing)` + `countUnit`).
    - Danh sách chất đã xác nhận (`confirmed == true`) của lần uống đó: tên chất tiếng Việt (`ReferencePack.nutrients[id].nameVi` hoặc `freeName`) và hàm lượng nhân theo `servings` (ưu tiên `labelAmount`/`labelUnit`, thiếu thì `amountPerServing`/`unit`, định dạng qua `fmt` và `unitLabel`). Ngoại lệ hợp chất (`isCompound`): số trên nhãn là khối lượng hợp chất nên dùng `amountPerServing`/`unit` (lượng nguyên tố đã quy đổi); chưa quy đổi được thì chỉ tên chất ([kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 2).
  - Chi tiết (tên sản phẩm, lượng uống, thành phần) chỉ gửi và lưu khi màn hình chính có widget (`HomeWidgetHostApi.hasDoseWidget`, hỏi lại mỗi lần quay lại app); gỡ widget cuối (`onDisabled`) thì xóa. Phần giờ luôn lưu ([kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 10).
  - Các mã lịch cùng sản phẩm trong một khung vẫn nhóm để đếm đúng số sản phẩm và tránh trùng tên khi có hai lịch trùng sản phẩm. Không lưu mã sản phẩm; xóa dữ liệu hoặc rút đồng ý sẽ xóa toàn bộ bản chụp.
- **Interface & Thuần logic:**
  - Mở rộng `HomeWidgetSnapshot` và kênh Pigeon `HomeWidgetHost` để nhận dữ liệu mô tả từng lần uống (hoặc giữ tương thích ngược nếu đọc bản chụp cũ chưa có trường mới thì rơi về hiển thị giờ + số sản phẩm).
  - Trong `DoseWidgetLogic` (thuần Kotlin, có test JVM): dựa trên các `scheduleId` chưa nằm trong `handled` của khung kế tiếp và đủ 4 pha theo giờ hiện tại (khớp `schedule_phase.dart`), tạo dữ liệu hiển thị:
    1. Chip giờ + trạng thái (`Sắp tới` trước giờ uống, `Đến giờ` từ đúng giờ tới +2 giờ, `Chưa đánh dấu` khi quá +2 giờ).
    2. Nút thao tác theo pha: sớm hơn 1 giờ ẩn nút; trong 1 giờ trước giờ uống là `Uống sớm?` (ghi ngay qua ADR 0016 trên Android 12+ đã mở khóa); trong khung +2 giờ là `Đã uống` / `Đã uống cả N`; quá +2 giờ là `Đánh dấu` / `Đánh dấu cả N` (mở app bảng xác nhận để chọn giờ đã uống).
    3. Dòng sản phẩm (`Vitamin D3 + K2 · 1 viên`, hoặc nhiều sản phẩm ghép gọn với phần dư) và dòng thành phần chất (tối đa 3 chất + `+N chất`; rỗng nếu sản phẩm chưa có thành phần).
    4. Nhãn TalkBack cho vùng nội dung và nút ghi (đọc đủ giờ, trạng thái, sản phẩm, chất và hành động nút).
- **Bố cục 4×1 (chi tiết ở Thiết kế UX):**
  - Thẻ nền bo 20 dp có viền mảnh `1dp` màu `borderSubtle` (đồng bộ `AppCard` sáng/tối).
  - Vùng trái chiếm toàn bộ bề rộng tới sát nút:
    - Hàng đầu: chip giờ (`07:00`, chữ số thẳng hàng, nền `series2.container` / chữ `series2.text` hoặc chuyển tông `warning` khi quá +2 giờ) đứng cạnh nhãn trạng thái/số loại.
    - Dòng chính: tên sản phẩm và lượng uống (đậm vừa, tối đa 1–2 dòng khi nhiều sản phẩm hoặc chữ 200%).
    - Dòng phụ: danh sách chất và hàm lượng (chữ nhỏ hơn màu `textSecondary`, tối đa 1–2 dòng, tự ẩn khi sản phẩm chưa có thành phần).
  - Bên phải: nút pill theo pha (`Uống sớm?`, `Đã uống` / `Đã uống cả N`, `Đánh dấu` / `Đánh dấu cả N`, hoặc ẩn khi sớm hơn 1 giờ), căn giữa dọc, tương phản WCAG AA sáng/tối.
- **Luồng xử lý & Làm mới:**
  - `AppCoordinator` nghe lịch, lần uống hôm nay, danh mục sản phẩm và thành phần (`SupplementCatalog` đã sẵn có cả `products` lẫn `ingredients`) cùng `ReferencePack` để đẩy bản chụp mỗi khi một trong các dữ liệu này đổi.
  - Báo thức một lần (`AlarmManager.RTC`) đặt đúng mốc chuyển pha (`time - 60` để hiện `Uống sớm?`, `time` đổi sang `Đã uống`, `time + 121` chuyển `Chưa đánh dấu` + `Đánh dấu`, hoặc nửa đêm).
  - Khi bấm `Uống sớm?` / `Đã uống` trên Android 12+ đã mở khóa, `DoseWidgetActionActivity` kiểm lại pha hiện tại rồi đi qua đường ghi ADR 0016; quá +2 giờ, máy khóa hoặc Android 9–11 mở bảng xác nhận (tiêu đề `Uống sớm · HH:mm`, `Đến giờ uống · HH:mm` hoặc `Chưa đánh dấu · HH:mm`). Khi khung đang xem ghi xong một phần hoặc toàn bộ, `DoseWidgetProvider` vẽ lại ngay khung kế tiếp.
- **Lỗi và biên:**
  - Sản phẩm chưa nhập thành phần (hoặc chỉ có dòng chưa `confirmed`): chỉ hiện giờ + tên sản phẩm · lượng uống, ẩn dòng chất để không thừa dòng trống.
  - Sản phẩm đa vi chất (10–20 chất) hoặc khung có 3+ sản phẩm: giới hạn số chất hiển thị trong chuỗi tóm tắt + `+N chất`, bật `ellipsize="end"`, chạm vùng chữ để mở `Lần uống hôm nay` xem đầy đủ.
  - Bản chụp chưa có chi tiết (widget vừa đặt, hay bản chụp cũ khi nâng cấp app): hiển thị an toàn như bản cũ (`07:00 · N sản phẩm`) kèm dòng phụ `Mở app để hiện tên và thành phần` tới lần mở app kế tiếp.
  - JSON hỏng: `runCatching` rơi về rỗng an toàn, không crash launcher widget.

## Tiêu chí đạt

- [x] Khung có 1 sản phẩm đã có thành phần: widget 4×1 hiện chip giờ, tên sản phẩm + lượng uống, và tên/hàm lượng các chất đã xác nhận.
- [ ] Khung có nhiều sản phẩm hoặc sản phẩm nhiều chất: hiển thị tóm tắt gọn (kèm `+N chất` nếu quá dài), không tràn, đọc được ở cỡ chữ 200%; chưa có thành phần thì không chừa dòng trống _(logic và JSON đã qua test JVM/Dart; cần kiểm tra hiển thị thực tế chữ 200% trên máy)_.
- [x] Quá giờ: chip giờ và nhãn chuyển trạng thái `Chưa đánh dấu` (có cả chữ và tông màu cảnh báo, không dựa chỉ màu); đạt tương phản AA sáng/tối.
- [ ] Bấm `Đã uống` (Android 12+, đã mở khóa): ghi đúng các mã lịch còn chờ của khung đang xem như ADR 0016, kho trừ đúng, bấm hai lần không ghi đôi, không tạo thông báo thừa khi chưa tới giờ nhắc hoặc tắt thông báo _(hàng đợi/quy tắc đã qua test JVM; cần thử bấm thực tế trên máy Android)_.
- [x] Hết khung trong ngày hiện `Đã xong hôm nay`; không có lịch mời mở app; xóa toàn bộ dữ liệu hoặc rút đồng ý xóa sạch bản chụp (gồm cả tên sản phẩm và chất).
- [x] Chính sách quyền riêng tư (`docs/privacy-policy.md`, `privacy_policy_text.dart`) mô tả khớp 100% nội dung bản chụp mới; `privacy_rules_test.dart` xác nhận dữ liệu chỉ ở máy, không rò ra Log/mạng/quảng cáo.

## Ngoài phạm vi

- Widget cỡ lớn 4×2 / danh sách cuộn nhiều khung giờ cùng lúc.
- Cảnh báo vượt giới hạn an toàn (UL) hoặc tổng chất cả ngày ngay trên widget.
- Widget nước, buổi tập.
- Widget màn hình khóa, iOS, Wear OS.

## Quyết định đã chốt (18/12/2026)

1. **Quyền riêng tư (1A):** Widget luôn hiện tên sản phẩm, lượng uống và thành phần chất (vì người dùng chủ động đặt widget ra màn hình chính); sẽ cập nhật [privacy-policy.md](../privacy-policy.md), [privacy_policy_text.dart](../../app/lib/ui/privacy_policy_text.dart) và [privacy_rules_test.dart](../../app/test/app_wide/privacy_rules_test.dart) nói rõ điều này kể cả khi tắt nhắc giờ.
2. **Định dạng chất (2A):** Hiện cả **tên chất + hàm lượng theo lần uống** (`Vitamin D 2.000 IU · Vitamin K2 100 µg`, tối đa 3 chất + `+N chất`). Hợp chất hiện lượng nguyên tố đã quy đổi (chốt 22/12/2026, [kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md)).
3. **Nhiều sản phẩm cùng khung giờ (3A):** Gộp tên sản phẩm ở dòng trên (`Sắt, Vitamin C · 2 loại`) và gộp các chất ở dòng dưới (`Sắt 30 mg · Vitamin C 500 mg`).
