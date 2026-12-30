# Đặc tả: Chất trùng giữa các sản phẩm, báo trước khi ghi món

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/overlap-and-food-preview.md](../design/overlap-and-food-preview.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 2/7); mục 207 trong [docs/status.md](../status.md).

> **Đổi 30/12/2026:** màn "Chất trùng" và dòng "Chất có trong nhiều sản phẩm" ở Thời gian biểu được thay bằng màn [Tổng các chất theo lịch](tong-chat-theo-lich.md), có đủ mọi chất. Mục "Cũng có trong sản phẩm khác" ở Chi tiết sản phẩm và phần báo trước khi ghi món giữ nguyên.

## Mục tiêu

Hai chỗ người dùng dễ vượt giới hạn an toàn mà chưa thấy rõ:

1. **Một chất có trong nhiều sản phẩm.** Ví dụ viên tổng hợp, B-complex và viên kẽm cùng có kẽm hoặc B6. Lịch uống đã cảnh báo khi tổng theo lịch vượt giới hạn, nhưng người dùng không thấy chất nào đang **trùng** giữa những sản phẩm nào khi chưa vượt.
2. **Ghi món chưa báo trước.** Màn ghi lần uống đã có thẻ "Sau lần này sẽ vượt giới hạn an toàn"; màn ghi món chưa có. Món có retinol cao (gan), món tăng cường axit folic, niacin có thể đẩy tổng ngày qua giới hạn.

## Người dùng và tình huống

- **Thêm sản phẩm mới vào lịch:** người dùng mở chi tiết B-complex và thấy "B6 cũng có trong: Viên tổng hợp (2 mg mỗi khẩu phần)".
- **Xem cả lịch:** ở thời gian biểu, người dùng mở "Chất trùng" và thấy kẽm có trong 3 sản phẩm, tổng theo lịch 45 mg/ngày so với giới hạn 40 mg.
- **Ghi gan lợn bữa trưa:** trước khi bấm lưu, màn ghi món báo "Sau món này sẽ vượt giới hạn an toàn: vitamin A (retinol) …".

## Ràng buộc

- **Không gợi ý liều, không khuyên bỏ sản phẩm nào.** Chỉ liệt kê và tính tổng. Không có câu "nên ngừng", "nên giảm".
- **Không có số liệu hay quy tắc mới.** Tổng theo lịch dùng `ScheduleSafetyUseCase` có sẵn; báo trước khi ghi món dùng `ulPreviewFlags` có sẵn (cùng cách màn ghi lần uống đang dùng). Phạm vi giới hạn từng chất giữ nguyên (magie chỉ bổ sung, vitamin A chỉ retinol, folate chỉ axit folic, niacin và vitamin E chỉ bổ sung và thực phẩm tăng cường).
- **"Trùng" chỉ là trùng chất** (cùng `nutrientId`), không xét dạng. Dạng chỉ hiện kèm để người dùng đọc.
- **Không có quy tắc tương tác** giữa các chất (ví dụ canxi–sắt): nguồn không nói rõ thì không có quy tắc (AGENTS.md).
- **Chế độ thận trọng:** dòng nhắc chung vẫn hiện; danh sách trùng vẫn hiện (chỉ là dữ liệu người dùng nhập).

## Nguồn

- **Giới hạn an toàn, phạm vi tính:** gói dữ liệu hiện có (NASEM; natri theo Dietary Guidelines), không đổi.
- **Không có số liệu mới.**

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ.
- **Interface:**
  - **Engine:** không có hàm mới.
  - **`SupplementOverlapUseCase`** (mới, `app/lib/domain/use_cases/`): nhận danh sách sản phẩm (thành phần theo khẩu phần) và lịch đang chạy (thời gian biểu đang bật, lịch chưa kết thúc, không tạm dừng), trả:
    - `byNutrient`: mỗi chất có trong **từ 2 sản phẩm** đang có lịch: danh sách `{productId, tên, lượng mỗi khẩu phần, lượng theo lịch mỗi ngày}`, tổng theo lịch mỗi ngày, phần tính vào giới hạn, giới hạn (nếu có).
      - Tổng, giới hạn và phần tính vào giới hạn của từng sản phẩm (`counted`) tính theo chất mang giới hạn (`limitId`: axit folic của folate, retinol của vitamin A, chất khác là chính nó) và hiện bằng đơn vị của chất đó. Phần tính vào giới hạn của các sản phẩm cộng lại đúng bằng tổng (thêm 25/12/2026, [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md) D06; trước đó tổng và giới hạn axit folic mang nhầm đơn vị µg DFE).
    - `forProduct(productId)`: các chất của sản phẩm này cũng có trong sản phẩm khác đang có lịch. Dòng ghi "axit folic" tính vào folate, như `byNutrient` (thêm 25/12/2026, D06; trước đó bị bỏ sót).
  - Lượng theo lịch mỗi ngày tính như `ScheduleSafetyUseCase` (theo thứ trong tuần thì lấy ngày nhiều nhất), để hai chỗ ra cùng một số.
  - **`AddFoodViewModel`:** thêm `ulPreview` như `SupplementDoseViewModel`: khi khẩu phần đổi, chờ 300 ms rồi gọi `ulPreviewFlags` với dòng chất của món, ngày và giờ đang chọn.
