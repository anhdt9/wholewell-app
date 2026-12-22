# Đặc tả: Ba mục còn lại của kiểm toán S24 22/12/2026 (widget, ghi nhanh buổi tập)

Trạng thái: Đã duyệt (chủ dự án 22/12/2026: mục 9 phương án C, mục 10 giữ phần giờ)
Thiết kế UX: [docs/design/kiem-toan-s24-muc-2-9-10.md](../design/kiem-toan-s24-muc-2-9-10.md)
Thứ tự MVP: mục 314 trong docs/status.md; [báo cáo kiểm toán S24 22/12/2026](../audit-s24-2026-12-22.md), mục 2, 9, 10

## Mục tiêu

Ba mục của bản kiểm toán phải sửa đặc tả đã duyệt hoặc cần chủ dự án chọn cách làm, nên không sửa thẳng như mục 1, 3, 5–8 (mục 313):

- **Mục 2.** Widget hiện đúng lượng chất khi sản phẩm nhập theo lượng hợp chất: 1.500 mg canxi carbonat thì hiện "Canxi 600 mg", không hiện "Canxi 1.500 mg".
- **Mục 10.** Tên sản phẩm và thành phần chất chỉ nằm ngoài CSDL mã hóa khi trên màn hình chính có widget.
- **Mục 9.** Ghi nhanh buổi tập không âm thầm đánh dấu một buổi theo lịch cách nhiều giờ.

## Người dùng và tình huống

- **Mục 2:** nhãn ghi "Calcium (as calcium carbonate) 1.500 mg", người dùng chọn lượng hợp chất. Chi tiết sản phẩm và nhật ký đều tính 600 mg canxi, nhưng widget ghi "Canxi 1.500 mg". Người dùng dễ tưởng mỗi lần uống 1.500 mg canxi.
- **Mục 10:** người dùng chưa từng đặt widget. Tên sản phẩm và thành phần vẫn nằm trong bộ nhớ cài đặt không mã hóa của app (`wholewell_dose_widget`).
- **Mục 9:** lịch tập 20:00 gồm Đạp xe và Chạy bộ, có nhắc. 06:00 người dùng đạp xe thêm 25 phút, bấm "Ghi" ở Gần đây. App coi cả buổi 20:00 là đã tập, tối không nhắc nữa, dù Chạy bộ chưa ghi.

## Ràng buộc

- Quy tắc AGENTS.md. Không đổi engine, gói dữ liệu, lược đồ CSDL. Không thêm việc chạy nền.
- Phần Android vẫn không đọc CSDL, không quy đổi đơn vị ([đặc tả widget](home-widget.md)).
- Mục 9 không đặt mốc thời gian mới. Phương án C chỉ dùng lại mốc 2 giờ đã có của lịch uống ([lịch kế hoạch](planner.md), "Uống thêm gần giờ lịch"; khung của `matchDoseToScheduleWindow` trong `health_engine`), nếu chủ dự án chọn.

## Nguồn

Không có số hay quy tắc chuẩn mới. Hệ số quy hợp chất ra nguyên tố đã có trong gói dữ liệu (`tools/build_pack.py`); widget chỉ dùng lượng app đã quy đổi.

## Thiết kế kỹ thuật

### Mục 2. Lượng chất trên widget khi nhập theo hợp chất

- `AppCoordinator._widgetScheduleDetail`: thành phần có `isCompound == true` thì hàm lượng lấy `amountPerServing`/`unit`, nhân `servings`. Đây là lượng nguyên tố app đã quy đổi, cùng số với chi tiết sản phẩm và nhật ký. Chưa quy đổi được (`amountPerServing == null`) thì chỉ hiện tên chất, không kèm số.
- Thành phần không phải hợp chất giữ cách đã duyệt: ưu tiên số trên nhãn (`labelAmount`/`labelUnit`), vd. "Vitamin D 2.000 IU".
- PR code sửa [đặc tả widget](home-widget.md) (mục "Dữ liệu & Bản chụp" và quyết định 2A) thêm ngoại lệ này.

### Mục 10. Chỉ lưu chi tiết khi có widget

