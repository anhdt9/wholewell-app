# Đặc tả: Theo thứ trong màn Thêm giờ, Sửa giờ

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/slot-weekly.md](../design/slot-weekly.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 07/12/2026. Nối tiếp [thời gian biểu](timetables.md) và [lịch kế hoạch, đợt 3](planner.md).

## Mục tiêu

Ở **Thời gian biểu uống**, nút "Thêm giờ" hiện chỉ tạo lịch **mỗi ngày**. Muốn uống vài sản phẩm vào các thứ nhất định (vd. T2, T4, T6) phải vào từng sản phẩm, "Đặt lịch", từng cái một. Cho "Thêm giờ" và "Sửa giờ" chọn **Mỗi ngày** hoặc **Theo thứ** như màn Đặt lịch của sản phẩm, để tích nhiều sản phẩm cùng giờ, cùng thứ, lưu một lần.

## Đã chốt trước đó, nay đổi

- Đặc tả [planner.md](planner.md) (đợt 3) và thiết kế `planner.md` ghi **"mở rộng màn Thêm giờ cho kiểu lặp: đã bỏ"** (chủ dự án chọn bản thu gọn 06/12/2026). Chủ dự án yêu cầu làm lại ngày 07/12/2026; khi duyệt đặc tả này, các dòng đó đổi theo (xem "Tệp tài liệu phải sửa").

## Người dùng và tình huống

- Người đang dùng một bộ vi chất: sáng mỗi ngày canxi, vitamin D; riêng T2, T4, T6 thêm sắt. Mở Thời gian biểu uống, "Thêm giờ", chọn "Theo thứ", T2 T4 T6, tích các sản phẩm, lượng, lưu.
- Trên điện thoại, tab Bổ sung → Thời gian biểu uống.

## Ràng buộc

- Dữ liệu ở máy; không số liệu hay quy tắc mới. Cảnh báo vượt giới hạn an toàn và lưu ý lịch dùng chuẩn hiện có, tính đúng theo thứ như màn Đặt lịch.
- Chỉ nhắc và xem trước; không khuyên liều.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. Lịch đã có cột `weekdays` (mặt nạ 7 bit, `allWeekdays` = mỗi ngày); `StartSchedule` đã nhận `weekdays`.
- **Khái niệm:** một "giờ" ở màn này là cặp **(giờ, các thứ)**. Cùng giờ nhưng khác thứ là hai giờ riêng (08:00 mỗi ngày và 08:00 T2·T4·T6 cùng tồn tại). Chọn đủ 7 thứ thì là "Mỗi ngày".
- **Domain (`app/lib/domain/timetable.dart`):**
  - `isEditableRow`: bỏ điều kiện `daily`; vẫn loại lịch có ngày kết thúc, tạm dừng, không giờ cố định (sửa ở màn Đặt lịch của sản phẩm như hiện nay).
  - `Timetable.editableAt(timeOfDay)` → `editableAt(timeOfDay, weekdays)`: chỉ lịch đúng giờ và đúng mặt nạ thứ.
  - `slotEdits(..., weekdays)`: lịch mới `StartSchedule(weekdays: …)`; lịch cũ đổi giờ, lượng hay **thứ** là `ReviseSchedule` (thêm trường `weekdays`, null: giữ thứ cũ; kho dữ liệu đã có `updateSchedule(weekdays:)`, nên hôm nay đã đánh dấu thì tự từ ngày mai).
  - `previewEdits`: có lịch theo thứ (trong lịch hiện có hoặc lịch mới) thì xét đủ 7 ngày liên tiếp từ ngày mai (mỗi thứ một lần), để bảng cảnh báo bắt đúng thứ vượt.
  - `newScheduleStart` giữ nguyên: lịch cùng sản phẩm, cùng giờ đã đánh dấu hôm nay thì bắt đầu từ ngày mai.
- **ViewModel (`TimeSlotViewModel`):** nhận `originalWeekdays` (null khi thêm), giữ `weekdays` đang chọn (mặc định `allWeekdays`), `weekly` (đang chọn "Theo thứ"), `weekdaysMissing` (Theo thứ mà chưa chọn thứ nào: không lưu được). `mergesIntoSlot` xét đúng (giờ, thứ); `duplicateAt` ("uống hai lần") xét cùng sản phẩm, cùng giờ và **có thứ trùng nhau** (vd. mỗi ngày 08:00 và T2·T4·T6 08:00 trùng vào T2, T4, T6). `ulFlags` đổi thành báo cáo có thứ (dùng chung cách của `EditScheduleViewModel.ulReport`) để bảng cảnh báo ghi các thứ vượt.
- **Màn Thời gian biểu:** thẻ ở nhóm "Theo thứ" cùng bố cục thẻ "Mỗi ngày" và mở được "Sửa giờ" đúng (giờ, thứ) đó khi chạm cả thẻ (chủ dự án đổi 07/12/2026: không còn lối vào Đặt lịch ở từng dòng sản phẩm). Hai nhóm "Mỗi ngày", "Theo thứ" gập, mở được. Nhóm "Không giờ cố định" không đổi.
- **Nhắc giờ, Lần uống hôm nay, kho:** không đổi (đã đọc `weekdays` từ đợt 3).
- **Lỗi và biên:**
  - Theo thứ mà chưa chọn thứ nào: dòng "Chọn ít nhất một thứ." dưới các ô, nút Lưu tắt.
  - Sửa một giờ mà đổi thứ trúng giờ khác đã có lịch cùng thứ: "Giờ {giờ} ({thứ}) đã có lịch; lưu thì gộp chung."
  - Hôm nay đã đánh dấu: thay đổi áp dụng từ ngày mai, báo bằng thông báo nhỏ có sẵn ("Đã lưu. {n} thay đổi áp dụng từ ngày mai…").
  - Lịch thuộc thời gian biểu khác: không hiện trong màn (phạm vi theo thời gian biểu, như hiện nay).

## Tiêu chí đạt

- [ ] Thêm giờ, chọn Theo thứ và T2 T4 T6, tích hai sản phẩm: tạo đúng hai lịch có `weekdays` = T2·T4·T6, `time_of_day` đã chọn, trong đúng thời gian biểu.
- [ ] Chọn đủ 7 thứ lưu thành lịch mỗi ngày (`allWeekdays`).
- [ ] Theo thứ mà không chọn thứ nào: không lưu được, có dòng báo lỗi.
- [ ] Sửa giờ một thẻ Theo thứ mở đúng các sản phẩm của (giờ, thứ) đó, không lẫn lịch cùng giờ khác thứ; sửa lượng, đổi giờ giữ nguyên thứ.
- [ ] Đổi thứ khi sửa: lịch cũ kết thúc, lịch mới theo thứ mới; hôm nay đã đánh dấu thì từ ngày mai.
- [ ] Bỏ cả giờ ở thẻ Theo thứ chỉ kết thúc lịch của (giờ, thứ) đó.
- [ ] Bảng "Lịch này vượt giới hạn an toàn" ghi đúng các thứ vượt khi lưu từ màn này; lưu ý lịch (quy tắc cách giờ…) chỉ xét ngày có cả hai lịch.
- [ ] Màn Hôm nay, Lần uống hôm nay, nhắc giờ chỉ có lịch vào đúng thứ.
- [ ] Chữ 200% ở 360 dp: không tràn; vùng chạm 48 dp; ô thứ có nhãn trợ năng.
- [ ] Test màn Thêm giờ, Sửa giờ hiện có vẫn qua (mặc định Mỗi ngày).

## Tệp tài liệu phải sửa khi duyệt

- `docs/specs/planner.md` mục đợt 3 và `docs/design/planner.md` (dòng "Đã bỏ…" và dòng "Màn Thêm giờ không đổi, chỉ làm việc với lịch hằng ngày"), `docs/status.md`.

## Ngoài phạm vi

- Không giờ cố định, ngày kết thúc, ngày bắt đầu sau hôm nay trong màn Thêm giờ: vẫn ở Đặt lịch của sản phẩm.
- Kiểu lặp khác (cách ngày, theo tuần chẵn lẻ).
- Lịch tập, lịch ăn.

## Câu hỏi còn mở

Không còn. Đã chốt (chủ dự án duyệt 07/12/2026): chạm thẻ Theo thứ mở "Sửa giờ" cả thẻ. (Lúc đầu: chạm tiêu đề mở Sửa giờ, chạm dòng sản phẩm mở Đặt lịch; cùng ngày chủ dự án đổi thành một bố cục chung với thẻ Mỗi ngày, bỏ mũi tên ở từng dòng sản phẩm.)
