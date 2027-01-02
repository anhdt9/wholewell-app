# Đặc tả: Sửa đơn vị đếm và khẩu phần của sản phẩm đang dùng

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/product-serving-edit.md](../design/product-serving-edit.md)
Cập nhật 01/01/2027: ô "Số đơn vị mỗi khẩu phần" thành dòng "Nhãn ghi lượng cho …" và ô "Mỗi lần uống" ([so-vien-thuc-uong](so-vien-thuc-uong.md)); việc quy đổi khi sửa số trên nhãn giữ nguyên như dưới đây.
Thứ tự MVP: việc còn treo của [rà soát Flutter 08/12/2026](../audit-flutter-best-practices-2026-12-08.md), mục 9.1 ("Sửa đơn vị đếm, khẩu phần của sản phẩm đã có hộp, lịch"; [status.md](../status.md), mục 158).

## Mục tiêu

Màn Thông tin sản phẩm cho sửa tự do "Đơn vị đếm" và "Số đơn vị mỗi khẩu phần" của sản phẩm đã có hộp, lịch và lần uống, nhưng không nói rằng việc sửa làm đổi số viên ở lịch và nhật ký. Cần làm cho việc sửa này **giữ nguyên số viên người dùng đã đặt và đã uống**, và báo trước những gì sẽ đổi.

## Người dùng và tình huống

Hai ô này là thông số của sản phẩm in trên nhãn, app điền sẵn khi thêm sản phẩm: thư viện DSLD lấy từ khẩu phần và dạng bào chế (viên, viên nang, bột, dung dịch…), đọc ảnh lấy từ dòng "Serving size". Nên sửa sau khi đã dùng chỉ là **sửa chỗ điền sai**:

- Đọc ảnh nhầm khẩu phần, hoặc người dùng nhập tay sai: app ghi 1 viên mỗi khẩu phần, nhãn ghi "Serving size: 2 viên". Lượng thành phần đọc từ nhãn đã là lượng mỗi khẩu phần 2 viên, lịch đang là "2 viên lúc 08:00" đúng số viên người dùng uống. Sửa thành 2 thì hôm nay lịch hiện thành "4 viên", app trừ kho 4 viên mỗi lần, lượng chất mỗi lần tính gấp đôi. Nhật ký các ngày trước cũng hiện "4 viên" cho lần đã uống 2 viên.
- Nhãn ghi khẩu phần theo thìa, không ghi số gam (ô khẩu phần để trống khi thêm): người dùng đoán số gam, sau cân lại thì sửa.
- Chọn nhầm "Viên nén" thay cho "Viên nang mềm": chỉ đổi tên đơn vị, không đổi số.
- Nhập tay chọn nhầm "Viên" cho loại bột, muốn đổi sang "g" (hiếm): số còn lại trong hộp và số mỗi lần giữ nguyên con số (60 viên thành 60 g). Người dùng phải biết để sửa hộp.

## Hiện trạng (đã đọc mã 16/12/2026)

- `Product.unitsPerServing`: số đơn vị trong một khẩu phần. Thành phần (`ingredients`) lưu lượng **mỗi khẩu phần**.
- Lịch (`Schedule.servings`), lần uống (`DoseEntry.servings`) lưu theo **khẩu phần**. Người dùng nhập và xem theo **đơn vị** (viên): màn Sửa giờ, Giờ uống, Ghi bổ sung đổi số viên thành khẩu phần bằng cách chia cho `unitsPerServing`, và hiện lại bằng `doseUnits(servings, unitsPerServing)`.
- Lần uống đã ghi có ảnh chụp lượng chất (`lines`) và các dòng trừ kho theo đơn vị (`deductions`). Hai phần này không tính lại khi sửa sản phẩm.
- Hộp (`StockBox.remaining`) lưu theo đơn vị.
- `updateProduct` chỉ ghi lại bốn trường của sản phẩm.

Hệ quả: đổi `unitsPerServing` thì số viên hiện ở lịch, ở lần uống đã ghi, số trừ kho mỗi lần tới và lượng chất mỗi lần tới đều nhân theo tỷ lệ mới. Đổi `countUnit` chỉ đổi tên đơn vị, con số giữ nguyên.

## Ràng buộc

- Dữ liệu ở máy; không số liệu hay quy tắc mới; không đổi engine.
- Không tính lại lượng chất của lần uống đã ghi (`lines`), không đổi các dòng trừ kho đã có: lịch sử là điều đã xảy ra.
- Không tự đổi lượng thành phần mỗi khẩu phần: app không biết người dùng nhập thành phần theo khẩu phần nào.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

### 1. Đổi "Số đơn vị mỗi khẩu phần": giữ nguyên số viên

Khi lưu với `unitsPerServing` mới (`u1`) khác cũ (`u0`), trong **một giao dịch**:

