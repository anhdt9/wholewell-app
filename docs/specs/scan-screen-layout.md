# Đặc tả: Bố cục màn Thêm sản phẩm

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/scan-screen-layout.md](../design/scan-screen-layout.md)
Thứ tự MVP: mục 84 trong docs/status.md

## Mục tiêu

Màn Thêm sản phẩm (quét mã vạch, chụp nhãn, nhập tay) gọn và dễ đọc hơn (chủ dự án góp ý 02/12/2026). Hiện các dòng chữ trạng thái, nút "Quét mã khác" và bốn nút viền to xếp liền nhau, khó thấy đâu là kết quả quét, đâu là cách thêm khác.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi hành vi, luồng, dữ liệu: cùng các thao tác, cùng màn mở ra.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

Chỉ đổi cách xếp trong `scan_product_screen.dart`, chia ba phần:

1. **Quét mã vạch:** khung camera (hoặc nút "Quét mã vạch" ở bản không có khung), dưới là câu hướng dẫn chữ nhỏ, xám.
2. **Kết quả quét** (chỉ khi có): một thẻ.
   - Mã không có trong dữ liệu: icon ⓘ, "Mã {mã} chưa có trong thư viện nhãn.", dòng phụ "Hãy chụp bảng thành phần hoặc nhập tay.", nút chữ "Quét mã khác" ở góc phải dưới. Thay dòng "Mã vạch đã quét: …" và câu báo riêng lẻ hiện nay.
   - Các trạng thái khác (đang đọc, lỗi đọc, từ chối quyền máy ảnh…): câu báo trong cùng kiểu thẻ; lỗi dùng màu lỗi, như hiện nay.
3. **Cách thêm khác:** tiêu đề nhỏ "Cách khác", rồi **một thẻ danh sách** bốn dòng có icon, chữ và mũi tên ›, ngăn bằng đường kẻ mảnh (giống các danh sách ở tab Tôi, Nhật ký): Tìm theo tên sản phẩm (khi có thư viện nhãn), Chụp ảnh nhãn, Chọn ảnh từ thư viện, Nhập tay từng dòng. Thay bốn nút viền to.
   - Có ảnh đã chọn: danh sách ảnh và nút chính "Đọc thông tin từ {n} ảnh" (nút đặc, nổi nhất màn) ở ngay trên "Cách khác"; dòng chụp ảnh, chọn ảnh đổi chữ thành "Chụp thêm ảnh khác", "Chọn thêm ảnh" như hiện nay.
- Khoảng cách giữa các phần theo `AppSpacing` (lg giữa phần, sm trong phần); lề trang 16 dp.
- Câu trạng thái thư viện nhãn (đang chuẩn bị, không dùng được) đặt ngay trên "Cách khác".

### Lỗi và biên

- Cỡ chữ 200%, rộng 360 dp: không tràn; dòng danh sách cao ít nhất 48 dp.
- Đang bận (đang tra mã, đang đọc ảnh): các dòng danh sách mờ, không bấm được (như hiện nay).

## Tiêu chí đạt

- [x] Mã không có: một thẻ kết quả có mã, câu hướng dẫn, nút "Quét mã khác"; không còn dòng "Mã vạch đã quét: …" riêng.
- [x] Bốn cách thêm khác nằm trong một thẻ danh sách dưới tiêu đề "Cách khác", icon thẳng một lề, có mũi tên ›; bấm mỗi dòng làm đúng việc cũ.
- [x] Có ảnh: nút "Đọc thông tin từ {n} ảnh" ở trên "Cách khác".
- [x] Cỡ chữ 200%, rộng 360 dp: không tràn (test màn).

## Ngoài phạm vi

- Đổi luồng quét, đổi màn Xác nhận thành phần, màn Tìm theo tên.

## Câu hỏi còn mở

- Không.
