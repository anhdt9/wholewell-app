# Đặc tả: Tính theo số viên người dùng thực uống

Trạng thái: Đã duyệt (chủ dự án duyệt 01/01/2027, theo ba đề xuất)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/so-vien-thuc-uong.md](../design/so-vien-thuc-uong.md)
Thứ tự MVP: chủ dự án yêu cầu 01/01/2027; [status.md](../status.md), mục 359.

## Mục tiêu

Người dùng chỉ cần nhập **số viên mình uống**; app tự tính đúng lượng chất. Người dùng không phải hiểu "khẩu phần", và không thể vì hiểu nhầm một ô mà làm lượng chất bị tính sai.

## Người dùng và tình huống

Chủ dự án dùng Calcium Citrate with Vitamin D: nhãn ghi 1 viên có 200 mg canxi, nhu cầu thật là 4 viên mỗi ngày (2 viên lúc 08:00, 2 viên lúc 20:00). Ô "Số đơn vị mỗi khẩu phần" được app điền sẵn 1, chủ dự án hiểu là số viên mình uống nên sửa thành 4. App hiểu thành "4 viên mới có 200 mg", nên màn Tổng các chất theo lịch ghi 200 mg/ngày thay vì 800 mg.

Nhập sai theo hướng này làm mọi con số **thấp đi**: Hôm nay, tổng theo lịch và cảnh báo vượt giới hạn an toàn. Người uống quá giới hạn có thể không được báo.

## Hiện trạng

- `Product.unitsPerServing`: số viên mà lượng trên nhãn tính cho. Thành phần lưu lượng theo số viên đó.
- Lượng chất mỗi lần uống = (số viên uống ÷ `unitsPerServing`) × lượng trên nhãn. Công thức đúng; sai là do ô nhập gây hiểu nhầm.
- Chưa có chỗ nào lưu "mỗi lần tôi uống mấy viên". Lịch mới, Ghi bổ sung và nút ghi nhanh đều điền sẵn một khẩu phần của nhãn.

**Vì sao không dùng thẳng một con số:** trong thư viện DSLD của app, khoảng 37% sản phẩm dạng viên ghi lượng cho từ 2 viên trở lên (20.595 trên 56.313 nhãn). Ví dụ nhãn ghi "2 viên: 200 mg magie", người dùng uống 1 viên thì đúng là 100 mg. Nếu chỉ giữ số người dùng nhập và bỏ số trên nhãn, app sẽ tính thành 200 mg. Vì vậy cần cả hai số, nhưng người dùng chỉ phải nhập số của mình.

## Ràng buộc

- Không số liệu hay quy tắc mới; không đổi engine, gói dữ liệu.
- App không gợi ý liều: ô số viên của người dùng không có gợi ý, không lấy từ "Cách dùng trên nhãn".
- Không tự đổi sản phẩm đã lưu; không tính lại lần uống đã ghi.

## Nguồn

- Không có số liệu hay quy tắc mới. Số viên trên nhãn lấy từ thư viện NIH DSLD hoặc dòng "Serving Size" đọc từ ảnh, như hiện nay.

## Thiết kế kỹ thuật

### 1. Hai số tách riêng

| | Số trên nhãn | Số người dùng uống |
|---|---|---|
| Trường | `unitsPerServing` (có sẵn) | `usualUnits` (mới, có thể trống) |
| Ý nghĩa | Lượng trên nhãn tính cho mấy viên | Mỗi lần tôi uống mấy viên |
| Ai điền | App, từ thư viện hay ảnh nhãn | Người dùng |
| Dùng để | Đổi số viên ra lượng chất | Điền sẵn lịch mới, Ghi bổ sung, nút ghi nhanh |

Lượng chất luôn tính theo số viên thực uống ghi ở lịch hay lần uống. Đổi `usualUnits` không đổi lịch và lần uống đã có.

### 2. Màn Thông tin sản phẩm

