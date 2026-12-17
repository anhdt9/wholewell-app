# Audit luồng màn hình, Best Practices & Hành vi người dùng (17/12/2026)

Kiểm tra toàn bộ ~54 màn hình trong `app/lib/ui/`, điều hướng ([app_router.dart](../app/lib/routing/app_router.dart)), vòng đời/thông báo ([app_coordinator.dart](../app/lib/config/app_coordinator.dart)) và thành phần dùng chung (`app/lib/ui/common/`, `app/lib/ui/core/`, `packages/design_system/`) trên nhánh `main` tại commit `8fd5fab`.

> **Lưu ý quy trình ([AGENTS.md](../AGENTS.md)):**
> - Các lỗi kỹ thuật không đổi giao diện hay quy tắc sản phẩm (sửa `.trim()`, chống crash, sửa `loading`/`failed`/double-tap, `_popToRoot()`, giữ `push` thay `pushReplacement` khi không đổi đặc tả…) có thể tách PR sửa trực tiếp kèm test.
> - Các mục đổi bố cục màn, thêm nút/dòng mới, đổi luồng người dùng (`Đợt 3–4` bên dưới) cần cập nhật **Đặc tả (`docs/specs/`) → duyệt → Thiết kế UX (`docs/design/`) → duyệt → Test → Code**.

---

## Tóm tắt đề xuất chia đợt xử lý cho Developer

| Đợt | Trọng tâm | Nội dung chính | Loại việc |
|---|---|---|---|
| **Đợt 1** | **Mức Cao — Mất dữ liệu, crash, khóa khôi phục, sai ngày ghi** | Khớp `.trim()` mật khẩu sao lưu; sửa crash `CalendarDatePicker` Lịch tập; gắn `FormDialog`/`UnsavedChangesScope` cho `ScanProduct`, `WaterCreate`, `WaterSlot`; bỏ `pushReplacement` sang `ProductInfoScreen`; sửa `UpgradeConsentFlow` mở chính sách; sửa `ReminderConfirmViewModel.logAt`; sửa `disconnectDrive` báo thành công giả; xử lý `_firstSetupFlow` từ chối quyền thông báo | Sửa lỗi + test (1–2 mục có chuỗi/đặc tả nhỏ) |
| **Đợt 2** | **Mức Cao — Kẹt vòng tải, `AppCoordinator`, đặt lịch bất đối xứng, double-tap** | Bổ sung `ErrorState`/`DelayedProgress` (`Today`, `Diary`, `Product*`, `TodayDoses`, `Timetable`, `SupplementOverlap`, `TimeSlot`); thêm `_popToRoot()` khi bấm notification; đồng bộ logic `EditScheduleScreen` với `TimeSlotScreen`; khóa double-tap `Navigator.push` / `router.push` | Sửa lỗi luồng + test |
| **Đợt 3** | **Mức Vừa — K3/K4/K7, bàn phím, chữ 200%, vùng chạm 32 dp, nửa đêm** | Sửa `PlanLogSheet` theo K4; bỏ ghim đầu khi bàn phím/200% (`WorkoutLog`, `FoodPortion`); cuộn tới ô lỗi + xóa lỗi khi sửa; sửa `PillSegmented` 3 ô, `DailyBarChart` vùng chạm, tách nút lồng nhau (`WaterCard`, `WorkoutPlanCard`, `NextDoseCard`), `DayTimes._TimeRow`; bổ sung `SecretScreenGuard` cho ô Hiện mật khẩu khôi phục; cập nhật ViewModel qua 00:00 | Sửa lỗi + điều chỉnh thiết kế nhẹ |
| **Đợt 4** | **Cải thiện hành vi người dùng (UX)** | Rút gọn chốt chặn đặt lịch lần đầu; giữ `confirmed` khi sửa dòng `"Chưa nhận ra"`; đổi nút chính/nhãn `"Chưa có hộp"`; đồng bộ `MealChips` & mở khóa sửa món >20; bỏ calo khi đặt lịch tập + tìm không dấu; hiện tổng uống nước thực tế; cải thiện `DoseAdherence` & rõ hóa Backup vs JSON vs CSV | Thiết kế UX → Test → Code |

---

## 1. Điểm làm tốt (giữ nguyên)

- **Từ ngữ & an toàn chuẩn:** Không lộ viết tắt chuẩn (`RDA`, `UL`, `EER`, `AMDR`), không dùng chữ phán xét `"thiếu"`, tôn trọng `hideCalories = true` ở tất cả các màn có năng lượng (`EnergyAndMacroCard`, `DiaryEntryTile`, `ActivityWeekCard`, `ActivityWeeklyScreen`, `NutrientDetailScreen`, `FoodPortionScreen`, `WorkoutLogScreen`, `ReportExportScreen`).
- **Hạ tầng chung tốt:** `AppFeedback` (3s có nút / 4s không nút / giữ mở với TalkBack và `Thử lại`), `SwipeToDelete` (có `CustomSemanticsAction`), `ContentWidthLimit` (600 dp màn rộng), `dispose()` đầy đủ trên các controller/handle/timer, bảng test kiểm toán đạt `maxA11yExceptions = 0`.

---

## 2. Lỗi luồng & Sai lệch Best Practice — Mức Cao