- Cập nhật sản phẩm như hiện nay.
- Mọi lịch của sản phẩm (kể cả lịch đã kết thúc, đang tạm dừng): `servings = servings × u0 / u1`. Số viên mỗi lần `servings × u1` giữ nguyên.
- Mọi lần uống đã ghi của sản phẩm: `servings = servings × u0 / u1`, **giữ nguyên** `lines` và `deductions`. Nhật ký, Chi tiết chất hiện đúng số viên đã uống. Sửa lại một lần uống cũ thì lượng chất tính lại theo khẩu phần mới (như mọi lần sửa).
- Hộp không đổi (đã theo đơn vị).

Kết quả: lịch "2 viên lúc 08:00" vẫn là 2 viên, trừ kho 2 viên; lượng chất mỗi lần tới bằng 2 viên ÷ 2 viên mỗi khẩu phần = 1 khẩu phần. Lần đã uống vẫn ghi lượng chất như lúc ghi.

`journal_db`: `updateProduct` thêm việc quy đổi trên (không đổi lược đồ). Hợp đồng `JournalWrites.product` thêm bảng `schedules`, `dose_entries` để các màn đang nghe tự đọc lại.

### 2. Báo trước trên màn Thông tin sản phẩm

Chỉ khi sửa sản phẩm **có lịch, hộp hoặc lần uống**:

- Đổi ô "Số đơn vị mỗi khẩu phần" sang số khác: dưới ô hiện dòng giải thích (chữ ở bước thiết kế), ý chính:
  - lịch và lần đã uống giữ nguyên số {đơn vị};
  - lượng chất mỗi lần uống tới tính theo khẩu phần mới;
  - lượng thành phần trên sản phẩm vẫn là lượng mỗi khẩu phần, nên kiểm lại nếu đã nhập theo một {đơn vị}.
- Đổi "Đơn vị đếm": dòng giải thích dưới ô chọn, ý chính: số còn lại trong hộp và số mỗi lần giữ nguyên con số, chỉ đổi tên đơn vị. Khi đổi giữa nhóm đếm (viên, viên nang, viên nang mềm, gói, giọt) và nhóm đo (ml, g), thêm ý: kiểm lại số còn lại trong hộp.
- Không hỏi thêm hộp thoại khi lưu: dòng giải thích đã hiện trước khi bấm Lưu.

### 3. Lỗi và biên

- `u1` không hợp lệ (≤ 0, không phải số): lỗi hiện có, không lưu.
- Lịch sau quy đổi có `servings` lẻ (vd. 1 viên khi khẩu phần 3 viên = 0,333…): lưu số thực như hiện nay, số viên hiện lại vẫn đúng 1.
- Lần uống của sản phẩm đã lưu trữ: vẫn quy đổi (cùng sản phẩm).
- Nhập lại đúng số cũ: không quy đổi, không hiện dòng giải thích.
- Sao lưu và phục hồi: không đổi lược đồ, không có gì mới.

## Tiêu chí đạt

- [ ] Sản phẩm 1 viên mỗi khẩu phần, lịch 2 viên, 1 lần đã uống 2 viên; sửa thành 2 viên mỗi khẩu phần: lịch hiện 2 viên, lần đã uống hiện 2 viên, lượng chất của lần đã uống không đổi; lần uống tới trừ 2 viên và tính 1 khẩu phần.
- [ ] Quy đổi chạy trong một giao dịch; lỗi giữa chừng thì không trường nào đổi.
- [ ] Hộp, dòng trừ kho, `lines` của lần đã uống không đổi.
- [ ] Màn Thông tin sản phẩm hiện dòng giải thích khi đổi khẩu phần hay đơn vị đếm của sản phẩm có lịch, hộp hoặc lần uống; không hiện khi thêm mới hoặc sản phẩm chưa dùng.
- [ ] Chữ 200% ở 360 dp: dòng giải thích không bị cắt.
- [ ] Test `journal_db` (quy đổi lịch, lần uống, giao dịch), ViewModel, màn.

## Ngoài phạm vi

- Tự đổi lượng thành phần mỗi khẩu phần theo khẩu phần mới.
- Quy đổi số còn lại trong hộp khi đổi đơn vị đếm (app không biết 1 viên bằng bao nhiêu g).
- Sửa lượng chất của lần uống đã ghi.

## Câu hỏi còn mở

1. **Giữ số viên hay giữ số khẩu phần?** Em đề xuất giữ số viên (mục 1): người dùng đặt lịch và ghi lần uống theo viên, và việc sửa là sửa khẩu phần điền sai, còn số viên thực uống không đổi. Cách còn lại là giữ khẩu phần như hiện nay và chỉ thêm dòng báo trước: lịch "2 viên" thành "4 viên".
2. **Quy đổi cả lần uống đã ghi?** Em đề xuất có, để nhật ký hiện đúng số viên đã uống; lượng chất đã ghi không đổi. Không quy đổi thì nhật ký các ngày trước hiện số viên theo khẩu phần mới.
3. **Khóa "Đơn vị đếm" khi đã có hộp?** Rà soát gợi ý khóa. Em đề xuất không khóa, chỉ hiện dòng giải thích (mục 2): chọn nhầm tên đơn vị là lỗi hay gặp, khóa thì phải xóa sản phẩm làm lại.