- Bản chụp `wholewell_dose_widget` chia hai phần:
  - **Phần giờ:** ngày, cờ có lịch, giờ uống, mã lịch, các lịch đã đánh dấu. Lưu như hiện nay, kể cả khi chưa có widget, để widget mới đặt hiện ngay giờ và nút ghi. Phần này không có tên sản phẩm hay chất.
  - **Phần chi tiết** (`details`): tên sản phẩm, lượng uống, thành phần chất. Chỉ lưu khi có ít nhất một widget.
- Pigeon `HomeWidgetHostApi` thêm `bool hasDoseWidget()`: Android đếm `AppWidgetManager.getAppWidgetIds` của `DoseWidgetProvider`. `HomeWidgetService` thêm hàm tương ứng; bản giả có cờ để test.
- `AppCoordinator` hỏi `hasDoseWidget()` lúc khởi động và mỗi lần quay lại app (`resume`, đã có). Không có widget thì gửi `detailsJson` rỗng (`{}`) và không dựng chi tiết. Cờ có widget nằm trong khóa chống gửi trùng (`_sentWidget`), nên vừa đặt widget rồi mở app là gửi lại đủ chi tiết.
- Android chặn thêm một lớp:
  - `DoseWidgetProvider.update` không có widget thì xóa khóa `details` thay vì ghi.
  - `onDisabled` (gỡ widget cuối) xóa `details`, cùng lúc hủy chuông làm mới như hiện nay.
  - Quyết định "giữ hay xóa chi tiết" là hàm thuần trong `DoseWidgetLogic`, có test JVM.
- Widget có giờ mà chưa có chi tiết (mới đặt, hoặc bản chụp cũ khi nâng cấp app) thì giữ cách hiện đã duyệt: "N sản phẩm". Thêm dòng phụ "Mở app để hiện tên và thành phần" (xem thiết kế).
- Nâng cấp từ bản trước: chưa có widget thì lần đồng bộ đầu tiên của bản mới xóa `details` cũ.
- Chính sách quyền riêng tư (`docs/privacy-policy.md`, `privacy_policy_text.dart`, trang đăng qua `pages.yml`): câu về widget nói rõ tên sản phẩm, lượng uống, thành phần chỉ lưu khi có widget, gỡ widget cuối cùng thì xóa.

### Mục 9. Ghi nhanh buổi tập và buổi theo lịch

Chủ dự án chọn **C** ngày 22/12/2026 (màn và chữ ở [thiết kế](../design/kiem-toan-s24-muc-2-9-10.md)). A và B đã cân nhắc, không chọn.

- **A. Báo rõ, giữ quy tắc khớp.** Vẫn khớp buổi chưa đánh dấu cùng hoạt động, gần giờ nhất trong ngày. Dòng ở Gần đây có thêm dòng "Thay cho buổi {giờ} theo lịch". Thông báo sau khi ghi nêu buổi đã đánh dấu. Muốn ghi thêm thì chạm dòng để mở biểu mẫu, chọn "Ghi thêm".
- **B. Ghi nhanh luôn là ghi thêm.** Không bao giờ đánh dấu buổi theo lịch; đánh dấu bằng thẻ ở Hôm nay hay biểu mẫu. Bỏ tiêu chí "ghi nhanh đánh dấu buổi đó" của [đặc tả ghi nhanh](workout-quick-log.md).
- **C. Dùng lại mốc 2 giờ của lịch uống (đã chốt).**
  - Ghi nhanh chỉ đánh dấu buổi cách giờ ghi không quá 2 giờ. Xa hơn thì ghi thêm: buổi theo lịch vẫn chờ, vẫn nhắc.
  - Thông báo sau khi ghi nêu buổi đã đánh dấu, như A.
  - Biểu mẫu Thêm buổi tập vẫn hiện khối chọn cho mọi buổi khớp trong ngày. Trong 2 giờ thì chọn sẵn "Thay cho buổi theo lịch" như hiện nay; xa hơn thì chọn sẵn "Ghi thêm".
  - Code: `isNearPlanSession` (`workout_plans.dart`). Ghi nhanh chỉ đánh dấu buổi khớp khi gần giờ; màn chọn sẵn theo cùng hàm, theo giờ đang chọn tới khi người dùng tự chọn. Mốc 2 giờ là hằng số `scheduleMatchWindowMinutes` của `health_engine`, dùng chung với khớp lần uống gần giờ lịch (`matchDoseToScheduleWindow`, lệch không quá 120 phút, đúng 2 giờ vẫn tính). Khi viết đặc tả ghi nhầm khung ở `schedule_phase.dart`; sửa lại khi code.
