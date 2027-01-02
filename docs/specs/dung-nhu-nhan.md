# Đặc tả: Thông tin sản phẩm đúng như nhãn

Trạng thái: Đã duyệt (chủ dự án duyệt 01/01/2027)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dung-nhu-nhan.md](../design/dung-nhu-nhan.md)
Thứ tự MVP: chủ dự án yêu cầu 01/01/2027; [status.md](../status.md), mục 361. Làm sau [so-vien-thuc-uong](so-vien-thuc-uong.md) (PR #391).

## Mục tiêu

Áp dụng cho **mọi sản phẩm**: phần thông tin sản phẩm ghi đúng những gì nhãn ghi (khẩu phần, tên, lượng, đơn vị, cách dùng). Người dùng uống bao nhiêu là phần riêng, không làm thay đổi phần của nhãn.

## Hiện trạng

Đo 01/01/2027 trên 2.288 nhãn lấy đều trong thư viện DSLD của app, so chữ trên nhãn với những gì Chi tiết sản phẩm hiện:

| Khác nhãn ở đâu | Số nhãn | Ví dụ |
|---|---|---|
| Ít nhất một chất hiện số hay đơn vị app đã đổi thay vì số in trên nhãn | 408 (18%) | nhãn "Vitamin D 400 IU", app hiện 10 µg; nhãn "Calcium Carbonate 30 mg", app hiện canxi 12 mg |
| Có dòng trên nhãn mà app không hiện | 1.156 (51%) | năng lượng, chất bột đường, thảo dược không ghi lượng, chất con trong hỗn hợp |

- Số trên nhãn vẫn được lưu (`labelAmount`, `labelUnit`), nhưng chỉ nằm ở dòng phụ. Số đã đổi cần cho việc so với mức khuyến nghị và giới hạn an toàn.
- Khẩu phần, cách dùng và lượng thực uống nằm rải ở nhiều chỗ. Không có chỗ nào ghi tổng mỗi ngày của riêng một sản phẩm.
- Sửa thông tin và sửa thành phần là hai màn.

## Ràng buộc

- Không đổi cách tính, engine, gói dữ liệu hay lược đồ CSDL.
- App không đánh giá liều: chỉ ghi nhãn nói gì và người dùng đang uống bao nhiêu.
- Chữ của nhãn lấy từ NIH DSLD (CC0), giữ nguyên văn tiếng Anh. Tên vi chất vẫn là tên tiếng Việt của app.

## Nguồn

Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

### 1. Khối "Theo nhãn" (Chi tiết sản phẩm)

- **Khẩu phần:** `unitsPerServing` và đơn vị đếm.
- **Mỗi chất:** số và đơn vị **in trên nhãn** là số chính. App tính ra số khác thì ghi ở dòng phụ, vd. "App tính: 12 mg canxi".
- **Nhãn còn ghi:** các hàng của nhãn chưa có trong danh sách chất ở trên, đúng thứ tự, tên và lượng nguyên văn (chủ dự án chỉnh 01/01/2027: bảng đầy đủ lặp lại các chất đã nêu). Hàng chỉ bị bỏ khi đúng là hàng mà dòng đang lưu lấy lượng và lượng, đơn vị còn khớp; không còn hàng nào thì không có mục này. Đọc từ thư viện theo mã vạch lúc mở, như "Cách dùng trên nhãn" hiện nay, nên không cần lưu thêm. Mã có nhiều phiên bản nhãn thì lấy bản trùng lượng chất đang lưu; không có bản trùng thì lấy bản đầu.
- Các chất theo đúng thứ tự trên nhãn, không tách riêng chất không có mức tham chiếu. Số trên nhãn không làm tròn. Chỉ khác cách gọi đơn vị (mg và mg NE) thì không có dòng phụ.
- Nhãn có nhiều cột khẩu phần hay nhóm tuổi: "Nhãn còn ghi" có cả hàng đó, mỗi lượng một dòng, kèm khẩu phần hay nhóm.
- Sản phẩm chụp ảnh hay nhập tay mà không có trong thư viện: hiện những dòng đã xác nhận, không có "Nhãn còn ghi".

### 2. Khối "Bạn uống"

- Tính từ lịch của chủ máy cho riêng sản phẩm này, bằng đúng phép tính của màn Tổng các chất theo lịch.
- Các ngày khác nhau thì lấy ngày uống nhiều nhất và ghi rõ.
- Nằm cùng thẻ với các lịch, ngay dưới các lịch (chủ dự án yêu cầu 01/01/2027). Không có lịch thì thẻ chỉ có dòng "Đặt lịch". Không lưu gì thêm.

### 3. Màn "Sửa sản phẩm"

- Gộp "Sửa thông tin sản phẩm" và "Sửa thành phần". Một nút Lưu, ghi cùng một giao dịch: lỗi thì không phần nào đổi.
- Chỉ đính chính thông tin theo sản phẩm thật: không hỏi người dùng uống bao nhiêu (chủ dự án chốt 01/01/2027). "Mỗi lần uống" đã lưu khi thêm sản phẩm giữ nguyên, trừ khi đổi giữa viên và g, ml thì bỏ.
- Không sửa thành phần thì không ghi lại thành phần.
- Dòng cần kiểm của sản phẩm cũ chỉ chặn Lưu khi người dùng có sửa thành phần.
- Thêm sản phẩm mới giữ hai bước như hiện nay.

## Tiêu chí đạt

- [x] Nhãn "Vitamin D 400 IU": "Theo nhãn" ghi 400 IU, dòng phụ ghi 10 µg. Nhãn ghi 2,5 µg thì không có dòng phụ.
- [x] Nhãn ghi khối lượng hợp chất: số chính là số trên nhãn, dòng phụ là lượng app tính.
- [x] Khối "Theo nhãn" và "Nhãn còn ghi" cộng lại có đủ mọi hàng của nhãn; không hàng nào ghi hai lần.
- [x] Nhãn 1 viên 200 mg canxi, lịch 2 viên × 2 lần: "Theo nhãn" ghi 200 mg, "Bạn uống" ghi 4 viên và 800 mg. Đổi lịch thì "Theo nhãn" không đổi.
- [x] Sửa tên và lượng một chất rồi Lưu: cả hai được ghi; lỗi ghi thì không phần nào đổi.
- [x] Chữ 200% ở 360 dp không bị cắt.

## Ngoài phạm vi

- Dịch chữ của nhãn sang tiếng Việt.
- Tính lượng cho dòng mà nhãn không ghi lượng.
- Lưu ảnh nhãn.

## Câu hỏi còn mở

Không có.
