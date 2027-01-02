# Đặc tả: Ghi nhanh lần uống bổ sung

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/supplement-quick-log.md](../design/supplement-quick-log.md)
Thứ tự MVP: mục 91 trong docs/status.md

## Mục tiêu

Ghi một lần uống từ sản phẩm có sẵn trong tủ trong 3 lần chạm từ màn chính, như ghi món gần đây. Hiện cần 4 lần: Ghi → Bổ sung → chọn sản phẩm → Lưu. Kết quả [kiểm giao diện 03/12/2026](../audit-ui-2026-12-03.md) ghi nhận việc này vượt tiêu chí 3 lần chạm trong [nguyên tắc thiết kế](../design/README.md). Chủ dự án chọn cách A ngày 03/12/2026: nút ghi nhanh trên từng sản phẩm.

## Người dùng và tình huống

- Người uống bổ sung không theo lịch, hoặc uống ngoài giờ lịch: mở app, bấm Ghi → Bổ sung, chạm nút ghi nhanh cạnh sản phẩm là xong.
- Muốn đổi giờ hay số khẩu phần thì chạm vào dòng sản phẩm như hiện nay, hoặc chạm "Sửa" trên thông báo nhỏ sau khi ghi.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md.
- Không đổi engine, gói dữ liệu, lược đồ CSDL hay cách repository ghi lần uống. Ghi nhanh gọi đúng đường ghi của màn hiện nay (`SupplementDoseRepository.recordDose`), với các giá trị mặc định của màn.
- Giữ mọi bước an toàn hiện có:
  - chỉ còn hộp hết hạn thì hỏi trừ hay không trừ kho;
  - lần ghi làm vượt giới hạn an toàn thì mở bảng cảnh báo;
  - luôn có Hoàn tác.

## Nguồn

Không có số hay quy tắc dinh dưỡng mới. "Tối đa 3 lần chạm" là nguyên tắc thiết kế của app.

## Thiết kế kỹ thuật

### Màn chọn sản phẩm (`SupplementDoseScreen`, bước `choosing`)

- **Nút ghi nhanh:** mỗi dòng sản phẩm có thêm nút ghi nhanh ở bên phải, thay cho mũi tên. Chữ trên nút chốt ở bước thiết kế.
  - Chạm nút: ghi 1 khẩu phần vào giờ hiện tại của ngày đang xem, giống giá trị mặc định khi mở màn nhập. Từ 01/01/2027, sản phẩm đã nhập "Mỗi lần uống" thì ghi số viên đó ([so-vien-thuc-uong](so-vien-thuc-uong.md)).
  - Chạm phần còn lại của dòng: mở màn nhập giờ và số khẩu phần như hiện nay.
- **Sản phẩm không có nút:** sản phẩm không ra dòng chất nào (chưa có thành phần, hoặc thành phần chưa đủ chất, lượng, đơn vị). Lý do: `doseLinesFromIngredients` trả danh sách rỗng, nên lần ghi sẽ không đóng góp gì. Dòng vẫn chạm được để mở màn nhập như cũ.
- **Hết hàng:** sản phẩm không còn hộp nào vẫn có nút. Cách ghi giống màn nhập hiện nay. Thông báo sau khi ghi giữ nút "Thêm hộp" như hiện nay.
- **Lối "Ghi một lần"** (nhập từng chất) không đổi.

### ViewModel (`SupplementDoseViewModel`)

- Thêm `quickLog`: `Command1<DoseLogOutcome, ({int productId, ExpiredBoxChoice expired})>`.
  - Dựng dòng chất bằng `doseLinesFromIngredients(pack, ingredients, 1)`.
  - Ghi qua `recordDose`: giờ là ngày đang xem cộng giờ phút hiện tại, như `_at` khi ghi mới.
- Thêm `canQuickLog(productId)`: true khi sản phẩm ra ít nhất một dòng chất.
- **Chạm hai lần:** khi `quickLog` đang chạy thì mọi nút ghi nhanh tắt, nên không ghi trùng.
- Không đổi `save` và luồng của màn nhập.