- Vì sao chọn C: ca 06:00 và 20:00 đúng ngay mà người dùng không phải để ý; ghi gần giờ lịch vẫn một chạm; quy tắc trùng với lịch uống nên dễ hiểu. A vẫn đánh dấu sai nếu người dùng không đọc dòng phụ. B bắt người tập đúng lịch phải đánh dấu thêm một lần.

## Tiêu chí đạt

**Mục 2**

- [x] 1.500 mg canxi carbonat, chọn lượng hợp chất: widget ghi "Canxi 600 mg" với 1 khẩu phần, "Canxi 300 mg" với nửa khẩu phần, "Canxi 1.200 mg" với 2 khẩu phần.
- [x] 600 mg canxi, chọn lượng nguyên tố: "Canxi 600 mg" như cũ. Vitamin D 2.000 IU: "Vitamin D 2.000 IU", nửa khẩu phần "Vitamin D 1.000 IU", như cũ.
- [x] Hợp chất chưa quy đổi được: chỉ tên chất, không có số.

**Mục 10**

- [x] Chưa đặt widget: bản chụp không có `details` _(test Dart với bản giả, test JVM cho hàm quyết định; máy ảo API 35 bản dev 22/12/2026: mở app khi chưa có widget, tệp `wholewell_dose_widget` chỉ có phần giờ)_.
- [x] Vừa đặt widget: widget hiện ngay giờ, số sản phẩm, nút ghi và dòng "Mở app để hiện tên và thành phần". Mở app thì có tên, lượng, chất _(test JVM, test Dart; máy ảo API 35 bản dev 22/12/2026, đặt bằng launcher: "21:22 · Sắp tới · 1 sản phẩm · Mở app để hiện tên và thành phần", quay lại app thì "Canxi D3 thử widget · 1 viên", "Canxi 600 mg · Vitamin D 1.000 IU"; S24 bản prod, chủ dự án tự thử, đúng như thiết kế)_.
- [x] Gỡ widget cuối: `details` bị xóa, phần giờ còn _(test Dart; máy ảo API 35 bản dev 22/12/2026: gỡ widget khi app ở nền, không mở lại, tệp mất `details`, còn phần giờ; đặt lại widget thì hiện dòng "Mở app để hiện tên và thành phần")_.
- [x] Chính sách quyền riêng tư khớp; `privacy_rules_test` qua.

**Mục 9**

- [x] Lịch 20:00 gồm Đạp xe. Ghi nhanh Đạp xe lúc 06:00: buổi 20:00 vẫn chờ, vẫn nhắc; thông báo "Đã ghi Đạp xe · 25 phút".
- [x] Ghi nhanh lúc 19:00: buổi 20:00 thành đã tập; thông báo "Đã ghi Đạp xe · 25 phút, tính cho buổi 20:00 theo lịch"; Hoàn tác trả buổi về chưa đánh dấu.
- [x] Lệch đúng 2 giờ thì tính là gần, như lịch uống ("không quá 2 giờ").
- [x] Biểu mẫu, chọn Đạp xe lúc 06:00: khối chọn hiện, chọn sẵn "Ghi thêm". Lúc 19:00: chọn sẵn "Thay cho buổi theo lịch".

## Ngoài phạm vi

- Mục 4 (đọc nhãn giống ảnh chụp): giới hạn đã biết, còn đo trên nhãn thật.
- Widget mới đặt tự có tên ngay khi chưa mở app: phải chạy Dart nền để đọc CSDL, là việc chạy nền mới.
- Đổi quy tắc khớp của biểu mẫu Thêm buổi tập, ngoài phần chọn sẵn của phương án C.

## Đã chốt (chủ dự án, 22/12/2026)

1. Mục 9: phương án C.
2. Mục 10: khi chưa có widget vẫn giữ phần giờ (không có tên sản phẩm hay chất), để widget mới đặt hiện ngay giờ và nút ghi.
