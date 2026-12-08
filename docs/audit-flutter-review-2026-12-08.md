# WholeWell — rà soát Flutter toàn app

Ngày 08/12/2026 · Bản kiểm nhánh `feat/bo-tab-nhat-ky` tại `8e3eafc` (gồm `main` tại `9db27d9`) · Các mục dưới đây đang mở.

**Đề nghị xử lý theo thứ tự:** mục 2 (nhỏ, liên quan quyền riêng tư) → 1 → 5 → 4 → 3, rồi các mục trung bình. Mục 1, 2, 3, 5 sửa lỗi và hạ tầng, không đổi giao diện. Mục 4 đổi cách dựng màn Hôm nay, nên cần đặc tả trước theo quy trình trong `AGENTS.md`. Phần B là việc dọn nhỏ của nhánh bỏ tab Nhật ký, nên làm trước khi mở PR của nhánh đó.

## A. Toàn app

### 1. Lỗi Dart trong bản phát hành không ai thấy được

App không gắn `FlutterError.onError` hay `PlatformDispatcher.instance.onError`. Play Console chỉ ghi crash native và ANR. Exception Dart không làm app sập nên không hiện ở đó. Lỗi chỉ in ra console, tức là mất hẳn trên máy người dùng. [main](../app/lib/main.dart#L18)

Thêm vào đó, mã app có 41 chỗ `on Object` nuốt lỗi mà không ghi lại. Có vài Future được gọi `unawaited` mà không bắt lỗi, nên lỗi của chúng thành lỗi không ai xử lý:
- `_loadJournalDays` trong [today_view_model.dart:179](../app/lib/ui/today/view_models/today_view_model.dart#L179);
- `TableCache` ném lại `Error` bên trong một truy vấn chạy `unawaited` ([table_cache.dart:187](../app/lib/data/repositories/table_cache.dart#L187)).

**Hướng sửa:** gắn bộ bắt lỗi toàn cục. Bộ này ghi vào một tệp log xoay vòng trên máy (giới hạn dung lượng, không chứa dữ liệu sức khỏe, không gửi đi đâu). Người dùng tự xuất tệp log khi báo lỗi, ví dụ ở Tôi → Quyền riêng tư. Cách này vẫn đúng quy tắc không dùng SDK báo lỗi của bên thứ ba. Ở các chỗ `on Object` có chủ đích, nên ghi lỗi vào log trước khi bỏ qua.

**Nghiệm thu:** ném lỗi giả trong một callback của widget và trong một Future `unawaited`. Cả hai phải được ghi vào log, app vẫn chạy. Log không chứa tên chất, lượng, tên sản phẩm hay hồ sơ. Xuất được log qua bộ chọn tệp.

### 2. Ảnh nhãn không bao giờ bị xóa

Ảnh nhãn đi theo hai đường: chụp bằng document scanner, hoặc chọn từ thư viện qua `image_picker`. Ảnh nằm trong thư mục cache của app, không được mã hóa. `ScanProductViewModel` giữ đường dẫn ảnh trong `_imagePaths` nhưng không bao giờ xóa tệp, cả khi lưu xong, khi hủy lẫn khi `removeImage`. Ảnh vì thế dồn dần theo thời gian. [Danh sách ảnh](../app/lib/ui/supplements/view_models/scan_product_view_model.dart#L81) · [Bỏ một ảnh](../app/lib/ui/supplements/view_models/scan_product_view_model.dart#L259)

Hai việc liên quan:
- `pickImage(imageQuality: 95)` không đặt `maxWidth`, nên ảnh độ phân giải đầy đủ bị nén lại: chậm và tốn RAM. ML Kit chỉ cần cạnh dài khoảng 2.000–2.500 px. [ocr_service.dart:85](../app/lib/data/services/ocr_service.dart#L85)
- App không gọi `retrieveLostData`. Trên máy yếu, Android có thể đóng màn của app khi camera mở, và kết quả chụp sẽ mất.

[privacy-policy.md](privacy-policy.md) hiện chưa nói ảnh có được giữ lại hay không.

**Hướng sửa:** xóa tệp ảnh khi lưu sản phẩm xong, khi hủy luồng chụp, khi `removeImage` và khi ViewModel bị hủy. Lúc mở app, dọn các ảnh tạm còn sót lại. Đặt `maxWidth`/`maxHeight` cho `pickImage`. Xử lý `retrieveLostData`. Thêm một câu về việc này vào chính sách quyền riêng tư.

**Nghiệm thu:** chụp hai ảnh, xóa một ảnh, rồi lưu sản phẩm: thư mục cache không còn ảnh nào. Chụp rồi hủy luồng: cũng không còn ảnh. Ảnh chọn từ thư viện có cạnh dài không vượt mức đã đặt.

### 3. Dung lượng và bộ nhớ ở lần chạy đầu

APK chứa `food_library.db` 17 MB không nén, cộng `dsld_library.db.gz` 23,7 MB. Lần chạy đầu, app chép thư viện món ra thêm một bản 17 MB và giải nén DSLD thành 113 MB (94.612 sản phẩm). Tổng cộng app chiếm khoảng 170 MB trở lên trên máy.

`_extract` nạp nguyên tệp asset vào RAM qua `bundle.load`, rồi `Isolate.run` sao chép thêm mảng byte đó sang isolate. Đỉnh bộ nhớ của lần chạy đầu vì thế cao hơn cần thiết. [bundled_db_asset_store.dart:128](../app/lib/platform/bundled_db_asset_store.dart#L128)

**Hướng sửa:**
- Nén gz cả thư viện món.
- Giải nén theo từng khối, đọc asset dần thay vì nạp một lần. Nếu vẫn cần dùng isolate, chuyển dữ liệu bằng `TransferableTypedData` để khỏi sao chép.
- Cân nhắc lọc DSLD chỉ giữ những gì app thực sự dùng, ví dụ bỏ các cột hay sản phẩm không có mã vạch. Việc này đổi dữ liệu, nên cần chủ dự án duyệt.

**Nghiệm thu:** đo kích thước APK prod arm64, dung lượng app trên máy sau lần chạy đầu, và đỉnh RAM khi giải nén, trước và sau khi sửa, trên cùng một máy.

### 4. Màn Hôm nay nặng và khó bảo trì

- [today_screen.dart](../app/lib/ui/today/widgets/today_screen.dart) dài 1.708 dòng, khoảng 20 widget riêng trong một tệp.
- Cả màn là một `ListView` dựng hết các phần tử một lúc ([:206](../app/lib/ui/today/widgets/today_screen.dart#L206)). Mọi lần `TodayViewModel` báo thay đổi đều dựng lại toàn màn ([:175](../app/lib/ui/today/widgets/today_screen.dart#L175)). ViewModel này lại nghe rất nhiều nguồn: cài đặt, danh mục, sao lưu, ngày đang xem, lịch.
- Logic xét giờ uống (`classifyNextDosePhase`, `offersTakeEarly`, kiểm qua ngày) nằm trong widget `_NextDoseCardState._markSlotTaken` thay vì ViewModel. [today_screen.dart:443](../app/lib/ui/today/widgets/today_screen.dart#L443)

**Hướng sửa:**
- Chuyển sang `CustomScrollView` với sliver.
- Cho mỗi thẻ một kênh báo riêng, như đã làm với thẻ Nước (`waterChanges`).
- Chuyển logic giờ uống vào ViewModel, có test đơn vị.
- Tách mỗi thẻ ra tệp riêng trong `ui/today/widgets/`.

Cần đặc tả trước khi code.

**Nghiệm thu:** chạy `tools/perf/run_perf.py` trước và sau khi sửa: số khung hình chậm khi ghi nước và khi đánh dấu đã uống phải giảm. Test hiện có của Hôm nay vẫn qua. Các ca pha giờ uống (sớm, đúng khung, quá khung, qua nửa đêm) có test riêng cho ViewModel.

### 5. Bản CSDL giả trong bộ nhớ có thể chạy khác bản thật

Interface `JournalRepository` có khoảng 190 phương thức ([repository.dart:20](../packages/journal_db/lib/src/repository.dart#L20)). Bản giả `InMemoryJournalRepository` (khoảng 1.650 dòng, [repository.dart:256](../packages/journal_db/lib/src/repository.dart#L256)) được viết tay song song với bản drift thật. Hai bản đã từng chạy khác nhau: rà soát 03/12, mục 6, ghi nhận giao dịch lỗi không được hoàn tác ở bản giả. Mỗi phương thức mới phải viết hai lần.

**Hướng sửa:** test app dùng drift thật với `NativeDatabase.memory()` (sqlite3mc đã có sẵn qua build hook), rồi bỏ dần bản giả. Tách interface theo nhóm: nhật ký món, bổ sung và kho, lịch, cài đặt, sao lưu.

**Nghiệm thu:** `testApp()` chạy trên drift trong bộ nhớ. Toàn bộ test app vẫn qua. Có ca kiểm giao dịch lỗi giữa chừng không để lại dữ liệu dở. Thời gian chạy bộ test không tăng quá mức chấp nhận được (ghi số đo vào PR).

### Mức trung bình

6. **Kiểm thử.** Test đang đặt tên theo đợt rà soát (`audit_fixes_a_test`, `batch1_audit_fixes_test`, `quality_review_test`…) thay vì theo tính năng, nên khó biết tính năng nào đã được phủ. Repo cũng chưa có `integration_test` nào. Các luồng sống còn nên có test chạy trên máy ảo trong `release.yml`: khôi phục bản sao lưu, bấm "Đã uống" khi app đã đóng, mở app khi máy đang khóa.

7. **Dữ liệu nhắc giờ nằm ngoài CSDL mã hóa.** Khung giờ nhắc và tên sản phẩm sắp hết (khi người dùng bật hiện tên) được lưu dạng chữ rõ trong SharedPreferences. [ReminderScheduler.kt:40](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderScheduler.kt#L40) Đặc tả đã chấp nhận điều này, vì cần đọc được ngay sau khi khởi động lại máy. Tuy vậy, [privacy-policy.md](privacy-policy.md) chưa nói. Nên thêm một câu vào chính sách.

8. **`AppCoordinator` phụ thuộc vào giao diện.** Lớp này nằm ở `config/` nhưng import widget của tính năng Lịch (`reminder_confirm_sheet.dart`) và `material_ui`. [app_coordinator.dart:19](../app/lib/config/app_coordinator.dart#L19) · [:41](../app/lib/config/app_coordinator.dart#L41) Nên mở sheet qua route, để coordinator chỉ dùng `go_router`.

9. **Chỉ build `arm64-v8a`.** Các máy 32-bit giá rẻ (Android Go) sẽ không cài được. [build.gradle.kts:45](../app/android/app/build.gradle.kts#L45) Chưa có ADR nào ghi lại quyết định này. Nên ghi vào ADR 0014, hoặc bổ sung `armeabi-v7a` nếu muốn phủ những máy đó.

10. **[status.md](status.md) dài 853 dòng, viết như nhật ký.** Đầu tệp vẫn ghi lỗi của rà soát 03/12 là "đang mở", trong khi mục 96 đã sửa phần lớn. Hiện không còn một chỗ duy nhất cho biết lỗi nào thật sự còn mở. Nên có một bảng "Đang mở" ngắn ở đầu tệp (mục, báo cáo gốc, trạng thái), hoặc chuyển sang GitHub Issues.

## B. Nhánh bỏ tab Nhật ký (`8f07be7`, `ee56db2`, `8e3eafc`)

Không có lỗi chặn. Định dạng, `flutter analyze` và test app đều sạch. Nên dọn các mục sau trước khi mở PR.

11. **Tài liệu và chú thích vẫn nói về tab Nhật ký.**
    - [mvp-overview.md:14-15](design/mvp-overview.md#L14), dòng 54 và 111 vẫn ghi "Thanh dưới 4 mục: Hôm nay · Nhật ký · Bổ sung · Tôi" và "Nút nổi Ghi ở Hôm nay và Nhật ký". Cần cập nhật theo `today-diary-merge`.
    - Các chú thích còn gọi là "tab Nhật ký": [diary_view_model.dart:1](../app/lib/ui/diary/view_models/diary_view_model.dart#L1), [settings_repository.dart:152](../app/lib/data/repositories/settings_repository.dart#L152), [ui_state_keys.dart:9](../app/lib/data/repositories/ui_state_keys.dart#L9), [pump_app.dart:241](../app/test/helpers/pump_app.dart#L241), [eligibility_caution_water_test.dart:439](../app/test/eligibility_caution_water_test.dart#L439).

12. **Chú thích của `_selectTab` không khớp với code.** Chú thích ghi "Rời Hôm nay sang Bổ sung, Tôi", nhưng code đưa về hôm nay ở **mọi** lần đổi tab, kể cả khi quay lại Hôm nay. Hành vi này đúng: qua nửa đêm khi đang ở tab Bổ sung, quay lại Hôm nay sẽ thấy đúng ngày mới. Chỉ cần sửa chú thích. [home_screen.dart:121](../app/lib/ui/home/widgets/home_screen.dart#L121)

13. **Một tiêu chí trong đặc tả không khớp với thực tế.** Tiêu chí "mở Bổ sung, **Tôi** từ thông báo đúng tab" đã được đánh dấu xong. Nhưng hiện chỉ có đường mở tab Bổ sung từ thông báo, không có đường nào mở tab Tôi. Nên sửa câu tiêu chí. [today-diary-merge.md:47](specs/today-diary-merge.md#L47)

14. **Thiếu kiểm `mounted` sau `await`.** `_pickDay` gọi `vm.setDay` sau `await pickDate(...)` mà không kiểm `mounted`. Lỗi này có từ trước, chưa gây hỏng gì. Sửa bằng cách thêm `if (!mounted) return;`. [diary_day_screen.dart:34](../app/lib/ui/diary/widgets/diary_day_screen.dart#L34)

15. **Về trải nghiệm, ghi lại để chủ dự án cân nhắc, không phải lỗi.** Ở Nhật ký ngày, muốn đổi sang ngày bên cạnh giờ phải mở lịch, hoặc quay lại Hôm nay rồi bấm ‹ ›. Đây là lựa chọn đã chốt ngày 08/12/2026.

## Điểm làm tốt, cần giữ

- MVVM rõ ràng. Luật phụ thuộc được `architecture_rules_test.dart` kiểm, danh sách vi phạm chỉ được giảm.
- Engine viết bằng Dart thuần, kết quả được so với bản Python qua fixtures.
- `DbOpener` xử lý kỹ các trường hợp bị ngắt giữa chừng khi khôi phục hoặc đổi khóa. Phần dò và nâng lược đồ chạy trên isolate.
- Việc nặng không chạy trên luồng giao diện: drift dùng `createInBackground`, thư viện món và DSLD mở ở isolate.
- `TableCache` dùng số thứ tự thay đổi để không trả dữ liệu cũ sau khi ghi, và gộp các lần làm mới.

## Phạm vi kiểm chứng

- Đọc sâu: `main.dart`, `bootstrap.dart`, `app_coordinator.dart`, `dependencies.dart`, `app_router.dart` (phần tạo ViewModel), `table_cache.dart`, `today_screen.dart`, `today_view_model.dart`, `opener.dart` (luồng mở), `bundled_db_asset_store.dart`, `ocr_service.dart`, `backup_file_service.dart`, `AndroidManifest.xml`, `build.gradle.kts`, phần lưu trữ trong `ReminderScheduler.kt`, và diff của nhánh bỏ tab Nhật ký.
- Quét toàn `app/lib` tìm mẫu lỗi thường gặp: `ListView` dựng hết phần tử với danh sách không giới hạn, `addListener` thiếu `removeListener`, ViewModel thiếu `dispose`, `Timer`, giải mã ảnh, `print`, `// ignore`, `TODO`. Ngoài các mục đã nêu ở trên, không thấy vấn đề nào khác.
- Chưa đọc sâu: luồng nhập nhãn và DSLD, sao lưu Drive, phần lớn Kotlin nhắc giờ, `design_system`, `platform_bridge`. Các phần này đã có báo cáo 02/12 và 03/12.
- Kết quả chạy trên Windows (Flutter 3.50.1):
  - `dart format`: không tệp nào đổi.
  - `flutter analyze` (app): không có lỗi nào.
  - Test app: 959 qua, 8 bỏ qua (nhiều khả năng là golden, chỉ chạy trên Linux).
  - `health_engine`: 458 qua. `journal_db`: 203 qua.
  - Chưa chạy: test của các package còn lại, test Kotlin, đo trên máy thật.