- Khi thêm sản phẩm, ô nhập chính là **"Mỗi lần uống"** (số viên), điền sẵn bằng số trên nhãn. Màn Sửa sản phẩm không có ô này ([dung-nhu-nhan](dung-nhu-nhan.md), mục 3).
- Ngay dưới là dòng kết quả, đổi theo số đang gõ, vd. "2 viên nang = 400 mg canxi, 5 µg vitamin D". Nhiều chất thì nêu vài chất đầu.
- Số trên nhãn không còn là ô nhập ngang hàng. Nó là một dòng "Nhãn ghi lượng cho 1 viên nang" có nút sửa, chỉ cần khi app đọc sai nhãn.
- Chưa biết số trên nhãn (nhập tay, hay nhãn ghi theo thìa) thì hỏi thẳng: "Lượng trên nhãn tính cho mấy viên?".

### 3. Sản phẩm đã lưu sai

- Chi tiết sản phẩm so `unitsPerServing` với thư viện nhãn khi cùng mã vạch, cùng đơn vị đếm và cùng lượng của mọi chất. Khác nhau thì hiện thẻ nhắc, vd. "Nhãn ghi 200 mg canxi cho 1 viên nang, sản phẩm này đang lưu là 4 viên nang."
- Thẻ có hai nút: sửa theo nhãn, hoặc giữ nguyên. Chọn giữ nguyên thì không nhắc lại cho sản phẩm đó.
- Sửa theo nhãn dùng việc quy đổi có sẵn ([product-serving-edit](product-serving-edit.md)): lịch giữ nguyên số viên; lần uống đã ghi giữ nguyên lượng chất.
- Không nhắc khi sản phẩm không có mã vạch hay không có trong thư viện.

### 4. Dữ liệu

- `products` thêm `usual_units REAL NULL` (lớn hơn 0) và `serving_checked INTEGER NOT NULL DEFAULT 0` (đã chọn giữ nguyên). Tăng phiên bản lược đồ một bậc.
- Sản phẩm cũ: `usual_units` trống, điền sẵn một khẩu phần như hiện nay.
- Bản sao lưu cũ phục hồi được.

### 5. Lỗi và biên

- "Mỗi lần uống" nhận số lẻ (nửa viên), phải lớn hơn 0; để trống thì điền sẵn theo nhãn.
- Sửa số trên nhãn: `usual_units` giữ nguyên vì tính theo viên.
- Đổi đơn vị đếm giữa nhóm viên và nhóm đo (g, ml): xóa `usual_units`.
- Chất chưa rõ lượng không có trong dòng kết quả.
- Lịch của người nhà cũng điền sẵn theo `usual_units`, sửa được ở từng lịch.

## Tiêu chí đạt

- [x] Nhãn 1 viên 200 mg canxi, 2,5 µg vitamin D; lịch 2 viên × 2 lần mỗi ngày: tổng 800 mg canxi, 10 µg (400 IU) vitamin D, dù "Mỗi lần uống" là 1, 2 hay 4.
- [x] Nhãn 2 viên 200 mg magie, uống 1 viên: 100 mg.
- [x] Nhập 2 ở "Mỗi lần uống": lịch mới, Ghi bổ sung và nút ghi nhanh điền sẵn 2 viên; `unitsPerServing` không đổi.
- [x] Dòng kết quả đổi theo số đang gõ và khớp lượng tính khi ghi lần uống.
- [x] Sản phẩm lưu 4 viên mà thư viện ghi 1 viên, cùng lượng chất: có thẻ nhắc; sửa theo nhãn thì lịch vẫn 2 viên mỗi lần và tổng thành 800 mg; giữ nguyên thì không nhắc lại.
- [x] Lượng chất đã sửa tay khác thư viện: không nhắc.
- [x] Nâng lược đồ giữ nguyên dữ liệu; phục hồi được bản sao lưu cũ.
- [x] Chữ 200% ở 360 dp không bị cắt.

## Ngoài phạm vi

- Đặt mục tiêu số viên mỗi ngày và nhắc khi lịch chưa đủ số đó.
- Tính lại lượng chất của lần uống đã ghi.
- Gợi ý nên uống mấy viên.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 01/01/2027, chốt theo đề xuất:

1. **Số người dùng nhập là mỗi lần:** lịch và lần uống đều ghi theo lần. Tổng mỗi ngày do lịch cộng ra, như 2 viên × 2 lần.
2. **Có nhắc sản phẩm đã lưu sai** (mục 3): không nhắc thì sản phẩm đó vẫn tính sai mà người dùng không biết.
3. **App không tự sửa**, chỉ nhắc, vì nhãn đang cầm có thể khác bản trong thư viện.
