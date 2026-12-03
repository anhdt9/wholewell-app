# Rà soát luồng, hiệu năng và trải nghiệm — WholeWell (`main` @ `bdbcdfe`)

- **Ngày rà soát:** 2026-12-03
- **Bản kiểm:** `main` tại `bdbcdfe`, sau khi gộp PR #130 (`feat/supplement-quick-log`).
- **Cách kiểm:** đọc mã `app/`, các package và phần Android (nhắc giờ, giao diện lúc mở app). Không chạy test, analyzer, không đo lại trên máy. Số đo hiệu năng lấy từ [lần đo trên S24 ngày 30/11/2026](perf/2026-11-30-s24-big-data.json).
- **Không lặp lại** các mục đã sửa theo [rà soát chất lượng 02/12](quality-review-2026-12-02.md) (status mục 89) và [kiểm giao diện 03/12](audit-ui-2026-12-03.md) (mục 87). Mục nào nối tiếp một mục cũ thì có ghi rõ.
- **Mã mục:** L là luồng và logic, H là hiệu năng, T là trải nghiệm. Mỗi mục ghi loại việc theo [AGENTS.md](../AGENTS.md):
  - *sửa lỗi*: không đổi giao diện hay hành vi, không cần đặc tả;
  - *cần đặc tả*: có đổi giao diện hay hành vi;
  - *chủ dự án quyết*.

---

## Tổng quan

| Trụ cột | Mức | Nhận xét chính |
|---|---|---|
| Luồng và logic | Cần sửa | <ul><li>Giờ ghi lần uống có thể là giờ cũ.</li><li>Ghi nhiều lần một lúc chỉ hoàn tác được lần cuối.</li><li>Chưa xử lý nút Quay lại.</li><li>Màn nháy "ngày trống" trước khi có dữ liệu.</li></ul> |
| Hiệu năng | Tốt trên máy mạnh, chưa đo trên máy yếu | <ul><li>S24: mở app tới Hôm nay 340 ms; khi cuộn, dựng khung 4,3 ms, vẽ khung 8,1 ms (p99).</li><li>Còn việc tốn công vô ích: băm khoảng 125 MB mỗi lần mở app, đọc dữ liệu 7 ngày 3 lần mỗi lần ghi.</li></ul> |
| Trải nghiệm | Khá | <ul><li>Trợ năng làm kỹ, nhắc giờ trên Android chắc chắn.</li><li>Dễ mất dữ liệu vì app không nhắc sao lưu.</li><li>Cách xóa không thống nhất.</li><li>Camera quét mã vẫn chạy khi màn khác đã mở lên trên.</li></ul> |

---

## Phần 1 — Luồng và logic

### [L1] Giờ ghi lần uống lấy lúc dựng màn, không lấy lúc chạm — *sửa lỗi*

**Vị trí**