### 2.1. Sai lệch `.trim()` làm hỏng giải mã sao lưu & báo thành công giả ở Backup/Me
- **Khóa nhầm bản sao lưu:** [BackupSecretDialog._submit](../app/lib/ui/backup/widgets/backup_secret_dialog.dart#L116) lấy nguyên `_passCtl.text` (**không `.trim()`**), trong khi [RestoreBackupScreen._restore](../app/lib/ui/backup/widgets/restore_backup_screen.dart#L117) và [RestoreDriveBackupScreen._restore](../app/lib/ui/backup/widgets/restore_drive_backup_screen.dart#L105) đều `.trim()`. Người dùng đặt mật khẩu có khoảng trắng đầu/cuối (hoặc do bàn phím tự thêm) sẽ không thể giải mã khi khôi phục.
  - *Cách sửa:* thống nhất hoặc cảnh báo/không chấp nhận khoảng trắng thừa lúc tạo, hoặc bỏ `.trim()` khi nhập mật khẩu giải mã (giữ nguyên mật khẩu người dùng gõ; chỉ `.trim()` mã 24 ký tự nếu cần).
- **Báo ngắt kết nối Drive thành công giả:** [BackupRestoreScreen._disconnectDrive](../app/lib/ui/backup/widgets/backup_restore_screen.dart#L59-L63) kiểm tra `!deleteRemote || cleared` — khi `command.result` là `Err` (`okValue` trả `null`, `cleared == false`) và `deleteRemote == false`, app vẫn báo `"Đã ngắt kết nối Google Drive."`. Ngoài ra thiếu `command.clearResult()` và spinner phản hồi lúc `_busy = true`.
- **Quên báo lỗi khi lưu công tắc Lịch tập:** [DisplaySettingsScreen](../app/lib/ui/me/widgets/display_settings_screen.dart#L24-L32) gắn `_showErrorOnce` cho 8 lệnh nhưng thiếu `widget.viewModel.setShowPlanCard`.

### 2.2. Mất dữ liệu & kẹt quyền ở luồng `Thêm sản phẩm` (`supplements/`)
- **`pushReplacement` cắt đường quay lại sửa thành phần:** [ScanProductScreen._openConfirm](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L157-L158) mở `ProductInfoScreen` bằng `Navigator.of(ctx).pushReplacement(...)`. Sang bước đặt tên/khẩu phần nếu phát hiện sai thành phần hoặc muốn xem lại ảnh nhãn thì không quay lại `ConfirmIngredientsScreen` được; bấm `✕` là mất toàn bộ danh sách dòng đã xác nhận.
  - *Cách sửa:* đổi thành `Navigator.of(ctx).push<bool>(...)`; chỉ đóng luôn `ConfirmIngredientsScreen` khi `ProductInfoScreen` trả kết quả đã lưu thành công.
- **Mất ảnh nhãn khi lỡ Back ở `ScanProductScreen`:** [ScanProductScreen](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L427) không dùng `UnsavedChangesScope`; đang giữ ảnh trong `_imagePaths` mà Back là thoát thẳng và `dispose()` xóa hết ảnh tạm.
- **Từ chối quyền thư viện ảnh báo sai câu & kẹt đồng bộ cờ camera:**
  - `MlKitOcrService._pick` trả `permissionDenied: true` cả khi từ chối quyền thư viện (`photo_access_denied`), nhưng [ScanProductViewModel.addImage](../app/lib/ui/supplements/view_models/scan_product_view_model.dart#L248-L253) vẫn đặt `_status = ScanStatus.cameraDenied` dù `fromCamera == false`, làm `_resultCard` hiện `"Chưa có quyền máy ảnh..."` và ẩn nút `"Mở cài đặt"` (`vm.cameraDenied == false`).
  - Nút `"Mở cài đặt"` trong `_resultCard` ([scan_product_screen.dart#L273](file:///c:/Users/anhdt/Desktop/wholewell-app/app/lib/ui/supplements/widgets/scan_product_screen.dart#L273)) gọi thẳng `vm.openAppSettings`, bỏ qua hàm `_openSettings` (`_openedSettings = true`), nên cấp quyền xong quay về màn vẫn kẹt trạng thái từ chối.
  - Trong `addImage(fromCamera: true)`, khối `finally` bật lại `_scannerPaused = false` ngay cả khi quyền vừa bị từ chối khiến `livePreview` dựng lại và hỏi quyền lặp.
- **Trạng thái kẹt khác ở `ScanProductScreen`:** `removeImage` ([scan_product_view_model.dart#L297-L301](file:///c:/Users/anhdt/Desktop/wholewell-app/app/lib/ui/supplements/view_models/scan_product_view_model.dart#L297-L301)) xóa ảnh cuối nhưng giữ `_status = imagesAdded` → hiện `"tổng 0... bấm Đọc 0 ảnh"`; `lookupBarcode` không xóa `_status` cũ trước khi chờ DSLD; chọn ảnh từ thư viện có mã vạch không thấy trong DSLD thì nút `"Quét mã khác"` bị ẩn vì `_imagePaths` không rỗng; lỗi ở `_dsld.detail(dsldId)` im lặng; mã vạch khớp DSLD bị `_lastLiveCode` chặn vĩnh viễn nếu người dùng đóng sheet/back quay lại.

### 2.3. Crash `CalendarDatePicker` ở `Lịch tập` & Mất thay đổi ở `Thời gian biểu nước`
- **Crash `AssertionError` ở `WorkoutPlanFormScreen`:** [WorkoutPlanFormScreen._pickEnd](../app/lib/ui/workout_plan/widgets/workout_plan_form_screen.dart#L107-L117) truyền `initial: DateTime.parse(_vm.endDay!)` và `first: from` — nếu người dùng chọn `Kết thúc` trước rồi chỉnh `Bắt đầu` muộn hơn `Kết thúc`, mở lại `Kết thúc` sẽ truyền `initial < first` gây crash `CalendarDatePicker`. Đồng thời thiếu thao tác xóa ngày `Kết thúc` về `null`, và khi sửa lịch bắt đầu ở tương lai (`isEdit == true`), `endBeforeStart` so với `today` thay vì `max(today, _start)` nên `drift_repository.dart` âm thầm ép `validTo = oldFrom`.
- **Không hỏi `"Bỏ thay đổi?"` ở `WaterCreateScreen` & `WaterSlotScreen`:** [water_create_screen.dart#L99-L106](file:///c:/Users/anhdt/Desktop/wholewell-app/app/lib/ui/water/widgets/water_create_screen.dart#L99-L106) và `water_slot_screen.dart:149-156` dùng `FullScreenDialogScaffold` trực tiếp thay cho `FormDialog` (thiếu `UnsavedChangesScope`).

### 2.4. Kẹt luồng nâng cấp & xin quyền thông báo lần đầu
- **`UpgradeConsentFlow` không mở được Chính sách quyền riêng tư:** [ConsentView](../app/lib/ui/onboarding/widgets/consent_view.dart#L101) gọi cứng `AppRoutes.welcomePrivacyPolicy` (`/welcome/privacy-policy`). Khi phiên ở `SessionStage.upgradeRequired`, router redirect đẩy về `/upgrade-consent` ([app_router.dart#L372-L375](file:///c:/Users/anhdt/Desktop/wholewell-app/app/lib/routing/app_router.dart#L372-L375)), làm người dùng không xem được chính sách và bị mất hết tích/câu trả lời vừa nhập.
- **Kẹt thoát ở `NotificationSettingsScreen` (`?first=1`):**
  - `NotificationSettingsViewModel._enable` ([notification_settings_view_model.dart#L102-L110](file:///c:/Users/anhdt/Desktop/wholewell-app/app/lib/ui/me/view_models/notification_settings_view_model.dart#L102-L110)) luôn gọi `grantNotificationConsent` dù người dùng từ chối quyền thông báo hệ thống (`granted == false`). Trên màn `?first=1`, nhánh `Ok(value: true)` không chạy để pop, còn `_bottomActions()` thấy `vm.enabled == true` và `!needsExactAlarms` nên trả `null` (**biến mất nút `"Để sau"`**). Cấp quyền xong từ Cài đặt quay về cũng không tự `pop(true)`.
  - Nếu đã bật nhắc giờ nhưng máy thiếu quyền báo thức chính xác và người dùng bấm Back (thay vì `"Để sau"`), route trả `null`, khiến caller (`SupplementDoseScreen`…) hiểu nhầm là nhắc giờ đang tắt (`invited ?? false`).
  - `_disable()` gọi `syncSchedules([])` trước khi `withdrawNotificationConsent()`, nên nếu DB lỗi thì lịch chuông đã bị xóa mất.

### 2.5. Sai ngày ghi & trùng thông báo trên `ReminderConfirmSheet`
- **Tự lùi ngày về hôm qua:** [ReminderConfirmViewModel.logAt](../app/lib/ui/schedule/view_models/reminder_confirm_view_model.dart#L87-L92) chỉ cần giờ chọn lớn hơn giờ hiện tại là lùi `at.day - 1` (hôm qua). Mở sheet lúc `14:00` mà chọn `15:00` bị ghi âm thầm vào hôm qua thay vì báo lỗi `entryTimeNotYet` như `TodayDosesScreen`; ngược lại, mở nhắc của hôm qua mà chọn giờ nhỏ hơn hiện tại lại ghi nhầm vào hôm nay.
- **Bắn thông báo UL thừa trong app & không dùng `doseUnits`:** `reminder_confirm_sheet.dart` truyền `onNewUlFlags: vm.showUlAlertNotice` khiến khi vừa hiện sheet K4 cảnh báo vượt giới hạn trong app (`presentFoodFeedback`) lại bắn thêm OS notification; `today_doses_screen.dart` và `reminder_confirm_sheet.dart` nhân tay `servings * unitsPerServing` thay vì `doseUnits(...)`.

### 2.6. Trống trắng / Kẹt vòng tải vĩnh viễn / Rơi nhầm form khi lỗi hoặc thiếu dữ liệu phụ
- [TodayScreen._build](../app/lib/ui/today/widgets/today_screen.dart#L240) & `DiaryScreen._build`: trả `SizedBox.shrink()` khi chưa tải xong (thiếu `DelayedProgress()`); `TodayScreen` hoàn toàn không có `ErrorState` nếu đọc lần đầu lỗi trước khi mount (hoặc bị mất SnackBar).
- `loadProductDetail` (`supplement_repository.dart`) bắt mọi lỗi trả `null` → `ProductDetailScreen`, `ProductBoxesScreen`, `FinishedBoxesScreen` kẹt mãi ở `DelayedProgress()`. Còn `SupplementDoseScreen` mở theo `productId` mà `product == null` thì `choosing == false` nên rơi nhầm sang form **"Ghi một lần"**.
- Nhóm `schedule/`:
  - `TodayDosesViewModel`: `loaded`/`_loadHandles` chỉ kiểm `_schedules`, bỏ qua `_catalog`, `_sets`, `_upcoming`, `_journal`, `_settings`.
  - `TimetableViewModel`: `retry()` thiếu `_sets.refresh()`, `_day.refresh()`; `failed` thiếu `_settings.error`.
  - `SupplementOverlapViewModel`: `failed` và `retry()` bỏ qua `_settings`.
  - `TimeSlotViewModel` và `EditScheduleViewModel`: chưa có `loadFailed` / `ErrorState`.

### 2.7. Bất đối xứng đặt lịch, điều hướng notification & chống bấm đúp (double-tap)
- **Đặt lịch bất đối xứng giữa 2 chiều:** `EditScheduleScreen` khi thêm mới không dùng `newScheduleStart`, không cảnh báo trùng giờ hay sản phẩm đang tạm dừng, không hiện SnackBar khi lưu có hiệu lực ngay hôm nay (khác `TimeSlotScreen`). Trên `TimetableScreen`, khung giờ trộn lịch không `validTo` với lịch có `validTo != null` vẫn mở được `TimeSlotScreen`, nhưng bên trong `editableAt` ẩn lịch `validTo != null` khỏi danh sách đã tích → dễ tạo trùng lịch. `DoseAdherenceUseCase._pausedNow` không kiểm `scheduleNotEnded` với lịch thuộc `ScheduleSet` đã tắt.
- **Thiếu dọn stack khi chạm thông báo:** [AppCoordinator._handleAction](../app/lib/config/app_coordinator.dart#L245-L278) thiếu `await _popToRoot()` ở `markTaken`, `openTodayDoses` (cũng không kiểm đang ở `/today-doses`), `openWorkoutPlans`, `openWaterSchedule` → có thể mở sheet/màn đè lên form đang nhập dở.
- **Thiếu chống double-tap (mở 2 màn/sheet chồng nhau):**
  - `DiaryEntryTile._editFood`, `ScanProductScreen._manual`, `ConfirmIngredientsScreen` (`_editOrAddLine`, `_addUnrecognized`), `ProductDetailScreen` (`_editInfo`, `_editIngredients`, `_openSchedule`, `_openPause`), `ProductBoxesScreen._openBox`, `AddFoodScreen` (`_editLogged`, `_openPortion`, `_openLabelScreen`, `_createHome`, `_editHome`, `_openLibraryDetail` không check `.running`), `HomeRecipeScreen` (`_addIngredient`, `_editGrams`), `WorkoutLogScreen._openActivityForm`, `WorkoutPlanFormScreen._pickActivity` (`router.push` thay `pushOnce`), `TodayScreen` (`showLogSheet`, `_DateButton`, `TodayAlertsBell`, `AgeBumpedBanner` dùng `router.push`), `DataStatusScreen` (`startOver`, `restore`), `ReportExportScreen._export`, `WorkoutPlanCard` (`_logDifferent`, `onPressed` không check `_busy`).

---

## 3. Lỗi & Sai lệch Best Practice — Mức Vừa

### 3.1. Biểu mẫu K3/K4/K7, bàn phím & cuộn tới ô lỗi
- **`showPlanLogSheet` ([plan_log_sheet.dart#L28-L139](../app/lib/ui/core/plan_log_sheet.dart#L28-L139)):** đặt `RowActions` (`Hủy`/`Lưu`) trong phần cuộn thay vì tham số `actions: (_) => SheetActions(...)` của `showDsBottomSheet`; dùng `CheckboxRow`/`ValueTile` không `flush: true` tạo đệm kép 32 dp. Tương tự `showIngredientAmountSheet` đặt nút `"Thêm"` trong thân cuộn.
- **Bàn phím đè / bóp nghẹt vùng cuộn ở chữ 200%:** `WorkoutLogScreen._PinnedHeader` không bỏ ghim khi chữ lớn/mở bàn phím; [FoodPortionScreen](../app/lib/ui/food/widgets/food_portion_screen.dart#L100) chỉ check `textScale >= 1.5 && screenHeight < 760` (bỏ sót `viewInsets.bottom > 0` và máy `360×800`).
- **Kiểm lỗi K3 chưa nhất quán (`architecture.md` mục 3):**
  - Hiện lỗi trước khi bấm Lưu hoặc không đợi `_tried`: `WaterCreateScreen` (`toBeforeFrom`, `customInvalid`), `WaterSlotScreen` (`duplicate`, `customInvalid`), `WorkoutPlanFormScreen` (`weekdaysMissing`, `endBeforeStart`), `HomeRecipeScreen` (`servingsValid`), `EditFoodScreen` (`timeNotYet`), `WaterLogScreen` (`timeNotYet`). (Một phần do thiết kế riêng ở `water-schedule.md`, nhưng `HomeRecipe`, `WorkoutPlanForm` bị chớp đỏ lúc đang gõ/xóa tạm.)
  - Đang hiện lỗi nhưng sửa đúng chưa tự xóa hoặc lưu lỗi kẹt: `LabelFoodScreen` (`Form` thiếu `autovalidateMode` sau khi submit; `_flaggedNutrients` không xóa khi sửa số/đổi đơn vị/bỏ cảnh báo ở lần lưu lỗi; cảnh báo `folicAcid` tô nhầm ô chính và bỏ qua im lặng dòng chỉ có `folicAcid > 0`; `_formSnapshot` thiếu `meal` và `saveForReuse`).
  - Nút `"Lưu"` khóa/không báo lỗi: `WaterCreateScreen`/`WaterSlotScreen` khóa `confirmEnabled: vm.canSave`; `RestoreDriveBackupScreen` để nút `"Khôi phục"` bật ngay cả khi chưa đăng nhập/chưa có bản sao lưu (bấm im lặng); `HomeRecipeScreen` lúc `hasMissing == true` bấm Lưu không hiện `FieldErrorText`.
  - Thiếu cuộn tới ô lỗi ở `ListView` khi bấm Lưu: `HomeRecipeScreen`, `WorkoutLogScreen._editForm`, `CustomActivityFormScreen`, `EditFoodScreen`, `WaterLogScreen`, `WorkoutPlanFormScreen`, `EditIngredientScreen`, `RestoreBackupScreen`, `RestoreDriveBackupScreen`; `ProfileScreen._reveal(_bodyKey)` cuộn tới đầu khối (có thể vẫn khuất ô Cân nặng).
  - Khác: `WorkoutLogScreen` không kiểm khoảng `[1, 600]` ở `_parsedMinutes` khi đặt lịch một lần → bật dialog lỗi chung; `EditFoodScreen` & `WaterLogScreen` `_pickTime` xóa `second: 0` gây kích hoạt nhầm `"Bỏ thay đổi?"`; `EditIngredientScreen` dùng `DsDropdown` thay cho màn tìm K7; `EditScheduleScreen` tính lưu ý bằng `1.0` mặc định khi ô khẩu phần trống/lỗi; `SourcesScreen` thiếu cuộn tới `highlightRuleId` và gọi `showSnackBar` trực tiếp; `ReportExportScreen` ẩn mất thanh chọn khoảng ngày khi tải khoảng mới bị lỗi.

### 3.2. Cỡ chữ 200% (360 dp), vùng chạm 32 dp & thành phần thiết kế
- **`PillSegmented` 3 ô ở `NutrientDetailScreen`:** `"Hôm nay · 7 ngày · 30 ngày"` bị ngắt thành 2 dòng ở chữ 200% (trái [ui-dong-bo.md](../docs/design/ui-dong-bo.md)). `_contributionTile` / `_groupTile` đặt giá trị ở `trailing` không xuống dòng khi `textScale >= 1.3x`.
- **Biểu đồ 30 ngày (`DailyBarChart`) vùng chạm ~8,8–10,1 dp/cột:** 30 cột chia đều `Row` quá nhỏ để chạm ngón tay và không có nút bước `‹`/`›` hoặc chú thích chạm cột. `DoseAdherenceScreen` chưa rút gọn nhãn thứ thành `"2", "3", ..., "C"` ở chữ 200% như thiết kế; `_SevenDayChartCard` sát tràn ở 320 dp + 200%.
- **Nút lồng nhau & hai nút sát 0 dp:**
  - `NextDoseCard` (`outsideButton` 32 dp sát `✕` 36 dp cách 0 dp; nằm trong `ListRow.trailing` có `onTap`), `HomeScreen._TodayBarLayout` (`prev`, `date`, `next` sát 0 dp, ở 200% `_DayTitle` bị ẩn làm mất chữ `"Hôm nay"` và năm), `DiaryDayScreen` tiêu đề bị cắt ở 200%.
  - `WaterCard` và `WorkoutPlanCard` đặt nút thao tác bên trong `AppCard(onTap)` / `ListRow(onTap)` của thẻ tổng (`Semantics` lồng nhau, trượt mép nút là nhảy màn).
  - `DayTimesScreen._TimeRow`: nhét `Checkbox` 40 dp vào cột 32 dp, không `MergeSemantics`; bỏ tích bữa vẫn hiện icon bút chì mờ và chạm tên không bật lại được.
- **Cắt/ép chữ ở 200% & lệch token nhỏ:**
  - `inputDecoration.labelText` 1 dòng ở `EditIngredientScreen`, `ProductBoxesScreen`, `ProductInfoScreen`, `SupplementDoseScreen` có nguy cơ cắt `…`; `ProductDetailScreen._FishOilPurityRow` đặt `titleMaxLines: 1`; `UlFlagCard` đặt lượng vào `NoticeCard.trailing` làm ép tên chất ở 200%; `BrandSuggestField` còn dùng `cs.surfaceContainer` + `elevation: 2` của M3 cũ thay vì token `raised` + viền `borderSubtle`.
  - Thiếu `IconBadge`/màu trụ cột `series2` ở `EmptyState` của `SupplementsScreen`, `ProductBoxesScreen`, `StockOverviewScreen`; thiếu nền `ds.selected` ở các dòng tự gập mở tại `NutrientDetailScreen`, `NutrientGroupList`, `ActivityWeeklyScreen`; dùng `Text` đỏ trần thay `FieldErrorText` ở `repeat_section.dart`, `pending_drive_delete_card.dart`, `water_create_screen.dart`, `water_slot_screen.dart`.

### 3.3. Đồng bộ trạng thái, an toàn biên & bảo mật
- **An toàn xác nhận OCR (`ConfirmIngredientsScreen`):** luồng OCR cho nút `"Chọn tất cả (N)"` bỏ qua kiểm tra `quickConfirmAllowed` đối với dòng có `largeAmountWarning`; lúc `_saving == true` chưa tắt `Checkbox`/nút sửa/xóa dòng; ở `EditIngredientScreen`, danh sách cảnh báo đầu màn thiếu `largeAmountWarning` và đổi sang chất trùng trong lúc sửa vẫn gán `duplicateReviewed: true`.
- **Trạng thái trống/bận/lệch ngày:**
  - `FinishedBoxesScreen` thiếu `EmptyState`; `ProductBoxesScreen` giữ cả hộp `remaining == 0` trong danh sách đang dùng; `ProductDetailScreen` vẫn mở được sửa hộp/thông tin/thành phần khi sản phẩm đã lưu trữ.
  - `UnmarkedDosesScreen`: chạm nhanh 2 dòng ghi đè `_writing`, và bấm `"Bỏ qua"` lại hiện vòng quay trên nút `"Đã uống"`; `TodayDosesScreen`: nút từng dòng và nút nhóm không khóa lẫn nhau.
  - Qua 00:00: `TodayViewModel` (khi không có lịch nhắc), `StockOverviewViewModel` (cache theo tháng), `UnmarkedDosesViewModel`, `DoseAdherenceViewModel`, `SupplementOverlapViewModel`, `EditScheduleViewModel` không tự cập nhật ngày mới.
  - `DiaryScreen`: bật xếp theo giờ và lọc loại rỗng báo `"Chưa ghi gì trong ngày này"` dù các loại khác có dữ liệu; `ActivityWeeklyScreen` `EmptyState` nhắc `"bằng nút Ghi"` dù màn đó không có nút Ghi.
  - `TodayScreen` cộng cả `AppSpacing.fabClearance` (88 dp) lẫn padding của `FloatingTabBar` tạo thừa ~160 dp dưới đáy; `HomeScreen` gắn `ValueKey(_tab)` lên `DsAppBar` làm mất vạch ngăn khi đổi tab quay lại.
- **Bảo mật & đồng bộ phản hồi:**
  - `RestoreBackupScreen` và `RestoreDriveBackupScreen` cho bấm Hiện mật khẩu/mã khôi phục 24 ký tự rõ trên màn mà chưa gắn `SecretScreenGuard` (`setSecure(true)`).
  - `WholeWellApp._clearSnackBars` chạy theo microtask khi `_journalDb.changes` phát ra có rủi ro xóa ngay SnackBar `restoreSucceeded` hoặc `backupDrivePendingDelete` vừa hiện.
  - `PrivacyScreen` dòng `Xuất nhật ký lỗi` thiếu khóa khi `exportErrorLog.running` hay `busy`; khi `wipeAll` đang chạy mạng/DB chưa chặn Back và thiếu spinner; `wipe_confirm_dialog.dart` phân biệt hoa thường chữ `"XÓA"`.

---

## 4. Cải thiện hành vi người dùng (UX Friction & Trải nghiệm thực tế)

### 4.1. Bổ sung & Lịch uống
1. **Rút ngắn luồng Đặt lịch lần đầu (hiện tới 6–8 màn hình từ lúc thêm sản phẩm):** Cho nút `"Bỏ qua"` trên `dayTimesConfirm` (để vẫn đi tiếp với giờ mặc định thay vì `✕` hủy luôn ý định đặt lịch); không ép mở `dayTimesConfirm` khi sửa lịch hoặc đặt lịch không giờ; không đẩy `remindersFirstSetup` khi lịch tắt nhắc hoặc đang sửa lịch.
2. **Sửa dòng `"Chưa nhận ra"` trên `ConfirmIngredientsScreen`:** Sau khi mở `EditIngredientScreen` và bấm `"Xác nhận"`, quay lại cần tự động đánh dấu `confirmed = true` (tránh bắt tích tay lại); đổi toàn dòng sang `CheckboxRow` để chạm cả dòng là xác nhận (đặc biệt tiện cho lọ 1 chất).
3. **Tránh bấm nhầm `"Ghi lần uống"` thay vì `"Đặt lịch"` & nhãn `"Kho đã hết"`:** Trên `ProductDetailScreen`, cân nhắc phân cấp rõ giữa ghi ngay và đặt lịch; khi sản phẩm vừa tạo chưa thêm hộp nên hiện `"Chưa có hộp"` thay vì màu hổ phách `"Kho đã hết"`; cho lối dọn nhanh hộp hết hạn ngay từ `StockOverviewScreen` (hiện mất 4–5 chạm) và nêu rõ `HSD MM/YYYY` trong `askExpiredBox`.
4. **Cải thiện `DoseAdherenceScreen`, `TodayDosesScreen` & `TimetableScreen`:** Chạm ô `○` trên `DoseAdherenceScreen` nên mở đúng ngày/giờ (không chỉ lọc theo sản phẩm); phân biệt thị giác ô `○` bấm được trong 7 ngày với ô ngoài phạm vi; bổ sung `ScheduleRuleNote` (cách bữa Sắt–Canxi) lên `TodayDosesScreen`; thêm SnackBar xác nhận nhất quán cho `EditScheduleScreen`, `ProductInfoScreen`, `ProductBoxesScreen`, lưu trữ sản phẩm (và sửa chữ `"Đã ghi..."` khi *cập nhật* lần uống); trên `TimetableScreen`, thêm dòng giải thích khi nút `"Lưu"` bị mờ ở `TimeSlotScreen` và hướng dẫn sửa lịch có `validTo` ở `Chi tiết sản phẩm`.
5. **Tránh mất tên khi chọn hãng gợi ý:** `ProductInfoViewModel.chooseBrand` chỉ nên chèn/thay phần đầu hãng, không xóa tên sản phẩm phía sau nếu ô đã có chữ (OCR/DSLD/Sửa).

### 4.2. Ghi món ăn, Món nhà nấu, Nước & Tập luyện
1. **Ghi món (`food/`):**
   - Bổ sung `MealChips` lên `FoodPortionScreen` (nhất quán với `LabelFoodScreen`) để đổi bữa mà không mất số đang chỉnh; đồng bộ lại chip bữa ở `AddFoodScreen` khi quay về.
   - Mở khóa sửa/bỏ lưu món thứ **21 trở đi** trong `Món bạn đã lưu` & `Món nhà nấu` (hiện danh sách chính giới hạn 20, màn tìm lại tắt menu `⋮`), thêm nút `✕` + gợi ý trên `HomeIngredientPickerScreen`, bỏ chặn khoảng trắng cuối ở `AddFoodViewModel.search`, và bổ sung `onUndo`/`onEdit` cho `_editLogged`.
   - Khi ghi món `Gần đây`, giữ ổn định vị trí cuộn hoặc cuộn mượt để mục mới thêm ở `"Vừa ghi"` không đẩy trôi danh sách dưới ngón tay; sửa lỗi món tự lưu hỏng cần kèm nút nhập lại / bỏ lưu trực tiếp.
2. **Nước uống (`water/`):**
   - Trên `WaterScheduleScreen`, hiển thị tổng lượng **đã uống thực tế trong ngày** và danh sách các lần uống tự do (`+50 ml`, `Khác…`, `Ghi nước`) tách bạch với tổng kế hoạch để tránh nhầm lẫn; liên kết hoặc nhắc khi ghi nhanh sát khung giờ đang chờ tránh ghi đúp; đồng nhất SnackBar kèm tổng ngày ở `WaterLogScreen`.
3. **Tập luyện (`log/`, `workout_plan/`):**
   - `WorkoutLogViewModel.activities(query)`: chuẩn hóa bỏ dấu tiếng Việt (`foldVietnamese` / `normalizeSearchAscii`) và `.trim()` để gõ `"di bo"`, `"chay"` không ra rỗng và không kích hoạt người dùng tạo trùng hoạt động.
   - Khi đổi giờ sang tương lai trong `WorkoutLogScreen` (`plansOneOff`): ẩn kcal trên dòng danh sách (theo thiết kế Lịch tập) và thêm SnackBar xác nhận sau khi đặt lịch một lần; ở mode `pickOnly`, dùng `ListRow` thường thay vòng tròn `Radio` gây nhầm; ở `WorkoutPlanFormScreen`, điền sẵn gợi ý phút (vd. 30) khi thêm hoạt động mới; bổ sung cảnh báo nhẹ khi `"Thay cho buổi theo lịch"` sẽ đánh dấu hoàn tất một buổi nhiều môn mà mới ghi 1 môn; thêm SnackBar `"Hoàn tác"` khi ghi/sửa buổi tập.

### 4.3. Hôm nay, Nhật ký, Tôi & Sao lưu
1. **Nhật ký & Hôm nay:** Giữ dòng `"Mở Nhật ký ngày"` ngay cả khi hôm nay chưa ghi mục nào (`count == 0`); đổi nút sắp xếp `⇅` ở Nhật ký từ chỉ đổi màu sang kèm nhãn trạng thái (`"Theo bữa"` / `"Theo giờ"`); cân nhắc gom gọn thẻ phụ (`Nhắc giờ trễ`, `Sao lưu`) khi `WarningsBox` khẩn cấp đang mở để không đẩy `Nước uống` và `Vi chất` xuống quá sâu.
2. **Sao lưu, Quyền riêng tư & Tab `Tôi`:**
   - Giải thích rõ trên UI khi tạo sao lưu: *"Đây là mã mới chỉ dùng cho bản sao lưu lần này"* (hoặc gợi ý cách phân biệt với các bản Drive cũ), và thông báo trước lý do hệ thống chặn chụp màn hình khi hiện mã 24 ký tự. Ở `CreateBackupScreen`, phân biệt hủy bộ chọn tệp với lỗi ghi; ở `BackupSecretDialog`, chỉ báo lỗi `"Mật khẩu nhập lại chưa khớp"` sau khi dừng gõ hoặc bấm tiếp.
   - Phân biệt rõ 3 mục xuất dữ liệu: thêm subtitle cho `Xuất dữ liệu` (JSON thô, không dùng khôi phục) để tách bạch với `Xuất báo cáo` (CSV mở Excel) và `Tạo tệp sao lưu` (`.wwbackup`); ở `ReportExportScreen` `pickDate`, cân nhắc nhãn `"Chọn"` / `"Xong"` thay cho `"Lưu"`.
   - Tab `Tôi`: cân nhắc bỏ nút `Xóa toàn bộ dữ liệu` lặp lại ở cuối `Hồ sơ` (giữ ở `Quyền riêng tư`); bổ sung câu trấn an `onbCautionYesNote` ở `Hồ sơ`; thêm câu dẫn ngữ cảnh trên `DayTimesScreen` khi đi từ nút `Đặt lịch`; đổi tiêu đề nhóm `"Nhắc uống"` thành `"Nhắc giờ"` vì chứa cả `"Lịch tập"`; cho phép chạm dòng `Google Drive` trong `Quyền riêng tư` để nhảy tới màn `Sao lưu và khôi phục`; đưa `Tất cả nguồn chuẩn` lên trước hoặc ngang hàng trên `SourcesScreen`.

---

## Kết quả (17/12/2026)

Chủ dự án yêu cầu làm các phần là cải thiện. Làm ở nhánh `fix/audit-flow-ux-1712`; đặc tả và thiết kế ở [specs/flow-ux-2026-12-17.md](specs/flow-ux-2026-12-17.md), [design/flow-ux-2026-12-17.md](design/flow-ux-2026-12-17.md). Phần mô tả ở trên giữ như lúc rà soát.

### Đã làm

| Mục | Đã làm |
|---|---|
| 2.1 | Mật khẩu sao lưu dùng đúng như đã gõ, không mở được mới thử bản cắt khoảng trắng; ngắt Drive lỗi thì báo lỗi; công tắc Lịch tập báo khi lưu lỗi. |
| 2.2 | Đóng Thông tin sản phẩm về lại Xác nhận thành phần; còn ảnh thì hỏi trước khi thoát; quyền ảnh có câu riêng, "Mở cài đặt" quay lại thì thử lại được; bỏ câu báo cũ khi tra mã hay xóa ảnh; đọc chi tiết thư viện lỗi thì báo. |
| 2.3 | Bộ chọn ngày kết thúc không lỗi (cả Đặt lịch uống, bản rà soát chưa nêu); bỏ được ngày kết thúc; Tạo nhanh, Thêm giờ nước hỏi trước khi bỏ. |
| 2.4 | Nâng cấp mở được Chính sách quyền riêng tư; từ chối quyền thông báo vẫn có lối ra; Quay lại thì xem nhắc giờ đã bật chưa; tắt nhắc giờ ghi trước, hủy chuông sau. |
| 2.5 | Giờ chưa tới thì báo, không tự lùi ngày; ghi trong app không gửi thêm thông báo hệ thống; dùng `doseUnits`. |
| 2.6 | Các màn nêu trong mục đều có vòng quay và "Thử lại"; sản phẩm không còn thì báo, không rơi sang "Ghi một lần". |
| 2.7 | Đặt lịch báo như Thêm giờ; sửa giờ nêu lịch có ngày kết thúc; thông báo đóng màn cũ trước; `pushScreenOnce` chặn mở hai màn. |
| 3.1 | Nút ghim đáy bảng; chữ lớn thì phần ghim cuộn cùng trang; cuộn tới ô lỗi đầu tiên; Nhập theo nhãn bỏ dấu "kiểm lại" khi sửa, báo khi chỉ có phần axit folic; chọn lại đúng giờ cũ không tính là đã sửa; phút lịch một lần kiểm trong khoảng 1–600; Nguồn số liệu cuộn tới quy tắc; Xuất báo cáo giữ thanh chọn khoảng khi lỗi. |
| 3.2 | Lượng ở Chi tiết chất xuống dòng khi chữ lớn; biểu đồ 30 ngày có ‹ ›; khoảng cách nút và ✕ ở thẻ Lần uống; bữa tắt ở Giờ trong ngày chạm dòng là bật lại; biểu tượng màn trống; câu lỗi dùng `FieldErrorText`; danh sách hãng dùng màu nền nổi của app. |
| 3.3 | "Chọn tất cả" chừa dòng có số khá lớn; khóa khi đang lưu; báo trùng theo chất đang chọn; Lần chưa đánh dấu khóa lẫn nhau và vòng quay đúng nút; năm màn tự sang ngày mới lúc 0 giờ; chữ khi lọc rỗng; bỏ khoảng thừa dưới đáy Hôm nay, Bổ sung; màn Khôi phục chặn chụp; đang xóa dữ liệu thì chặn Quay lại; gõ "xóa" chữ thường cũng được. |
| 4.1 | Không hỏi Giờ trong ngày, không mời bật nhắc khi sửa lịch; dòng "Chưa nhận ra" đã xác nhận thì tính luôn; chạm tên dòng là tích; "Chưa có hộp" thay "Kho đã hết"; mở thẳng hộp từ nhóm hết hạn; ô ngày mở đúng ngày; thông báo nhỏ khi lưu; chọn hãng giữ phần tên phía sau. |
| 4.2 | Đổi bữa ở Chọn khẩu phần; món thứ 21 trở đi có ⋮; nước đã uống thật và lần ngoài lịch; tìm hoạt động không dấu; giờ chưa tới không hiện calo; phút điền sẵn 30; ghi rõ khi thay cho cả buổi nhiều hoạt động. |
| 4.3 | Phân biệt Xuất dữ liệu với sao lưu; câu về mã dùng một lần; "Nhắc giờ" thay "Nhắc uống"; dòng Google Drive mở Sao lưu; câu trấn an ở Hồ sơ; bộ chọn ngày ghi "Chọn". |

### Không làm

| Mục | Lý do |
|---|---|
| 4.3: giữ dòng "Mở Nhật ký ngày" khi ngày chưa ghi gì | Trái thiết kế đã duyệt (today-diary-merge): ngày trống thì ẩn cả mục. |
| 4.3: nút xếp ⇅ kèm chữ | Trái thiết kế đã duyệt (diary-sort): một nút biểu tượng 36 dp, hàng chip còn đủ chỗ. |
| 4.1: lưu ý cách giờ ở Lần uống hôm nay | Đã bỏ ở đợt sửa lỗi 1, mục 1; lưu ý vẫn có ở Hôm nay và màn đặt lịch. |
| 2.2: mã vừa quét bị bỏ qua khi quay lại | Chủ ý (ui-batch-3): máy còn hướng vào mã thì không mở lại. |
| 2.7: bảng "Đến giờ uống" đóng màn cũ trước | Bảng ghi nhanh hiện trên màn đang mở, đóng bảng là về lại chỗ cũ, không mất gì. |
| 2.7: khóa bấm đúp ở các nút chạy lệnh | `Command` đã bỏ qua lần chạy thứ hai. |
| 3.1: lỗi giờ chưa tới, ngày kết thúc, trùng giờ hiện ngay | Giữ: giá trị vừa chọn đã sai, báo ngay tốt hơn chờ bấm Lưu; hai màn nước khóa nút Lưu theo thiết kế đã duyệt. |
| 3.1: màn tìm chất ở Sửa dòng | Danh sách thả là thiết kế đã duyệt. |
| 3.2: nút trong thẻ chạm được, thanh chọn 3 ô xuống hai dòng ở chữ 200%, lượng ở thẻ cảnh báo | Thiết kế đã duyệt, chữ không bị cắt, kiểm trợ năng đạt. |
| 3.3: ẩn hộp đã hết khỏi Quản lý hộp | Đó là chỗ duy nhất sửa lại hộp ghi nhầm về 0. |
| 3.3: sửa sản phẩm đã lưu trữ | Cần để sửa tên, thành phần trước khi dùng lại. |
| 4.1: nút "Bỏ qua" ở Giờ trong ngày | "Tiếp tục" đã đi tiếp với giờ mặc định bằng một chạm; thêm câu nói rõ điều đó. |
| 4.2: nhắc khi ghi nước nhanh sát giờ lịch, giữ vị trí cuộn "Gần đây", món tự lưu hỏng | Cần thiết kế riêng, lợi ích nhỏ. |
| 4.3: bỏ nút xóa dữ liệu ở Hồ sơ, gom thẻ phụ khi có cảnh báo, đảo thứ tự Nguồn số liệu | Thứ tự và vị trí đã duyệt; bản rà soát chỉ ghi "cân nhắc". |
