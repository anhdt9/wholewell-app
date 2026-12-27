# Đặc tả: Lịch uống, nhắc giờ Android, nút "Đã uống"

Trạng thái: Đã duyệt (26/11/2026)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/schedule-reminders.md](../design/schedule-reminders.md)
Thứ tự MVP: Việc 6 trong [docs/status.md](../status.md)

> **Cập nhật 04/12/2026** ([đặc tả "Đã uống" trên thông báo](notification-log-dose.md), thay các ý liên quan bên dưới): trên Android 12 trở lên, nút "Đã uống" ghi ngay sau khi mở khóa máy, không mở app, kể cả khi app đã đóng ([ADR 0016](../adr/0016-ghi-nen-tu-thong-bao.md)); chữ trên các thông báo theo [thiết kế mới](../design/notification-log-dose.md).

## Mục tiêu
Cho phép người dùng đặt lịch uống cố định theo giờ cho các sản phẩm bổ sung, nhận lưu ý/gợi ý khoa học trước khi lưu lịch (cảnh báo vượt giới hạn theo lịch và 5 quy tắc lịch từ NIH ODS), nhận thông báo nhắc giờ trên Android bảo mật thông tin sức khỏe, và đánh dấu "Đã uống" / "Bỏ qua" gắn đúng khung giờ ±2 giờ (kể cả qua nửa đêm).

## Người dùng và tình huống
- Người dùng mở chi tiết một sản phẩm bổ sung → bấm **Đặt lịch uống** (chọn giờ trong ngày và số đơn vị mỗi lần). Nếu là lần đầu bật nhắc giờ, app nhắc xác nhận **Giờ trong ngày** (`day_times_confirmed` trong `settings`) và lưu đồng ý thông báo (`consents.kind = 'notifications'`). Trước khi lưu lịch, app kiểm tra giới hạn an toàn theo lịch và 5 quy tắc lịch.
- Hằng ngày, trên màn **Hôm nay** hiện thẻ **Lần uống tới** / danh sách **Lần uống hôm nay** (chưa uống, đã uống, bỏ qua, chưa đánh dấu) và thẻ **"Bạn có biết"** ở cuối màn (chỉ hiện khi không có cảnh báo vượt giới hạn và `settings.show_tip_card == 1`).
- Khi đến giờ, điện thoại Android hiện thông báo chung (không lộ tên chất/sản phẩm); người dùng chạm thông báo hoặc nút **"Đã uống"** để mở app ghi nhận ngay (luôn tính vào giới hạn dù kho = 0; nếu chỉ còn hộp hết hạn vẫn hỏi `"Trừ vào hộp đã hết hạn?"`). Sau 2 giờ (hết khung), Android tự gỡ thông báo bằng `setTimeoutAfter`.

## Ràng buộc
- **Dữ liệu ở máy & quyền riêng tư (`AGENTS.md`, `docs/design/README.md`, `docs/design/mvp-overview.md`):**
  - Thông báo trên màn hình khóa chỉ hiện chữ chung (ví dụ `"Đến giờ uống"` hoặc `"Đến giờ uống, 2 loại"`), **không** hiện tên chất, tên sản phẩm hay liều lượng. Nếu lần vừa ghi làm vượt giới hạn an toàn, gửi thêm thông báo chung `"Có thông tin mới cần xem trong WholeWell"`, chạm mở Chi tiết cảnh báo.
  - Siêu dữ liệu lịch nhắc lưu ngoài CSDL mã hóa (cho `AlarmManager` / `NotificationScheduler`) chỉ chứa `timeOfDay`, số lượng loại ở khung giờ đó và danh sách mã lịch (`scheduleId`); không chứa tên sản phẩm hay chất sức khỏe.
  - Nút **"Đã uống"** trên thông báo **mở app** (để người dùng mở khóa máy nếu đang khóa) rồi mới ghi; không ghi trong nền (vì Android Keystore `setUnlockedDeviceRequired` yêu cầu máy mở khóa).