- **Thẻ lần uống kế tiếp:**
  - Giờ được đọc bằng `clock.now()` ngay trong `build` ([today_screen.dart:342](../app/lib/ui/today/widgets/today_screen.dart#L342)).
  - Giờ đó dùng để xác định lần uống đang ở trạng thái nào ([:405](../app/lib/ui/today/widgets/today_screen.dart#L405)) và làm giờ ghi ([:441](../app/lib/ui/today/widgets/today_screen.dart#L441)).
- **Màn Lần uống hôm nay:**
  - `final now = vm.now` nằm trong `build` ([today_doses_screen.dart:38](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L38)), rồi được truyền vào `_take(now)` ([:314](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L314), [:347](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L347)).
  - `day` được chốt khi tạo ViewModel ([today_doses_view_model.dart:39-40](../app/lib/ui/schedule/view_models/today_doses_view_model.dart#L39-L40)).

**Hiện trạng**

- Hai màn không có hẹn giờ làm mới và không theo dõi việc app vào nền hay trở lại.
- Hôm nay vẫn hiện đúng sau khi quay lại app chỉ là nhờ một hành vi phụ:
  - `DriveService.checkState` lần nào cũng gọi `notifyListeners` ([drive_service.dart:49-67](../app/lib/data/services/drive_service.dart#L49-L67)).
  - `TodayViewModel` chuyển tiếp thông báo này ([today_view_model.dart:61](../app/lib/ui/today/view_models/today_view_model.dart#L61)), nên màn được dựng lại.

**Tác động**

- Mở Lần uống hôm nay lúc 07:50, khóa máy, 08:40 mở lại và chạm "Đã uống": lần uống bị ghi lúc 07:50.
- Nút và trạng thái (sớm, trong khung, quá giờ) không tự đổi khi qua mốc ±120 phút.
- Nếu để màn mở qua nửa đêm, lần uống rơi vào hôm qua.
- Khi bỏ thông báo thừa của `DriveService` (xem H4), lỗi này sẽ lộ ra cả ở Hôm nay.

**Hướng sửa**

- Đọc `clock.now()` trong hàm xử lý chạm, không đọc trong `build`.
- ViewModel hẹn giờ làm mới tới mốc đổi trạng thái kế tiếp.
- Khi app trở lại (`AppLifecycleState.resumed`), làm mới `day` và trạng thái.
- Test với `clock` giả: dựng màn, tăng giờ, chạm, rồi kiểm giờ được ghi.

### [L2] Ghi nhiều lần một lúc: Hoàn tác chỉ gỡ lần cuối — *sửa lỗi, cần bổ sung đặc tả*

**Vị trí**

- Hai nút "Đã uống cả N" ([today_screen.dart:316-336](../app/lib/ui/today/widgets/today_screen.dart#L316-L336)) và "Ghi đã chọn (N)" ([reminder_confirm_sheet.dart:120-134](../app/lib/ui/schedule/widgets/reminder_confirm_sheet.dart#L120-L134)) gọi `await logScheduledDose` cho từng lần uống.
- Mỗi lần gọi lại chạy `await presentFoodFeedback` ([scheduled_dose_flow.dart:73](../app/lib/ui/schedule/widgets/scheduled_dose_flow.dart#L73)).
- Hàm này ẩn thông báo nhỏ đang hiện rồi hiện thông báo mới ([food_feedback_sheet.dart:167-168](../app/lib/ui/common/food_feedback_sheet.dart#L167-L168)).

**Tác động**

- Thông báo nhỏ cuối cùng chỉ hoàn tác được lần cuối, trong khi người dùng tưởng đã gỡ cả nhóm.
- Nếu lần thứ k làm vượt giới hạn, bảng cảnh báo mở ra giữa chừng. Vòng lặp chờ người dùng đóng bảng rồi mới ghi tiếp. Nút Hoàn tác trên bảng chỉ gỡ lần thứ k.
- Có lỗi giữa chừng thì một phần đã được ghi, phần còn lại thì chưa.
- Ghi N lần mất khoảng 3N lượt đọc dữ liệu 7 ngày (xem H2).

**Hướng sửa**

- Một use case ghi cả N lần trong một giao dịch, so báo cáo trước và sau đúng một lần.
- Hiện một phản hồi chung, ví dụ "Đã ghi 3 lần uống"; Hoàn tác gỡ cả nhóm.
- Nếu vượt giới hạn thì hiện một bảng cảnh báo cho cả nhóm.
- Thêm câu phản hồi chung vào [next-dose-card.md](specs/next-dose-card.md) và [schedule-reminders.md](specs/schedule-reminders.md).

### [L3] Nút Quay lại chưa được xử lý — *cần đặc tả ngắn*

**Hiện trạng:** không có `PopScope` nào trong `app/lib`.

**Tác động**

- **Onboarding:** các bước đổi bằng `setState` trên cùng một route gốc ([onboarding_flow.dart:36](../app/lib/ui/onboarding/widgets/onboarding_flow.dart#L36)). Bấm Quay lại ở bước điều kiện, bước chưa đủ điều kiện hay bước đồng ý là thoát app.
- **Màn chính:** bấm Quay lại ở tab Nhật ký, Bổ sung hay Tôi là thoát app, thay vì về Hôm nay ([home_screen.dart:75](../app/lib/ui/home/widgets/home_screen.dart#L75)). Theo nguyên tắc điều hướng của Android, Quay lại phải về màn bắt đầu trước khi thoát.
- **Form dài** (Nhập theo nhãn, thông tin sản phẩm, đặt lịch, mật khẩu sao lưu): Quay lại hay vuốt từ mép màn hình là mất hết dữ liệu đã nhập, app không hỏi.

**Hướng sửa**

- Dùng `PopScope` để Quay lại lùi từng bước onboarding và đưa tab khác về Hôm nay.
- Form đã sửa thì hỏi "Bỏ thay đổi?" trước khi đóng.
- Thêm test cho nút Quay lại của hệ thống.

### [L4] Màn nháy "ngày trống" trước khi có dữ liệu — *sửa lỗi*

**Vị trí**

- **Màn Hôm nay:**
  - Chỉ kiểm `report == null` ([today_screen.dart:101-104](../app/lib/ui/today/widgets/today_screen.dart#L101-L104)).
  - Không dùng `vm.loaded` ở đâu ([today_view_model.dart:174](../app/lib/ui/today/view_models/today_view_model.dart#L174)).
  - Riêng chuông thì đã chờ `alertsLoaded` ([:361](../app/lib/ui/today/view_models/today_view_model.dart#L361)).
- **Báo cáo:** tính từ `_journal?.value ?? DayJournalData.empty` ([today_view_model.dart:155](../app/lib/ui/today/view_models/today_view_model.dart#L155), [:177-184](../app/lib/ui/today/view_models/today_view_model.dart#L177-L184)), nên khi chưa có dữ liệu thì tính từ dữ liệu rỗng.
- **Cache:**
  - Mục mới bắt đầu từ giá trị rỗng ([table_cache.dart:120](../app/lib/data/repositories/table_cache.dart#L120)).
  - Mục bị xóa ngay khi không còn ai theo dõi ([:111](../app/lib/data/repositories/table_cache.dart#L111)).

**Tác động**

- **Khi mở app và mỗi lần đổi ngày:**
  - Hôm nay hiện thẻ gợi ý ngày trống ([today_screen.dart:185](../app/lib/ui/today/widgets/today_screen.dart#L185)) và các số 0% rồi mới nhảy sang số thật. Nhật ký cũng vậy.
  - Màn Ghi món hiện gợi ý "chưa có món" trong lúc dữ liệu còn đang tải ([add_food_screen.dart:233-235](../app/lib/ui/food/widgets/add_food_screen.dart#L233-L235)).
- **Đo hiệu năng bị sai:**
  - Mốc `today_ready` ([today_screen.dart:104](../app/lib/ui/today/widgets/today_screen.dart#L104)) được ghi ở khung đầu tiên có báo cáo, kể cả báo cáo tính từ dữ liệu rỗng.
  - Vì vậy bản sửa P1-6 của rà soát 02/12 chưa đủ, và con số 340 ms lúc mở app có thể đang đo một màn rỗng.

**Hướng sửa**

- Màn chờ tới khi `loaded`.
  - Khi đổi ngày, giữ nội dung cũ tới khi ngày mới tải xong, hoặc dùng trạng thái đang tải đã có.
- Chỉ ghi mốc `today_ready` khi đã `loaded`.
- Cân nhắc giữ mục cache thêm một lúc sau khi không còn ai theo dõi, để lùi hay tiến ngày không phải tải lại.
- Đo lại thời gian mở app sau khi sửa.

### [L5] Lúc mở app người dùng thấy 4 màn nối tiếp nhau — *cần đặc tả ngắn*

**Hiện trạng:** người dùng lần lượt thấy:

1. Màn chờ mặc định của template Flutter, nền trắng hoặc đen theo theme hệ thống ([values/styles.xml](../app/android/app/src/main/res/values/styles.xml), [values-night/styles.xml](../app/android/app/src/main/res/values-night/styles.xml)). Màu này khác màu nền của app (#F7F9F8 khi sáng, #111413 khi tối).
2. Màn `/status/loading` có vòng xoay ([data_status_screen.dart:47](../app/lib/ui/status/widgets/data_status_screen.dart#L47)).
3. Khi phiên sẵn sàng, app chuyển sang `/` với hiệu ứng chuyển trang mặc định ([app_router.dart:205-214](../app/lib/routing/app_router.dart#L205-L214)).
4. Hôm nay còn trống (xem L4), sau đó mới có số.

**Hướng sửa**

- Màn chờ và `NormalTheme` dùng đúng màu nền của app, cả chế độ sáng và tối.
- Vòng xoay chỉ hiện khi phải chờ lâu hơn khoảng 300 ms.
- Bỏ hiệu ứng khi chuyển giữa màn trạng thái và màn chính.

### [L6] Lỗi ít gặp

**Sheet nhắc giờ ghi vào giờ tương lai** — *sửa lỗi*

- **Nguyên nhân:**
  - `logAt` ghép ngày mở sheet với giờ đang chọn ([reminder_confirm_view_model.dart:76-78](../app/lib/ui/schedule/view_models/reminder_confirm_view_model.dart#L76-L78)).
  - Trong khi đó danh sách trên sheet có thể là lịch của hôm qua ([:100](../app/lib/ui/schedule/view_models/reminder_confirm_view_model.dart#L100)).
- **Ví dụ:** lúc 00:30 xác nhận lần uống 23:00 của hôm qua và chọn 23:00, lần uống bị ghi vào 23:00 hôm nay.
- **Sửa:** nếu giờ chọn nằm sau thời điểm hiện tại thì lùi về ngày trước.

**Chữ hiển thị viết thẳng trong repository** — *sửa lỗi*

- Vị trí:
  - [food_repository.dart:97](../app/lib/data/repositories/food_repository.dart#L97), [:217](../app/lib/data/repositories/food_repository.dart#L217), [:307](../app/lib/data/repositories/food_repository.dart#L307), [:332](../app/lib/data/repositories/food_repository.dart#L332);
  - [supplement_dose_repository.dart:69-71](../app/lib/data/repositories/supplement_dose_repository.dart#L69-L71), [:306](../app/lib/data/repositories/supplement_dose_repository.dart#L306).
- Sửa: lớp dữ liệu trả kết quả có kiểu, ViewModel lấy chữ từ `app_vi.arb`.

---

## Phần 2 — Hiệu năng

Số đo hiện có, trên S24 Ultra với dữ liệu lớn ([30/11/2026](perf/2026-11-30-s24-big-data.json)):

| Chỉ số | Kết quả |
|---|---|
| Mở app tới Hôm nay (trung vị) | 340 ms (xem L4) |
| Cuộn Hôm nay: dựng khung p99 / vẽ khung p99 | 4,3 ms / 8,1 ms |
| Gõ tìm món: dựng khung p99 | ~10,2 ms |
| Mở thư viện bổ sung / thư viện món (chạy nền) | 864 ms / 216 ms |

### [H1] Mỗi lần mở app đều băm SHA-256 toàn bộ hai thư viện — *sửa lỗi*

**Vị trí**

- Hàm `openVerifiedPath` của [thư viện bổ sung](../packages/dsld_library/lib/src/sqlite_repository.dart#L53-L60) và [thư viện món](../packages/food_library/lib/src/sqlite_repository.dart#L69-L75).
- [bundled_db_asset_store.dart:72-75](../app/lib/platform/bundled_db_asset_store.dart#L72-L75) dùng lại tệp đã giải nén khi tệp dài hơn 0 byte.

**Hiện trạng**

- Mỗi lần mở app phải đọc và băm khoảng 125 MB: thư viện bổ sung sau giải nén 107,7 MB, thư viện món 17 MB.
- Nếu tệp sai hash, thư viện bị báo hỏng suốt phiên và mọi lần mở sau, vì app không giải nén lại. Lỗi kéo dài tới khi cập nhật app có thư viện mới.

**Tác động**

- Ước tính mất vài giây trên máy yếu.
- Lần tìm món hay tra mã vạch đầu tiên phải chờ bước băm này.
- Tốn pin mỗi lần mở app.

**Hướng sửa**

- Chỉ băm một lần ngay sau khi giải nén, rồi ghi một tệp đánh dấu cạnh CSDL (hash, kích thước).
- Các lần mở sau chỉ so tệp đánh dấu với manifest và kích thước tệp.
- Nếu sai hash thì xóa, giải nén lại một lần, vẫn sai mới báo hỏng.

### [H2] Mỗi lần ghi đọc dữ liệu 7 ngày 3 lần — *sửa lỗi, đo trước*

**Vị trí**

- **Ghi món:** [food_repository.dart:317-340](../app/lib/data/repositories/food_repository.dart#L317-L340); sửa món ở [:272](../app/lib/data/repositories/food_repository.dart#L272).
- **Ghi lần uống:** [supplement_dose_repository.dart:130-181](../app/lib/data/repositories/supplement_dose_repository.dart#L130-L181); đọc trước ở [:149](../app/lib/data/repositories/supplement_dose_repository.dart#L149), đọc sau ở [:171](../app/lib/data/repositories/supplement_dose_repository.dart#L171).
- **Mỗi lần `readDayReport`** ([day_journal_data.dart:82](../app/lib/data/repositories/day_journal_data.dart#L82)) gồm:
  - đọc hồ sơ;
  - chạy 3 truy vấn cho 7 ngày ([:32](../app/lib/data/repositories/day_journal_data.dart#L32));
  - tính `dailyReport`.

**Hiện trạng:** mỗi lần ghi gồm:

1. Đọc dữ liệu và tính báo cáo trước khi ghi.
2. Ghi.
3. Đọc và tính lại báo cáo sau khi ghi.
4. Cache ngày bị đánh dấu cũ, nên Hôm nay và Nhật ký đọc thêm lần thứ ba và tính báo cáo lần thứ ba.

**Hướng sửa**

- Thêm mốc đo "chạm Ghi → hiện phản hồi" vào `tools/perf/run_perf.py`.
- Nếu thời gian đáng kể:
  - Tính báo cáo sau khi ghi từ dữ liệu trước khi ghi cộng dòng mới, không đọc lại.
  - Chuyển phần so trước và sau lên một use case dùng dữ liệu ngày đang có trong cache. Use case được phép dùng nhiều repository, nên vẫn đúng luật phụ thuộc.

### [H3] Giải mã JSON lượng chất trên luồng giao diện — *sửa lỗi, đo trước*

**Vị trí:** [drift_repository.dart:63](../packages/journal_db/lib/src/drift_repository.dart#L63).

**Hiện trạng**

- SQLite chạy trên isolate nền, nhưng việc chuyển từng dòng thành object lại chạy trên isolate gọi.
- Vì vậy cột `amounts`/`ul_amounts` của mọi dòng trong 7 ngày được giải mã trên luồng giao diện mỗi lần tải lại. Do H2, việc này lặp lại 3 lần cho mỗi lần ghi.

**Hướng sửa**

- Đo bằng bản profile.
- Nếu đáng kể thì đọc và giải mã cả lô trên isolate nền.

### [H4] Hôm nay tính lại báo cáo và dựng lại cả trang sau mọi thay đổi — *sửa lỗi*

**Vị trí:** [today_view_model.dart:59-61](../app/lib/ui/today/view_models/today_view_model.dart#L59-L61), [:115](../app/lib/ui/today/view_models/today_view_model.dart#L115), [:135-138](../app/lib/ui/today/view_models/today_view_model.dart#L135-L138), [:177-184](../app/lib/ui/today/view_models/today_view_model.dart#L177-L184).

**Hiện trạng**

- **Báo cáo bị tính lại thừa:**
  - Nhật ký, cài đặt, danh mục bổ sung và lịch đều báo thay đổi qua cùng một hàm `_changed`, và hàm này đánh dấu báo cáo là cũ.
  - Vì vậy báo cáo 7 ngày bị tính lại cả khi chỉ danh mục, lịch hay trạng thái giao diện đổi. Ví dụ: mở Chi tiết chất làm `markUlSeen` ghi vào cài đặt, kéo theo tính lại báo cáo.
- **Cả trang bị dựng lại:**
  - `DriveService` báo thay đổi mỗi lần quay lại app, nên cả trang được dựng lại.
  - Trang là `ListView(children:)`, nên mỗi lần dựng phải dựng hết khoảng 30 dòng chất.

**Hướng sửa**

- Chỉ tính lại báo cáo khi hồ sơ hoặc dữ liệu ngày đổi, so sánh theo cách các getter đã ghi nhớ ở P2-1.
- Mỗi thẻ chỉ theo dõi phần dữ liệu của chính thẻ đó.
- `DriveService.checkState` chỉ báo khi trạng thái thật sự đổi. Phải sửa L1 trước.
- Chuyển trang sang sliver đã được ghi là việc dài hạn ở status mục 89.

### [H5] Mới đo trên máy mạnh — *việc đo*

**Hiện trạng**

- Trên S24, vẽ khung p99 mất 8,1 ms, đã sát ngân sách 8,3 ms của màn hình 120 Hz.
- Chưa có số đo trên máy tầm thấp, nơi dựng và vẽ chậm hơn nhiều lần.

**Hướng sửa**

- Chọn một máy Android tầm thấp (arm64, Android 9 trở lên) làm máy chuẩn.
- Đặt ngân sách thời gian cho:
  - mở app tới khi Hôm nay có dữ liệu;
  - khung p99 khi cuộn và khi gõ;
  - chạm Ghi tới khi hiện phản hồi.
- Chạy `run_perf.py` trên máy đó trước mỗi lần phát hành.

### [H6] Tìm món tự tạo tải hết rồi mới lọc trong Dart — *thấp*

**Hiện trạng**

- Mỗi lần gõ, app tải mọi món tự tạo chưa lưu trữ rồi lọc trong Dart ([drift_repository.dart:775-818](../packages/journal_db/lib/src/drift_repository.dart#L775-L818)).
- Càng nhiều món tự tạo thì càng chậm.
- Liên quan P2-5 ([việc để sau, mục 5](later/README.md)).

**Hướng sửa:** thêm cột tên đã bỏ dấu, lọc và giới hạn số dòng ngay trong SQL.

### [H7] Không bỏ được lệnh tìm cũ trong thư viện — *thấp*

**Hiện trạng**

- Lệnh tìm chạy lần lượt từng lệnh ([background_host.dart:71-73](../app/lib/data/services/background_host.dart#L71-L73)).
- Truy vấn của chữ cũ vẫn chạy hết rồi mới tới truy vấn mới.
- Liên quan P2-5.

**Hướng sửa:** đánh số thứ tự cho lệnh tìm; lệnh nào đã có lệnh mới hơn đang chờ thì bỏ.

### [H8] `TextPainter` tạo trong `build` mà không `dispose` — *thấp*

**Vị trí:** [today_doses_screen.dart:391](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L391), [:407](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L407), [home_screen.dart:284](../app/lib/ui/home/widgets/home_screen.dart#L284), [nutrient_detail_screen.dart:520](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart#L520).

**Hướng sửa:** đo một lần theo chữ, kiểu chữ và cỡ chữ của hệ thống, nhớ kết quả, rồi gọi `dispose`.

### [H9] App chiếm khoảng 225 MB trên máy — *làm trước khi phát hành*

**Hiện trạng**

| Phần | Dung lượng |
|---|---|
| APK prod arm64 | ~98–103 MB |
| Thư viện món: nằm nguyên trong APK, cộng thêm một bản chép ra máy | 17 MB |
| Thư viện bổ sung: nén trong APK / sau khi giải nén ra máy | 23,7 MB / 107,7 MB |

Liên quan [việc để sau, mục 7](later/README.md).

**Hướng sửa**

- Nén thư viện món giống thư viện bổ sung.
- Xem lại cột và chỉ mục của CSDL thư viện bổ sung xem có dữ liệu trùng không.

---

## Phần 3 — Trải nghiệm

### [T1] Không nhắc sao lưu; tab Tôi bỏ qua bản sao trên Drive — *cần đặc tả; chủ dự án quyết phần tự động*

**Hiện trạng**

- Dữ liệu chỉ nằm trên máy, và `allowBackup=false`.
- App không nhắc sao lưu và không tự sao lưu.
- Mỗi lần tạo bản sao trên Drive phải đặt mật khẩu hoặc mã khôi phục.
- Tab Tôi chỉ đọc `lastFileBackupAt` ([me_view_model.dart:52](../app/lib/ui/me/view_models/me_view_model.dart#L52), [me_screen.dart:62](../app/lib/ui/me/widgets/me_screen.dart#L62)). Vì vậy người đã sao lưu bằng Drive vẫn thấy "Chưa sao lưu qua tệp".

**Tác động:** nếu quên sao lưu, người dùng mất toàn bộ nhật ký khi mất máy, hỏng máy hay gỡ app. Đây là rủi ro lớn nhất về trải nghiệm.

**Hướng sửa**

1. Một dòng trạng thái chung cho cả sao lưu ra tệp và lên Drive.
2. Nhắc nhẹ khi đã quá N ngày chưa sao lưu.
3. Tùy chọn tự sao lưu lên Drive. Cách giữ khóa cần chủ dự án quyết, vì nguyên tắc hiện tại là "khóa chỉ người dùng giữ".

### [T2] Cách xóa mục trong Nhật ký không thống nhất — *cần đặc tả và thiết kế*

**Hiện trạng** ([diary_screen.dart:128-172](../app/lib/ui/diary/widgets/diary_screen.dart#L128-L172))

| Loại mục | Cách xóa |
|---|---|
| Lần uống ([:138](../app/lib/ui/diary/widgets/diary_screen.dart#L138)), buổi tập ([:159](../app/lib/ui/diary/widgets/diary_screen.dart#L159)) | Vuốt để xóa, có hộp xác nhận |
| Món, nước | Không vuốt được |

Trong khi đó, khi ghi thì app dùng Hoàn tác 7 giây.

**Hướng sửa**

- Một cách chung cho cả bốn loại: xóa ngay, có Hoàn tác 7 giây.
- Vẫn có cách xóa không cần vuốt, cho người dùng trình đọc màn hình.

### [T3] Thư viện món hỏng thì cả màn Ghi món thành màn lỗi — *cần cập nhật thiết kế*

**Hiện trạng** ([add_food_screen.dart:174-183](../app/lib/ui/food/widgets/add_food_screen.dart#L174-L183))

- Màn lỗi chỉ còn nút Nhập theo nhãn.
- Màn lỗi che luôn món gần đây và món tự tạo, dù hai phần này nằm trong CSDL nhật ký và vẫn dùng được.
- Thư viện bị coi là hỏng suốt phiên (xem H1).

**Hướng sửa**

- Chỉ hiện một dải báo lỗi ở chỗ kết quả từ thư viện.
- Giữ lại món gần đây, món tự tạo và Nhập theo nhãn.

### [T4] Chạm nhanh hai lần — *sửa lỗi*

**Hiện trạng**

- Khi mở màn (`context.push`) và ở các ô của [log_sheet.dart](../app/lib/ui/common/log_sheet.dart), app không chặn chạm hai lần. Chạm nhanh có thể mở hai màn hay hai bảng chồng lên nhau.
- Chạm món gần đây ([add_food_screen.dart:93-108](../app/lib/ui/food/widgets/add_food_screen.dart#L93-L108)) đã được chặn ghi hai lần, nhưng dòng món không cho thấy là đang ghi.

**Hướng sửa**

- Một helper dùng chung ở `ui/core/`, bỏ qua lần chạm mở màn khi đang có màn đang mở.
- Khóa dòng món gần đây trong lúc ghi.

### [T5] Camera quét mã vẫn chạy khi màn khác mở lên trên — *sửa lỗi; đèn pin và khung ngắm cần thiết kế*

**Hiện trạng**

- **Đã sửa:** P1-3 của rà soát 02/12 tắt camera khi mở màn từ ảnh có mã.
- **Chưa sửa:**
  - Các đường còn lại, như tra mã từ camera rồi mở kết quả, hay mở Nhập tay.
  - Ở các đường này camera vẫn chạy dưới màn mới. Mã quét được chỉ bị bỏ qua nhờ kiểm `routeIsCurrent` ([scan_product_screen.dart:356-369](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L356-L369), [scan_product_view_model.dart:129](../app/lib/ui/supplements/view_models/scan_product_view_model.dart#L129)).
- **`MobileScanner`** ([barcode_service.dart:48-55](../app/lib/data/services/barcode_service.dart#L48-L55)):
  - không có controller;
  - không giới hạn loại mã;
  - không có đèn pin;
  - không có khung ngắm.

**Tác động**

- Tốn pin, nóng máy; đèn báo camera vẫn sáng khi người dùng đã sang màn khác.
- Nhận cả mã QR và các mã không phải mã sản phẩm.
- Khó quét chai lọ bóng ở chỗ tối.

**Hướng sửa**

- Tắt khung quét khi màn quét không còn ở trên cùng, dùng cùng cơ chế `scannerPaused`.
- Controller chỉ nhận EAN-13, EAN-8, UPC-A, UPC-E.
- Đèn pin và khung ngắm làm theo thiết kế.

### [T6] Giờ mặc định không theo bữa đã chọn — *cần đặc tả*

**Hiện trạng** ([meal_times.dart:8-18](../app/lib/domain/meal_times.dart#L8-L18))

- App chỉ chọn sẵn bữa chính khi đang trong khoảng ±90 phút quanh giờ của bữa đó; ngoài khoảng này thì chọn bữa phụ.
- Với hôm nay, giờ ghi luôn là giờ hiện tại, dù người dùng chọn bữa nào. Chọn "Bữa trưa" lúc 15:00 thì giờ ghi vẫn là 15:00.
- Khi ghi bù nhiều bữa phụ liền nhau, các bữa nhận giờ sát nhau. Theo quy tắc 30 phút, chúng bị gộp thành một bữa khi tính giới hạn đường mỗi bữa.

**Hướng sửa**

- Chọn bữa chính đã qua trong ngày thì giờ mặc định là giờ của bữa đó; bữa chưa tới thì giữ giờ hiện tại.
- Ghi bù bữa phụ thì gợi ý người dùng chỉnh giờ.

---

## Phần 4 — Những điểm đã tốt, nên giữ

- **Kiến trúc:**
  - MVVM rõ ràng.
  - Test kiến trúc chỉ cho danh sách vi phạm giảm đi.
  - `Command` chặn một lệnh chạy hai lần cùng lúc.
- **Dữ liệu:**
  - Cache tự làm mới theo bảng dữ liệu và `seq`.
  - Hai thư viện chạy trên isolate riêng.
  - Các tab giữ trạng thái khi chuyển qua lại; tab đang ẩn không được vẽ.
- **Ghi món:**
  - Danh sách dựng dần.
  - Chờ 120 ms sau phím cuối mới tìm.
  - Vòng xoay chỉ hiện khi phải chờ quá 200 ms.
- **Trợ năng:** chữ phóng tới 200%, vùng chạm 48 dp, có kiểm độ tương phản.
- **Nhắc giờ trên Android:**
  - Dùng báo thức đúng giờ khi được cấp quyền, không thì dùng báo thức thường.
  - Tự đặt lại sau khi khởi động lại máy, đổi giờ hay đổi múi giờ ([ReminderScheduler.kt:111-118](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderScheduler.kt#L111-L118)).
  - Có nhắc cấp quyền báo thức đúng giờ trong cài đặt thông báo.

## Phần 5 — Thứ tự đề xuất

1. **Sửa lỗi, không cần đặc tả (một nhánh):**
   - L1;
   - L4 (chờ `loaded`, mốc `today_ready`);
   - L6;
   - H1;
   - T4;
   - T5 (tắt camera khi bị màn khác che, giới hạn loại mã).
2. **Một đặc tả ngắn cho cả nhóm:**
   - L2 (phản hồi chung);
   - L3 (nút Quay lại);
   - L5 (lúc mở app);
   - T3;
   - T5 (đèn pin, khung ngắm).
3. **Đo rồi mới tối ưu:**
   - Thêm mốc đo khi ghi và chọn máy tầm thấp làm chuẩn (H5).
   - Sau đó làm H2, H3, H4.
   - H6–H9 làm khi đã có số đo hoặc trước khi phát hành.
4. **Chủ dự án quyết:**
   - T1 (nhắc sao lưu, tự sao lưu);
   - T2 (một cách xóa chung);
   - T6 (giờ theo bữa).

## Phần chưa kiểm

- **Chưa xem kỹ:**
  - biểu đồ ở Chi tiết chất;
  - màn chi tiết sản phẩm và màn sửa lịch;
  - các màn sao lưu;
  - bên trong engine.
- **Chưa chạy:** test, analyzer, đo lại trên máy. Tác động trên máy yếu là ước lượng.
