# Đặc tả: Thời gian biểu uống nước

Trạng thái: Đã duyệt (10/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/water-schedule.md](../design/water-schedule.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 10/12/2026

## Mục tiêu

Đặt sẵn các giờ uống nước trong ngày, mỗi giờ một lượng. Tới giờ thì máy nhắc, một chạm là ghi nước. Làm giống thời gian biểu uống vi chất để không phải học cách mới.

## Đã chốt (chủ dự án, 10/12/2026)

1. Chạm mũi tên ở thẻ Nước (Hôm nay) mở thời gian biểu uống nước.
2. Chỉ có **một** thời gian biểu uống nước. Tạo, sửa, xóa được; bật, tắt được.
3. Bật thì tới từng giờ có chuông nhắc uống.
4. Cách đánh dấu đã uống giống bên vi chất.
5. **Tách riêng**, không nằm trong thời gian biểu uống ở tab Bổ sung:
   - bên đó mỗi lúc chỉ một thời gian biểu chạy, nên đổi bộ vi chất sẽ tắt luôn lịch nước;
   - nước nhiều lần một ngày, trộn vào thì lấn các giờ uống vi chất và làm sai con số "đã uống 2/7";
   - lịch bên đó gắn với sản phẩm, kho và giới hạn an toàn, còn nước không có.
6. Chạm chỗ nào trên thẻ Nước (trừ các nút) cũng mở thời gian biểu. "Ghi nước" có chọn giờ vào bằng nút ＋ → Nước.
7. Nước ghi tay ("+50 ml", "Khác…", Ghi nước) không tự tính là đã uống giờ hẹn, giống vi chất.
8. Có "Tạo nhanh": chọn khoảng giờ, cách nhau bao lâu, mỗi lần bao nhiêu ml.

## Quyết định cũ bị thay

- [Lịch kế hoạch](planner.md), mục Đã chốt 3 ("Nước: … giữ nguyên, không đặt lịch") và dòng đầu mục Ngoài phạm vi.
- [Ghi nước nhanh](water-quick-add.md) và [Mức tham chiếu nước](water-reference.md): bỏ "nhắc uống nước" khỏi mục Ngoài phạm vi. Các phần khác giữ nguyên, kể cả việc **không** có mục tiêu nước, thanh tiến độ, phần trăm, cảnh báo thiếu nước.
- [ADR 0016](../adr/0016-ghi-nen-tu-thong-bao.md): ghi nền từ thông báo áp dụng thêm cho nước.
- AGENTS.md, mục Sản phẩm: thêm "lịch uống nước" vào phần đặt lịch.

## Người dùng và tình huống

- Hay quên uống nước khi làm việc: đặt 07:00 đến 21:00, cách 2 giờ, mỗi lần một ly. Tới giờ máy rung, bấm "Đã uống" ngay trên thông báo.
- Uống ngoài giờ hẹn thì vẫn chạm "+50 ml" như hiện nay.
- Đi xa vài ngày: tắt thời gian biểu, về bật lại, các giờ còn nguyên.

## Ràng buộc

- Dữ liệu chỉ ở máy. Ngoài CSDL mã hóa, phần Android chỉ giữ giờ, lượng (ml), mã của từng giờ và các giờ đã đánh dấu hôm nay, như cách nhắc uống vi chất đang làm.
- **App không gợi ý nên uống bao nhiêu.** Lượng mỗi lần do người dùng chọn, ô để trống lúc tạo. Màn thời gian biểu ghi tổng lượng mỗi ngày và mức tham chiếu đang có (kèm "cả thức ăn"), không so sánh, không chấm đạt hay thiếu.
- **Lịch không phải nhật ký:** chưa đánh dấu thì không cộng vào lượng nước trong ngày.
- Chế độ thận trọng: màn có dòng nhắc chung như các màn khác.
- Không xin thêm quyền, không thêm thư viện, không thêm việc chạy nền định kỳ.

## Nguồn

Không có số liệu hay quy tắc mới. Mức tham chiếu nước là số của NASEM đã có trong gói dữ liệu ([Mức tham chiếu nước](water-reference.md)). Các mốc 1 giờ, 2 giờ, 30 phút là quy tắc của app, lấy theo lịch uống vi chất.

## Thiết kế kỹ thuật

### Tạo, sửa, xóa, bật, tắt

- **Tạo nhanh:** chọn "Từ", "Đến" (điền sẵn giờ thức dậy, giờ đi ngủ ở Giờ trong ngày), "Cách nhau" (1 đến 3 giờ, điền sẵn 2 giờ), "Mỗi lần" (ml). App hiện trước danh sách giờ và tổng mỗi ngày rồi mới lưu. Tạo xong là bật.
- **Từng giờ:** thêm, đổi giờ, đổi lượng, bỏ. Hai giờ không được trùng nhau. Tối đa 24 giờ một ngày; lượng mỗi lần từ 1 đến 5.000 ml như khi ghi nước.
- **Tạo lại nhanh** thay toàn bộ các giờ, có hỏi trước.
- **Tắt:** giữ nguyên các giờ, ngừng nhắc, thẻ Nước trở về như hiện nay. **Bật:** chạy lại.
- **Xóa:** hỏi trước, xong có "Hoàn tác". Nước đã ghi vẫn ở Nhật ký.
- Lặp mỗi ngày như nhau.
- Giờ đã qua lúc tạo, sửa hay bật thì tính từ ngày mai, để không hiện một loạt giờ "chưa đánh dấu".

### Đánh dấu

Giống lịch uống vi chất, tính theo giờ hẹn:

| Lúc | Nút | Ghi vào nhật ký |
|---|---|---|
| Sớm hơn 1 giờ trước | Bỏ qua | – |
| Trong 1 giờ trước | Uống sớm?, Bỏ qua | lượng của giờ đó, giờ lúc chạm |
| Từ đúng giờ tới 2 giờ sau | Đã uống, Bỏ qua | lượng của giờ đó, đúng giờ hẹn (chủ dự án yêu cầu 02/01/2027) |
| Quá 2 giờ | Đã uống, Bỏ qua | như trên, không hỏi giờ |
| Đã uống | chạm để sửa lượng, giờ | – |
| Đã bỏ qua | Hủy bỏ qua | – |

- Ghi xong có thông báo nhỏ kèm "Hoàn tác". Xóa lần nước đó trong Nhật ký thì giờ trở lại chưa đánh dấu.
- Nước ghi theo lịch là một lần nước bình thường: cộng vào tổng, hiện ở Nhật ký, sửa và xóa được.
- "+50 ml" không gộp vào lần ghi theo lịch (hiện các lần cách nhau 5 phút được gộp), để lượng của lịch không bị đổi.
- Giờ chưa đánh dấu của ngày đã qua thì bỏ, không có danh sách đánh dấu bù: nước không có kho để đối chiếu như vi chất.

### Nhắc

- Thông báo có chuông như nhắc uống vi chất, không phải báo thức toàn màn hình. Kênh riêng "Nhắc uống nước", để tắt tiếng riêng trong cài đặt máy được.
- Tiêu đề "Đến giờ uống nước · 10:00", dòng dưới "250 ml"; màn hình khóa hiện cả hai vì không nói gì về sức khỏe hay sản phẩm. Nút "Đã uống" ghi ngay không mở app (Android 12 trở lên, cần mở khóa máy), và "Nhắc sau 30 phút".
- **Mỗi lúc chỉ một thông báo nước:** lần sau thay lần trước chưa bấm; thông báo tự mất sau 2 giờ.
- Trùng giờ với nhắc uống vi chất: hai thông báo riêng, chỉ kêu một lần.
- Đã đánh dấu hoặc bỏ qua trước giờ thì không kêu.
- Dùng chung công tắc "Nhắc giờ" ở tab Tôi. Chưa bật thì lúc bật thời gian biểu app mời bật; không bật vẫn lưu và đánh dấu trong app được. Máy chưa cho nhắc đúng giờ thì dùng thẻ báo đang có.

### Chỗ vào

- **Thẻ Nước ở Hôm nay:** khi thời gian biểu đang bật, thẻ có thêm lần kế tiếp (giờ, lượng) và nút "Đã uống" khi tới giờ. Bố cục chốt ở thiết kế UX; thẻ vẫn phải gọn như yêu cầu ngày 07/12.
- **Tôi → Nhắc giờ:** một dòng mở thời gian biểu uống nước, cho người đã tắt thẻ Nước ở Hiển thị.

### Dữ liệu

Lược đồ v8, chỉ thêm bảng, không đổi bảng cũ:

- `water_schedule`: một dòng duy nhất (`CHECK (id = 1)`), có `enabled`. Không có dòng nào là chưa tạo.
- `water_slots`: `time_of_day` (duy nhất), `ml`, `starts_on` (ngày đầu tiên giờ này có hiệu lực, `YYYY-MM-DD`; tên cột sửa khi làm PR 1 cho khớp kiểu ngày của lược đồ).
- `water_occurrences`: khóa (`slot_id`, `day`), `status` là `taken` hoặc `skipped`, `water_entry_id` trỏ tới `water_entries`, xóa lần nước thì dấu mất theo. Cùng khuôn với `dose_occurrences`.

Bản sao lưu cũ khôi phục vào app mới thì được nâng lên v8 như mọi lần; "Bắt đầu lại" xóa cả ba bảng.

### Interface

- `JournalRepository` (Drift và bản bộ nhớ): đọc, lưu, bật tắt, xóa, hoàn tác xóa thời gian biểu nước; ghi một lần nước theo lịch trong một giao dịch (lần nước và dấu).
- `WaterScheduleRepository`, `WaterScheduleViewModel`, màn `WaterScheduleScreen`; luật khung giờ dùng lại `domain/schedule_phase.dart`.
- `NotificationService` và Pigeon: đồng bộ các giờ uống nước, giờ đã đánh dấu; yêu cầu ghi từ thông báo thêm loại (vi chất hay nước). `LogReminderWaterUseCase` ghi như `LogReminderDosesUseCase`, dùng chung hàng chờ và hạn 8 giây.

### Lỗi và biên

- Ghi lỗi: "Chưa lưu được. Thử lại", trạng thái giữ nguyên. Ghi từ thông báo lỗi hoặc quá hạn: thông báo đổi thành lời mời ghi trong app.
- "Đến" sớm hơn "Từ": báo lỗi dưới ô.
- Bấm "Đã uống" sau nửa đêm trên thông báo tối qua: đánh dấu và ghi nước đúng giờ hẹn của hôm qua (như vi chất, 02/01/2027).
- Bấm "Đã uống" hai lần hoặc đã đánh dấu trong app: không ghi thêm.
- Sửa lần nước đã ghi sang ngày khác: giờ đó trở lại chưa đánh dấu.

### Chia PR

1. Dữ liệu: lược đồ v8, `journal_db`, repository, luật khung giờ, test.
2. Màn thời gian biểu, thẻ Nước, dòng ở Nhắc giờ.
3. Nhắc giờ: Pigeon, Kotlin, ghi từ thông báo.

## Tiêu chí đạt

- [x] Nâng v7 lên v8 giữ nguyên dữ liệu cũ; chưa có thời gian biểu nước nào. Bản sao lưu v7 khôi phục được.
- [x] Tạo nhanh 07:00 đến 21:00, cách 2 giờ, 250 ml: ra 8 giờ, tổng 2.000 ml; lưu xong là bật.
- [x] Thêm, đổi giờ, đổi lượng, bỏ một giờ; trùng giờ thì báo lỗi.
- [x] Không tạo được thời gian biểu thứ hai.
- [x] Tạo lúc 15:00: các giờ trước 15:00 không hiện "chưa đánh dấu" trong hôm nay, từ mai có đủ.
- [x] "Đã uống" lúc 10:05 cho giờ 10:00: nhật ký có 250 ml lúc 10:05, tổng trong ngày tăng 250; bấm lần hai không ghi thêm; "Hoàn tác" bỏ cả hai.
- [x] Chưa đánh dấu thì lượng nước trong ngày không đổi.
- [x] Nút đúng theo bảng ở các mốc: 61 phút trước, 60 phút trước, đúng giờ, 120 phút sau, 121 phút sau.
- [x] Xóa lần nước trong Nhật ký: giờ đó trở lại chưa đánh dấu.
- [x] "+50 ml" ngay sau khi đánh dấu: thành lần ghi riêng, lượng của lịch giữ nguyên.
- [x] Tắt: không nhắc, thẻ Nước như cũ; bật lại đủ các giờ. Xóa rồi "Hoàn tác": đủ giờ, đủ dấu của hôm nay.
- [x] App đã đóng: tới giờ có thông báo; "Đã uống" trên thông báo ghi đúng và không mở app; giờ đã đánh dấu thì không kêu (test Kotlin, thử trên máy ảo).
- [x] Hai giờ liền nhau chưa bấm: chỉ còn một thông báo nước.
- [x] Chưa bật Nhắc giờ: bật thời gian biểu thì được mời; từ chối vẫn đánh dấu được trong app.
- [x] Màn không có mục tiêu, phần trăm, màu chê trách; chế độ thận trọng có dòng nhắc chung.
- [x] Chữ 200% ở 360 dp và chữ 100% ở 320 dp không tràn; có nhãn cho trình đọc màn hình.

## Ngoài phạm vi

- Nhiều thời gian biểu nước; lịch theo thứ; ngày bắt đầu, ngày kết thúc.
- Mục tiêu nước, thanh tiến độ, nhắc theo lượng đã uống, theo thời tiết hay buổi tập.
- Báo thức toàn màn hình, chọn nhạc chuông trong app.
- Đánh dấu bù cho ngày đã qua; loại đồ uống khác.

## Câu hỏi còn mở

Không còn. Ba câu hỏi của bản nháp đã chốt ở mục Đã chốt 6, 7, 8.
