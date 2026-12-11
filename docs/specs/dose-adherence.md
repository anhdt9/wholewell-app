# Đặc tả: Xem lại việc uống theo lịch

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dose-adherence.md](../design/dose-adherence.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 3/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

App đã ghi từng lần uống theo lịch là "đã uống", "bỏ qua" hay chưa đánh dấu. Người dùng chưa xem lại được những lần đó theo thời gian. Đặc tả này thêm màn **"Xem lại lịch uống"**: trong 7 hoặc 30 ngày, mỗi lịch đã uống bao nhiêu lần, bỏ qua bao nhiêu, chưa đánh dấu bao nhiêu, và giờ nào hay bị quên.

## Người dùng và tình huống

- **Cuối tuần:** người dùng xem 7 ngày, thấy viên tối 22:00 chưa đánh dấu 3 lần, viên sáng đủ.
- **Trước khi mua thêm:** xem 30 ngày để biết mình có thật sự uống hằng ngày không.

## Ràng buộc

- **Không chấm điểm, không khen chê.** Không có "tốt", "kém", huy hiệu, chuỗi ngày, mục tiêu tỷ lệ. Chỉ số đếm và tỷ lệ phần trăm.
- **Không có chuẩn hay số liệu mới.** Chỉ đếm từ nhật ký.
- **Không gợi ý đổi giờ uống hay liều.**
- **Chỉ dữ liệu trên máy**, không đọc thêm gì ngoài CSDL.

## Nguồn

- Không có số liệu hay quy tắc ngoài; chỉ dữ liệu người dùng ghi.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ.
  - **`JournalRepository.occurrencesBetween(fromDay, toDay)`** (mới, cả bản drift và bản trong bộ nhớ): trả mọi `Occurrence` (đã uống, bỏ qua) trong khoảng.
  - **Lần uống đến hạn** của mỗi ngày tính lại từ lịch (`validFrom`, `validTo`, thứ trong tuần, thời gian biểu bật hay tắt) bằng đúng hàm mà màn "Lần chưa đánh dấu" đang dùng, để hai màn ra cùng kết quả.
  - Thời gian biểu bật hay tắt theo ngày: dùng ngày hiệu lực đã lưu (lịch của thời gian biểu tắt đã có `validTo`), không đoán.
- **Interface:**
  - **`DoseAdherenceUseCase`** (mới): nhận lịch, lần uống đến hạn và `Occurrence` trong khoảng, trả:
    - theo lịch: `{scheduleId, sản phẩm, giờ, đến hạn, đã uống, bỏ qua, chưa đánh dấu}`;
    - tổng: ba số và tỷ lệ "đã uống / đến hạn".
  - **`DoseAdherenceViewModel`**, màn `DoseAdherenceScreen` ở `ui/schedule/`.
- **Luồng xử lý:**
  1. Lối vào: ở màn Thời gian biểu (và mục Bổ sung), dòng "Xem lại lịch uống".
  2. Nút chọn "7 ngày | 30 ngày". Khoảng kết thúc ở **hôm qua** (câu hỏi 1, đã chốt); hôm nay hiện riêng "Hôm nay: {x}/{y} lần đã đánh dấu".
  3. Phần đầu: "Đã uống {a} / {n} lần đến hạn ({p}%) · Bỏ qua {b} · Chưa đánh dấu {c}".
  4. Danh sách theo lịch, sắp theo giờ; mỗi dòng ba số và thanh ba đoạn.
  5. Lưới ngày (7 hoặc 30 ô) cho mỗi lịch: ô đã uống, bỏ qua, chưa đánh dấu, không đến hạn; phân biệt bằng hình và chữ, không chỉ bằng màu.
  6. Chạm một ô chưa đánh dấu của ngày trước: mở màn "Lần chưa đánh dấu" của ngày đó để đánh dấu (màn có sẵn).
- **Lỗi và biên:**
  - **Lịch bắt đầu giữa khoảng:** chỉ đếm từ ngày bắt đầu.
  - **Lịch đã kết thúc trong khoảng:** vẫn hiện, đếm tới ngày kết thúc; ghi "Đã kết thúc {ngày}".
  - **Tạm dừng:** ngày tạm dừng không đến hạn (đúng như "không tính vào ngày đủ uống" hiện nay).
  - **Lịch "Không có giờ cố định":** đứng cuối danh sách theo lịch.
  - **Lần uống ghi ngoài lịch** (`DoseKind.extra`, `oneOff`): không tính vào đến hạn; hiện riêng "Ngoài lịch: {k} lần".
  - **Sửa lịch** (lịch mới áp dụng từ ngày mai): lịch cũ và lịch mới là hai dòng, như CSDL đang lưu; màn này gộp các lịch của cùng sản phẩm cùng giờ thành một dòng (câu hỏi 2, đã chốt).
  - **Không có lịch nào trong khoảng:** chữ "Chưa có lịch uống nào trong {7/30} ngày qua".

## Tiêu chí đạt

- [ ] Lịch mỗi ngày 08:00, 7 ngày qua: uống 5, bỏ qua 1, không đánh dấu 1 → dòng ghi 5/1/1, tỷ lệ 71%.
- [ ] Lịch chỉ thứ hai, tư, sáu: chỉ các ngày đó đến hạn.
- [ ] Lịch tạm dừng 3 ngày trong khoảng: 3 ngày đó không đến hạn.
- [ ] Lịch bắt đầu 5 ngày trước: chế độ 7 ngày chỉ đếm 5 ngày đến hạn.
- [ ] Số "chưa đánh dấu" của một ngày khớp màn "Lần chưa đánh dấu" của ngày đó.
- [ ] Lần uống ngoài lịch không làm đổi tỷ lệ.
- [ ] `occurrencesBetween` bản drift và bản trong bộ nhớ trả cùng kết quả (test chung).
- [ ] Không có chuỗi ARB mới chứa "tốt", "kém", "chuỗi", "huy hiệu".
- [ ] Trình đọc màn hình đọc từng ô của lưới ngày: ngày và trạng thái.

## Ngoài phạm vi

- Lịch uống nước (thời gian biểu uống nước): đặc tả water-schedule đã chốt không có mục tiêu; để sau nếu chủ dự án muốn.
- Thông báo tổng kết tuần.
- Chuỗi ngày, mục tiêu tỷ lệ, nhắc "bạn hay quên".

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 11/12/2026, chốt theo đề xuất:

1. **Khoảng tính:** kết thúc ở hôm qua; hôm nay hiện riêng.
2. **Sửa lịch tạo dòng mới:** gộp các lịch của cùng sản phẩm cùng giờ thành một dòng.
3. **Thời gian biểu uống nước:** không xem lại trong lần này.
