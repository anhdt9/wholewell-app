# Đặc tả: Nhắc giờ đúng ngày hiệu lực của lịch

Trạng thái: Nháp
Thiết kế UX: không cần (chữ thông báo, màn, luồng giữ nguyên; chỉ đổi ngày nào chuông kêu)
Thứ tự MVP: mục 86 trong docs/status.md

## Mục tiêu

Chuông nhắc chỉ kêu cho những lịch còn hiệu lực trong ngày, **kể cả khi người dùng không mở app nhiều ngày liền**. Hiện nay phần Android chỉ biết danh sách khung giờ "của hôm nay" lúc app đồng bộ lần cuối, nên:

1. **Kết thúc lịch sau khi đã uống hôm nay** (lịch hết hiệu lực từ ngày mai): từ ngày mai chuông vẫn kêu mỗi ngày tới khi mở app.
2. **Đổi giờ lịch sau khi đã uống hôm nay** (giờ mới có hiệu lực từ ngày mai): ngày mai chuông kêu theo giờ cũ, không kêu giờ mới, tới khi mở app.
3. Ngày mai nếu app chỉ còn chạy nền (tiến trình bị hệ điều hành dừng) thì không có lần đồng bộ lúc 0 giờ, nên cũng sai như hai trường hợp trên.

Đây là lỗ hổng đã ghi ở `docs/status.md` việc 1 và `docs/handoff.md` mục 6.

## Người dùng và tình huống

- Người dùng ngừng một sản phẩm tối nay (đã uống liều tối), rồi vài ngày không mở app: không được nhắc nữa.
- Người dùng chuyển lịch từ 7:00 sang 8:00 sau khi đã uống lúc 7:00: từ mai nhắc 8:00, không nhắc 7:00.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không máy chủ, không việc chạy nền định kỳ (chưa có `BackgroundJobs`); chỉ dùng `AlarmManager` sẵn có.
- **Dữ liệu ngoài CSDL mã hóa tối thiểu:** hiện phần Android đã lưu (SharedPreferences) giờ, số loại, mã lịch và tên sản phẩm (chỉ khi người dùng bật "hiện tên trên thông báo"). Thêm **ngày bắt đầu, ngày kết thúc của từng lịch** (dạng `YYYY-MM-DD`). Không thêm tên chất, liều, lượng.
- Chữ thông báo không đổi ("Đến giờ uống", "Đến giờ uống, {n} loại", hoặc kèm tên khi bật tùy chọn); số loại và tên tính theo các lịch còn hiệu lực trong ngày chuông kêu.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

### Dữ liệu

- `journal_db`: thêm `Future<List<Schedule>> schedulesFrom(String day)`: mọi lịch chưa kết thúc tính tới ngày `day` (`validTo == null || validTo > day`), gồm cả lịch bắt đầu sau `day`. Cài cho bản drift và bản trong bộ nhớ; integration test qua SQLite3MultipleCiphers.
- Pigeon `PbReminderSlot` thêm `entries: List<PbReminderEntry>`, mỗi phần tử `{scheduleId, validFrom, validTo?, name?}` (`name` chỉ có khi bật hiện tên). Bỏ `itemCount`, `scheduleIds`, `detailText` cũ (tính lại ở phần Android từ `entries`).
- Phần Android lưu danh sách khung theo dạng mới. Dữ liệu dạng cũ (bản trước) vẫn đọc được: coi như mọi lịch còn hiệu lực (như hiện nay) cho tới lần đồng bộ kế tiếp.

### Luồng xử lý

1. **Dart (`AppCoordinator` → `ReminderSyncUseCase`):** gom lịch từ `schedulesFrom(hôm nay)` theo giờ thay vì `schedulesOn(hôm nay)`. Mỗi khung giờ mang danh sách lịch kèm ngày hiệu lực. Vẫn đồng bộ khi dữ liệu đổi, khi nạp nhật ký, khi qua 0 giờ.
2. **Android, khi chuông của một khung kêu** (`ReminderReceiver`):
   - Lấy ngày theo giờ máy; chọn các lịch trong khung có hiệu lực ngày đó (`validFrom ≤ ngày < validTo`).
   - Có ít nhất một lịch: hiện thông báo với số loại, tên, mã lịch của các lịch đó (nút "Đã uống" chỉ mang mã lịch đó).
   - Không có lịch nào: không hiện gì.
   - Đặt chuông ngày kế tiếp **chỉ khi** khung còn lịch có hiệu lực từ ngày mai trở đi; hết thì gỡ khung khỏi danh sách đã lưu.
3. **Khởi động lại máy, đổi giờ hay múi giờ:** đặt lại chuông cho các khung còn lịch có hiệu lực từ hôm nay trở đi (như trên).
4. Logic chọn lịch theo ngày viết trong `ReminderLogic` (Kotlin thuần), test JVM.

### Lỗi và biên

- Lịch bắt đầu từ ngày mai (đổi giờ): khung giờ mới được đặt chuông ngay từ lần đồng bộ hôm nay, hôm nay không kêu, mai kêu.
- Hai lịch cùng giờ, một lịch hết hôm nay: mai thông báo "Đến giờ uống" (1 loại) thay vì "2 loại".
- Lưu trữ phần Android hỏng hoặc trống: như hiện nay, không kêu cho tới lần đồng bộ sau.
- Người dùng chỉnh ngày giờ máy lùi về quá khứ: so theo ngày máy lúc chuông kêu; không đoán thêm.

## Tiêu chí đạt

- [ ] Kết thúc lịch sau khi đã uống hôm nay, không mở app: hôm nay không nhắc lại, từ mai không nhắc (test JVM `ReminderLogic` + test Dart phần gom lịch).
- [ ] Đổi giờ sau khi đã uống hôm nay: mai nhắc giờ mới, không nhắc giờ cũ (test JVM + Dart).
- [ ] Hai lịch cùng giờ, một lịch hết hiệu lực: số loại, tên, mã lịch trên thông báo chỉ gồm lịch còn hiệu lực (test JVM).
- [ ] Khung không còn lịch nào từ mai: không đặt chuông ngày kế tiếp, gỡ khỏi danh sách (test JVM).
- [ ] Đọc được dữ liệu dạng cũ đã lưu (test JVM).
- [ ] `schedulesFrom` đúng trên drift + SQLite3MultipleCiphers (test `journal_db`).
- [ ] Thử trên máy ảo: kết thúc lịch, chỉnh giờ máy sang ngày mai, không mở app: không có thông báo.

## Ngoài phạm vi

- Việc chạy nền mỗi ngày (`BackgroundJobs`), iOS.
- Đổi chữ thông báo, thêm tùy chọn nhắc.

## Câu hỏi còn mở

- **Đã uống trước giờ nhắc mà chuông vẫn kêu.** Hiện nay nếu đánh dấu "Đã uống" hoặc "Bỏ qua" cả khung (vd. 6:50 cho khung 7:00), app chỉ gỡ thông báo đang hiện; 7:00 chuông vẫn kêu. Đề xuất làm cùng đặc tả này vì cùng cơ chế: Dart báo phần Android "khung {giờ} ngày {ngày} đã xử lý hết", phần Android bỏ qua chuông của khung đó trong ngày đó (lưu ngày + giờ, không lưu gì khác). Anh chọn: **làm cùng** (đề xuất) hay **để đặc tả riêng**?
