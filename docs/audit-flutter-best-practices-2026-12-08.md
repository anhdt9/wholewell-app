# Rà soát sai khác so với Flutter Best Practices — WholeWell

Ngày: 08/12/2026 · Nhánh kiểm tra ban đầu: `docs/thu-may-ao-json-tam` tại `39dca42` (nối sau `main` tại `8ba2b2e`).
Cập nhật rà soát lại: 09/12/2026 · `main` tại `9620bfe` (sau PR `#180`–`#183` và commit sửa bổ sung hộp thoại `9620bfe`). Các điểm đã vá hoặc được chủ dự án chốt giữ nguyên ở [status.md](status.md#L881-L952) đã được đánh dấu lại; danh sách mọi việc **đã xong / còn chưa fix** nằm ở **Mục 9**, và đánh giá UX chi tiết từng nhóm màn hình nằm ở **Mục 10**.

Báo cáo này rà toàn bộ mã nguồn (`app/`, 7 package trong `packages/`, cấu hình Android/Kotlin) đối chiếu trực tiếp với khuyến nghị chuẩn của Flutter/Dart về vòng đời tài nguyên, quản lý trạng thái (`ChangeNotifier`/`Command`), điều hướng (`go_router`), hiệu năng dựng widget, form/A11y và cấu hình build phát hành.

---

## 1. Kết quả kiểm tra tự động (Windows, Flutter 3.50.1)

| Hạng mục | Lệnh / phạm vi | Kết quả |
|---|---|---|
| Định dạng | `dart format --output=none --set-exit-if-changed app packages` | Đạt (`422` tệp, `0` đổi) |
| Phân tích tĩnh | `flutter analyze` (`app`, `app_core`, `design_system`, `platform_bridge`) & `dart analyze` (`health_engine`, `journal_db`, `food_library`, `dsld_library`) | Sạch (`No issues found!`) |
| Gói dữ liệu | `python tools/verify_pack.py` | Đạt (`schema 2`, `40` chất, `16` nhóm, `57` hoạt động) |
| Test 7 package | `health_engine` (`+458`), `journal_db` (`+204`), `food_library` (`+2`), `dsld_library` (`+2`), `app_core` (`+8`), `design_system` (`+21 ~4`), `platform_bridge` (`+2`) | Đạt (`~4` ca `golden` bỏ qua trên Windows) |
| Test `app` | `flutter test --no-pub --exclude-tags golden` | Đạt (`+989 ~2`; `~2` ca seed bỏ qua do thiếu biến môi trường; `golden` loại qua cờ trên Windows) |
| Test Kotlin JVM | `testProdDebugUnitTest` | Chưa chạy lại trong lượt kiểm tra này |

---

## 2. Điểm làm tốt, đúng chuẩn Flutter (nên giữ)

- **Kiến trúc MVVM & luật phụ thuộc tự động hóa:** `very_good_analysis` (v11 kèm `strict-casts`, `strict-inference`, `strict-raw-types`) và [architecture_rules_test.dart](../app/test/architecture_rules_test.dart) chặn sớm các phản mẫu: cấm `context.watch`, `Consumer`, `Selector`, `ChangeNotifierProvider.value`; cấm `DateTime.now()`; cấm ViewModel nhập `material_ui`/`provider`/`journal_db.dart`; cấm widget nhập `data/` hay plugin phần cứng; khóa `AppCoordinator` không nhập UI; khóa Material 3, thang chữ, `AppSpacing` và ARB.
- **Tầng CSDL & xử lý nặng ngoài UI:** SQLite3MultipleCiphers dùng `NativeDatabase.createInBackground`, `WAL`, `PRAGMA foreign_keys = ON`, `temp_store = MEMORY`; dò/nâng lược đồ và nén/mã hóa Argon2id–ChaCha20 chạy trên `Isolate.run`; giải nén thư viện dùng `TransferableTypedData`; [TableCache](../app/lib/data/repositories/table_cache.dart) chống race condition bằng `seq`.
- **An toàn lỗi & điều khiển ô nhập:** Đã gắn `FlutterError.onError`, `PlatformDispatcher.onError` và `ErrorReporter` ghi log xoay vòng không PII tại [error_log.dart](../app/lib/data/services/error_log.dart); các `TextEditingController` và `FocusNode` trên form được `dispose()` đầy đủ.

---

## 3. Các điểm sai khác với Flutter Best Practices — Mức cao

### 3.1. Bỏ sót giải phóng tài nguyên native và isolate khi hủy `AppBootstrap` — **Đã sửa (PR `#182`)**

- **Chỗ gặp:**
  - [MlKitOcrService.dispose](../app/lib/data/services/ocr_service.dart#L283) đóng native `TextRecognizer` và `DocumentScanner`, nhưng [AppBootstrap.dispose](../app/lib/config/bootstrap.dart#L387-L401) không gọi `unawaited(ocr.dispose())`.
  - [FoodLibraryService](../app/lib/data/services/food_library_service.dart#L13-L57) không override `dispose()` để gọi `_library?.close()` (trái với [DsldLibraryService.dispose](../app/lib/data/services/dsld_library_service.dart#L45)), khiến background SQLite isolate của thư viện món không được đóng khi `AppBootstrap.dispose()` chạy.
- **Hướng sửa:** Gọi `unawaited(ocr.dispose())` trong `AppBootstrap.dispose()`, và override `dispose()` trên `FoodLibraryService` để đóng `_library?.close()`.

### 3.2. Gọi `Listenable.merge([...])` trực tiếp trong `build()` ở 12 màn/widget — **Đã sửa phần rủi ro cao (PR `#182`)**

- **Vấn đề:** Tạo instance `Listenable.merge` mới trên mỗi lần `build()` khiến `ListenableBuilder.didUpdateWidget` hủy và đăng ký lại listener liên tục. Nguy hiểm nhất là khi màn con được push bằng `Navigator.push` và bên gọi `vm.dispose()` trong `finally` ngay khi màn đóng: khung hình exit animation chạy thêm một nhịp `build()` sẽ đăng ký lại lên `ChangeNotifier` đã `dispose`, gây lỗi `A ChangeNotifier was used after being disposed`. Chính mã nguồn đã ghi chú sửa lỗi này tại [label_food_screen.dart](../app/lib/ui/food/widgets/label_food_screen.dart#L82-L83) và [schedule_pause_sheets.dart](../app/lib/ui/common/schedule_pause_sheets.dart#L63-L64).
- **13 điểm `build()` còn lại (trong 12 tệp):**
  - Rủi ro cao nhất (màn con tự `dispose()` ViewModel trong `finally` của bên gọi): [edit_food_screen.dart](../app/lib/ui/food/widgets/edit_food_screen.dart#L119), [food_portion_screen.dart](../app/lib/ui/food/widgets/food_portion_screen.dart#L85).
  - Các màn/widget khác còn tạo trong `build()`: [water_log_screen.dart](../app/lib/ui/log/widgets/water_log_screen.dart#L123), [workout_log_screen.dart](../app/lib/ui/log/widgets/workout_log_screen.dart#L121) và [#L341](../app/lib/ui/log/widgets/workout_log_screen.dart#L341), [day_times_screen.dart](../app/lib/ui/me/widgets/day_times_screen.dart#L55), [notification_settings_screen.dart](../app/lib/ui/me/widgets/notification_settings_screen.dart#L92), [privacy_screen.dart](../app/lib/ui/me/widgets/privacy_screen.dart#L61), [profile_screen.dart](../app/lib/ui/me/widgets/profile_screen.dart#L136), [today_doses_screen.dart](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L514), [dsld_search_results.dart](../app/lib/ui/supplements/widgets/dsld_search_results.dart#L22), [product_boxes_screen.dart](../app/lib/ui/supplements/widgets/product_boxes_screen.dart#L195), [supplement_dose_screen.dart](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L296).
- **Hướng sửa:** Chuyển sang `late final Listenable _changes = Listenable.merge([...]);` trong `State` (cập nhật ở `didUpdateWidget` nếu `viewModel` đổi) hoặc cấp `Listenable` đã gộp sẵn từ ViewModel / hàm mở sheet.

### 3.3. Gọi `notifyListeners()` sau `await` thiếu cờ `_disposed` & `StatefulWidget` thiếu `didUpdateWidget` — **Đã sửa phần lớn (PR `#182`, còn `DriveService`)**

- **Thiếu `_disposed` guard:**
  - [DriveService.checkState](../app/lib/data/services/drive_service.dart#L68), [DsldLibraryService.ensureOpen](../app/lib/data/services/dsld_library_service.dart#L40), [FoodLibraryService.attach](../app/lib/data/services/food_library_service.dart#L30) và [SupplementsViewModel.retry](../app/lib/ui/supplements/view_models/supplements_view_model.dart#L165-L171) gọi `notifyListeners()` sau `await` (hoặc sau khi `dispose()` có thể đã chạy) mà chưa kiểm `_disposed`.
- **Thiếu `didUpdateWidget` khi nhận `viewModel` qua tham số widget:**
  - Chỉ 4 màn (`HomeScreen`, [TodayScreen](../app/lib/ui/today/widgets/today_screen.dart#L59), [SupplementsScreen](../app/lib/ui/supplements/widgets/supplements_screen.dart#L37), [SupplementDoseScreen](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L74)) cập nhật listener khi `widget.viewModel` đổi.
  - Các `StatefulWidget` khác có gắn listener hoặc tạo trạng thái dẫn xuất từ `widget.viewModel` trong `initState` đều chưa có `didUpdateWidget`: `AddFoodScreen`, `EditFoodScreen`, `FoodPortionScreen`, `LabelFoodScreen`, `MeScreen`, `ProfileScreen`, `OnboardingFlow`, `BodyProfileScreen`, `ScanProductScreen`.

### 3.4. Chưa kiểm `messenger.mounted` trước khi dùng `messenger.context` sau `await` — **Chốt giữ nguyên ([status.md](status.md#L888))**

- **Chỗ gặp:** [AppFeedback.show](../app/lib/ui/common/common_widgets.dart#L60-L62) truy cập `messenger.context` để đọc `MediaQuery.accessibleNavigationOf`. [delete_undo.dart](../app/lib/ui/common/delete_undo.dart#L17) kiểm `if (!messenger.mounted) return;`, nhưng [today_screen.dart](../app/lib/ui/today/widgets/today_screen.dart#L86-L112) (`_quickAddWater`, `_undoQuickWater`, `_hideWarnings`) và [next_dose_card.dart](../app/lib/ui/today/widgets/next_dose_card.dart#L88-L97) (`_hide`) gọi `AppFeedback.show(messenger, ...)` sau `await` mà không kiểm. Nếu `ScaffoldMessengerState` đã unmount trong lúc chờ, truy cập `messenger.context` sẽ ném assertion error.
- **Hướng sửa:** Đặt `if (!messenger.mounted) return;` ngay đầu `AppFeedback.show`.

### 3.5. Pha trộn `go_router` với `Navigator.push` và dựa vào `state.extra` không tuần tự hóa

- **Chỗ gặp:**
  - Nhiều màn con vẫn mở bằng `Navigator.of(context).push(MaterialPageRoute(...))` kèm tự tạo/hủy ViewModel trong widget: [diary_entry_tile.dart](../app/lib/ui/diary/widgets/diary_entry_tile.dart#L61-L65), [add_food_screen.dart](../app/lib/ui/food/widgets/add_food_screen.dart#L102-L175), [product_detail_screen.dart](../app/lib/ui/supplements/widgets/product_detail_screen.dart#L31-L91), [scan_product_screen.dart](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L131-L150), [timetable_screen.dart](../app/lib/ui/schedule/widgets/timetable_screen.dart#L78-L92), [me_screen.dart](../app/lib/ui/me/widgets/me_screen.dart#L78), [confirm_ingredients_screen.dart](../app/lib/ui/supplements/widgets/confirm_ingredients_screen.dart#L38-L42), [product_boxes_screen.dart](../app/lib/ui/supplements/widgets/product_boxes_screen.dart#L35-L39).
  - Các route sửa `/log-water`, `/log-workout`, `/log-supplement` trong [app_router.dart](../app/lib/routing/app_router.dart#L381-L433) truyền object `WaterRecord`, `WorkoutRecord`, `DoseEntry`, `DosePrefill` qua `state.extra`. Nếu hệ điều hành thu hồi Activity khi chạy nền rồi khôi phục stack, `state.extra` mất (`null`) khiến màn sửa rơi về chế độ tạo mới.
  - [isHomeLocation](../app/lib/routing/app_router.dart#L176-L195) dùng whitelist liệt kê tay 15 đường dẫn con dưới `/`; thêm route mới mà quên cập nhật whitelist sẽ bị `redirect` kéo về `/`.

---

## 4. Các điểm sai khác với Flutter Best Practices — Mức trung bình

### 4.1. Cache trực tiếp instance `Widget` trong `State` — **Đã sửa nhánh chữ rỗng (PR `#182`), còn cache widget**

- **Chỗ gặp:** [today_screen.dart](../app/lib/ui/today/widgets/today_screen.dart#L138-L165) giữ `_energy` (và `_lastBody` ở [#L188-L193](../app/lib/ui/today/widgets/today_screen.dart#L188-L193)); [nutrient_section.dart](../app/lib/ui/today/widgets/nutrient_section.dart#L36-L71) giữ `_list` theo tuple `_listKey = (groups, _filter, _openGroups, vm.pack, l10n)`.
- **Sai khác & rủi ro:** Việc lưu `Widget` trong `State` đi ngược mô hình khai báo của Flutter và dễ bỏ sót `InheritedWidget`. Cụ thể trong `TodayNutrientSection`, `_listKey` **không gồm `Theme.of(context)`**; khi danh sách lọc rỗng (`groups.isEmpty`), màu `cs.onSurfaceVariant` đã gắn thẳng vào widget cache nên khi chuyển Sáng ↔ Tối mà dữ liệu/bộ lọc không đổi, màu chữ vẫn giữ nguyên theme cũ. Chuẩn Flutter là tách thành widget con / `ListenableBuilder` theo từng nhánh hẹp và để `StatelessWidget` / `const` xử lý phần dựng lại.

### 4.2. Phạm vi `ListenableBuilder` rộng, `ListView` dựng háo hức & thiếu `Key` — **Đã sửa `SupplementsViewModel` qua 0 giờ (PR `#182`)**

- **Phạm vi dựng lại:** Đa số màn (`DiaryScreen`, `AddFoodScreen`, `WorkoutLogScreen`, `ProfileScreen`, `NotificationSettingsScreen`, `EditScheduleScreen`, `TimetableScreen`, `SupplementsScreen`, `SupplementDoseScreen`, `NutrientDetailScreen`...) đặt một `ListenableBuilder` ở gốc `build()`, dựng lại trọn `Scaffold`/`AppBar`/`FormDialog`/danh sách mỗi lần ViewModel báo đổi.
- **Danh sách không lazy:** Ngoài `AddFoodScreen`, `DsldSearchResults`, `PrivacyPolicyScreen` dùng `ListView.builder`, phần lớn màn danh sách vẫn dùng `ListView(children: [...])` hoặc `SingleChildScrollView(child: Column(...))`.
- **Thiếu `Key` & tính lại trong getter / `build()`:**
  - [confirm_ingredients_screen.dart](../app/lib/ui/supplements/widgets/confirm_ingredients_screen.dart#L133) dựng danh sách dòng có hỗ trợ thêm/xóa mà không gắn `ObjectKey` (khác [label_food_screen.dart](../app/lib/ui/food/widgets/label_food_screen.dart#L309)).
  - [next_dose_card.dart](../app/lib/ui/today/widgets/next_dose_card.dart#L105) hủy và tạo lại `Timer` bên trong `build()`.
  - [SupplementsViewModel](../app/lib/ui/supplements/view_models/supplements_view_model.dart#L61-L162) tính lại `timetable`, `todayPreview`, `overLimitNutrients`, `noticeProducts` mỗi lần getter được gọi và cố định `_day` tại `activate()` (chưa tự đổi ngày khi qua 0 giờ).

### 4.3. Edge-to-edge bottom padding & Predictive Back (Android 14–15+) — **Đã sửa đệm đáy 17 màn (PR `#182`), còn Predictive Back & 1 ô tìm**

- **Thiếu đệm đáy khi đặt `padding` cứng cho `ListView`:** Các màn không có `bottomNavigationBar` nhưng truyền `padding:` trực tiếp vào `ListView` (như [nutrient_detail_screen.dart](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart#L83), `DiaryScreen`, `SourcesScreen`, `PrivacyScreen`, `BackupRestoreScreen`) khiến Flutter không tự chèn `MediaQuery.padding.bottom`, dễ sát/chạm thanh điều hướng cử chỉ trên Android 15+.
- **`canPop: false` tĩnh & thiếu `enableOnBackInvokedCallback`:** [UnsavedChangesScope](../app/lib/ui/core/unsaved_changes.dart#L43-L45) và [HomeScreen](../app/lib/ui/home/widgets/home_screen.dart#L186) đặt `canPop: false` kể cả khi form chưa có thay đổi; [AndroidManifest.xml](../app/android/app/src/main/AndroidManifest.xml) chưa bật `android:enableOnBackInvokedCallback="true"` nên không tận dụng được Predictive Back của Android 14+.

### 4.4. Khởi động, xử lý lỗi bất đồng bộ, biến toàn cục & Form — **Đã sửa đồng bộ nhắc giờ & dọn tệp tạm trước Drive (PR `#182`)**

- **Khởi động trước `runApp()`:** [main.dart](../app/lib/main.dart#L24-L27) parse `reference_pack.json` và 2 manifest JSON trên main isolate trước khi gọi `runApp()`, làm chậm khung hình đầu; sau đó `unawaited(app.start())` không bọc `catch`.
- **Mất cờ đồng bộ khi lỗi trong `AppCoordinator`:** [app_coordinator.dart](../app/lib/config/app_coordinator.dart#L399-L437) chạy `unawaited(_apply())` không có `try/catch` quanh `_applyOnce()`, và đặt `_forceSync = false` trước khi `await _reminders.sync(...)`.
- **Nuốt lỗi & tạo controller lặp ở scanner:** [barcode_service.dart](../app/lib/data/services/barcode_service.dart#L94-L103) tạo/hủy `MobileScannerController` mới mỗi lượt quét từ ảnh, và ở [#L199-L201](../app/lib/data/services/barcode_service.dart#L199-L201) dùng `.catchError((Object _) {})` không ghi qua `ErrorReporter`.
- **Biến toàn cục & `Command` chưa dọn:** [push_once.dart](../app/lib/ui/core/push_once.dart#L8) dùng `bool _pushPending` toàn cục mức file; [edit_food_screen.dart](../app/lib/ui/food/widgets/edit_food_screen.dart#L105-L115) và [workout_log_screen.dart](../app/lib/ui/log/widgets/workout_log_screen.dart#L107-L117) gọi `_vm.delete.execute()` nhưng chưa gọi `delete.clearResult()`; kiểm lỗi form còn trộn giữa `Form`/`TextFormField` (`LabelFoodScreen`) và cờ lỗi thủ công (`WorkoutLogScreen`, `ProductBoxesScreen`, `EditIngredientScreen`, `ProfileScreen`).

### 4.5. Cấu hình build Android & nợ kỹ thuật đang mở

- **Gradle release:** [build.gradle.kts](../app/android/app/build.gradle.kts#L68-L92) bật `isMinifyEnabled = true` nhưng chưa bật `isShrinkResources = true`; đặt `lint { checkReleaseBuilds = false }` thay vì lint baseline; chỉ build `arm64-v8a` (ADR 0014); chưa có mục tiêu `app/ios`.
- **Các mục đã ghi ở bảng "Đang mở" ([status.md](status.md#L11-L21)):** Thay `InMemoryJournalRepository` (~1.650 dòng viết tay song song Drift) bằng `NativeDatabase.memory()`, chuẩn hóa tên test theo tính năng và bổ sung `integration_test` trong `release.yml`.

---

## 5. Đề xuất thứ tự xử lý *(lúc lập báo cáo; mục 1 đã xử lý xong ở PR `#182`, phần còn lại xem [Mục 9](#9-tổng-hợp-những-gì-còn-chưa-fix-tại-main-9eb05c9))*

1. **Ngắn gọn, sửa ngay (ít rủi ro giao diện):**
   - Gọi `ocr.dispose()` trong `AppBootstrap.dispose()` và thêm `dispose()` đóng thư viện cho `FoodLibraryService`.
   - Thêm `if (!messenger.mounted) return;` trong `AppFeedback.show`.
   - Memo hóa `Listenable.merge` ở 13 chỗ (ưu tiên `EditFoodScreen`, `FoodPortionScreen`, `ProductBoxesScreen`, `SupplementDoseScreen`).
   - Bổ sung `_disposed` cho `DriveService`, `DsldLibraryService`, `FoodLibraryService`, `SupplementsViewModel.retry`; thêm `try/catch` và giữ `_forceSync` tới sau `sync()` ở `AppCoordinator._apply`.
2. **Đợt chuẩn hóa kiến trúc & Android:**
   - Truyền ID qua query/path cho `/log-water`, `/log-workout`, `/log-supplement` thay vì `state.extra`; đưa dần các màn `Navigator.push` về `go_router`.
   - Bổ sung `didUpdateWidget` cho `StatefulWidget` nhận `viewModel`, đệm đáy `SafeArea` cho `ListView(padding: ...)` không có `bottomNavigationBar`, và đánh giá bật `isShrinkResources = true`.
3. **Dài hạn:**
   - Bỏ cache `Widget` trong `State` của `TodayScreen`/`TodayNutrientSection`, tách `ListenableBuilder` hẹp, dùng `CustomScrollView`/`SliverList.builder` cho danh sách lớn, và thay `InMemoryJournalRepository` bằng Drift in-memory theo kế hoạch tại [status.md](status.md).

---

## 6. Đánh giá hiệu năng chi tiết (Performance Audit)

**Kết luận tổng quát:** App chưa có điểm nghẽn nghiêm trọng làm treo UI ở các luồng chính (nhiều đường nóng đã được tối ưu bài bản), **nhưng vẫn còn các vấn đề hiệu năng thực tế** — đáng chú ý nhất là gõ tìm món ăn vượt ngưỡng khung hình 120 Hz (`p99 > 10 ms` trên S24 Ultra), tab Bổ sung tính lại trong getter + dựng `ListView` háo hức, ghi log lỗi `flush: true` trên UI isolate, và thiếu số đo mới sau các đợt tách màn hình.

### 6.1. Các đường nóng đã tối ưu tốt

- **Khởi động nguội nhanh, không khóa UI thread:** [main.dart](../app/lib/main.dart#L19-L28) và [bootstrap.dart](../app/lib/config/bootstrap.dart#L54-L63) chỉ nạp `reference_pack.json` (53,7 KB) và 2 manifest JSON trước `runApp()`, rồi mở 2 CSDL thư viện ở nền ([bootstrap.dart](../app/lib/config/bootstrap.dart#L369-L385)). Trên máy thật `SM-S928B` (Galaxy S24 Ultra, profile arm64, flavor `dev`, [s24-big-data.json](perf/2026-11-30-s24-big-data.json#L12-L38)): `to_today_ms` trung vị `340 ms`, `ui_blocked_over_50ms_total_ms = 0`.
- **Giải nén & tìm kiếm FTS5 trên isolate riêng:** [bundled_db_asset_store.dart](../app/lib/platform/bundled_db_asset_store.dart#L86-L144) giải nén theo chunk 1 MB bằng `TransferableTypedData` trong `Isolate.run` và lưu tệp dấu `.sha256` để không băm lại ở các lần mở sau; [library_isolates.dart](../app/lib/data/services/library_isolates.dart#L49-L136) + [background_host.dart](../app/lib/data/services/background_host.dart#L55-L64) chạy FTS5 trên isolate nền và hủy lượt gõ trung gian (`runLatest`).
- **Truy vấn CSDL mã hóa & tách kênh màn Hôm nay:** `DriftJournalRepository` chạy trong isolate nền, đã có index cho các truy vấn nóng theo ngày/thời điểm ([schema.dart](../packages/journal_db/lib/src/schema.dart#L86-L91)) và đọc dòng chất theo batch ([drift_repository.dart](../packages/journal_db/lib/src/drift_repository.dart#L638-L659)). [TodayViewModel](../app/lib/ui/today/view_models/today_view_model.dart#L131-L160) tách riêng kênh nước, memoize báo cáo và các cờ UL; [TodayNutrientSection](../app/lib/ui/today/widgets/nutrient_section.dart#L28) giữ trạng thái cuộn/nhóm; [NutrientDetailViewModel](../app/lib/ui/nutrient/view_models/nutrient_detail_view_model.dart#L286-L333) đã memoize `sevenDays`, `contributions`, `contributionGroups`.

### 6.2. Các vấn đề hiệu năng thực tế còn tồn tại

1. **Trung bình – Cao: Gõ tìm món ăn vượt ngân sách 120 Hz (`8 ms`) & scan toàn bảng `custom_foods`:**
   - **Số đo thực tế (`SM-S928B`, 30/11/2026):** Trong [s24-big-data.json](perf/2026-11-30-s24-big-data.json#L170-L178), `type_search_frames_us` có trung vị `build_p90 = 5.670 µs` và **`build_p99 = 10.195 µs`** (vượt ngưỡng `_slowUs = 8.000 µs` trong [perf_probe.dart](../app/lib/platform/perf_probe.dart#L32); trên máy tầm trung 60/90 Hz sẽ dễ drop frame hơn).
   - **Nguyên nhân:** Dù `AddFoodViewModel.search` ([add_food_view_model.dart](../app/lib/ui/food/view_models/add_food_view_model.dart#L164-L209)) đã debounce 120 ms, [drift_repository.dart](../packages/journal_db/lib/src/drift_repository.dart#L877-L887) (`searchCustomFoods`) đọc toàn bộ `custom_foods WHERE archived = 0` về Dart rồi mới lọc `normalizeSearchAscii(name).contains(q)` ở mỗi lần tìm; [sqlite_repository.dart](../packages/food_library/lib/src/sqlite_repository.dart#L131-L138) chạy correlated subquery tính `energyKcal` cho từng kết quả + sort theo `length(f.name_vi)`; và [add_food_screen.dart](../app/lib/ui/food/widgets/add_food_screen.dart#L196-L267) đặt `ListenableBuilder(listenable: _vm)` ở cả màn gốc lẫn `_searchResults`, dựng mới danh sách tới 50 closure tile mỗi lần kết quả về.

2. **Trung bình: Tab Bổ sung không memoize & dựng `ListView` háo hức:**
   - [SupplementsViewModel](../app/lib/ui/supplements/view_models/supplements_view_model.dart#L115-L198) tính lại `timetable`, `todayPreview`, `overLimitNutrients`, `noticeProducts` từ đầu ở mỗi lần gọi getter.
   - [SupplementsScreen](../app/lib/ui/supplements/widgets/supplements_screen.dart#L57-L109) + [`_TodayPlanCard`](../app/lib/ui/supplements/widgets/supplements_screen.dart#L151-L155) bọc `ListenableBuilder` ở gốc màn hình, dựng `ListView(children: [for (final s in items) ...])` thay vì `ListView.builder`.

3. **Trung bình: Chi phí phụ trong `TodayViewModel`, `TodayScreen` và `NextDoseCard`:**
   - [today_view_model.dart](../app/lib/ui/today/view_models/today_view_model.dart#L87) mở `_recentActivities = journalDay.watchRecentActivities(() {})` ngay từ lúc khởi tạo `TodayViewModel`, kể cả khi người dùng không mở màn buổi tập.
   - Các getter `pendingSchedules`, `pendingAnytime` ([L371-L380](../app/lib/ui/today/view_models/today_view_model.dart#L371-L380)) và `scheduleNotices`, `groupedScheduleNotices`, `unacknowledgedNotices`, `tipRule` ([L604-L693](../app/lib/ui/today/view_models/today_view_model.dart#L604-L693)) chưa memoize, bị tính lặp giữa `HomeScreen`, `TodayScreen` và `NextDoseCard`.
   - [next_dose_card.dart](../app/lib/ui/today/widgets/next_dose_card.dart#L104-L105) hủy và tạo mới `Timer` trong mọi lần `build()`.
   - [today_screen.dart](../app/lib/ui/today/widgets/today_screen.dart#L308) vẫn dùng `ListView(children: [...])` dựng danh sách gốc eager khi `settings`/`schedules` đổi (dù `_energy` và `TodayNutrientSection` đã cache).

4. **Trung bình – Thấp: I/O đồng bộ trên UI isolate & vòng đời ML Kit / Isolate:**
   - [error_log.dart](../app/lib/data/services/error_log.dart#L26-L41) dùng `createSync`, `existsSync`, `lengthSync`, `renameSync` và `writeAsStringSync(..., flush: true)` trực tiếp trên UI isolate — phát sinh nhiều lỗi liên tiếp lúc cuộn/gõ sẽ làm khựng khung hình.
   - [barcode_service.dart](../app/lib/data/services/barcode_service.dart#L92-L105) khởi tạo rồi `dispose()` một `MobileScannerController` mới cho mỗi lần gọi `detectFromImages`.
   - [ocr_service.dart](../app/lib/data/services/ocr_service.dart#L210-L225) chạy OCR nhiều ảnh tuần tự từng ảnh (`for` + `await recognizeLabelFromImage`), đồng thời `AppBootstrap.dispose()` ([bootstrap.dart](../app/lib/config/bootstrap.dart#L387-L401)) chưa đóng `ocr` / isolate `FoodLibraryService` (xem mục 3.1).

5. **Dung lượng cài đặt & Khoảng trống đo kiểm:**
   - [build.gradle.kts](../app/android/app/build.gradle.kts#L85-L92) đã bật `isMinifyEnabled = true` nhưng chưa bật `isShrinkResources = true`. APK `release_arm64` nặng `102,627,902` bytes (~97,9 MiB, theo [s24-after-typing.json](perf/2026-11-30-s24-after-typing.json#L195-L198)) do kèm 2 DB tĩnh (`dsld_library.db.gz` 23,2 MB + `food_library.db` 16,8 MB).
   - Như [status.md](status.md#L15) và [L872](status.md#L872) đã ghi nhận, [run_perf.py](../tools/perf/run_perf.py) chưa có kịch bản đo ghi nước, bấm "Đã uống", hay màn Hôm nay sau đợt refactor; và số đo `30/11/2026` mới chỉ thực hiện trên S24 Ultra, chưa có máy Android tầm trung 60 Hz.

6. **Ít ảnh hưởng (chấp nhận được ở quy mô hiện tại):**
   - [diary_screen.dart](../app/lib/ui/diary/widgets/diary_screen.dart#L183) dùng `ListView(children: [...])` dựng eager (nhẹ với số mục ăn uống thông thường một ngày).
   - `IntrinsicWidth` ở [macro_table.dart](../app/lib/ui/today/widgets/macro_table.dart#L90) ([L217](../app/lib/ui/today/widgets/macro_table.dart#L217), [L254](../app/lib/ui/today/widgets/macro_table.dart#L254)) và `IntrinsicHeight` ở [log_sheet.dart](../app/lib/ui/common/log_sheet.dart#L42-L53) chỉ bọc ô chữ ngắn hoặc lưới 2×2.
   - `exportReadableJson()` ([drift_repository.dart](../packages/journal_db/lib/src/drift_repository.dart#L2102-L2103)) gom JSON vào RAM trước khi `jsonDecode`, nhưng luồng sao lưu thực tế đã xuất qua stream `readableJsonChunks()` ([L2128-L2168](../packages/journal_db/lib/src/drift_repository.dart#L2128-L2168)) phân trang `2.000` dòng/lượt.

### 6.3. Đề xuất thứ tự tối ưu hiệu năng

1. **Trước khi phát hành rộng:**
   - Memoize các getter nặng trong `SupplementsViewModel` và đổi `SupplementsScreen` sang `ListView.builder`.
   - Memoize `scheduleNotices` / `pendingSchedules` ở `TodayViewModel`, hoãn `watchRecentActivities` tới lúc mở màn buổi tập, và giữ `Timer` ở `NextDoseCardState` chỉ đặt lại khi slot/giờ đổi.
   - Bỏ `flush: true` / đưa ghi log [error_log.dart](../app/lib/data/services/error_log.dart#L26-L41) ra luồng nền bất đồng bộ (chỉ giữ fallback an toàn khi app thoát); đánh giá bật `isShrinkResources = true`.
2. **Nếu cần kéo `p99` gõ tìm món xuống dưới `8 ms`:**
   - Lập chỉ mục tìm kiếm cho `custom_foods` (FTS5 hoặc cột `search_ascii` có index) thay vì quét toàn bảng trong Dart; tách phạm vi `ListenableBuilder` ở `AddFoodScreen` để ô tìm/chip bữa không dựng lại theo danh sách kết quả.
3. **Bổ sung đo thực tế:** Thêm kịch bản đo ghi nước, "Đã uống" vào [run_perf.py](../tools/perf/run_perf.py) và đo kiểm trên thêm ít nhất 1 thiết bị Android tầm trung 60 Hz bằng flavor `dev`.

---

## 7. Kiểm toán giao diện, bố cục & mức độ sẵn sàng thương mại hóa (UI/UX Polish Audit)

**Kết luận tổng quát:**
- **Theo chuẩn kỹ thuật Material Design 3 trên điện thoại dọc (portrait):** **Đạt mức cao (85–90%)**, kỷ luật hơn đa số app Flutter thường nhờ kiểm soát chặt token khoảng cách, vùng chạm và độ phóng đại chữ.
- **Theo chuẩn app thương mại hóa hoàn chỉnh (Play Store / App Store):** **Chưa đạt trọn vẹn.** Sau đợt đồng bộ về M3 baseline ([ui-dong-bo.md](design/ui-dong-bo.md)), app mang dáng **app tiện ích / biểu mẫu kỹ thuật** hơn là consumer health app trau chuốt; đồng thời còn thiếu tương thích tablet/màn hình rộng, sót 4 màn edge-to-edge, vài lỗi màu/component và chưa kiểm trực quan Dark Mode trên máy thật.

### 7.1. Điểm đã đạt chuẩn

- **Hệ thống token & khoảng cách:** Thống nhất lưới `4 dp` qua [AppSpacing](../packages/design_system/lib/src/tokens.dart#L4-L14), [Gutter](../app/lib/ui/common/common_widgets.dart#L429) và đệm `ListTile` 16 dp hai đầu ([theme.dart](../packages/design_system/lib/src/theme.dart#L29-L31)); hầu như không có padding số lẻ tự đặt.
- **Bảng màu WCAG AA:** Sinh từ hạt teal `#1B6B5C` ([WholeWellPalette](../app/lib/ui/design_system/tokens.dart#L14-L22)) và [CustomColorRoles.fromSource](../packages/design_system/lib/src/ds_colors.dart#L14-L22) cho cả sáng/tối; tách rõ màu ngữ nghĩa (thực phẩm, bổ sung, đạm/béo/carb, cảnh báo, lỗi).
- **Trợ năng & tiếng Việt:** `maxA11yExceptions = 0` ([a11y_exceptions.dart](../app/test/helpers/a11y_exceptions.dart#L23-L26)); [ui_m3_layout_test.dart](../app/test/ui_m3_layout_test.dart#L1-L7) kiểm 0 tràn ở `360 dp` với chữ `100/130/200%`, vùng chạm ≥ 48 dp, tối đa 1 `FilledButton`/màn; font `BeVietnamPro` tiếng Việt kèm `tabularNumberStyle`.
- **Component M3 đồng bộ:** Dùng `Card.outlined` / `Card.filled`, `Material Symbols`, không dùng `ElevatedButton` hay `DropdownButton` cũ; chuẩn hóa `FormDialog`, `FullScreenDialogScaffold`, `showDsBottomSheet`, `EmptyState`, `ErrorState`, `BusyLabel`.

### 7.2. Điểm chưa đạt chuẩn thương mại hóa

1. **Bố cục (Layout) & Tương thích thiết bị:**
   - **Chỉ tối ưu điện thoại dọc (compact-only):** Toàn bộ các màn không có giới hạn `maxWidth` (vd. `600–720 dp`) hay bố cục 2 cột / `NavigationRail` cho tablet, màn hình gập hoặc xoay ngang ([ui-dong-bo.md](design/ui-dong-bo.md#L15) đặt ngoài phạm vi).
   - **Đệm đáy Android 15+ edge-to-edge:** Đã bổ sung `.withSystemBottom(context)` cho cả 17 màn ở PR `#182`; chỉ còn sót [_searchResults](../app/lib/ui/log/widgets/workout_log_screen.dart#L343) trong `WorkoutLogScreen` (vẫn dùng `EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)` khi bàn phím đóng).
   - **Thiếu Predictive Back Android 14+:** chưa bật `enableOnBackInvokedCallback` trong `AndroidManifest.xml` và giữ `canPop: false` tĩnh ở `UnsavedChangesScope` / `HomeScreen` (xem mục 4.3).

2. **Màu sắc & Dark Mode:**
   - **Sai vai màu ở `EnergyArcGauge`:** Dòng `"Hơn mục tiêu {x} kcal"` nằm trên nền `surface` của `Card.outlined` nhưng [data_viz.dart](../app/lib/ui/common/data_viz.dart#L112-L116) lại dùng `ww.onWarningContainer` (chỉ dành cho nền `warningContainer`) thay vì `ww.warning`.
   - **Màu cứng trong painter:** `_ShareBarPainter` ([data_viz.dart](../app/lib/ui/common/data_viz.dart#L285)) dùng `const Color(0x59000000)` cố định cho họa tiết sọc/chấm.
   - **Nền bề mặt phẳng:** [theme.dart](../packages/design_system/lib/src/theme.dart#L20-L42) dùng mặc định `ColorScheme.fromSeed`, chưa áp dụng phân tầng bề mặt (`scaffoldBackground` / `cardSurface` / `subtleSurface`) như đặc tả đã duyệt [visual-refresh.md](design/visual-refresh.md#L45-L51).
   - **Chưa kiểm trực quan Dark Mode trên máy thật:** [audit-m3-2026-12-06.md](design/audit-m3-2026-12-06.md#L18) xác nhận lần đo 41 màn mới chụp ở chế độ sáng.

3. **Font chữ & Nhịp điệu thị giác (Typography):**
   - **Phân cấp trọng lượng phẳng:** Toàn bộ độ đậm đã đưa về `400` và `500` ([audit-m3-2026-12-06.md](design/audit-m3-2026-12-06.md#L41-L44)) nên thiếu điểm nhấn cho số liệu chính (`28 sp / SemiBold` trong [visual-refresh.md](design/visual-refresh.md#L72-L75)), trong khi [pubspec.yaml](../app/pubspec.yaml#L62-L72) vẫn nhúng đủ cả file `-SemiBold.ttf` (`600`) và `-Bold.ttf` (`700`).
   - **Còn `TextStyle(color: ...)` trần:** 7 chỗ viết `TextStyle(color: ...)` trực tiếp ([backup_secret_dialog.dart](../app/lib/ui/backup/widgets/backup_secret_dialog.dart#L192), `pending_drive_delete_card.dart`, `diary_entry_tile.dart`, `not_eligible_view.dart`, `timetable_screen.dart`, `supplement_dose_screen.dart`, `warnings_box.dart`) và `backup_secret_dialog.dart` dùng `fontFamily: 'monospace'` ([L168](../app/lib/ui/backup/widgets/backup_secret_dialog.dart#L168)).

4. **Sử dụng Component & Polish thương mại:**
   - **Chưa thống nhất đóng khung danh sách giữa các tab/màn:** `TodayScreen`, [supplements_screen.dart](../app/lib/ui/supplements/widgets/supplements_screen.dart#L102), `BackupRestoreScreen` bọc khối vào `Card.outlined`; trong khi `MeScreen`, `ProductDetailScreen`, `DiaryScreen`, [timetable_screen.dart](../app/lib/ui/schedule/widgets/timetable_screen.dart#L173) dùng `ListTile` nền trơn hoặc ngăn bằng `Divider` + `SectionHeader`.
   - **Sót tái sử dụng Shared Component:** [data_status_screen.dart](../app/lib/ui/status/widgets/data_status_screen.dart#L79-L106) tự viết `_DelayedSpinner` (`SizedBox(width: 36, height: 36)`) thay vì dùng `DelayedProgress`; nhiều nơi viết `AlertDialog` riêng; biểu mẫu pha trộn giữa `Form`/`TextFormField` và cờ lỗi thủ công; 12 màn còn tạo `Listenable.merge` trong `build()` (mục 3.2).
   - **Bản sắc thương hiệu, trạng thái trống & tải chậm còn khô:** Toàn app mới có 1 đồ họa `CustomPaint` ở [welcome_view.dart](../app/lib/ui/onboarding/widgets/welcome_view.dart#L46-L52); mọi [EmptyState](../packages/design_system/lib/src/widgets.dart#L319) khác chỉ là `Icon(48 dp) + text`; chưa có skeleton placeholder cho tải chậm (như `LoadingSkeletonBox` ở [visual-refresh.md](design/visual-refresh.md#L134)); chưa có cấu hình `app/ios/`.

### 7.3. Mức độ sẵn sàng & việc cần làm

1. **Vá ngay trước phát hành Android MVP:**
   - Thêm `.withSystemBottom(context)` ở 4 màn con còn thiếu; sửa `ww.onWarningContainer` → `ww.warning` trong `EnergyArcGauge`.
   - Gộp `_DelayedSpinner` về `DelayedProgress`; kiểm trực quan Dark Mode + chữ `200%` trên máy thật.
2. **Nâng cấp lên tầm app thương mại hóa đại trà:**
   - Thống nhất ngôn ngữ thẻ/bề mặt phân tầng (như `visual-refresh.md`) cho `Me`, `ProductDetail`, `Timetable`, `Diary`.
   - Thêm `maxWidth` / bố cục thích ứng cho tablet, màn hình gập, xoay ngang và Predictive Back Android 14+.
   - Bổ sung minh họa `EmptyState`, skeleton cho luồng tải chậm (`DSLD` / `Drive`) và cấu hình phát hành `iOS`.

---

## 8. Đánh giá trải nghiệm người dùng theo chuẩn app thương mại hóa (Commercial UX Audit)

**Kết luận tổng quát:**
- **Về độ tin cậy, an toàn thông tin & thao tác nhanh cho Nước / Bổ sung:** **Rất tốt.** Cách app tránh làm phiền bằng popup rác, cho phép hoàn tác thật và tối ưu 1 chạm cho nước/liều uống đã ngang tầm app thương mại nghiêm túc.
- **Về trải nghiệm giữ chân người dùng phổ thông hằng ngày:** **Chưa đạt chuẩn app thương mại hóa.** Điểm nghẽn chính nằm ở **ma sát cao lúc mới mở app (onboarding pháp lý nặng)**, **ma sát lớn ở luồng Ghi món ăn 3–4 lần/ngày**, và độ chênh giữa dữ liệu Mỹ (NIH DSLD) với sản phẩm phổ biến tại Việt Nam.

### 8.1. Điểm UX đã làm tốt

- **Ghi nhanh Nước & Bổ sung ít chạm:** [WaterCard](../app/lib/ui/today/widgets/water_card.dart#L73-L90) cho bấm `+50 ml` 1 chạm (tự gộp nếu trong 5 phút); [SupplementDoseScreen](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L323-L336) cho ghi nhanh từ dòng sản phẩm; [ConfirmIngredientsScreen](../app/lib/ui/supplements/widgets/confirm_ingredients_screen.dart#L98-L108) có nút xác nhận tất cả (`confirmAll`) cho sản phẩm DSLD.
- **Xóa tức thì + Hoàn tác thật:** Sửa/xóa ở [edit_food_screen.dart](../app/lib/ui/food/widgets/edit_food_screen.dart#L109-L119) hay Nhật ký xóa thẳng không hỏi xác nhận lắt nhắt nhưng cho phép `Hoàn tác` khôi phục cả tồn kho và lần uống theo lịch. Đóng biểu mẫu đang nhập dở có cảnh báo mất dữ liệu; bấm `Lưu` cuộn thẳng tới ô lỗi đầu tiên ([validateAndReveal](../app/lib/ui/common/form_dialog.dart#L97-L100)).
- **Phản hồi thông minh, không spam hộp thoại:** [presentFoodFeedback](../app/lib/ui/common/food_feedback_sheet.dart#L70-L100) chỉ mở bảng cảnh báo khi phát sinh vượt giới hạn an toàn *mới*; bình thường chỉ hiện snackbar nhẹ. Tôn trọng ẩn số calo, không gây áp lực gamification, và có [EmptyTodayHintCard](../app/lib/ui/today/widgets/empty_today_hint_card.dart#L19-L49) dẫn ngay tới 2 thao tác đầu ngày.

### 8.2. Khoảng trống UX cần giải quyết cho bản thương mại hóa

1. **Ma sát lớn ở phút đầu tiên (Onboarding & Time-to-Value chậm):**
   - Chuỗi [WelcomeView](../app/lib/ui/onboarding/widgets/welcome_view.dart) → [EligibilityView](../app/lib/ui/onboarding/widgets/eligibility_view.dart) (`1/3`) → [ConsentView](../app/lib/ui/onboarding/widgets/consent_view.dart) (`2/3`) → [OnboardingBodyProfileScreen](../app/lib/ui/onboarding/widgets/body_profile_screen.dart) (`3/3`) buộc người dùng khai báo đủ tuổi, giới tính, thai kỳ, chế độ thận trọng, đồng ý xử lý dữ liệu và gõ chiều cao/cân nặng/vận động trước khi thấy được bất kỳ màn hình chính nào, làm tăng nguy cơ thoát sớm (drop-off) ở lần mở đầu.
2. **Ma sát lớn nhất hằng ngày ở luồng Ghi món ăn (`AddFoodScreen`):**
   - **Đứt luồng khi ghi nhiều món trong một bữa:** Chọn xong 1 món ở [AddFoodScreen](../app/lib/ui/food/widgets/add_food_screen.dart#L80-L85) là `pop` ngay về Hôm nay; ghi bữa ăn Việt 3–5 món phải mở lại từ `+ Ghi → Món ăn` nhiều lần.
   - **Thiếu lặp thông minh theo thói quen:** [AddFoodViewModel.refresh](../app/lib/ui/food/view_models/add_food_view_model.dart#L193) mới lấy `8` món gần đây chung mọi bữa — chưa có **Món ghim/yêu thích**, gợi ý **theo từng bữa**, **Chép lại bữa hôm qua**, hay chọn nhanh khẩu phần ngay từ món gần đây.
   - **Chưa quét mã vạch thực phẩm đóng gói:** Quét mã vạch ở [ScanProductScreen](../app/lib/ui/supplements/widgets/scan_product_screen.dart) chỉ phục vụ thực phẩm bổ sung; đồ ăn đóng gói phải tìm tay hoặc nhập qua [LabelFoodScreen](../app/lib/ui/food/widgets/label_food_screen.dart).
3. **Độ vênh dữ liệu bổ sung với thị trường Việt Nam & luồng OCR:**
   - Thư viện sản phẩm cài sẵn là **NIH DSLD của Mỹ** ([buildSafeDsldFts5Query](../packages/dsld_library/lib/src/sqlite_repository.dart#L24-L25) chỉ nhận ký tự ASCII `[a-z0-9]`). Sản phẩm nội địa VN hoặc hàng Nhật/Úc/Đức dễ quét trượt → người dùng phổ thông phải tự chụp nhãn OCR và kiểm từng thành phần hóa học.
   - Ở [ScanProductScreen](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L418-L452), chọn/chụp ảnh xong phải bấm thêm nút `Phân tích {n} ảnh` và chạy tuần tự chưa có thanh tiến độ từng ảnh (`1/3`, `2/3`).
4. **Thiếu tổng kết tuần & Rủi ro quên khóa sao lưu:**
   - Dữ liệu 7 ngày hiện nằm sâu trong từng chất ở [NutrientDetailScreen](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart); thiếu màn/thẻ **Tổng quan 7 ngày** cho cả calo, đa lượng, nước và cảnh báo an toàn để giữ nhịp thói quen.
   - [BackupSecretDialog](../app/lib/ui/backup/widgets/backup_secret_dialog.dart#L40-L80) yêu cầu tự lưu khóa khôi phục 24 ký tự hoặc mật khẩu ≥ 8 ký tự (quên khóa sẽ mất bản sao lưu khi đổi máy) mà chưa có hướng dẫn/luồng lưu khóa nhẹ nhàng hơn cho người dùng phổ thông.

### 8.3. Đề xuất thứ tự cải thiện UX

1. **Giảm ma sát Ghi món:** Hỗ trợ ghi liên tiếp nhiều món trong một bữa, thêm gợi ý theo bữa / món ghim / chép lại bữa trước, và cho đổi nhanh khẩu phần từ danh sách gần đây.
2. **Làm mượt Onboarding:** Cho xem trước màn mẫu hoặc vào giao diện chính sớm rồi mới yêu cầu hoàn thiện hồ sơ khi tính mục tiêu cá nhân; rút gọn phần đọc pháp lý lúc khởi động.
3. **Tổng kết tuần & OCR nhãn:** Bổ sung thẻ tổng quan 7 ngày (trung tính, không phán xét) và báo tiến độ rõ khi OCR nhiều ảnh nhãn.

---

## 9. Tổng hợp trạng thái các mục rà soát tại `main` (`9620bfe`)

*(Đã loại trừ các lỗi đã sửa ở PR `#180`, `#182`, đồng bộ với [status.md](status.md#L888-L952) sau PR `#183` và commit `9620bfe`.)*

### 9.1. Lỗi logic, biên dữ liệu & kẽ hở kỹ thuật

- [x] **Cho sửa đơn vị đếm & khẩu phần sản phẩm đã có hộp/lịch** (xong: [status.md](status.md), mục 256)**:** [ProductInfoViewModel.save](../app/lib/ui/supplements/view_models/product_info_view_model.dart#L90-L103), [product_info_screen.dart](../app/lib/ui/supplements/widgets/product_info_screen.dart#L183-L204) và [DriftJournalRepository.updateProduct](../packages/journal_db/lib/src/drift_repository.dart#L1060-L1075) vẫn cho sửa tự do `countUnit` và `unitsPerServing` trên sản phẩm đang dùng ([status.md](status.md#L911) ghi chờ chủ dự án quyết hướng khóa/quy đổi).
- [x] **Lưu lịch với Thời gian biểu khác/mới qua một giao dịch (PR `#183`):** [ScheduleRepository.addSchedule](../app/lib/data/repositories/schedule_repository.dart#L217-L251) và [EditScheduleViewModel._save](../app/lib/ui/schedule/view_models/edit_schedule_view_model.dart#L340-L359) đã gộp bật/tạo thời gian biểu cùng giao dịch thêm lịch.
- [x] **Đổi cân nặng làm lệch calo vận động quá khứ** (xong: lược đồ v15, [status.md](status.md), mục 257)**:** [workout_entries](../packages/journal_db/lib/src/schema.dart#L315-L322) chưa lưu `weight_kg` lúc tập ([status.md](status.md#L912) ghi chờ quyết vì đổi cách tính calo ngày cũ).
- [ ] **Giới hạn cứng `8 giây` khi ghi nền từ thông báo lúc app bị kill:** Giữ giới hạn 8.000 ms tại [ReminderLogic.kt](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderLogic.kt#L63), [ReminderLogRunner.kt](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderLogRunner.kt#L37) và [LogReminderDosesUseCase](../app/lib/domain/use_cases/log_reminder_doses_use_case.dart#L70) theo trần ~10 giây của `BroadcastReceiver.goAsync` ([status.md](status.md#L901)).
- [x] **Sót `.withSystemBottom(context)` ở ô tìm buổi tập (PR `#183`):** `_searchResults` trong [workout_log_screen.dart](../app/lib/ui/log/widgets/workout_log_screen.dart#L352) đã cộng thêm `MediaQuery.paddingOf(context).bottom` qua `.withSystemBottom(context)`.
- [x] **Sửa các điểm vòng đời, đồng bộ & component trùng (PR `#183`):**
  - [DriveService](../app/lib/data/services/drive_service.dart#L29-L151) đã có `_disposed` guard chặn `notifyListeners()`.
  - [EditFoodScreen](../app/lib/ui/food/widgets/edit_food_screen.dart#L124-L138) đã ghép `_vm.delete` vào `_changes` và `busy:` của `FormDialog`.
  - [data_status_screen.dart](../app/lib/ui/status/widgets/data_status_screen.dart#L58) đã bỏ `_DelayedSpinner`, dùng chung `DelayedProgress(delay: Duration(milliseconds: 300))`.
  - Toàn bộ 11 chỗ `Listenable.merge` trong `build()` đã chuyển sang [ListenableMemo](../app/lib/ui/core/listenable_memo.dart).
  - Gộp hộp thoại "chỉ còn hộp hết hạn" về [expired_box_dialog.dart](../app/lib/ui/core/expired_box_dialog.dart) (`scrollable: true`); hỏi bỏ thay đổi ([unsaved_changes.dart](../app/lib/ui/core/unsaved_changes.dart#L10-L20)) và từ chối đồng ý dùng `showConfirmDialog`.
  - **Commit `9620bfe` ([status.md](status.md#L944)):** Mở rộng [showConfirmDialog](../app/lib/ui/common/common_widgets.dart#L89-L106) nhận `Widget? content`, gộp nốt 2 `AlertDialog` không phải form là ngắt Google Drive ([backup_restore_screen.dart](../app/lib/ui/backup/widgets/backup_restore_screen.dart#L30-L53)) và cảnh báo đơn vị nhãn ([label_food_screen.dart](../app/lib/ui/food/widgets/label_food_screen.dart#L150-L168)).
- [ ] **Nợ dọn component & điều hướng còn lại:** chuẩn hóa kiểu kiểm lỗi form (`Form`/`TextFormField`); giữ [schedule_set_dialog.dart](../app/lib/ui/schedule/widgets/schedule_set_dialog.dart#L88) do là biểu mẫu; chuyển 10 chỗ gọi `Navigator.push` (8 tệp) sang `go_router` khi có kế hoạch đổi phạm vi ViewModel và giữ `_pushPending` ([status.md](status.md#L902-L903, L947-L948)).

### 9.2. Hiệu năng & Đo kiểm

- [x] **Các tối ưu đã sửa ở PR `#183` (`6e25c5d`):**
  - Tìm món tính `_kcalOf` sau `LIMIT ?` ([sqlite_repository.dart](../packages/food_library/lib/src/sqlite_repository.dart#L103-L155)), khớp kết quả trên thư viện thật.
  - [FileErrorLog.record](../app/lib/data/services/error_log.dart#L39) bỏ `flush: true` trên UI isolate.
  - [NextDoseCard](../app/lib/ui/today/widgets/next_dose_card.dart#L56-L69) chỉ đặt lại `Timer` khi mốc đổi và `_resync()` theo giờ thật khi app trở lại.
  - [build.gradle.kts](../app/android/app/build.gradle.kts#L25-L57) khóa `abiFilters` theo `target-platform` (APK prod giảm từ 102,4 MB còn 74,4 MB theo [status.md](status.md#L899); không bật `isShrinkResources` vì tài nguyên chỉ 0,2 MB).
- [ ] **Các tối ưu tạm hoãn chờ số đo ([status.md](status.md#L904-L909)):** FTS5 cho `custom_foods`, tách scope `ListenableBuilder` ở `AddFoodScreen`, memoize getter tab Bổ sung / Hôm nay, bỏ tải trước `watchRecentActivities`, giữ `MobileScannerController`, chuyển `TodayScreen` sang sliver (`CustomScrollView`), và dùng lint baseline thay `checkReleaseBuilds = false` (do lỗi ở plugin `image_picker_android`).
- [ ] **Build release & đo thực tế trên thiết bị:** bổ sung kịch bản đo ghi nước, bấm `"Đã uống"`, màn Hôm nay sau refactor vào [run_perf.py](../tools/perf/run_perf.py) và đo trên thiết bị Android tầm trung 60 Hz ([status.md](status.md#L952) ghi chờ chủ dự án quyết hướng chạy với bản `dev` + hoàn tác ngay để không làm bẩn nhật ký prod).

### 9.3. Giao diện (UI), Trải nghiệm (UX) & Mở rộng thương mại hóa (cần đặc tả trước khi làm)

- [ ] **Đa kích thước màn hình & Android 14+:** Giới hạn `maxWidth` (`600–720 dp`) / bố cục 2 cột / `NavigationRail` cho tablet, màn hình gập, xoay ngang; bật `enableOnBackInvokedCallback` + `canPop` động cho Predictive Back; thêm mục tiêu phát hành `app/ios/`.
- [ ] **Hoàn thiện thẩm mỹ & đồng nhất bề mặt / component UX:**
  - Làm rõ vai màu `onWarningContainer` trên `surface` (chủ dự án chốt giữ 16/12/2026, [status.md](status.md), mục 257): `EnergyArcGauge` ([data_viz.dart](../app/lib/ui/common/data_viz.dart#L112-L116)) đang theo đúng [today-warnings-and-energy.md](design/today-warnings-and-energy.md#L109) ([status.md](status.md#L951) chờ chủ dự án quyết nếu muốn đổi), riêng [NutrientDetailScreen](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart#L178) là **số vượt giới hạn an toàn (UL)** trên nền `surface` (trái quy ước màu `error` ở [ui-dong-bo.md](design/ui-dong-bo.md#L96-L98)); bỏ màu cứng `0x59000000` trong `_ShareBarPainter` ([data_viz.dart](../app/lib/ui/common/data_viz.dart#L285)) và 7 chỗ `TextStyle(color: ...)` trần.
  - Sửa UX [SchedulePauseSheets](../app/lib/ui/common/schedule_pause_sheets.dart#L140-L156) (đồng nhất hướng ô tick `trailing` vs `leading` cạnh `Divider`; riêng hành vi dòng ngày mờ vẫn chạm được là có chủ ý theo [status.md](status.md#L949)), thống nhất 3 kiểu thẻ cảnh báo UL giữa `UlBanner` / `_UlCard` / `ScheduleUlCard` (xong: [status.md](status.md), mục 258), và nâng cấp hiển thị Markdown ở [PrivacyPolicyScreen](../app/lib/ui/privacy_policy_screen.dart#L38) thay vì xóa `**` thô.
  - Xử lý độ vênh khung thẻ giữa [ui-dong-bo.md](design/ui-dong-bo.md#L104) (list trải hết bề ngang như `MeScreen`, `ProductDetailScreen`, `TimetableScreen`, `DiaryScreen`) với các màn còn bọc `Card.outlined` từng mục (`SupplementsScreen`, `BackupRestoreScreen`), hoặc chuyển đồng bộ theo phân tầng nền [visual-refresh.md](design/visual-refresh.md#L45-L51); tận dụng trọng số `600 SemiBold` đã đóng gói cho Hero metrics; kiểm trực quan **Dark Mode + chữ 200% trên máy thật**; bổ sung minh họa `EmptyState`, chạm xem số cột 7 ngày ở `NutrientDetailScreen` và skeleton cho luồng tải chậm (`DSLD` / `Drive`).
- [ ] **Giảm ma sát UX hằng ngày:** Hỗ trợ ghi liên tiếp nhiều món trong cùng một bữa ở `AddFoodScreen`, đặt lối "Nhập theo nhãn" không bị danh sách Gần đây đẩy trôi xuống dưới nếp gấp, gợi ý theo bữa / món ghim / chép bữa trước, chỉnh nhanh khẩu phần từ món gần đây; thu gọn số khối chồng dọc ở `TodayScreen` và làm mượt Onboarding; thêm thẻ **Tổng quan 7 ngày** và báo tiến độ OCR nhiều ảnh (`1/n`; xong: [status.md](status.md), mục 259); cải thiện UX hướng dẫn lưu khóa sao lưu 24 ký tự.
- [ ] **Dữ liệu & thực địa Việt Nam:** Mở rộng dữ liệu món Việt (hiện `food_library.db` mới có `34/7.553` món `recipe`); thiết kế cách hiển thị tránh gây nản với 10 vi chất thiếu số liệu từ thức ăn; thử nghiệm thực tế chuông + `"Đã uống"` lúc app bị kill trên máy OEM VN (Xiaomi/Oppo/Vivo/Samsung) và bộ đọc nhãn OCR không Gemini Nano trên 20–30 lọ bổ sung phổ biến tại nhà thuốc VN.

### 9.4. Nợ kỹ thuật & kiểm thử khác

- [ ] Theo bảng "Đang mở" của [status.md](status.md#L11-L21): thay `InMemoryJournalRepository` (~1.650 dòng) bằng `NativeDatabase.memory()`, chuẩn hóa tên test theo tính năng và bổ sung `integration_test` trong `release.yml`.
- [x] Chạy kiểm thử Dart/Flutter sau PR `#183` (`ec1a355`): `dart format` (425 tệp, 0 đổi), `verify_pack.py`, `check_food_library.py`, `flutter analyze` & `dart analyze` (sạch), `packages/food_library` (`+3`), và toàn bộ suite `app` (`--exclude-tags golden`: `+1003 ~2`, 2 ca seed bỏ qua do thiếu biến môi trường). Tại `9620bfe` đã chạy lại `dart format`, `verify_pack.py`, `check_food_library.py`, `flutter analyze` (sạch) và `audit_flutter_best_practices_2026_12_09_test.dart` + `architecture_rules_test.dart` (`+29` đạt).
- [x] Test Kotlin JVM (`testProdDebugUnitTest`) và `golden` test trên Linux đã chạy qua trong CI của PR `#183` (run `48158464931`, trùng mã `ec1a355`, ghi nhận tại [status.md](status.md#L945)).

---

## 10. Đánh giá UX chi tiết tất cả các màn hình (UX Designer Review — 09/12/2026)

*Tổng hợp từ góc độ UX Designer trên toàn bộ 10 nhóm màn hình tại `main` (`9620bfe`; lưu ý `EmptyTodayHintCard` đã được gỡ bỏ ở commit `15586d0`). Đã lưu ý các nguyên tắc cốt lõi của app: dùng lời thường tiếng Việt (không hiện chữ viết tắt chuẩn Mỹ), không quảng cáo trong MVP, hỗ trợ cỡ chữ `200%` và không phán xét.*

### 10.1. Nhận định UX tổng quát & các điểm xuyên suốt

- **Nền tảng kỹ thuật UX vững:** Tuân thủ kỷ luật ngôn ngữ bấm được theo [ui-dong-bo.md](design/ui-dong-bo.md) (mũi tên `▸`, icon `edit`, nút viền trên nền lỗi/cảnh báo, `SelectableText` màu chữ thường cho URL không bấm); tự co giãn tốt ở cỡ chữ ≥ 130% và màn hẹp; phản hồi thông minh không spam modal ([FoodFeedbackSheet](../app/lib/ui/common/food_feedback_sheet.dart) chỉ bật sheet khi phát sinh chất **mới vượt** giới hạn an toàn).
- **Vấn đề xuyên suốt khiến app còn mang dáng "công cụ kỹ thuật":**
  1. **Lệch ngôn ngữ "Card vs List phẳng":** `Diary`, `ProductDetail`, `Timetable`, `Me`, `Privacy` dùng `ListTile` trải phẳng đúng chuẩn [ui-dong-bo.md](design/ui-dong-bo.md#L104), nhưng vênh với `Today`, `Supplements` (mỗi sản phẩm 1 `Card.outlined`), `BackupRestore` bọc viền; một phần phân tầng nền ở [visual-refresh.md](design/visual-refresh.md) chưa được triển khai đồng bộ.
  2. **Phân cấp chữ bị nén:** Trọng lượng chữ nén về `w400`/`w500` dù gói sẵn `BeVietnamPro` `600`/`700` ([app/pubspec.yaml](../app/pubspec.yaml#L62-L72)), khiến số liệu chính trên thẻ ít nổi bật hơn nhãn phụ.
  3. **Màu `onWarningContainer` trên nền `surface`:** `EnergyArcGauge` ([data_viz.dart](../app/lib/ui/common/data_viz.dart#L112-L116)) dùng theo thiết kế `Hơn mục tiêu` ([today-warnings-and-energy.md](design/today-warnings-and-energy.md#L109)), nhưng [NutrientDetailScreen](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart#L178) cũng dùng màu này cho số **vượt giới hạn an toàn (UL)** trên `Card.outlined` (lệch quy ước `error` trong `ui-dong-bo.md`).
  4. **Trạng thái trống/tải & báo lỗi biểu mẫu chưa đồng đều:** Mọi `EmptyState` ngoài `WelcomeView` chỉ có icon 48 dp + chữ; thiếu skeleton cho DSLD/Drive; nút Next ở một số bước (`EligibilityView`, `ConsentView`, `WaterAmountSheet`) bị khóa im lặng thay vì gợi ý ô còn thiếu; pha trộn `Form`/`TextFormField` với cờ lỗi thủ công.

### 10.2. Đánh giá chi tiết từng nhóm màn hình

1. **Chào mừng, Onboarding & Trạng thái** ([welcome_view.dart](../app/lib/ui/onboarding/widgets/welcome_view.dart), [eligibility_view.dart](../app/lib/ui/onboarding/widgets/eligibility_view.dart), [not_eligible_view.dart](../app/lib/ui/onboarding/widgets/not_eligible_view.dart), [consent_view.dart](../app/lib/ui/onboarding/widgets/consent_view.dart), [body_profile_screen.dart](../app/lib/ui/onboarding/widgets/body_profile_screen.dart), [data_status_screen.dart](../app/lib/ui/status/widgets/data_status_screen.dart), [restore_source_picker.dart](../app/lib/ui/common/restore_source_picker.dart)):
   - *Tốt:* `WelcomeView` gọn, thẻ cam kết rõ, có sẵn lối Khôi phục; `StepScaffold` ghim CTA ổn định dưới đáy.
   - *Chưa ổn:* Khối chữ điều kiện và 3 đoạn bullet ở `ConsentView` còn dài, buộc khai báo đủ bước trước khi thấy bất kỳ màn chính nào; nút tiếp tục disable im lặng khi thiếu tick (đã gộp `DataStatusScreen` sang dùng `DelayedProgress` chung ở PR `#183`).

2. **Khung chính, Hôm nay & Bảng nhanh** ([home_screen.dart](../app/lib/ui/home/widgets/home_screen.dart), [today_screen.dart](../app/lib/ui/today/widgets/today_screen.dart), [next_dose_card.dart](../app/lib/ui/today/widgets/next_dose_card.dart), [energy_macro_card.dart](../app/lib/ui/today/widgets/energy_macro_card.dart#L101-L115), [macro_table.dart](../app/lib/ui/today/widgets/macro_table.dart), [water_card.dart](../app/lib/ui/today/widgets/water_card.dart), [water_amount_sheet.dart](../app/lib/ui/today/widgets/water_amount_sheet.dart), [nutrient_section.dart](../app/lib/ui/today/widgets/nutrient_section.dart), [nutrient_group_list.dart](../app/lib/ui/today/widgets/nutrient_group_list.dart), [warnings_box.dart](../app/lib/ui/today/widgets/warnings_box.dart), [reminder_cards.dart](../app/lib/ui/today/widgets/reminder_cards.dart), [today_alerts_sheet.dart](../app/lib/ui/today/widgets/today_alerts_sheet.dart), [log_sheet.dart](../app/lib/ui/common/log_sheet.dart), [pending_drive_delete_card.dart](../app/lib/ui/common/pending_drive_delete_card.dart)):
   - *Tốt:* Thanh đổi ngày + chuông `Badge` đỏ/hổ phách rất rõ; `LogSheet` 2×2 ô ≥ 96 dp kèm haptics; `WaterCard` bấm `+50 ml` 1 chạm; `WaterAmountSheet` autofocus bàn phím số.
   - *Chưa ổn:* `TodayScreen` chồng tới 8–10 khối dọc khi có đủ banner/cảnh báo/thẻ → cuộn rất dài, đẩy `DiaryRecentSection` xuống quá sâu; cảnh báo UL dùng kiểu trình bày khác nhau giữa `UlBanner` (`warnings_box.dart#L111-L190`), `_UlCard` (`today_alerts_sheet.dart#L269-L280`) và `ScheduleUlCard`; `_ShareBarPainter` dùng `Color(0x59000000)` cứng (`EnergyArcGauge` dùng `onWarningContainer` theo `today-warnings-and-energy.md`, chờ chốt nếu đổi sang `warning`).

3. **Chi tiết chất** ([nutrient_detail_screen.dart](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart)):
   - *Tốt:* Tách thanh 2 đoạn thực phẩm vs bổ sung trực quan; biểu đồ 7 ngày làm mờ cột cũ, tô đậm ngày mới nhất, đường đứt nét mốc khuyến nghị/giới hạn an toàn, trục ngày co 2 dòng ở chữ to.
   - *Chưa ổn:* Dòng chỉ số vượt giới hạn an toàn tại `#L178` dùng `ww.onWarningContainer` trên `Card.outlined` (lệch quy ước `error` của `ui-dong-bo.md`); cột biểu đồ 7 ngày chưa cho chạm để xem giá trị chính xác từng ngày.

4. **Nhật ký** ([diary_day_screen.dart](../app/lib/ui/diary/widgets/diary_day_screen.dart), [diary_screen.dart](../app/lib/ui/diary/widgets/diary_screen.dart), [diary_recent_section.dart](../app/lib/ui/diary/widgets/diary_recent_section.dart), [diary_entry_tile.dart](../app/lib/ui/diary/widgets/diary_entry_tile.dart)):
   - *Tốt:* Hàng chip lọc cuộn ngang + nút đổi cách sắp xếp neo phải gọn; `Dismissible` vuốt xóa kèm Hoàn tác thực và `CustomSemanticsAction`.
   - *Chưa ổn:* Danh sách phẳng toàn tập thiếu nhịp nghỉ giữa các nhóm; `DiaryEntryTile` còn dùng `TextStyle(color: cs.onError)` trần ở nền xóa.

5. **Món ăn** ([add_food_screen.dart](../app/lib/ui/food/widgets/add_food_screen.dart), [food_portion_screen.dart](../app/lib/ui/food/widgets/food_portion_screen.dart), [edit_food_screen.dart](../app/lib/ui/food/widgets/edit_food_screen.dart), [label_food_screen.dart](../app/lib/ui/food/widgets/label_food_screen.dart), [quantity_stepper.dart](../app/lib/ui/food/widgets/quantity_stepper.dart)):
   - *Tốt:* `_NutritionPreviewCard` ghim đầu `FoodPortionScreen` nhảy calo/đa lượng tức thì theo `QuantityStepper`; `PortionChoices` tự đổi sang `RadioListTile` khi tên khẩu phần dài > 20 ký tự.
   - *Chưa ổn:* `AddFoodScreen` đặt tối đa 8 món gần đây + món đã lưu phía trên nên đẩy nút "Nhập theo nhãn" xuống dưới nếp gấp; chọn xong 1 món là `pop` ngay khiến ghi bữa nhiều món phải lặp thao tác; `LabelFoodScreen` rất dài (8 chỉ số + danh sách vi chất).

6. **Ghi nước & Buổi tập** ([water_log_screen.dart](../app/lib/ui/log/widgets/water_log_screen.dart), [workout_log_screen.dart](../app/lib/ui/log/widgets/workout_log_screen.dart)):
   - *Tốt:* `WaterLogScreen` đưa chữ `ml` lên tiêu đề để chip số gọn trên 320 dp; `WorkoutLogScreen` ghim header phút/tìm/tóm tắt kcal+MET bên trên danh sách radio hoạt động.
   - *Chưa ổn:* Kiểm lỗi thủ công chưa đồng bộ kiểu `TextFormField` chuẩn như ở `LabelFoodScreen` (đệm đáy `.withSystemBottom(context)` ở `_searchResults` đã được vá tại PR `#183`).

7. **Bổ sung, Quét nhãn & Kho** ([supplements_screen.dart](../app/lib/ui/supplements/widgets/supplements_screen.dart), [scan_product_screen.dart](../app/lib/ui/supplements/widgets/scan_product_screen.dart), [dsld_search_results.dart](../app/lib/ui/supplements/widgets/dsld_search_results.dart), [confirm_ingredients_screen.dart](../app/lib/ui/supplements/widgets/confirm_ingredients_screen.dart), [edit_ingredient_screen.dart](../app/lib/ui/supplements/widgets/edit_ingredient_screen.dart), [product_info_screen.dart](../app/lib/ui/supplements/widgets/product_info_screen.dart), [product_detail_screen.dart](../app/lib/ui/supplements/widgets/product_detail_screen.dart), [product_boxes_screen.dart](../app/lib/ui/supplements/widgets/product_boxes_screen.dart), [supplement_dose_screen.dart](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart)):
   - *Tốt:* `_UlPreviewCard` ([supplement_dose_screen.dart](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L440-L449)) cảnh báo vượt giới hạn ngay trước khi lưu liều; `ScanProductScreen` nối tìm DSLD sang chụp nhãn mạch lạc; `ConfirmIngredientsScreen` đếm số dòng đã xác nhận trên nút đáy.
   - *Chưa ổn:* `SupplementsScreen` bọc từng sản phẩm bằng `Card.outlined` đầy ắp chữ/badge trong khi `ProductDetailScreen` kế tiếp lại trải phẳng; nút `Xác nhận tất cả` ở `ConfirmIngredientsScreen` khác cấp nút giữa nguồn DSLD (`FilledButton.tonalIcon`) và nguồn khác (`TextButton.icon`); `ProductInfoScreen` cho sửa đơn vị/khẩu phần sản phẩm đang dùng mà chưa có cảnh báo tác động.

8. **Lịch uống & Nhắc nhở** ([today_doses_screen.dart](../app/lib/ui/schedule/widgets/today_doses_screen.dart), [unmarked_doses_screen.dart](../app/lib/ui/schedule/widgets/unmarked_doses_screen.dart), [timetable_screen.dart](../app/lib/ui/schedule/widgets/timetable_screen.dart), [time_slot_screen.dart](../app/lib/ui/schedule/widgets/time_slot_screen.dart), [edit_schedule_screen.dart](../app/lib/ui/schedule/widgets/edit_schedule_screen.dart), [schedule_set_dialog.dart](../app/lib/ui/schedule/widgets/schedule_set_dialog.dart), [reminder_confirm_sheet.dart](../app/lib/ui/schedule/widgets/reminder_confirm_sheet.dart), [schedule_pause_sheets.dart](../app/lib/ui/common/schedule_pause_sheets.dart), [schedule_ul_card.dart](../app/lib/ui/common/schedule_ul_card.dart), [ul_warning_sheet.dart](../app/lib/ui/common/ul_warning_sheet.dart)):
   - *Tốt:* Timeline `TodayDosesScreen` rõ mốc giờ; `ShowUlWarningSheet` ([ul_warning_sheet.dart](../app/lib/ui/common/ul_warning_sheet.dart#L38-L44)) đảo nút chính thành `Quay lại` và hạ `Vẫn lưu` xuống `TextButton` để chống ấn nhầm; `ReminderConfirmSheet` cho tích hàng loạt và chỉnh giờ thực tế.
   - *Chưa ổn:* [SchedulePauseSheets](../app/lib/ui/common/schedule_pause_sheets.dart#L140-L156) đảo hướng checkbox `trailing` -> `leading` ngay cạnh một `Divider` (riêng hành vi làm mờ `Opacity(0.6)` hàng chọn ngày mà vẫn cho chạm là có chủ ý theo [status.md](status.md#L949)); `TimetableScreen` xếp nhiều cấp bộ lịch/khung giờ/quy tắc vào list phẳng chỉ cách nhau `Divider(height: 16)`.

9. **Tôi, Cài đặt, Nguồn & Pháp lý** ([me_screen.dart](../app/lib/ui/me/widgets/me_screen.dart), [profile_screen.dart](../app/lib/ui/me/widgets/profile_screen.dart), [day_times_screen.dart](../app/lib/ui/me/widgets/day_times_screen.dart), [display_settings_screen.dart](../app/lib/ui/me/widgets/display_settings_screen.dart), [notification_settings_screen.dart](../app/lib/ui/me/widgets/notification_settings_screen.dart), [privacy_screen.dart](../app/lib/ui/me/widgets/privacy_screen.dart), [sources_screen.dart](../app/lib/ui/me/widgets/sources_screen.dart), [privacy_policy_screen.dart](../app/lib/ui/privacy_policy_screen.dart), [wipe_confirm_dialog.dart](../app/lib/ui/common/wipe_confirm_dialog.dart), [wipe_data_dialog.dart](../app/lib/ui/me/widgets/wipe_data_dialog.dart)):
   - *Tốt:* `MeScreen` chọn theme Sáng/Tối/Hệ thống bằng icon vừa chữ 200%; `DayTimesScreen` tắt/bật bữa bằng checkbox rất trực quan; `WipeConfirmDialog` khóa nút xóa tới khi gõ đúng chữ và tự cuộn khi bật bàn phím.
   - *Chưa ổn:* `PrivacyPolicyScreen` ([privacy_policy_screen.dart](../app/lib/ui/privacy_policy_screen.dart#L38)) xóa thô `**` và `` ` `` làm mất định dạng in đậm/danh sách; `SourcesScreen`, `PrivacyScreen`, `NotificationSettingsScreen` (trước khi đồng ý) trình bày nặng kiểu văn bản tài liệu.

10. **Sao lưu & Khôi phục** ([backup_restore_screen.dart](../app/lib/ui/backup/widgets/backup_restore_screen.dart), [backup_secret_dialog.dart](../app/lib/ui/backup/widgets/backup_secret_dialog.dart), [create_backup_screen.dart](../app/lib/ui/backup/widgets/create_backup_screen.dart), [create_drive_backup_screen.dart](../app/lib/ui/backup/widgets/create_drive_backup_screen.dart), [drive_consent_screen.dart](../app/lib/ui/backup/widgets/drive_consent_screen.dart), [restore_backup_screen.dart](../app/lib/ui/backup/widgets/restore_backup_screen.dart), [restore_drive_backup_screen.dart](../app/lib/ui/backup/widgets/restore_drive_backup_screen.dart)):
   - *Tốt:* `BackupSecretDialog` tách rõ Khóa khôi phục 24 ký tự monospace dễ chép và Mật khẩu ≥ 8 ký tự; màn khôi phục cảnh báo rõ việc ghi đè dữ liệu.
   - *Chưa ổn:* [BackupRestoreScreen](../app/lib/ui/backup/widgets/backup_restore_screen.dart#L143-L182) xếp chồng nhiều nút toàn chiều rộng liên tiếp trong card (đặc biệt thẻ Drive gồm cả nút tonal, nút viền và nút chữ đỏ) tạo cảm giác nặng nề.
