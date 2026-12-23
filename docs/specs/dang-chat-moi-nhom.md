# Đặc tả: Dòng dạng chất ở mọi dòng chất của Hôm nay

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dang-chat-moi-nhom.md](../design/dang-chat-moi-nhom.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm sau [đặc tả dạng chất](dang-chat-hap-thu.md) (mục 317), chủ dự án chọn 23/12/2026 ("1, 3" sau đề xuất mở rộng dòng dạng ra nhóm một chất).

## Mục tiêu

Hiện nay chỉ nhóm "Vitamin tổng hợp" ở Hôm nay có dòng dạng thụt vào dưới từng chất. Lần này thêm dòng dạng cho **mọi dòng chất có lượng từ viên bổ sung**: Magie, Canxi, Vitamin D3, Vitamin C, Kẽm, nhóm chất của kho (Sắt, Selen, Iốt…), dòng ALA của Omega-3 và các dòng trong "Các chất khác". Người dùng thấy ngay viên mình đã uống ghi dạng gì (vd. "Magnesium Glycinate 200 mg", "Cholecalciferol 1000 IU") mà không phải mở Chi tiết chất.

Giữ nguyên cách hiện, cách gộp, cách làm nổi bật của đặc tả dạng chất. Chỉ mở rộng **chỗ hiện**.

## Người dùng và tình huống

- Người uống một viên magie glycinat 200 mg buổi sáng. Mở Hôm nay: dưới dòng "Magie" (thanh tiến độ) có dòng thụt vào "Magnesium Glycinate 200 mg", chữ phụ.
- Người uống canxi của hai sản phẩm (carbonat và citrat). Dòng "Canxi" có hai dòng dạng, lượng lớn trước. Chạm dòng thì nhóm mở ra hai hàng nguồn như hiện nay.
- Người uống vitamin D3 trong viên dầu cá: dòng "Vitamin D3" có "Cholecalciferol 1000 IU" (hay "mcg", theo đơn vị người dùng chọn).
- Hôm chỉ ăn, chưa uống gì, hay nhãn không ghi dạng ("Magnesium 200 mg"): các dòng giữ đúng như hiện nay.
- Không có tên nào được làm nổi bật ở các nhóm này: danh sách làm nổi bật chỉ có vitamin nhóm B (ngoại lệ đã chốt). Dòng dạng chỉ là chữ trên nhãn.

## Ràng buộc

- Mọi ràng buộc của [đặc tả dạng chất](dang-chat-hap-thu.md) giữ nguyên: chỉ ghi chữ dạng trên nhãn, không câu so sánh, không lời khuyên, không chữ "tốt", "kém", "nên". Câu so sánh của NIH ODS (vd. magie citrat và oxid) vẫn **chỉ ở Chi tiết chất**, không cạnh dòng dạng.
- Không đổi gói dữ liệu, engine, CSDL, cách tính lượng, mức khuyến nghị, giới hạn an toàn. Không thêm nguồn.
- Không thêm chất vào danh sách làm nổi bật.
- Thanh tiến độ, số, màu cảnh báo, nhãn "Vượt", cách gập mở nhóm không đổi.

## Nguồn

Không có số hay quy tắc mới. Chữ dạng lấy nguyên từ nhãn người dùng đã xác nhận (OCR hay NIH DSLD), đã lưu ở mỗi dòng lần uống (`labelForm`).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi. Dùng lại `formLinesFor` (`app/lib/domain/form_highlight.dart`) cho mọi chất.
- **`buildNutrientGroups`** (`app/lib/domain/nutrient_groups.dart`):
  - `SingleNutrientGroupView` thêm trường `formLines` (danh sách `FormLine`), tính bằng `formLinesFor` từ lần uống trong ngày; chế độ 7 ngày thì từ `doses7`, chia cho `loggedDays`, như nhóm "Vitamin tổng hợp".
  - `MultiNutrientGroupView.formLines` tính cho mọi nhóm nhiều dòng, không chỉ `multivitaminGroupId` (Omega-3 có dòng ALA). Dòng EPA + DHA không có dòng dạng (là dòng tên tự do, không có thanh).
  - "Các chất khác" (`others`): mỗi chất kèm dòng dạng. Thêm `NutrientGroupsView.otherFormLines` (theo id chất).
  - Bỏ hằng `multivitaminGroupId` nếu không còn chỗ dùng.
- **Hôm nay** (`app/lib/ui/today/widgets/nutrient_group_list.dart`): `NutrientRow` đã nhận `formLines`; truyền vào cho dòng của nhóm một chất, dòng trong nhóm nhiều dòng và dòng của "Các chất khác". Bố cục, tối đa 3 dòng rồi "+n dạng khác", trợ năng ("Dạng trên nhãn: …") như đã có.
- **Nhóm một chất mở ra** (từ hai nguồn): dòng dạng vẫn nằm dưới thanh của dòng chất (thuộc dòng, không đổi khi mở hay đóng). Hàng nguồn bên dưới giữ như hiện nay: tên sản phẩm, dạng có tên tiếng Việt trong gói (vd. "canxi carbonat") hay "Chưa rõ dạng", lượng. Xem Câu hỏi còn mở 1.
- **Bỏ mảnh chỉ là tên chất:** hàm bỏ mảnh tên chất (`_bareVitaminName`) thêm tên khoáng chất đứng một mình: "Magnesium", "Calcium", "Zinc", "Iron", "Selenium", "Iodine", "Copper", "Manganese", "Chromium", "Potassium", "Molybdenum", "Phosphorus" (DSLD có khoảng 70 dòng ghi tên khoáng chất trong trường dạng, vd. "Chromium"). "Vitamin D3", "D3", "Vitamin K2" vẫn giữ vì là dạng.
- **Lỗi và biên:**
  - Chữ dạng là nguồn nguyên liệu hay tên thương mại (vd. "Lanolin", "Lichen", "Kelp" ở vitamin D3 và iốt): hiện đúng như nhãn, như nhóm "Vitamin tổng hợp" đã làm (vd. "Quatrefolic"). App không thêm hay bớt chữ, không gắn với nhãn hàng.
  - Một dòng nhãn ghi nhiều dạng chung một lượng ("Magnesium Citrate, Magnesium Oxide 200 mg"): một dòng, các tên nối " · ", lượng chung ở cuối, không tự chia.
  - Canxi từ hợp chất (vd. "Calcium Ascorbate" trong viên vitamin C) đã tính vào dòng Canxi: dòng dạng của Canxi có "Calcium Ascorbate" với lượng canxi nguyên tố, cùng số với hàng nguồn và Chi tiết chất.
  - Lịch chưa đánh dấu đã uống không tính.

## Tiêu chí đạt

- [ ] Ghi uống một khẩu phần viên "Magnesium (as Magnesium Glycinate) 200 mg": dòng "Magie" có dòng thụt vào "Magnesium Glycinate 200 mg", không tên nào nổi bật. Hai khẩu phần thì "400 mg".
- [ ] Hai sản phẩm canxi (carbonat 500 mg, citrat 200 mg): dòng "Canxi" có hai dòng dạng, carbonat trước; chạm dòng mở hai hàng nguồn như hiện nay, dòng dạng không đổi khi mở.
- [ ] Vitamin D3 "Cholecalciferol" 25 mcg: dòng dạng ghi "Cholecalciferol 1000 IU" khi chọn IU, "25 mcg" khi chọn mcg.
- [ ] Nhóm của kho (vd. Sắt "Ferrous Bisglycinate Chelate"), dòng ALA của Omega-3 và một dòng trong "Các chất khác" đều có dòng dạng.
- [ ] Dòng EPA + DHA và dòng của "Không có mức khuyến nghị" không có dòng dạng.
- [ ] Mảnh chỉ là tên khoáng chất ("Magnesium", "Chromium") bỏ; "Vitamin D3", "D3" giữ.
- [ ] Chế độ 7 ngày: lượng của dòng dạng là trung bình theo số ngày có ghi, như nhóm "Vitamin tổng hợp".
- [ ] Chưa uống gì, chỉ ăn, hay nhãn không ghi dạng: các dòng giữ như hiện nay (golden test của Hôm nay không đổi).
- [ ] Trợ năng dòng "Magie" đọc "…. Dạng trên nhãn: Magnesium Glycinate, 200 mg"; `pumpApp` qua kiểm trợ năng ở Hôm nay; chữ 200% không tràn.
- [ ] Bộ lọc "Có bổ sung", "Dưới mức khuyến nghị", "Vượt giới hạn an toàn" lọc như cũ; dòng dạng đi theo dòng chất.

## Ngoài phạm vi

- Thêm dạng vào danh sách làm nổi bật (khoáng chất, vitamin D, C…): danh sách là ngoại lệ đã chốt chỉ cho vitamin nhóm B.
- Câu so sánh dạng cạnh dòng dạng ở Hôm nay.
- Dòng dạng ở Chi tiết sản phẩm, thông báo, widget.
- Đổi hàng nguồn của nhóm một chất (xem Câu hỏi còn mở 1).

## Câu hỏi còn mở

1. **Nhóm một chất đang mở có cả dòng dạng (dưới thanh) và hàng nguồn (tên sản phẩm, dạng tiếng Việt):** dạng hiện hai lần khi mở. Đề xuất **giữ cả hai** (dòng dạng là chữ nhãn kèm lượng theo dạng; hàng nguồn là theo sản phẩm). Cách khác: khi nhóm đang mở thì ẩn dòng dạng dưới thanh.
2. **Giới hạn 3 dòng:** giữ 3 dòng rồi "+n dạng khác" như nhóm "Vitamin tổng hợp" (đề xuất), hay nhóm một chất chỉ 2 dòng cho màn đỡ dài.
