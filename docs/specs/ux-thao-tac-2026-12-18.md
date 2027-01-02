# Đặc tả: Rút ngắn thao tác (rà soát 18/12/2026)

Trạng thái: Đã duyệt (chủ dự án gộp PR #302 ngày 18/12/2026)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/ux-thao-tac-2026-12-18.md](../design/ux-thao-tac-2026-12-18.md)
Nguồn: [rà soát trải nghiệm 18/12/2026](../audit-ux-thao-tac-2026-12-18.md)

## Mục tiêu

Bớt chạm ở bốn luồng còn dài: đánh dấu bù nhiều lần uống, thêm sản phẩm rồi đặt lịch, thêm hộp, ghi buổi tập ngoài lịch. Thêm một lối tắt cho lần uống quá giờ ở thẻ Hôm nay.

## Ràng buộc

- Quy tắc trong AGENTS.md áp dụng. Không thêm số liệu hay quy tắc dinh dưỡng, không đổi lược đồ CSDL nhật ký.
- Khung ±2 giờ, cách tính giới hạn an toàn, cách trừ kho giữ như cũ.

## Nguồn

- Mục 6 dùng trường `netContents` của NIH DSLD (CC0), bản JSON đầy đủ 16/01/2026, cùng đợt với thư viện đang đóng gói.
- Không có con số hay quy tắc dinh dưỡng mới.

## Thiết kế kỹ thuật

1. **Đánh dấu bù cả một ngày** (màn Chưa đánh dấu). Ngày có từ 2 lần trở lên thì có nút "Đã uống cả {n}".
   - Ghi qua `recordScheduledDoses(atScheduleTime: true)`: một giao dịch, mỗi lần mang đúng giờ lịch của nó trên ngày của nó.
   - Hỏi hộp hết hạn một lần cho cả nhóm. Một phản hồi chung; Hoàn tác gỡ cả nhóm.
   - Trong lúc ghi, mọi nút khác của màn bỏ qua lần chạm.
2. **"Uống sớm?"** giữ như hiện nay:
   - thẻ Hôm nay ghi ngay (chủ dự án chọn 08/12/2026, đặc tả next-dose-card);
   - màn Lần uống hôm nay vẫn hỏi ghi vào lần theo lịch hay lần uống thêm.
   - Chỉ sửa tài liệu thiết kế cũ cho khớp.
3. **Chi tiết sản phẩm chưa có lịch**: nút ghim đáy là "Đặt lịch", bên dưới là nút chữ "Ghi lần uống".
   - Sản phẩm có lịch (kể cả đang tạm dừng): "Ghi lần uống" như cũ.
   - Sản phẩm đã lưu trữ: "Dùng lại" như cũ.
4. **Thêm hộp**:
   - Nút "Thêm hộp" của bảng cảnh báo sau khi ghi mở thẳng biểu mẫu Thêm hộp (route mới `/product/:id/add-box`). Lưu hay đóng đều về màn trước.
   - Ở màn Kho, dòng nhóm "Sắp hết" mở danh sách hộp. Nhóm "Đủ dùng" vẫn mở Chi tiết sản phẩm.
5. **Ghi buổi tập**: khi thêm buổi tập, chọn một hoạt động mà người dùng chưa gõ ô phút thì điền số phút của lần ghi gần nhất của hoạt động đó.
   - Truy vấn mới: `lastWorkoutMinutes(code)`, lấy lần có giờ bắt đầu muộn nhất.
   - Chưa ghi lần nào: nếu số trong ô do người dùng gõ thì giữ, còn do app tự điền thì đưa về 30 (chủ dự án duyệt 18/12/2026).
   - Sửa buổi tập đã ghi thì không điền.
6. **Số viên của hộp đầu từ thư viện nhãn**: thư viện DSLD thêm `products.net_qty` và `net_unit_id` (bảng `net_units`), lấy từ dòng `netContents` đầu tiên có số dương.
   - Thêm sản phẩm từ thư viện thì điền sẵn ô "Số còn lại" khi đơn vị là viên (viên nén, viên nang, viên nang mềm) và đơn vị đếm gợi ý cũng là viên, hoặc hai đơn vị trùng nhau (gói).
   - mL, g, oz, lb, "ct" thì để trống.
   - Người dùng vẫn sửa được. Thư viện lên bản `2026.01.16-4`; tệp nén tăng khoảng 0,26 MB.
7. **Lần quá giờ ở thẻ Hôm nay** (từ 02/01/2027 thay bằng "Đã uống" ghi đúng giờ lịch, không hỏi giờ: [next-dose-card](next-dose-card.md)): "Đánh dấu" (1 lần) hoặc "Đánh dấu cả {n}" (từ 2 lần) mở thẳng bộ chọn giờ trên thẻ, rồi ghi cả khung giờ như nút nhóm của Lần uống hôm nay.
   - Giờ mặc định là lúc chạm (rà soát 03/12 đã chốt). Giờ chưa tới thì báo, không ghi.
   - Lần của ngày trước, hoặc đã được đánh dấu ở nơi khác, thì mở Lần uống hôm nay như trước.

## Tiêu chí đạt

- [x] Ngày có 3 lần chưa đánh dấu (08:00, 12:00, 20:00): "Đã uống cả 3" ghi 3 lần đúng giờ lịch, kho trừ 3, cả 3 được đánh dấu. Hoàn tác gỡ cả 3 và trả kho (CSDL thật).
- [x] Ngày chỉ có 1 lần: không có nút ngày.
- [x] Sản phẩm chưa có lịch: nút chính "Đặt lịch", "Ghi lần uống" là nút phụ. Có lịch: nút chính "Ghi lần uống".
- [x] Thêm hộp mở thẳng biểu mẫu; Lưu thì đóng và báo "Đã thêm hộp.".
- [x] Đi bộ ghi 45 phút: lần sau chọn Đi bộ, ô phút là 45; đổi sang hoạt động chưa ghi lần nào thì về 30. Đã gõ 20 thì giữ 20. Hoạt động chưa ghi lần nào thì giữ 30.
- [x] "60 Tablet(s)" với đơn vị gợi ý là viên: điền 60. "30 mL", "8 fl. Oz.", "1 lbs": để trống.
- [x] Thẻ có lần quá giờ: 1 lần hiện "Đánh dấu", 2 lần cùng giờ hiện "Đánh dấu cả 2"; bấm mở bộ chọn giờ; OK ghi đúng giờ chọn cho cả khung giờ, không mở màn khác; Huỷ thì không ghi.

## Ngoài phạm vi

- Nút "+" ghi món ngay từ kết quả tìm (rà soát mục 7, ý 2): dễ ghi nhầm món, không làm.
- Dòng "Gần đây" ghi buổi tập một chạm: cần thiết kế riêng.
