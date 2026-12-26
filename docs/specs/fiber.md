# Đặc tả: Chất xơ

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/fiber.md](../design/fiber.md)
Thứ tự MVP: mục 76 trong docs/status.md

## Mục tiêu

Người dùng thấy lượng chất xơ trong ngày so với mức khuyến nghị, gồm cả chất xơ từ thực phẩm bổ sung (bột psyllium, inulin, viên chất xơ…). Chủ dự án yêu cầu ngày 01/12/2026.

## Người dùng và tình huống

- Người ăn uống bình thường muốn biết mình ăn đủ chất xơ chưa.
- Người uống bột chất xơ muốn lượng đó được tính vào tổng trong ngày.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay lược đồ CSDL.
- Gói dữ liệu đã có mức khuyến nghị chất xơ: loại AI, hiện là "ước tính", ví dụ nam 19–50 tuổi 38 g/ngày ([tools/build_pack.py](../../tools/build_pack.py)). NASEM không đặt giới hạn an toàn cho chất xơ, nên app không có cảnh báo nào cho chất xơ.
- Thư viện món đã có chất xơ từ USDA (mã 1079). Engine đã tính trạng thái chất xơ trong báo cáo ngày.
- Chỉ dùng chuẩn đã có (AI của NASEM). Không thêm lời khuyên chất xơ nào khác như "ăn nhiều rau" hay mức theo kcal.

## Nguồn

- Mức khuyến nghị chất xơ: NASEM, DRI cho năng lượng và đa lượng, đã có trong gói kèm link và ô đối chiếu (`verify_pack.py`: fiber m51_70 = 30, f51_70 = 21).
- Số liệu chất xơ của món: USDA FoodData Central (CC0).
- Chất xơ trên nhãn bổ sung: dòng "Dietary Fiber" theo 21 CFR 101.36; NIH DSLD (CC0).

## Hiện trạng (tại sao chất xơ "mất")

| Chỗ | Hiện nay |
|---|---|
| Danh sách vi chất ở tab Hôm nay | Bỏ cả nhóm đa lượng, nên chất xơ không hiện ở đâu |
| Đọc nhãn bổ sung (quét, DSLD, AI trên máy) | Không có mẫu chữ cho "fiber", nên dòng "Dietary Fiber 5 g" bị bỏ qua |
| Sửa thành phần bổ sung, ghi một lần uống | Ô chọn chất bỏ nhóm đa lượng, nên không chọn được chất xơ |
| Nhập nhãn dinh dưỡng thực phẩm | Không có ô chất xơ, và ô "thêm chất khác" cũng bỏ nhóm đa lượng |
| Xem trước khẩu phần món | Chỉ hiện đạm, béo, carb, đường |

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ.
  - Chất xơ từ bổ sung lưu như một thành phần thường (`nutrientId: 'fiber'`, đơn vị nhãn g hoặc mg) và đổi đơn vị theo đường chung của `UnitConverter`: đơn vị chuẩn trong gói là g, dạng nguyên tố.
  - Chất xơ từ nhãn thực phẩm lưu là một dòng `CustomFoodLine` như đạm, béo, carb.
- **Interface:** không có interface mới. Chuỗi ARB mới:
  - `labelFiber` "Chất xơ (g)";
  - `previewFiber` "Chất xơ: {grams} g".
