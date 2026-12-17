# Đặc tả: Lịch uống chưa tới ngày bắt đầu

Trạng thái: Nháp (chủ dự án yêu cầu làm hết 17/12/2026: đặc tả, thiết kế và code cùng một PR; duyệt khi gộp)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/schedule-start-later.md](../design/schedule-start-later.md)

## Mục tiêu

Lịch uống mới đặt cho một ngày sau hiện đúng là chưa bắt đầu và sửa được như lịch thường. Trước đây app ghi "Tạm dừng, uống lại từ…" dù người dùng chưa tạm dừng gì (thấy khi thử trên S24 17/12/2026).

## Người dùng và tình huống

- Mua hộp mới, đặt lịch uống từ tuần sau. Mở Chi tiết sản phẩm hay Thời gian biểu uống để xem lại, đổi giờ hoặc lượng trước ngày bắt đầu.
- Thêm một lịch ở giờ đã đánh dấu hôm nay, nên lịch mới chạy từ ngày mai.

## Ràng buộc

- Quy tắc trong AGENTS.md áp dụng. Không đổi lược đồ CSDL, không đổi nhắc giờ, không đổi cách tính giới hạn an toàn.

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới.

## Thiết kế kỹ thuật

- **Nguyên nhân:** tạm dừng không có trường riêng (lịch cũ kết thúc, bản sao bắt đầu sau quãng nghỉ), nên app coi mọi lịch bắt đầu sau hôm nay mà không nối tiếp lịch nào là tạm dừng.
- **Dữ liệu:** `schedulesFrom` trả thêm `Schedule.afterBreak`, tính lúc đọc: có lịch cùng sản phẩm, giờ, lượng và các thứ đã kết thúc trước ngày lịch này bắt đầu. Lịch kết thúc vì tắt cả thời gian biểu thì không kể.
- **Trạng thái của lịch bắt đầu sau hôm nay** (`buildTimetable`), xét lần lượt:
  1. Ngày uống lại chưa rõ: tạm dừng.
  2. `afterBreak` và không nối tiếp lịch vừa đổi: tạm dừng.
  3. Bắt đầu ngày mai: "Từ ngày mai".
  4. Còn lại: chưa bắt đầu (`notStarted`, mới).
- Lịch chưa bắt đầu nằm trong giờ của nó ở Thời gian biểu và sửa được. Sản phẩm chỉ có lịch chưa bắt đầu thì chưa có "Tạm dừng".
- **Tạm dừng sản phẩm đang có lịch tương lai:** lịch bắt đầu sau ngày uống lại giữ nguyên; lịch bắt đầu trong quãng nghỉ lùi tới ngày uống lại. Trước đây lịch tương lai bị kéo về ngày uống lại, tức là chạy sớm hơn ngày đã chọn.
- **Thông báo sau khi sửa:** chỉ ghi "từ ngày mai" khi thay đổi thật sự bắt đầu ngày mai.

### Giới hạn

Lịch mới trùng hệt một lịch đã bỏ trước đây (cùng sản phẩm, giờ, lượng, các thứ) và đặt cho một ngày sau thì vẫn ghi "Tạm dừng, uống lại từ…". Trong dữ liệu, hai việc này giống nhau; muốn phân biệt phải thêm cột, chưa đáng làm.

## Tiêu chí đạt

- [x] Lịch mới bắt đầu sau ngày mai: không có chữ "Tạm dừng", có "Bắt đầu từ {ngày}", mở sửa được (test thuần và test màn).
- [x] Lịch mới có ngày kết thúc: ghi cả "Bắt đầu từ" và "Đến hết", không ghi "Từ ngày mai".
- [x] Tạm dừng thật, kể cả tạm dừng ngay trong ngày vừa đặt và lịch có ngày kết thúc, vẫn ghi "Tạm dừng" (CSDL thật).
- [x] Đổi lịch sau khi đã đánh dấu hôm nay vẫn ghi "Từ ngày mai"; chép thời gian biểu cũng vậy.
- [x] Tạm dừng sản phẩm không làm lịch tương lai chạy sớm hơn.

## Ngoài phạm vi

- Đổi ngày bắt đầu khi sửa lịch chưa bắt đầu (xóa rồi đặt lại).
- Xem lại lịch uống: màn này chỉ tính các ngày đã qua.

## Câu hỏi còn mở

Không có.
