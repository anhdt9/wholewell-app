# Đặc tả: Sản phẩm đã lưu trữ

Trạng thái: Đã duyệt (10/12/2026, chủ dự án duyệt theo các đề xuất ở cuối tệp)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/archived-products.md](../design/archived-products.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 10/12/2026

## Mục tiêu

Xem lại các sản phẩm đã lưu trữ (thường là đã uống hết hộp cuối và không mua tiếp): tên, thành phần, các hộp, lịch sử đã uống. Mua lại thì đưa sản phẩm về danh sách để dùng tiếp, không phải nhập lại.

## Hiện nay

- "Lưu trữ sản phẩm" (Chi tiết sản phẩm → Quản lý) ẩn hẳn sản phẩm khỏi tab Bổ sung và dừng mọi lịch uống của nó từ hôm nay. Hộp thoại ghi "Hiện chưa lấy lại được sản phẩm đã lưu trữ."
- Sản phẩm đã uống hết kho mà chưa lưu trữ vẫn ở danh sách chính, dòng phụ "Kho đã hết".
- Nhật ký, chi tiết chất vẫn hiện tên sản phẩm đã lưu trữ ở các lần uống cũ.

## Người dùng và tình huống

- Uống hết lọ vitamin D, lưu trữ cho gọn danh sách; ba tháng sau mua lại đúng loại đó: mở "Đã lưu trữ", chọn sản phẩm, "Dùng lại", thêm hộp mới.
- Muốn xem lại đã từng dùng những sản phẩm nào, thành phần ra sao.

## Ràng buộc

- Dữ liệu chỉ ở máy. Không đổi lược đồ: cột `products.archived` đã có.
- Không gợi ý mua, không gợi ý nhãn hàng (AGENTS.md).

## Nguồn

Không có con số hay quy tắc mới.

## Thiết kế kỹ thuật

- **Chỗ vào:** tab Bổ sung, cuối danh sách sản phẩm, dòng "Đã lưu trữ ({n})". Chỉ hiện khi có ít nhất một sản phẩm đã lưu trữ.
- **Màn "Sản phẩm đã lưu trữ":** mỗi sản phẩm một dòng, xếp theo tên. Dòng phụ là ngày uống lần cuối (hoặc "Chưa uống lần nào"), thêm số còn lại khi còn kho. Chạm mở Chi tiết sản phẩm như thường.
- **Chi tiết của sản phẩm đã lưu trữ:** đầu màn có nhãn "Đã lưu trữ" và dòng "Đã uống {n} lần", từ ngày nào đến ngày nào. Không có nhóm Lịch, dòng "Lưu trữ sản phẩm" và nút "Ghi lần uống"; nút ghim đáy là "Dùng lại".
- **Quét mã vạch:** mã trùng sản phẩm đang dùng thì mở sản phẩm đó như hiện nay. Không có, mà trùng sản phẩm đã lưu trữ thì mở chi tiết của sản phẩm đã lưu trữ (trước đây app coi là sản phẩm mới, nhập lại thành hai sản phẩm trùng).
- **"Dùng lại":** bỏ lưu trữ, sản phẩm về danh sách chính. Lịch đã dừng lúc lưu trữ không tự chạy lại, đặt lại ở Thời gian biểu. Xong có thông báo nhỏ "Đã đưa {tên} về danh sách".
- **Hộp thoại lưu trữ:** câu "Hiện chưa lấy lại được sản phẩm đã lưu trữ." đổi thành "Xem lại hay dùng lại ở mục Đã lưu trữ, cuối tab Bổ sung."
- **journal_db:** thêm `unarchiveProduct(int id)` ở bản CSDL và bản bộ nhớ, báo bảng `products`; `archivedProducts()` trả các sản phẩm đã lưu trữ kèm số còn lại (hộp chưa hết hạn), số lần, ngày đầu, ngày cuối đã uống; `productByBarcode` tìm cả sản phẩm đã lưu trữ, sản phẩm đang dùng được ưu tiên.
- **App:** `ArchivedProductsViewModel`, màn `ArchivedProductsScreen`, route `/archived-products` (route con của màn chính như các màn khác). `SupplementRepository` thêm `watchArchived` (xếp theo tên, không phân biệt dấu) và `unarchiveProduct`.

## Tiêu chí đạt

- [x] Chưa có sản phẩm lưu trữ: không có dòng "Đã lưu trữ".
- [x] Lưu trữ một sản phẩm: dòng "Đã lưu trữ (1)", màn liệt kê đúng sản phẩm đó, dòng phụ đúng ngày uống lần cuối, có số còn lại khi còn kho.
- [x] Lưu trữ hết sản phẩm: màn trống có lối vào danh sách đã lưu trữ.
- [x] Chạm sản phẩm đã lưu trữ: chi tiết có "Đã lưu trữ", số lần đã uống và "Dùng lại"; không có nhóm Lịch, "Lưu trữ sản phẩm", "Ghi lần uống".
- [x] Quét mã của sản phẩm đã lưu trữ: mở chi tiết của nó; có sản phẩm đang dùng cùng mã thì mở sản phẩm đang dùng.
- [x] "Dùng lại": sản phẩm về danh sách chính, biến khỏi "Đã lưu trữ"; lịch cũ không tự chạy lại.
- [x] Nhật ký, chi tiết chất vẫn hiện đúng tên sản phẩm đã lưu trữ.
- [x] Chữ 200% ở 360 dp, chữ 100% ở 320 dp không tràn.

## Ngoài phạm vi

- Ghi ngày lưu trữ; tự lưu trữ khi hết kho. (Xóa hẳn sản phẩm: đặc tả riêng [product-delete](product-delete.md), 17/12/2026.)

## Đã chốt (chủ dự án, 10/12/2026)

1. Danh sách chỉ gồm sản phẩm đã lưu trữ. Sản phẩm đã hết kho mà chưa lưu trữ vẫn ở danh sách chính như hiện nay.
2. Có "Dùng lại".