- **Quy tắc lịch là dữ liệu (`AGENTS.md`):**
  - 5 quy tắc lịch được định nghĩa thành dữ liệu trong `tools/build_pack.py` (`scheduleRules`), thêm quy tắc cùng loại không phải sửa code engine.
  - **Không** thêm quy tắc canxi–magie, canxi–kẽm hay khoảng cách giờ cụ thể (vì nguồn không nêu). Vitamin C tăng hấp thu sắt chỉ là thông tin ở chi tiết chất, không thành gợi ý lịch.
- **Không chặn lưu lịch / ghi lần uống:** Khi vượt giới hạn theo lịch hoặc chạm quy tắc lịch, app cảnh báo/lưu ý rõ ràng nhưng vẫn cho người dùng tự quyết định lưu.
- **Giao diện tiếng Việt thường ngày:** Không hiện viết tắt chuẩn (RDA, UL, EER, AMDR).

## Nguồn
Tất cả 5 quy tắc lịch lấy từ fact sheet Health Professional của **NIH Office of Dietary Supplements (ODS)** (đã đối chiếu qua Chrome ngày 23/11/2026, đối chiếu lại 26/12/2026 và thay câu trích trong gói bằng nguyên văn; `docs/plan.md` mục 4; bổ sung đủ vào `SOURCES` của `tools/build_pack.py` để `verify_pack.py` kiểm tham chiếu):
1. **Canxi mỗi lần >500 mg:** hấp thu cao nhất khi mỗi lần ≤500 mg — [NIH ODS Calcium](https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/)
2. **Canxi cùng bữa ăn (canxi carbonat):** hấp thu tốt hơn cùng thức ăn; canxi carbonat cần bữa ăn với người ít axit dạ dày; citrat uống lúc đói được — [NIH ODS Calcium](https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/)
3. **Canxi & sắt cùng giờ:** chuyên gia khuyên uống khác giờ; tác động chưa xác lập chắc chắn — [NIH ODS Iron](https://ods.od.nih.gov/factsheets/Iron-HealthProfessional/)
4. **Sắt ≥25 mg & kẽm cùng giờ:** sắt bổ sung ≥25 mg uống cùng lúc với kẽm bổ sung làm giảm hấp thu kẽm — [NIH ODS Zinc](https://ods.od.nih.gov/factsheets/Zinc-HealthProfessional/)
5. **Vitamin D cùng bữa ăn:** chất béo trong bữa giúp hấp thu vitamin D; không có vẫn hấp thu một phần — [NIH ODS Vitamin D](https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/)

*(Quy tắc của app: **"cùng bữa"** = ±1 giờ quanh giờ một bữa chính trong bảng `settings`; **"cùng giờ"** cho quy tắc 3 & 4 = hai lịch có `|t1 - t2| ≤ 60 phút`, quy tắc 4 cộng sắt của nhiều lần thì mọi lần, kể cả lần kẽm, phải nằm gọn trong một khung 60 phút (làm rõ 26/12/2026); **khung khớp lần uống** = ±2 giờ quanh giờ lịch.)*

## Thiết kế kỹ thuật

### 1. Gói dữ liệu (`tools/build_pack.py`, `verify_pack.py`, `reference_engine.py`)
- Bổ sung các nguồn NIH ODS (Calcium, Iron, Zinc, Vitamin D Health Professional, ngày tra 23/11/2026) vào `SOURCES` nếu chưa có.
- Bổ sung mảng `scheduleRules` vào `reference_pack.json`, mỗi phần tử gồm:
  - `id`, `type`, `severity` (`notice` cho quy tắc 1, 3, 4; `suggestion` cho quy tắc 2, 5), `nutrients`, `forms` (nếu có), `threshold` / `unit` (nếu có), `windowMinutes` (`60` cho cùng giờ, `60` cho quanh bữa), `uncertain` (`bool`), `messageVi` (câu lưu ý/gợi ý hiển thị khi đặt lịch/trên Hôm nay), `tipVi` (câu hiển thị ở thẻ `"Bạn có biết"`), `source`, `url`, `accessedDate`, `quote`.
- 4 loại `type` tổng quát chạy bằng dữ liệu:
  - `single_dose_max` (quy tắc 1: tổng `calcium` bổ sung trong một khung giờ / một lần > 500 mg → lưu ý).
  - `take_with_meal` (quy tắc 2: `calcium` dạng `calcium_carbonate` → gợi ý xếp vào ±60 phút quanh `breakfast`/`lunch`/`dinner`; quy tắc 5: `vitD` → gợi ý nhẹ xếp vào bữa).
  - `co_timing_caution` (quy tắc 3: `calcium` + `iron` bổ sung chênh lệch ≤ 60 phút, `uncertain: true` → lưu ý `"chưa chắc chắn"`). Hai chất trong cùng một sản phẩm (vd. viên tổng hợp) thì không nhắc, vì không tách giờ được (thêm 11/12/2026).
  - `co_timing_threshold` (quy tắc 4: `iron` bổ sung ≥ 25 mg + `zinc` bổ sung chênh lệch ≤ 60 phút → lưu ý). Lượng sắt là tổng các lần nằm trong cùng một khung 60 phút có lần kẽm: sắt lúc 8 giờ và 10 giờ không cộng với nhau dù cùng cách kẽm lúc 9 giờ 60 phút. Lưu ý chỉ nêu các sản phẩm sắt của khung đạt 25 mg (sửa 26/12/2026, kiểm toán dinh dưỡng D17).
  - Khoảng cách của hai lần tính theo ngày giờ thật: 23:55 và 00:05 chỉ là cách nhau 10 phút khi hai lần ở hai ngày liền nhau. Hai lịch cùng chỉ chạy thứ hai thì cách nhau gần 24 giờ, không nhắc (sửa 27/12/2026, D17). Lưu ý tính theo lịch của từng ngày, nên hai lịch không chạy chung ngày nào (viên 23:55 chỉ thứ hai, viên 00:05 chỉ thứ ba) chưa được nhắc.
  - Hai quy tắc có ngưỡng (canxi 500 mg, sắt 25 mg) bỏ phần dư của phép cộng số thực khi so, bằng `exceedsLimit` của [engine v2](engine-v2.md): đúng 500 mg canxi thì chưa quá, đúng 25 mg sắt thì là "từ 25 mg" (26/12/2026).
- Cập nhật `verify_pack.py` để kiểm mọi phần tử trong `scheduleRules` có đủ `source` hợp lệ trong `SOURCES`, `url`, `quote`, `accessedDate`, `messageVi`, `tipVi`.

### 2. Engine (`packages/health_engine` & `tools/reference_engine.py`)
- Đọc `scheduleRules` từ `ReferencePack` kèm mô hình `ScheduleRule`, `MealTimes` (lấy `breakfast`, `lunch`, `dinner` từ bảng `settings`), `ScheduledDoseInput`, `ScheduleNotice`.
- `evaluateScheduleRules(pack, mealTimes, scheduledDoses)`: xử lý hoàn toàn dựa trên dữ liệu `scheduleRules` (không viết cứng quy tắc cho từng cặp chất), hỗ trợ cả tính gộp nhiều sản phẩm uống cùng khung giờ (vd. 2 viên canxi uống cùng 08:00 tổng 600 mg > 500 mg).
- `matchDoseToScheduleWindow(doseAt, schedules, occurrencesOfDay, occurrencesOfPrevDay)`:
  - Chỉ xét các lần theo lịch **chưa đánh dấu** (`unmarked`: chưa có `Occurrence` trạng thái `taken` hay `skipped`) trong khung **±2 giờ** quanh giờ lịch của ngày ghi `D` **và** các lịch của ngày `D - 1` có khung ±2 giờ vắt qua nửa đêm (ví dụ lịch 23:00 ngày `D - 1` khớp lần uống 00:30 ngày `D`).
  - Nếu nhiều khung chồng nhau, chọn lần có khoảng cách thời gian `|doseAt - scheduledAt|` nhỏ nhất.
  - Khi người dùng sửa giờ hoặc đổi ngày của một lần uống, tính lại liên kết khớp (xóa `Occurrence` cũ nếu rời khung và gắn `Occurrence` mới nếu vào khung chưa đánh dấu).
  - **Từ đợt 0 của [lịch kế hoạch](planner.md) (05/12/2026):** lần uống **tay** trong khung không còn tự gắn với lịch. Người dùng chọn "theo lịch" hay "uống thêm" (chọn sẵn theo lượng: bằng lượng lịch thì theo lịch, khác thì uống thêm); ghi nhanh áp dụng cùng quy tắc chọn sẵn. Sửa lần uống giữ cách đang lưu khi giờ còn trong khung. Hàm khớp khung của engine giữ nguyên, dùng để tìm lần ứng viên.
- Dùng lại `checkUlSchedule(pack, profile, scheduledDailyItems)` để kiểm tra vượt giới hạn theo lịch trước khi lưu lịch. Bảng cảnh báo chỉ gồm chất mà lịch của sản phẩm đang lưu góp vào theo đúng phạm vi giới hạn (đổi 05/12/2026: trước đây hiện cả chất vượt chỉ do lịch của sản phẩm khác).

### 3. CSDL (`packages/journal_db`)
- Giữ nguyên lược đồ `v2` (`schedules`, `dose_occurrences`, `settings`, `consents` đã có đủ bảng và cột).
- Đưa các phương thức lịch vốn đã cài trên `DriftJournalRepository` lên interface `JournalRepository` và cài đặt đầy đủ trên `InMemoryJournalRepository`:
  - `addSchedule`, `updateSchedule`, `schedulesOn`, `occurrencesOn`, `skipOccurrence`, `clearOccurrence` (không tạo `recordScheduledDose` riêng vì `recordDose` đã nhận `DoseInput.occurrence`).
  - Bổ sung `endSchedule(int id, {required String validTo})` trên cả `Drift` và `InMemory` (đặt `valid_to = validTo` để ẩn lịch từ ngày đó mà không làm mất liên kết lịch sử `dose_occurrences` cũ).
  - Cập nhật `InMemoryJournalRepository.listProducts` dùng `schedulesOn(today)` thật thay cho `activeSchedules: const []` hiện tại (để dự kiến ngày hết kho tính cả lịch đang hoạt động trong test).
  - Đọc/ghi `settings` (`wake`, `breakfast`, `lunch`, `dinner`, `sleep`, `day_times_confirmed`, `show_tip_card`) và `consents` (`kind = 'notifications'`, `granted` / `withdrawn`) qua `JournalRepository` để phục vụ bước Giờ trong ngày và bật/tắt nhắc giờ.

### 4. Interface nền tảng (`NotificationScheduler`) & Android (`app/`)
- **Khuyến nghị kỹ thuật Android:** Dùng Kotlin `AlarmManager` + `NotificationCompat` qua `MethodChannel` (nhẹ, không kéo thêm thư viện ngoài, kiểm soát trực tiếp `setTimeoutAfter` và quyền `SCHEDULE_EXACT_ALARM` trên Android 14+).
- Interface `NotificationScheduler` trong `app/lib/platform/notification_scheduler.dart` + `FakeNotificationScheduler`:
  - `Future<bool> requestPermission()` (kiểm/xin `POST_NOTIFICATIONS` trên Android 13+).
  - `Future<void> syncSchedules(List<ScheduledReminderSlot> slots)` (nhóm theo `timeOfDay`, chỉ truyền `timeOfDay`, `itemCount`, danh sách `scheduleIds`).
  - `Future<void> cancelWindow(int timeOfDayMinutes)` (hủy thông báo đang hiện khi đã ghi/bỏ qua hết khung đó).
  - `Future<void> showUlAlertNotice()` (thông báo chung `"Có thông tin mới cần xem trong WholeWell"` khi lần ghi từ nhắc giờ vượt giới hạn; từ 17/12/2026 chỉ khi ghi lúc app đóng, ghi trong app thì chỉ có bảng cảnh báo).
  - `Stream<NotificationAction> get onNotificationAction` **và** `Future<NotificationAction?> takePendingNotificationAction()` để xử lý **cold start** (app đang tắt hẳn được mở từ nút `"Đã uống"` trên thông báo: giữ payload chờ đến khi CSDL mở khóa xong).
- **Xử lý Android cụ thể:**
  - Dùng `NotificationCompat.Builder.setTimeoutAfter(120 * 60 * 1000L)` (tương thích `minSdk = 28`) để tự gỡ thông báo đúng sau 2 giờ mà không cần alarm hủy riêng.
  - Trên Android 14+ (API 34+), kiểm `AlarmManager.canScheduleExactAlarms()`: nếu chưa cấp thì fallback sang `setAndAllowWhileIdle(...)` (inexact alarm) thay vì ném `SecurityException`.
  - Bổ sung 04/12/2026 (sửa lỗi thông báo không hiện khi đã đóng app): Android 14+ mặc định chưa cấp quyền này cho app mới, nên app phải xin (mở `ACTION_REQUEST_SCHEDULE_EXACT_ALARM`) và đặt lại chuông khi nhận `SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED`. Không dùng `USE_EXACT_ALARM`: quyền đó chỉ dành cho app báo thức, app lịch ([Android](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms)).
- **Luồng nút `"Đã uống"` / hộp hết hạn:**
  - Nếu khung giờ có nhiều hơn 1 sản phẩm đang chờ: mở sheet xác nhận nhanh danh sách các loại trong khung (mặc định chọn tất cả, cho bỏ tick từng loại) và bấm 1 chạm `[Ghi đã chọn]`.
  - Mọi lần ghi từ thẻ lịch hoặc thông báo đều qua `DiaryController.recordDose`: vẫn tính vào giới hạn dù kho = 0, và nếu `recordDose` trả `DoseNeedsExpiredChoice` (chỉ còn hộp hết hạn) thì mở hộp thoại `"Trừ vào hộp đã hết hạn?"` giống `AddSupplementScreen`.

### 5. Lỗi và biên
- **Từ chối quyền thông báo:** không crash, không chặn dùng lịch trong app; hiện trạng thái `"Chưa bật quyền thông báo"` kèm nút `[Mở cài đặt]`.
- **Khung qua nửa đêm (22:00–23:59 hoặc 00:00–01:59):** lần uống lúc 00:30 ngày `D` khớp được với lịch 23:00 ngày `D - 1` nếu chưa `taken`/`skipped`, nhưng lượng nạp vẫn tính vào ngày `D` (ngày uống thực tế).
- **Thẻ `"Bạn có biết"` trên Hôm nay:** mỗi ngày 1 câu luân phiên từ các quy tắc lịch có chất đang có trong kho; chữ đứng yên; ẩn ngay khi đang có bất kỳ cảnh báo vượt giới hạn nào hoặc khi người dùng tắt `show_tip_card`.

- **Máy bật lại sau khi tắt qua giờ nhắc** (bổ sung 17/12/2026, chủ dự án duyệt): khi nhận `BOOT_COMPLETED`, mỗi giờ nhắc uống bổ sung đã qua **không quá 2 giờ** (kể cả giờ của hôm trước khi mới qua nửa đêm) mà còn lịch chưa đánh dấu thì hiện lại thông báo của giờ đó, thông báo tự mất khi hết khung. Giờ đang "Nhắc sau 30 phút" thì để lần nhắc lại lo. Đổi giờ máy, đổi múi giờ thì không nhắc bù. Thông báo người dùng đã gạt đi trước khi tắt máy cũng hiện lại nếu lần đó chưa đánh dấu. Nhắc uống nước, nhắc tập không nhắc bù.
- **Mã thông báo** khai ở `NotificationIds.kt`, mỗi loại một mã riêng (test JVM kiểm không trùng).
- **Lưu ý kẽm và sắt** không nhắc khi cả hai chất chỉ nằm trong một sản phẩm (không tách giờ được), như canxi và sắt. Nhiều cặp sản phẩm cùng gặp một quy tắc ở cùng giờ thì nêu đủ mọi cặp (bổ sung 17/12/2026).

## Tiêu chí đạt
- [ ] `tools/build_pack.py` + `verify_pack.py` + `reference_engine.py` có đủ 5 `scheduleRules` (kèm `messageVi`, `tipVi`, nguồn trong `SOURCES`) và fixtures đối chiếu.
- [ ] `packages/health_engine` đọc `scheduleRules` (dữ liệu thuần), cài `evaluateScheduleRules` + `matchDoseToScheduleWindow` (kèm ca 23:00 → 00:30, nhiều khung chồng nhau, chỉ xét `unmarked`), và `dart analyze && dart test` pass.
- [x] Sắt quanh một lần kẽm (26/12/2026): sắt 13 mg lúc 8 giờ, kẽm lúc 9 giờ, sắt 12 mg lúc 10 giờ thì không lưu ý; cả ba lần trong 60 phút thì có. Sắt 25 mg lúc 8 giờ, kẽm lúc 9 giờ, sắt 5 mg lúc 10 giờ: chỉ nêu viên 25 mg. Khớp với cách dò từng phút trên lịch ngẫu nhiên.
- [x] Hai bên nửa đêm (27/12/2026): canxi 23:55 và sắt 00:05 mỗi ngày thì nhắc; cùng chỉ thứ hai thì không; canxi thứ hai, sắt thứ hai và thứ ba thì nhắc; canxi bắt đầu hôm nay còn sắt hết hôm nay thì không.
- [ ] `packages/journal_db` đưa đủ API lịch lên `JournalRepository`, cài `InMemoryJournalRepository` (dùng lịch thật trong `listProducts`), `endSchedule`, đọc/ghi `settings` & `consents.kind = 'notifications'`, toàn bộ test qua SQLite3MultipleCiphers pass.
- [ ] `app/` có `NotificationScheduler` + `AndroidNotificationScheduler` (`MethodChannel` + Kotlin `AlarmManager`/`NotificationCompat` kèm unit test JVM & `setTimeoutAfter` + fallback API 34+) + `FakeNotificationScheduler` (có `takePendingNotificationAction` cho cold start), luồng Đặt lịch + `Giờ trong ngày` + cảnh báo UL theo lịch + lưu ý 5 quy tắc + `Lần uống hôm nay` + `"Bạn có biết"` + xử lý `NeedsExpiredChoice`, và toàn bộ `flutter analyze && flutter test` pass.

## Ngoài phạm vi
- **Nhắc giờ iOS (`UNUserNotificationCenter`):** làm ở giai đoạn iOS sau MVP.
- **Lịch cách ngày / theo thứ trong tuần (ví dụ 2-4-6):** MVP chỉ hỗ trợ lịch hằng ngày theo giờ (`time_of_day`).

## Quyết định chờ duyệt
1. Dùng **Kotlin `AlarmManager` + `NotificationCompat` qua `MethodChannel`** cho Android.
2. Định nghĩa **"cùng giờ"** cho quy tắc 3 & 4 là **`|t1 - t2| ≤ 60 phút`**.
3. Khi bấm **"Đã uống"** từ thông báo ở khung có nhiều loại: mở sheet xác nhận nhanh danh sách các loại trong khung để ghi 1 chạm (vẫn hỏi nếu chỉ còn hộp hết hạn).