- **Luồng xử lý:**
  1. **Chi tiết sản phẩm:** mục mới "Cũng có trong sản phẩm khác" dưới thành phần, chỉ hiện khi có chất trùng. Mỗi dòng: tên chất, các sản phẩm khác kèm lượng mỗi khẩu phần. Chất có giới hạn đứng trước.
  2. **Thời gian biểu:** dòng "Chất có trong nhiều sản phẩm ({n})" mở màn "Chất trùng": mỗi chất một thẻ, các sản phẩm và lượng theo lịch, tổng mỗi ngày; nếu tổng (phần tính giới hạn) vượt giới hạn thì đánh dấu vượt như thẻ "Lịch này vượt giới hạn an toàn" hiện có. Câu cố định: "Chưa tính thức ăn."
  3. **Ghi món:** khi món và khẩu phần làm tổng ngày vượt giới hạn, thẻ "Sau món này sẽ vượt giới hạn an toàn:" hiện trên nút lưu, cùng thành phần `NoticeCard` và cách viết số như màn ghi lần uống. Không chặn lưu.
  4. Phản hồi sau khi ghi món (đã có) giữ nguyên.
- **Lỗi và biên:**
  - **Sản phẩm không có lịch:** không tính vào "trùng" (câu hỏi 1, đã chốt).
  - **Sản phẩm đã lưu trữ, lịch tạm dừng, thời gian biểu tắt:** không tính.
  - **Thành phần tên tự do** (không khớp chất trong gói): không xét trùng.
  - **Dạng chưa rõ:** phần tính giới hạn theo cách thận trọng nhất, như hiện nay.
  - **Món không có dòng nào tính vào giới hạn:** không gọi `ulPreviewFlags`.
  - **Đã vượt trước khi ghi món:** thẻ vẫn hiện, ghi lượng sau khi ghi (như màn ghi lần uống).

## Tiêu chí đạt

- [ ] Ba sản phẩm có lịch cùng có kẽm: màn "Chất trùng" có thẻ kẽm với đủ ba sản phẩm; tổng theo lịch bằng tổng của thẻ "Lịch này vượt giới hạn an toàn" cho kẽm.
- [ ] Sản phẩm không có lịch hoặc đã lưu trữ không xuất hiện.
- [ ] Chi tiết B-complex hiện "B6 cũng có trong: Viên tổng hợp …" khi cả hai có lịch; không hiện mục này khi không có chất trùng.
- [ ] Magie trùng giữa hai sản phẩm: tổng tính giới hạn chỉ gồm bổ sung.
- [x] Hai sản phẩm, mỗi sản phẩm 600 µg axit folic: mỗi dòng 1020 µg DFE kèm "600 µg axit folic", tổng 1200 µg axit folic, vượt giới hạn 1000 µg (D06).
- [x] Phần tính vào giới hạn của các sản phẩm cộng lại đúng bằng tổng: folate, vitamin A có beta-caroten, vitamin E tổng hợp, canxi và sắt chưa rõ dạng (D06).
- [x] Chi tiết sản phẩm có nhãn ghi "axit folic" vẫn hiện folate trong mục "Cũng có trong sản phẩm khác" (D06).
- [ ] Ghi 100 g gan lợn khi retinol trong ngày đã gần giới hạn: thẻ báo trước hiện với số khớp `ulPreviewFlags`; bấm lưu vẫn lưu được.
- [ ] Ghi món không có dòng tính giới hạn: không có thẻ, không gọi hàm tính.
- [ ] Không có chữ khuyên ngừng, giảm hay đổi sản phẩm (test kiểm chuỗi ARB mới).
- [ ] Trình đọc màn hình đọc được từng dòng trùng và thẻ báo trước.

## Ngoài phạm vi

- Báo trước ở nút ghi nhanh một chạm (đã có phản hồi sau khi ghi).
- Quy tắc tương tác giữa các chất, thời điểm uống tách nhau.
- Trùng tính cả sản phẩm chưa có lịch.
- Gợi ý sản phẩm thay thế.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 11/12/2026, chốt theo đề xuất:

1. **"Trùng" xét sản phẩm nào:** chỉ sản phẩm đang có lịch chạy.
2. **Chất nào hiện:** mọi chất trùng; chất có giới hạn an toàn đứng trước.
