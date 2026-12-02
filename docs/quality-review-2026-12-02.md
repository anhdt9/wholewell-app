# Báo cáo rà soát chất lượng kỹ thuật — WholeWell (`main` @ `1333c8a`)

- **Ngày rà soát:** 2026-12-02
- **Nhánh / Commit:** `main` (`1333c8a`, sau khi gộp PR #124 `spec/alerts-mark-all-read`)
- **Mục đích:** Danh sách toàn bộ lỗi logic, lifecycle, điểm nghẽn hiệu năng/UX, vấn đề CSDL/isolate và rào cản phát hành trên `main` để xử lý lần lượt.
- **Lưu ý đối chiếu:** Code trên `main` (`1333c8a`) giữ nguyên toàn bộ các vấn đề được rà soát trước khi gộp PR #124; riêng PR #124 bổ sung thêm cơ chế `markAllAlertsRead` (xem mục [P1-4] và [P2-2]).

---

## Tổng quan theo trụ cột

| Hạng mục | Mức hiện tại | Nhận xét chính |
|---|---|---|
| Kiến trúc & kỷ luật mã nguồn | Tốt | Pub Workspace tách 7 package sạch, MVVM + `TableCache`, biên import được cưỡng chế bằng test |
| Độ đúng logic & Lifecycle UI | Cần sửa ngay | Có 1 lỗi logic gắn nhãn vượt giới hạn (`overLimitProducts`), 2 điểm use-after-dispose sau `pop`/đóng sheet, 1 lỗi state scanner |
| Hiệu năng render & độ mượt UX | Khá, còn điểm nghẽn | Cuộn Hôm nay đạt chuẩn 120Hz trên S24 Ultra, nhưng mất state khi đổi tab, đo `today_ready` bị sớm và `build_p99` khi tìm món vượt 8.33 ms |
| CSDL, mã hóa & I/O nền | Tốt về bảo mật, nghẽn UI ở backup | `sqlite3mc` + Keystore/Argon2id bài bản; sao lưu/khôi phục/nén gzip và mở DB còn chạy đồng bộ trên UI isolate; thiếu 4 index nóng và có 1 N+1 query |
| Trợ năng (A11y) & đa thiết bị | Khá (Android ARM64), thiếu iOS | Có test font 200% + Dark Mode 360dp; còn 4 ngoại lệ A11y; chỉ build `arm64-v8a`, APK ~102.6 MB, chưa có thư mục `ios/` |

---

## Phần 1 — Lỗi Logic & Lifecycle (Ưu tiên sửa trước)

### [P0-1] Gắn nhầm nhãn vượt giới hạn an toàn cho toàn bộ sản phẩm có lịch
- **Vị trí:** `SupplementsViewModel.overLimitProducts` — [`app/lib/ui/supplements/view_models/supplements_view_model.dart#L71-L80`](../app/lib/ui/supplements/view_models/supplements_view_model.dart#L71-L80)
- **Hiện trạng:**
  ```dart
  return flags.isEmpty ? const {} : {for (final s in schedules) s.productId};
  ```
- **Tác động:** Chỉ cần **một** chất bất kỳ vượt giới hạn an toàn hôm nay (`flags.isNotEmpty`), mọi sản phẩm đang có lịch hôm nay đều bị đánh dấu là vượt giới hạn — kể cả sản phẩm không chứa chất đó.
- **Hướng sửa:** Lọc theo đúng các sản phẩm thực sự đóng góp chất nằm trong `flags` (kiểm tra thành phần của từng sản phẩm so với tập `nutrientId` và `ulScope` của `flags`), sau đó thêm unit test xác nhận sản phẩm khác chất không bị gắn nhãn.

### [P1-1] Callback Hoàn tác / Sửa gọi ViewModel sau khi màn hình đã `pop` và dispose
- **Vị trí:** `AddFoodScreen._finishWithFeedback` — [`app/lib/ui/food/widgets/add_food_screen.dart#L56-L78`](../app/lib/ui/food/widgets/add_food_screen.dart#L56-L78), kết hợp vòng đời route ở [`app/lib/routing/app_router.dart#L398-L407`](../app/lib/routing/app_router.dart#L398-L407) và `AddFoodViewModel.dispose` ở [`app/lib/ui/food/view_models/add_food_view_model.dart#L211-L224`](../app/lib/ui/food/view_models/add_food_view_model.dart#L211-L224)
- **Hiện trạng:** Gọi `nav.pop(fb)` (làm `ChangeNotifierProvider` của route `add-food` hủy `AddFoodViewModel` cùng `deleteFood`/`foodById`), rồi vẫn truyền closure giữ `vm` vào `presentFoodFeedback` (`vm.deleteFood.execute(savedId)`, `vm.foodById.execute(savedId)`, `vm.createEditFood(entry)`). Hiện tại chưa crash nhờ `Command._notify()` kiểm tra `!_disposed` ([`packages/app_core/lib/src/command.dart#L43-L51`](../packages/app_core/lib/src/command.dart#L43-L51)), nhưng đây là hành vi use-after-dispose thực sự trên `ChangeNotifier`/`Command`.
- **Hướng sửa:** Thực hiện thao tác hoàn tác / nạp lại món để sửa qua hàm hoặc repository không gắn vòng đời với `AddFoodViewModel` vừa bị hủy, tương tự mẫu `SupplementDoseViewModel.undoFor` ([`app/lib/ui/supplements/view_models/supplement_dose_view_model.dart#L336-L339`](../app/lib/ui/supplements/view_models/supplement_dose_view_model.dart#L336-L339)).

### [P1-2] `ReminderConfirmViewModel` bị `dispose` trước khi hết thời gian SnackBar Hoàn tác
- **Vị trí:** `AppCoordinator` — [`app/lib/config/app_coordinator.dart#L216-L220`](../app/lib/config/app_coordinator.dart#L216-L220), `showReminderConfirmSheet` — [`app/lib/ui/schedule/widgets/reminder_confirm_sheet.dart#L90-L99`](../app/lib/ui/schedule/widgets/reminder_confirm_sheet.dart#L90-L99), `presentFoodFeedback` — [`app/lib/ui/common/food_feedback_sheet.dart#L163-L172`](../app/lib/ui/common/food_feedback_sheet.dart#L163-L172)
- **Hiện trạng:** Khi ghi lần uống từ thông báo không có cảnh báo vượt mới, `presentFoodFeedback` gọi `messenger?.showSnackBar(...)` (hiển thị 7 giây) và **trả về ngay** thay vì đợi SnackBar đóng. Khối `finally { vm.dispose(); }` trong `AppCoordinator` chạy ngay lập tức, hủy `vm.actions` (`ScheduledDoseActions.undo`) trong lúc nút "Hoàn tác" trên SnackBar vẫn còn hiệu lực.
- **Hướng sửa:** Callback `onUndo` của `logScheduledDose` trong `showReminderConfirmSheet` nên gọi thẳng thao tác xóa theo `doseId` qua `JournalDayRepository` (hoặc service/helper sống cùng `AppCoordinator`) thay vì giữ `actions.undo` của `ReminderConfirmViewModel`.

### [P1-3] Double notify và bỏ tạm dừng scanner sai thời điểm ở `ScanProductViewModel`
- **Vị trí:** `ScanProductViewModel.addImage` — [`app/lib/ui/supplements/view_models/scan_product_view_model.dart#L225-L249`](../app/lib/ui/supplements/view_models/scan_product_view_model.dart#L225-L249)
- **Hiện trạng:** Khi ảnh tìm thấy mã vạch, nhánh `if (detected != null)` đặt `_busy = false; _scannerPaused = false;` rồi `return await lookupBarcode(detected);` trong khối `try`; sau đó khối `finally` lại gọi `_set(() { _busy = false; _scannerPaused = false; });` thêm một lần nữa — gây notify thừa và tự bật lại camera preview ngay cả khi `lookupBarcode` vừa hoàn tất để chuẩn bị chuyển màn/mở sheet.
- **Hướng sửa:** Quản lý `_busy`/`_scannerPaused` tập trung, không gọi `_set` lặp ở nhánh giữa `try` nếu `finally` đã reset, hoặc giữ `_scannerPaused = true` cho tới khi xác nhận không điều hướng/mở sheet.

### [P1-4] Nhỏ: `try/finally` trong `_AlertsHeader._markAll` (code mới gộp từ PR #124)
- **Vị trí:** [`app/lib/ui/today/widgets/today_alerts_sheet.dart#L113-L118`](../app/lib/ui/today/widgets/today_alerts_sheet.dart#L113-L118)
- **Hiện trạng:** Đặt `_busy = true`, `await widget.viewModel.markAllAlertsRead();`, rồi mới đặt `_busy = false` không bọc `try/finally` (hiện tại `SettingsRepository` bắt lỗi qua `writeJournal` nên không văng, nhưng dùng `try/finally` sẽ an toàn tuyệt đối trước mọi ngoại lệ hoặc thay đổi tương lai).

---

## Phần 2 — Hiệu năng Render, Tab & Độ mượt UX

### [P1-5] `HomeScreen` phá hủy state toàn bộ 4 tab khi chuyển tab & rebuild thừa phần vỏ
- **Vị trí:** [`app/lib/ui/home/widgets/home_screen.dart#L87-L134`](../app/lib/ui/home/widgets/home_screen.dart#L87-L134)
- **Hiện trạng:**
  - `HomeScreen` dùng `ListenableBuilder(listenable: widget.todayViewModel, ...)` bọc trọn `Scaffold` và chuyển trang bằng `body: pages[_tab]` (toàn bộ `app/lib` hiện có 0 `IndexedStack`, 0 `AutomaticKeepAliveClientMixin`).
  - Hệ quả: mỗi lần chuyển tab giữa `Hôm nay`, `Nhật ký`, `Bổ sung`, `Tôi`, cây widget của tab cũ bị hủy hoàn toàn (mất vị trí cuộn, mất state UI), còn tab mới phải dựng lại từ đầu và chạy lại animation (trùng với ghi nhận khung 41 ms khi chuyển tab trong [`docs/perf/2026-11-30-s24-big-data.json`](../docs/perf/2026-11-30-s24-big-data.json)). Đồng thời mọi biến động ở `TodayViewModel` đều kéo `HomeScreen` rebuild cả `NavigationBar`.
- **Hướng sửa:** Dùng `IndexedStack` (kết hợp lazy-mount từng tab ở lần mở đầu nếu muốn giữ thời gian khởi động) hoặc `StatefulShellRoute`, và thu hẹp `ListenableBuilder` xuống chỉ phần `AppBar` / `FloatingActionButton` cần nghe `todayViewModel`. Lưu ý kiểm tra cơ chế `tab-return-today` (khi quay lại tab Hôm nay từ tab khác thì đặt về ngày hôm nay) để đảm bảo không ảnh hưởng hành vi đã chốt.

### [P1-6] Điểm đo khởi động `today_ready` báo sớm & có nhịp chớp trống
- **Vị trí:** [`app/lib/config/bootstrap.dart#L248-L252`](../app/lib/config/bootstrap.dart#L248-L252) và `TodayScreen._build` — [`app/lib/ui/today/widgets/today_screen.dart#L98-L101`](../app/lib/ui/today/widgets/today_screen.dart#L98-L101)
- **Hiện trạng:** `AppBootstrap` gọi `PerfProbe.markTodayReadyAfterNextFrame()` ngay sau `_onJournalReady()`, trong khi `TodayScreen._build` trả `const SizedBox.shrink()` khi `vm.report == null` (lúc `TableCache` chưa nạp xong).
- **Tác động:** Có khả năng chớp trống ngắn lúc mới mở và con số `to_today_ms` (`333.0` ms median trong [`docs/perf/2026-11-30-s24-after-typing.json`](../docs/perf/2026-11-30-s24-after-typing.json)) đo frame có thể chưa có thẻ nội dung thật (cũng đã được ghi chú ở [`docs/handoff.md`](../docs/handoff.md)).
- **Hướng sửa:** Chỉ gọi `PerfProbe.markTodayReadyAfterNextFrame()` khi `TodayScreen` lần đầu render trạng thái `vm.report != null` (hoặc hiện khung giữ chỗ tối giản có kiểm soát nếu cache chưa sẵn sàng).

### [P2-1] Tính toán lặp trong `TodayViewModel` & `NutrientDetailViewModel` mỗi lần build
- **Vị trí:**
  - `TodayViewModel` — [`app/lib/ui/today/view_models/today_view_model.dart#L222-L350`](../app/lib/ui/today/view_models/today_view_model.dart#L222-L350):
    - `ulFlags` (L231-234): cấp phát list mới và gọi `.sort()` mỗi lần getter được truy cập.
    - `_allNotices` (L287-288): gọi `_safety.notices(...)` không cache; bị gọi lặp nhiều lần trong cùng một frame qua `showAlertsBell` (L316) -> `scheduleNotices` (L291), `groupedScheduleNotices` (L299), `unacknowledgedNotices` (L302) và `tipRule` (L343).
    - `productOf` (L222-227): tìm kiếm tuyến tính O(N) trên `_catalog.value.products`.
  - `NutrientDetailViewModel` — [`app/lib/ui/nutrient/view_models/nutrient_detail_view_model.dart#L103-L114`](../app/lib/ui/nutrient/view_models/nutrient_detail_view_model.dart#L103-L114), [`L184-L243`](../app/lib/ui/nutrient/view_models/nutrient_detail_view_model.dart#L184-L243):
    - `sevenDays` và `contributions` tính lại + sort lại mỗi lần getter được đọc trong `build`.
    - `_markSeenOnce()` gọi `markUlSeen` tự động khi mở màn, phát sinh một vòng reload cài đặt cho mọi người nghe `SettingsRepository`.
- **Hướng sửa:** Cache theo identity của `report` / `_data` / `_catalog.value` / `_s.dayTimes` (giống mẫu `latestUlFlag` và `ulSourceSplit` đã làm ở L257 và L326 của `TodayViewModel`), lập `Map<int, Product>` một lần khi `_catalog` đổi.

### [P2-2] `markAllAlertsRead` ghi CSDL 2 lần rời & gây 2 lần reload cài đặt
- **Vị trí:** [`app/lib/ui/today/view_models/today_view_model.dart#L279-L285`](../app/lib/ui/today/view_models/today_view_model.dart#L279-L285)
- **Hiện trạng:** Khi bấm "Đánh dấu đã đọc" ở bảng chuông, hàm `await _settingsRepo.markUlSeen(...)` rồi `await _settingsRepo.dismissScheduleNotices(...)` tách làm 2 giao dịch `writeJournal` riêng — vừa không nguyên tử (lỗi nửa chừng thì chỉ ghi được 1 phần), vừa kích hoạt `SettingsRepository.loadSettings` chạy lại 2 lần liên tiếp (30 query).
- **Hướng sửa:** Thêm phương thức gộp trong `SettingsRepository` ghi cả 2 khóa `ui_state` trong một `transaction(() async { ... })` duy nhất.

### [P2-3] Eager rendering, `IntrinsicHeight`, `ClipRRect` và thiếu `RepaintBoundary`
- **Vị trí:**
  - `TodayScreen`: [`today_screen.dart#L115`](../app/lib/ui/today/widgets/today_screen.dart#L115) (`ListView(children: ...)` dựng eager), [`#L254-L258`](../app/lib/ui/today/widgets/today_screen.dart#L254-L258) (`Column` toàn bộ bảng vi chất), [`#L382`](../app/lib/ui/today/widgets/today_screen.dart#L382), [`#L409`](../app/lib/ui/today/widgets/today_screen.dart#L409), [`#L580`](../app/lib/ui/today/widgets/today_screen.dart#L580), [`#L1178-L1181`](../app/lib/ui/today/widgets/today_screen.dart#L1178-L1181) (`ClipRRect` bọc `IntrinsicHeight`).
  - `TodayDosesScreen`: [`today_doses_screen.dart#L105`](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L105) (`IntrinsicHeight` trong item).
  - `MacroShareBar` / `_ShareBarPainter`: [`app/lib/ui/common/data_viz.dart#L205-L300`](../app/lib/ui/common/data_viz.dart#L205-L300) (`ShareSegment` không override `==`, bên gọi truyền list mới nên `shouldRepaint` ở L300 luôn trả `true`; kết hợp `ClipRRect` ngoài `CustomPaint` ở L218 và L242 thay vì `canvas.clipRRect` như [`packages/design_system/lib/src/data_viz.dart#L112`](../packages/design_system/lib/src/data_viz.dart#L112)).
  - `SupplementsScreen`: [`supplements_screen.dart#L98`](../app/lib/ui/supplements/widgets/supplements_screen.dart#L98) lồng `Scaffold` con bên trong body của `HomeScreen` khi có sản phẩm; [`#L217`](../app/lib/ui/supplements/widgets/supplements_screen.dart#L217) bọc `LinearProgressIndicator` bằng `ClipRRect` thay vì truyền `borderRadius`.
  - Shimmer 280 ms: [`packages/design_system/lib/src/widgets.dart#L152`](../packages/design_system/lib/src/widgets.dart#L152) — toàn bộ `app/lib` và `packages/design_system/lib` hiện **chưa dùng `RepaintBoundary` nào** quanh animation hay thẻ vẽ phức tạp.
- **Hướng sửa:** Loại bỏ `IntrinsicHeight` (dùng `Stack`/border painter hoặc bố cục flex thường), clip thẳng trong `CustomPainter` + implement `==`/`hashCode` cho `ShareSegment`, bỏ `Scaffold` lồng ở `SupplementsScreen` (chuyển FAB lên `HomeScreen` hoặc kiểm soát thống nhất), dùng `LinearProgressIndicator(borderRadius: ...)` và bọc `RepaintBoundary` quanh shimmer / biểu đồ. Về dài hạn chuyển `TodayScreen` sang `CustomScrollView` + slivers.

### [P2-4] Nhảy bố cục khi tạm dừng camera & tạo lặp `MobileScannerController`
- **Vị trí:** [`app/lib/ui/supplements/widgets/scan_product_screen.dart#L350-L373`](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L350-L373) và [`app/lib/data/services/barcode_service.dart#L61-L74`](../app/lib/data/services/barcode_service.dart#L61-L74)
- **Hiện trạng:** Khi `_vm.scannerPaused` đổi sang `true`, `ScanProductScreen` thay khung `SizedBox(height: 180)` bằng `SizedBox(height: 110)` gây giật dọc 70 dp; `BarcodeService.detectFromImages` tạo và `dispose()` mới một `MobileScannerController` mỗi lần phân tích ảnh.
- **Hướng sửa:** Giữ chiều cao cố định `180` cho trạng thái tạm dừng ở `ScanProductScreen`; cân nhắc tái sử dụng hoặc tách riêng analyzer nhẹ nếu plugin hỗ trợ.

### [P2-5] Khung hình vượt ngưỡng 120Hz (8.33 ms) khi gõ tìm món ăn
- **Số liệu đo máy thật (S24 Ultra profile arm64):** Theo [`docs/perf/2026-11-30-s24-after-typing.json`](../docs/perf/2026-11-30-s24-after-typing.json), `scroll_today_frames_us` (`n=848`) đạt `build_p99 = 4073 us`, `raster_p99 = 6462 us` (ổn), nhưng `type_search_frames_us` median có `build_p90 = 5158 us` và **`build_p99 = 9738 us` (> 8.33 ms)** khi danh sách kết quả xuất hiện/cập nhật. Cần profile `AddFoodScreen` khi gõ từ khóa để tách nhỏ item build hoặc hoãn cập nhật giữa các lần gõ.

---

## Phần 3 — CSDL, Isolate & Đường nóng Dữ liệu

### [P1-7] Chạy tác vụ nặng đồng bộ trên UI isolate khi sao lưu, khôi phục và mở CSDL
- **Vị trí:**
  - `DbOpener.exportBackup` & `restoreFromBackup` — [`packages/journal_db/lib/src/opener.dart#L492-L644`](../packages/journal_db/lib/src/opener.dart#L492-L644): chạy đồng bộ `sqlite3` `rekey` (`decryptFileInPlace` / `encryptPlainFileInPlace`), `PRAGMA integrity_check` (`verifyPlainBackupFile`) và `readAsBytesSync`/`writeAsBytesSync(..., flush: true)` ngay trên UI isolate.
  - `BackupCodec.encryptSnapshot` — [`packages/journal_db/lib/src/backup_codec.dart#L94`](../packages/journal_db/lib/src/backup_codec.dart#L94): dù Argon2id + ChaCha20 chạy trong `Isolate.run`, bước `gzip.encode(plainSqliteBytes)` lại chạy đồng bộ trên UI isolate trước khi gửi sang isolate.
  - `DbOpener._openExisting` — [`packages/journal_db/lib/src/opener.dart#L251-L285`](../packages/journal_db/lib/src/opener.dart#L251-L285): gọi đồng bộ `sqlite3.open`, `SELECT count(*) FROM sqlite_master`, và sao lưu/migrate khi nâng schema trên UI isolate trước khi mở isolate nền của Drift.
- **Tác động:** Khi nhật ký người dùng phình lớn (nhiều năm dữ liệu), sao lưu/khôi phục hoặc nâng schema có thể làm đứng UI hàng trăm mili-giây đến vài giây.
- **Hướng sửa:** Đưa toàn bộ nén `gzip.encode`, `rekey` trên tệp tạm, `PRAGMA integrity_check` và file I/O vào `Isolate.run` (chỉ truyền đường dẫn tệp tạm và khóa); chuyển bước probe/migrate mở DB sang bất đồng bộ hoặc isolate khởi tạo.

### [P2-6] Thiếu 4 index cho truy vấn nóng & lỗi N+1 query trong `journal_db`
- **Vị trí:** [`packages/journal_db/lib/src/schema.dart`](../packages/journal_db/lib/src/schema.dart) và [`packages/journal_db/lib/src/drift_repository.dart`](../packages/journal_db/lib/src/drift_repository.dart)
- **Hiện trạng:**
  - Thiếu index:
    1. `food_entries (at, id)` phục vụ `recentFoods` (`ORDER BY at DESC, id DESC LIMIT ?`).
    2. `water_entries (at, id)` phục vụ `lastWaterMl` (`ORDER BY at DESC, id DESC LIMIT 1`).
    3. `dose_occurrences (day)` — khóa chính hiện là `(schedule_id, day)` nên truy vấn `WHERE day = ?` (`occurrencesOn`) không dùng được prefix của khóa chính.
    4. `schedules (valid_to, valid_from)` phục vụ `schedulesOn` / `schedulesFrom`.
  - **N+1 query:** `DriftJournalRepository.listProducts` ([`drift_repository.dart#L862-L894`](../packages/journal_db/lib/src/drift_repository.dart#L862-L894)) gọi `await boxesOf(p.id)` trong vòng `for` từng sản phẩm.
  - **Quét toàn bảng ở Dart:** `searchCustomFoods` ([`drift_repository.dart#L764-L807`](../packages/journal_db/lib/src/drift_repository.dart#L764-L807)) tải toàn bộ `custom_foods WHERE archived = 0` về Dart để lọc O(N) trong bộ nhớ (nên cân nhắc giới hạn/lọc SQL hoặc FTS nếu người dùng tạo nhiều món tự nhập).
- **Hướng sửa:** Tăng `schemaVersion` + bổ sung 4 index trong `migration` (kèm test nâng schema theo đúng mẫu CSDL mã hóa), và gộp `listProducts` thành tối đa 2 query (hoặc 1 join / `IN (...)`).

### [P2-7] `SettingsRepository.loadSettings` bắn 15 query rời mỗi lần cache làm mới
- **Vị trí:** [`app/lib/data/repositories/settings_repository.dart#L52-L87`](../app/lib/data/repositories/settings_repository.dart#L52-L87)
- **Hiện trạng:** Hàm thực hiện 8 truy vấn đọc cài đặt/đồng ý cộng `Future.wait` gồm 7 lần gọi `getUiState(k)` (tổng 15 truy vấn) mỗi khi bất kỳ bảng nào trong `profile`, `consents`, `settings`, `ui_state` thay đổi — kể cả lúc chỉ đánh dấu đã đọc một chất (`markUlSeen`).
- **Hướng sửa:** Thêm truy vấn batch `getUiStates(List<String> keys)` bằng `WHERE key IN (...)` trong `JournalRepository`, giảm 7 query xuống 1 query (hoặc gộp thêm các bảng cấu hình 1-dòng).

---

## Phần 4 — Đồng bộ UX, Trợ năng, Đa thiết bị & Sẵn sàng Phát hành

### [P2-8] Chuẩn hóa thông báo lỗi & dọn 4 ngoại lệ trợ năng
- **Thông báo lỗi không đồng bộ:** Đa số màn dùng `AppFeedback.showSnack` ([`app/lib/ui/common/common_widgets.dart#L54`](../app/lib/ui/common/common_widgets.dart#L54)), nhưng hai chỗ vẫn gọi trực tiếp `ScaffoldMessenger.of(context).showSnackBar(...)`:
  - [`app/lib/ui/diary/widgets/diary_screen.dart#L52`](../app/lib/ui/diary/widgets/diary_screen.dart#L52)
  - [`app/lib/ui/me/widgets/display_settings_screen.dart#L36`](../app/lib/ui/me/widgets/display_settings_screen.dart#L36)
- **Ngoại lệ Trợ năng (A11y):** [`app/test/helpers/a11y_exceptions.dart`](../app/test/helpers/a11y_exceptions.dart) còn 4 ngoại lệ chưa dọn: `DiaryScreen`, `EditFoodScreen`, `FoodPortionScreen` (`labeledTapTarget`) và `HomeScreen` (`androidTapTarget` do nút `_DaySwitcherPill` cỡ `40x44` thay vì tối thiểu `48x48`).

### [P3 / Phát hành] Tương thích thiết bị, dung lượng APK, iOS và kiểm toán riêng tư
- **Hỗ trợ phần cứng Android (thị trường Việt Nam):** [`app/android/app/build.gradle.kts#L44-L46`](../app/android/app/build.gradle.kts#L44-L46) giới hạn `abiFilters += listOf("arm64-v8a")` (không đóng gói `armeabi-v7a` cho máy Android 32-bit giá rẻ/cũ) và đặt `minSdk = 28` (do `setUnlockedDeviceRequired(true)` trong Keystore), đồng thời tắt `lint.checkReleaseBuilds = false`. Cần xác nhận chủ trương phân phối (AAB / split-per-ABI hay giữ ARM64-only).
- **Dung lượng APK sát trần:** Bản `release_arm64` đo tại [`docs/perf/2026-11-30-s24-big-data.json`](../docs/perf/2026-11-30-s24-big-data.json) là `102,627,902` bytes (~102.6 MB), sát ngưỡng chặn `105,000,000` bytes ở [`.github/workflows/release.yml`](../.github/workflows/release.yml) do hai CSDL tài sản (`dsld_library.db.gz` ~23.76 MB + `food_library.db` ~17.17 MB) cộng thư viện native ML Kit / `mobile_scanner` / `sqlite3mc`.
- **Chưa có nền tảng iOS:** Hiện không có thư mục `app/ios/` và `packages/platform_bridge/ios/` — toàn bộ app chỉ chạy được trên Android (và test logic trên desktop/VM).
- **Mục kiểm toán & phát hành đang mở:** Như đã ghi ở [`docs/audit-2026-12-02-2462660.md`](../docs/audit-2026-12-02-2462660.md) và [`docs/handoff.md`](../docs/handoff.md), cần rà/minh bạch hành vi telemetry của ML Kit (`google_mlkit_document_scanner` / `text_recognition`) so với cam kết riêng tư không thu thập dữ liệu, hoàn tất OAuth Drive / secrets ký bản release và kiểm thử thủ công lại trên máy thật.

---

## Phần 5 — Dữ liệu kiểm chứng đã chạy

- **Trên `main` (`1333c8a`):**
  - `flutter analyze --no-pub` (tại `app/`): **No issues found!** (11.1s)
  - `flutter test --no-pub test/alerts_mark_all_read_test.dart` (tại `app/`): **4 passed** (All tests passed!)
  - `git status`: sạch, không có thay đổi chưa commit.
- **Ngay trước khi gộp PR #124 (chỉ khác đúng phần `alerts-mark-all-read` đã được gộp nguyên vẹn vào `1333c8a`):**
  - `dart analyze` trên 7 package (`app_core`, `design_system`, `dsld_library`, `food_library`, `health_engine`, `journal_db`, `platform_bridge`): **No issues found!**
  - `dart format --output=none --set-exit-if-changed app packages`: **310 files (0 changed)**
  - `python tools/verify_pack.py`: **OK** (40 chất, 16 nhóm, 57 hoạt động; 72 ô mục tiêu, 30 ô UL, 13 cờ tăng cơ khớp)
  - `packages/app_core`: **7 passed** (`flutter test --no-pub`)
  - `packages/design_system`: **5 passed, 4 skipped** (`flutter test --no-pub`, 4 test `golden` bỏ qua trên Windows)
  - `packages/platform_bridge`: **2 passed** (`flutter test --no-pub`)
  - `packages/food_library`: **2 passed** (`dart test`)
  - `packages/dsld_library`: **2 passed** (`dart test`)
  - `packages/health_engine`: **316 passed** (`dart test`)
  - `packages/journal_db`: **103 passed** (`dart test`)
  - `app` (`flutter test --no-pub --exclude-tags golden`): **443 passed, 1 skipped** (`seed_big_journal_test.dart` cần `WW_SEED_OUT`)
- **Chưa chạy trong phiên này:** Android Gradle/Kotlin JVM tests (`ReminderLogicTest`), `tools/reference_engine.py`, bộ `golden` trên Linux, và `tools/perf/run_perf.py` trên thiết bị Android thật sau PR #124.
