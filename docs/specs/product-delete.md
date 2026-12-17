# Đặc tả: Xóa hẳn sản phẩm

Trạng thái: Đã duyệt (chủ dự án gộp PR #294, 17/12/2026)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/product-delete.md](../design/product-delete.md)
Thứ tự MVP: việc thêm, [status.md](../status.md) mục 264

## Mục tiêu

Bỏ hẳn một sản phẩm khỏi máy: sản phẩm nhập nhầm, nhập thử, hay không bao giờ dùng lại. Lưu trữ chỉ ẩn sản phẩm ([archived-products](archived-products.md), mục "Ngoài phạm vi" ghi "xóa hẳn sản phẩm"); danh sách Đã lưu trữ cứ dài thêm và không dọn được.

## Người dùng và tình huống

- Nhập thử hai sản phẩm khi mới cài, quét nhầm một nhãn, hay nhập trùng một sản phẩm đã có.
- Sản phẩm đã bỏ từ lâu, chỉ muốn danh sách Đã lưu trữ gọn.

## Ràng buộc

- Dữ liệu ở trên máy (AGENTS.md); xóa là xóa trong CSDL mã hóa, không có bản nào khác để khôi phục ngoài bản sao lưu người dùng đã tạo.
- Không hoàn tác: hỏi một lần, nói rõ không hoàn tác được.
- Không làm đổi số đã ghi: lượng chất trong nhật ký, cảnh báo vượt giới hạn của các ngày trước giữ nguyên.

## Nguồn

Không có số hay quy tắc chuyên môn mới.

## Thiết kế kỹ thuật

- **Chỉ sản phẩm đã lưu trữ xóa được.** Sản phẩm đang dùng phải lưu trữ trước (đã dừng mọi lịch từ hôm nay), nên một lần chạm không xóa được sản phẩm đang có lịch; hai bước giảm xóa nhầm.
- **Dữ liệu:** không đổi lược đồ (vẫn v15). `JournalRepository.deleteProduct(id)`, một giao dịch:
  1. Đọc sản phẩm; không có hoặc chưa lưu trữ thì `StateError`, không ghi gì.
  2. Xóa trạng thái các lần theo lịch của sản phẩm (`dose_occurrences` của các lịch của nó).
  3. Xóa dòng trừ kho trỏ tới các hộp của sản phẩm (`dose_box_deductions`).
  4. Lần uống của sản phẩm (`dose_entries`) ở lại: bỏ mã sản phẩm, loại thành `one_off`, tên là tên đã lưu lúc uống hoặc tên sản phẩm. Lần uống này giống lần "Ghi một lần" không lưu vào Kho: nhật ký hiện tên, sửa được lượng từng chất. Dòng chất (`intake_lines`), số khẩu phần, giờ giữ nguyên. Khi sửa (bổ sung 17/12/2026): ô lượng hiện số và **đơn vị trên nhãn** của dòng đã lưu; đổi số thì nhân lượng tính mức khuyến nghị và lượng tính giới hạn theo tỷ lệ số mới trên số cũ, giữ dạng, phần quy đổi từ hợp chất và dấu "chưa chắc chắn". Đổi đơn vị (IU) hay đổi dạng thì tính lại từ đầu.
  5. Xóa lịch, hộp, thành phần, rồi sản phẩm.
- **Báo thay đổi:** `JournalWrites.deleteProduct` gồm `products`, `ingredients`, `boxes`, `schedules`, `dose_entries`, `dose_occurrences`, `dose_box_deductions` (contract test kiểm đúng bảng đổi). Nhắc giờ đặt lại theo bảng lịch như mọi lần sửa lịch.
- **App:** `SupplementRepository.deleteProduct`; `ProductDetailViewModel.delete` (`Command0`). Lúc xóa, ViewModel giữ bản sản phẩm cuối để màn đang đóng không chớp vòng tải hay lỗi khi đọc lại không còn sản phẩm.
- **Lỗi và biên:**
  - Ghi lỗi (CSDL đầy, khóa): báo hộp thoại "Chưa lưu được", màn giữ nguyên, không xóa gì.
  - Chạm thêm khi đang xóa: bỏ qua.
  - Sao lưu cũ vẫn còn sản phẩm; khôi phục bản đó thì sản phẩm trở lại (đúng như khôi phục mọi dữ liệu khác).
  - Thời gian biểu không mất: lịch của sản phẩm đã kết thúc lúc lưu trữ; thời gian biểu chỉ mất các dòng lịch đó.

## Tiêu chí đạt

- [x] Sản phẩm chưa lưu trữ: không có dòng "Xóa hẳn sản phẩm"; gọi `deleteProduct` thì `StateError`, không đổi gì (test `journal_db`, test màn).
- [x] Xóa xong: không còn sản phẩm, thành phần, hộp, lịch, trạng thái lần theo lịch; sản phẩm khác không đổi (bản bộ nhớ và bản CSDL mã hóa).
- [x] Lần uống đã ghi ở lại với tên sản phẩm, loại một lần, lượng chất và số khẩu phần không đổi, không còn dòng trừ kho.
- [x] Hộp thoại nói không hoàn tác được và số lần uống ở lại; Hủy thì không xóa.
- [x] Xóa xong về danh sách Đã lưu trữ, thông báo nhỏ "Đã xóa hẳn {tên}"; nhật ký vẫn hiện lần uống.
- [x] Ghi lỗi: hộp thoại "Chưa lưu được", màn giữ nguyên.
- [x] Contract test báo bảng: 78 hàm ghi, `deleteProduct` báo đúng bảng đổi.

## Ngoài phạm vi

- Xóa nhiều sản phẩm một lần, xóa từ danh sách Đã lưu trữ (vuốt, nhấn giữ).
- Xóa hẳn sản phẩm đang dùng không qua lưu trữ.
- Hoàn tác sau khi xóa.
- Xóa luôn các lần uống của sản phẩm (sẽ đổi số các ngày đã qua).
