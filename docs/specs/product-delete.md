# Đặc tả: Xóa hẳn sản phẩm

Trạng thái: Đã duyệt (chủ dự án gộp PR #294, 17/12/2026)  <!-- Nháp | Đã duyệt -->
Bổ sung "Xóa thẳng sản phẩm đang dùng" (cuối tệp): Đã duyệt (chủ dự án, 29/12/2026)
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

## Bổ sung 29/12/2026: xóa thẳng sản phẩm đang dùng

Trạng thái: Đã duyệt (chủ dự án, 29/12/2026)  <!-- Nháp | Đã duyệt -->

### Mục tiêu

Xóa một sản phẩm đang dùng ngay ở Chi tiết sản phẩm, không phải lưu trữ trước. Hiện sản phẩm đang dùng chỉ có dòng "Lưu trữ sản phẩm", nên người dùng tưởng app không xóa được. Phần này thay quy tắc "chỉ sản phẩm đã lưu trữ xóa được" và bỏ dòng "Xóa hẳn sản phẩm đang dùng không qua lưu trữ" khỏi "Ngoài phạm vi".

### Cách làm

- **Chỗ bấm:** nhóm Quản lý của Chi tiết sản phẩm có cả "Lưu trữ sản phẩm" và "Xóa hẳn sản phẩm". Sản phẩm đã lưu trữ vẫn chỉ có "Xóa hẳn sản phẩm".
- **Hỏi một lần, nói đủ những gì mất.** Bỏ bước lưu trữ thì hộp thoại là chỗ duy nhất chặn xóa nhầm, nên với sản phẩm đang dùng có thêm:
  - số lịch uống đang chạy sẽ dừng, tính cả lịch của người nhà;
  - gợi ý lưu trữ nếu còn muốn dùng lại.
- **Không hoàn tác**, như hiện nay.
- **Xóa những gì:** đúng như bước 2 đến 5 ở "Thiết kế kỹ thuật". Lần uống đã ghi, của cả người nhà, ở lại nhật ký; số các ngày đã qua không đổi. Dấu "Không uống" và lần bỏ lỡ của các ngày trước mất cùng lịch, như khi xóa sản phẩm đã lưu trữ.

### Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. `JournalRepository.deleteProduct` bỏ điều kiện `archived`; các bước và bảng báo đổi giữ nguyên.
- **Số cho hộp thoại:** thêm `JournalRepository.productDeleteSummary(id)`, đọc lúc chạm dòng xóa: số lần uống đã ghi và số lịch đang chạy (có hiệu lực hôm nay), tính mọi người. Lịch đang tạm dừng hay chưa tới ngày bắt đầu không đếm, nhưng vẫn bị xóa như câu đầu của hộp thoại nói. Nay số lần uống trong hộp thoại chỉ đếm của chủ máy, thiếu lần của người nhà dùng chung kho. Đọc lỗi thì báo và không mở hộp thoại, để không hỏi thiếu thông tin.
- **Nhắc giờ và widget:** tự đặt lại theo bảng lịch như mọi lần sửa lịch. Thông báo của lịch vừa xóa còn trên màn hình thì bấm "Đã uống" không ghi gì.
- **Lịch sử uống của người nhà** (thêm khi code): màn này dựng dòng theo lịch, nên xóa sản phẩm thì các lần đã uống của họ không còn dòng nào dù vẫn ở trong CSDL. Nay mỗi lần đó hiện một dòng đã tích, mang tên sản phẩm, ghi "Sản phẩm đã xóa", chỉ để xem. Lần "Không uống" không giữ.
- **Đóng màn:** xóa xong về màn đã mở chi tiết (Bổ sung, Hôm nay, quét mã), thông báo nhỏ "Đã xóa hẳn {tên}".

### Tiêu chí đạt

- [x] Sản phẩm đang dùng có cả hai dòng; sản phẩm đã lưu trữ chỉ có "Xóa hẳn sản phẩm".
- [x] Hộp thoại ghi đúng số lịch đang chạy và số lần uống đã ghi, gồm của người nhà; Hủy thì không đổi gì.
- [x] Xóa sản phẩm đang có lịch: mất sản phẩm, thành phần, hộp, lịch; Hôm nay và nhắc giờ không còn lần uống của nó; sản phẩm khác không đổi.
- [x] Lần uống đã ghi (kể cả hôm nay, kể cả của người nhà) ở lại với tên sản phẩm, lượng chất không đổi.
- [x] Lịch sử uống của người nhà vẫn hiện lần đã uống của sản phẩm đã xóa, không sửa được.
- [x] Bấm "Đã uống" trên thông báo của sản phẩm đã xóa: không ghi, không lỗi.
- [x] Ghi lỗi: "Chưa lưu được", màn giữ nguyên, không xóa gì.

### Ngoài phạm vi

- Vuốt hay nhấn giữ để xóa ở danh sách Bổ sung: dễ xóa nhầm một thao tác không hoàn tác được.
- Xóa nhiều sản phẩm một lần, hoàn tác sau khi xóa, xóa luôn lần uống đã ghi.