- **Luồng xử lý:**
  1. **Tab Hôm nay** (`today_screen.dart`): dưới thẻ danh sách vitamin và khoáng chất là một thẻ riêng cho chất xơ. **Từ 07/12/2026 (chủ dự án chọn):** chất xơ là **dòng cuối của bảng đạm, béo, carb** trong thẻ Năng lượng và đa lượng (vì là một phần của carb), cùng cột: tên (không ô màu, vì không nằm trong thanh "Năng lượng đến từ", mà là ô rỗng viền mảnh cùng cỡ để bốn tên thẳng lề trái; khoảng cách cột 12 dp để ở 360 dp mỗi dòng vẫn một hàng), số gam trong ngày, "≥ {mức} g" ở cột Khuyến nghị, trạng thái ✓ "Đủ" hoặc ↓ "Thấp hơn"; dưới bảng một dòng "Chất xơ tính theo gam, so với mức ước tính." Chữ lớn: "Mức ước tính từ {mức} g · trạng thái". Chạm dòng mở Chi tiết chất. Chỉ hiện khi bảng hiện (có món và đủ số đạm, béo, carb); không theo bộ lọc vi chất. **Từ 26/12/2026:** ngày chưa ghi món mà đã uống bổ sung có chất xơ thì dòng này vẫn hiện, dưới câu "Chưa ghi bữa ăn nào".
     - Thẻ dùng lại `_NutrientRow`: thanh hai màu thực phẩm/bổ sung, "ước tính", chạm mở Chi tiết chất.
     - Bộ lọc của danh sách không áp lên thẻ này.
     - Thẻ ẩn khi không có mức khuyến nghị cho hồ sơ.
     - Thẻ hiện ở mọi ngày.
  2. **Đọc nhãn bổ sung** (`supplement_label_parser.dart`):
     - thêm mẫu `('fiber', ['dietary fiber', 'total fiber', 'soluble fiber', 'insoluble fiber', 'fiber', 'fibre', 'chất xơ'])`;
     - nếu nhãn có cả dòng tổng ("Dietary Fiber") và dòng con ("Soluble Fiber"), chỉ lấy dòng tổng, để không cộng hai lần;
     - DSLD và gợi ý của AI trên máy đi qua cùng bộ đọc này, nên tự có chất xơ.
  3. **Ô chọn chất:** cho thêm chất xơ (vẫn bỏ các chất đa lượng khác) ở `edit_ingredient_sheet.dart` và `supplement_dose_view_model.dart`. Đơn vị chọn được là g và mg, đã có sẵn cho chất có đơn vị chuẩn g.
  4. **Nhãn dinh dưỡng thực phẩm** (`label_food_screen.dart`, `label_food_builder.dart`):
     - thêm ô "Chất xơ (g)" ngay dưới "Carb", theo thứ tự trên nhãn Nutrition Facts;
     - `LabelFoodDraft.fiberG`, thêm `fiber` vào danh sách đa lượng của builder và vào phần cộng xem trước.
  5. **Xem trước khẩu phần** (`food_portion_screen.dart`, `FoodPortionPreview`): thêm dòng "Chất xơ: {g} g" dưới dòng đạm, béo, carb khi lượng > 0.
- **Lỗi và biên:**
  - Không có giới hạn an toàn, nên chất xơ không vào bộ lọc "Vượt giới hạn an toàn" hay thẻ vượt giới hạn.
  - Bộ nhắc nhầm đơn vị hiện bỏ nhóm đa lượng. Chất xơ từ bổ sung đi qua kiểm "gấp 10 lần mức khuyến nghị" như chất không có UL, nên "5000 g" sẽ bị nhắc.
  - Món thư viện có chất xơ bằng 0 vẫn tính là 0, như hiện nay.

## Tiêu chí đạt

- [ ] Tab Hôm nay: thẻ chất xơ nằm dưới thẻ vitamin và khoáng chất (từ 07/12/2026: trong thẻ Năng lượng, dưới đạm, béo, carb). Thẻ có tên "Chất xơ", lượng/mức "… g" và "ước tính", chạm mở Chi tiết chất xơ. Đổi bộ lọc danh sách không làm thẻ này ẩn (test màn).
- [ ] Ghi món có 10 g chất xơ và uống bổ sung 5 g chất xơ: thẻ hiện tổng 15 g, thanh có cả phần thực phẩm và phần bổ sung (test màn).
- [ ] Chỉ uống bột chất xơ 5 g, chưa ghi món: thẻ Năng lượng có câu "Chưa ghi bữa ăn nào hôm nay." và dòng chất xơ 5 g, không có đạm, béo, carb (test màn).
- [ ] Bộ đọc nhãn: "Dietary Fiber 5 g" thành chất xơ 5 g. Nhãn có "Dietary Fiber 6 g" và "Soluble Fiber 4 g" chỉ cho một dòng chất xơ 6 g. "Chất xơ 3 g" thành chất xơ 3 g (test đơn vị).
- [ ] DSLD: sản phẩm có fact "Dietary Fiber 5 g" thành thành phần chất xơ 5 g (test đơn vị).
- [ ] Ô chọn chất khi sửa thành phần có "Chất xơ", không có đạm, béo hay carb (test màn).
- [ ] Nhãn thực phẩm: nhập Chất xơ 4 g (khẩu phần nhãn 100 g, dùng 50 g) thì ghi 2 g chất xơ, và xem trước có "Chất xơ: 2 g" (test).
- [ ] Engine, gói dữ liệu, fixtures không đổi.

## Ngoài phạm vi

- Tính chất xơ từ tên thành phần không ghi lượng chất xơ (vd. "Psyllium husk 5 g" là lượng vỏ hạt, không phải lượng chất xơ).
- Mục tiêu chất xơ theo kcal (14 g/1000 kcal) hay lời khuyên ăn uống.
- Hiện chất xơ ở tab Nhật ký.