### Luồng sau khi ghi (dùng lại luồng của `_save`)

1. **Kết quả là `DoseNeedsExpiredChoice`:** hiện cùng hộp thoại "hộp đã hết hạn".
   - Chọn trừ hoặc không trừ thì gọi lại `quickLog` với lựa chọn đó.
   - Đóng hộp thoại thì không ghi.
2. **Kết quả là `DoseLogged`:**
   - rung nhẹ, đóng màn, gọi `presentFoodFeedback` như màn nhập;
   - **có chất vượt mới:** mở bảng cảnh báo;
   - **không vượt:** thông báo nhỏ, có "Hoàn tác", "Sửa", và "Thêm hộp" khi hết hàng.
3. **"Sửa":**
   - mở màn Sửa lần uống (`AppRoutes.logSupplement`, `extra` là `DoseEntry` vừa ghi) qua `JournalDayRepository`;
   - đọc lần uống theo id trong ngày đã ghi, nếu không còn (đã hoàn tác) thì không làm gì;
   - dùng phần đọc lại đã có cho món nếu dùng chung được (`FoodLogFollowUp`, rà soát P1-1). Không giữ ViewModel đã hủy.
4. **Lỗi ghi:** thông báo "Chưa lưu được", ở lại màn chọn.

### Khác với màn nhập

Màn nhập báo trước khi lưu: khung hổ phách trên nút Lưu (alerts-improve-1, mục B). Ghi nhanh không có bước xem trước này. Nếu lần ghi làm vượt giới hạn thì bảng cảnh báo mở ngay sau khi ghi, kèm Hoàn tác, giống ghi món gần đây.

### Lỗi và biên

- Sản phẩm bị lưu trữ hoặc xóa khi đang ở màn chọn: danh sách cập nhật theo cache. Nếu `quickLog` không tìm thấy sản phẩm thì báo "Chưa lưu được".
- Ngày đang xem là ngày cũ: ghi vào ngày đó, như màn nhập.
- Chữ 200%: nút ghi nhanh không đẩy tên sản phẩm ra ngoài; không đủ chỗ thì nút xuống dưới tên. Vùng chạm 48 dp.

## Tiêu chí đạt

- [x] Từ Hôm nay: Ghi → Bổ sung → nút ghi nhanh là 3 lần chạm, nhật ký có thêm một lần uống: 1 khẩu phần, giờ hiện tại, đúng dòng chất như ghi qua màn nhập với giá trị mặc định.
- [x] Sản phẩm không ra dòng chất nào thì không có nút ghi nhanh; chạm dòng vẫn mở màn nhập.
- [x] Chỉ còn hộp hết hạn: hỏi; chọn trừ thì trừ hộp hết hạn, chọn không trừ thì không trừ; đóng hộp thoại thì không ghi.
- [x] Lần ghi làm vượt giới hạn: mở bảng cảnh báo, không có thông báo nhỏ; Hoàn tác xóa lần uống.
- [x] Không vượt: thông báo nhỏ có "Hoàn tác" và "Sửa". "Sửa" mở màn Sửa lần uống của đúng lần vừa ghi.
- [x] Chạm nút hai lần nhanh chỉ ghi một lần.
- [x] Lỗi ghi: thông báo "Chưa lưu được", không đóng màn.
- [x] Chữ 200%, màn 360 dp: không tràn, vùng chạm của nút ≥ 48 dp.

## Ngoài phạm vi

- Hiện sản phẩm dùng gần đây ngay trong bảng Ghi (cách B).
- Đổi thứ tự sản phẩm trong danh sách. Hiện xếp theo sản phẩm thêm gần nhất.
- Ghi nhanh cho "Ghi một lần" và cho lịch uống (lịch đã có "Đã uống").
- Chọn số khẩu phần khác 1 ngay trên dòng.
