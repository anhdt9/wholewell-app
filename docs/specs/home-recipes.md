# Đặc tả: Món nhà nấu ghép từ nguyên liệu

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/home-recipes.md](../design/home-recipes.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 5/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

Thư viện món có thực phẩm USDA (đã có tên tiếng Việt) và 34 công thức món Việt mẫu. Món người dùng tự tạo hiện chỉ nhập **theo nhãn** (số trên bao bì). Món nhà nấu thì khác mỗi nhà: canh chua của nhà này có cá lóc, cà chua, dứa, giá với lượng riêng. Đặc tả này cho người dùng **ghép một món từ nguyên liệu trong thư viện theo gam**, lưu lại, và ghi món đó theo phần ăn như món khác.

## Người dùng và tình huống

- **Bữa cơm gia đình:** người dùng tạo "Canh chua nhà mình" (cá lóc 300 g, cà chua 150 g, dứa 100 g, giá 100 g, dầu 10 g), nồi chia 4 phần, rồi ghi "1 phần" mỗi lần ăn.
- **Món sáng hay làm:** "Yến mạch sữa chuối" một phần, ghi mỗi sáng.
- **Đổi công thức:** bớt dầu trong canh, sửa món đã lưu; lần ghi cũ giữ số cũ.

## Ràng buộc

- **Không có số liệu mới.** Số của món là tổng số của nguyên liệu trong thư viện (USDA FoodData Central, CC0) theo gam, cùng các trường có sẵn (`source`, `form`, `ul_amount`, `added_sugar_known`). Không dùng dữ liệu Việt Nam, không thêm hệ số hao hụt khi nấu (nguồn không nói rõ thì không có quy tắc).
- **Món ghép luôn là "ước tính"** (như công thức mẫu `recipe:`), hiện nhãn ước tính ở mọi chỗ món hiện.
- **Không gợi ý món, không gợi ý thực đơn** (AGENTS.md); không chia sẻ công thức ra ngoài app.
- **Giới hạn an toàn đúng phạm vi:** dòng chất của món giữ nguyên `source`, `form` và lượng tính giới hạn của từng nguyên liệu, không gộp dạng khác nhau (ví dụ axit folic tăng cường và folate tự nhiên vẫn là hai dòng).
- **Chỉ dữ liệu trên máy**, nằm trong CSDL mã hóa, đi cùng sao lưu.

## Nguồn

- **Số liệu nguyên liệu:** thư viện món hiện có (USDA FoodData Central, FPED), không đổi.
- **Cách cộng:** cùng cách thư viện món đang dựng công thức mẫu (`tools/build_food_library.py`, mục "Công thức món Việt" trong [food-library.md](food-library.md)): cộng theo gam, đường bổ sung "đã biết" chỉ khi mọi nguyên liệu đã biết.

## Thiết kế kỹ thuật

- **Dữ liệu:** lược đồ CSDL tăng một phiên bản, hai bảng mới:
  - `home_recipes`: `id`, `name`, `servings REAL NOT NULL CHECK (servings > 0)` (nồi chia mấy phần), `created_at`, `updated_at`, `archived`.
  - `home_recipe_items`: `recipe_id` (xóa theo), `position`, `food_ref` (`usda:<id>` hoặc `recipe:<slug>`), `name_snapshot` (tên lúc thêm, để hiện khi thư viện không còn món đó), `grams REAL NOT NULL CHECK (grams > 0)`.
  - Lần ghi món dùng `foodRef = home:<id>`; dòng chất lưu sẵn lúc ghi như mọi món (không tính lại khi sửa công thức).
  - Sao lưu, khôi phục: hai bảng đi cùng tệp sao lưu.
- **Interface:**
  - **`HomeRecipeLines`** (mới, `app/lib/domain/`, hàm thuần): nhận các `FoodDetail` và gam của từng nguyên liệu, số phần, phần muốn ghi; trả `List<IntakeLine>` (cộng theo `nutrientId` + `source` + `form`, giữ lượng tính giới hạn) và `addedSugarKnown`.
  - **`HomeRecipeRepository`** (mới) + bản giả ở `app/testing/fakes/`.
  - **Ghi món:** món ghép hiện trong tìm kiếm của màn Ghi món (nhóm "Món nhà nấu" đứng đầu khi khớp), khẩu phần chọn theo "phần" hoặc "gam" (gam tính trên tổng gam nguyên liệu sống).
- **Luồng xử lý:**
  1. **Tạo:** Ghi món → "Tạo món nhà nấu". Nhập tên, thêm nguyên liệu bằng ô tìm thư viện, nhập gam (hoặc chọn khẩu phần của nguyên liệu, đổi ra gam), nhập "chia mấy phần".
  2. Màn tạo hiện trước số chính của **một phần** (năng lượng, đạm, béo, bột đường) để người dùng kiểm.
  3. **Lưu:** món vào danh sách "Món nhà nấu".
  4. **Ghi:** chọn món, chọn số phần hoặc gam, bữa, giờ; thẻ báo trước vượt giới hạn theo đặc tả [overlap-and-food-preview.md](overlap-and-food-preview.md); lưu như món thường.
  5. **Sửa** (menu ⋮ của dòng món ở Ghi món): đổi nguyên liệu, gam, số phần; lần ghi cũ giữ số cũ. **Bỏ lưu** (như món tự nhập): món ẩn khỏi tìm kiếm, lần ghi cũ giữ nguyên.
  6. **Ghi lại bữa** và **ghi nhiều món một bữa** (đã có) dùng được món nhà nấu như món thường.
- **Lỗi và biên:**
  - **Nguyên liệu không còn trong thư viện** (bản cập nhật bỏ mã USDA): món hiện "Có nguyên liệu không còn trong thư viện: {tên}", không cho ghi cho tới khi sửa.
  - **Nguyên liệu `niacinFortifiedUnseparated` hoặc `folateUnseparated`:** giữ cách tính thận trọng của thư viện như khi ghi riêng nguyên liệu đó.
  - **Thư viện cập nhật số:** lần ghi mới dùng số mới; lần ghi cũ giữ số cũ.
  - **Món một nguyên liệu:** cho phép.
  - **Giới hạn:** tối đa 40 nguyên liệu mỗi món; gam mỗi nguyên liệu tới 10.000 g; số phần tới 50.
  - **Trùng tên:** cho phép, như món tự tạo hiện nay (kiểm lại ở bước thiết kế).
  - **Nguyên liệu thiếu số năng lượng, đạm, béo, bột đường:** xem mục dưới.

### Nguyên liệu thiếu số (thêm 25/12/2026, sửa D10 của [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md))

USDA không ghi năng lượng cho 50 món (dầu ăn, hành lá, cải thảo… bản Foundation Foods). Cộng những số có rồi coi là đủ thì 100 g cơm với 10 g dầu đậu phộng ra đúng 129 kcal của cơm, thiếu 90 kcal của dầu.

- **Thư viện món** không cho tìm thấy món thiếu năng lượng; tên tiếng Việt chuyển sang bản có đủ số ([food-library.md](food-library.md), "Món USDA không có số năng lượng"). Người dùng chỉ còn gặp món thiếu số qua món nhà nấu, lần ghi đã lưu trước đó.
- **Món đủ số hay thiếu số**, xét riêng cho năng lượng, đạm, béo, bột đường (`mainFoodAmounts`; `FoodDetail.knows` cho món thư viện, `foodAmountKnown` cho lần ghi):
  - Có dòng thì đủ, số 0 cũng là đủ.
  - Không có dòng đạm, béo, bột đường: món có đủ năng lượng thì là 0 g (thư viện không ghi dòng 0 g, và USDA luôn có đủ ba chất khi có năng lượng; `build_food_library.py` dừng nếu không còn đúng). Món thiếu năng lượng thì là chưa rõ.
- **Món nhà nấu** giữ tổng đã biết. Có ít nhất một nguyên liệu chưa rõ một số thì số đó của món "chỉ là phần đã biết": `FoodNutrientPer100g.partial`, lưu vào cột `uncertain` có sẵn của `intake_lines` (không đổi lược đồ). Nhờ nằm ở dòng nên sửa khẩu phần, ghi lại món, ghi lại bữa, sao lưu đều giữ.
- **Màn hình** ghi "ít nhất" trước số đó. **Hôm nay** đếm món vào "chưa rõ hết năng lượng" và không đánh giá tỷ lệ đạm, béo, carb. **Tệp CSV** đếm vào hai cột món chưa rõ.
- **Không tự điền số thiếu** (vd. không lấy gam béo nhân 9): nguồn không ghi thì app nói chưa rõ.
- **Chất khác** (vitamin, khoáng, chất xơ) không đổi: thư viện không ghi dòng 0 nên không phân biệt được 0 với thiếu số.
- **Món nhà nấu đã lưu bằng bản cũ** của dầu, hành lá…: hiện "ít nhất". Muốn có đủ số thì xóa nguyên liệu đó rồi thêm lại, tên như cũ. App không tự đổi nguyên liệu. Lần ghi cũ giữ số cũ.

## Tiêu chí đạt

- [ ] Món 2 nguyên liệu (A 200 g, B 100 g), chia 2 phần: một phần có mỗi chất bằng (A × 2 + B × 1) / 2 theo số mỗi 100 g; khớp ca thử viết tay.
- [ ] Hai nguyên liệu cùng có folate, một tăng cường (`folic_acid`), một tự nhiên: món có hai dòng riêng; chỉ dòng axit folic tính vào giới hạn.
- [ ] Vitamin E tăng cường có `ul_amount` khác `amount`: lượng tính giới hạn của món là tổng `ul_amount`.
- [ ] Một nguyên liệu chưa rõ đường bổ sung: món "chưa rõ đường bổ sung".
- [ ] Ghi 1,5 phần: dòng chất bằng 1,5 lần một phần.
- [ ] Sửa công thức sau khi đã ghi: lần ghi cũ không đổi số.
- [ ] Nguyên liệu bị bỏ khỏi thư viện: không ghi được, có chữ báo.
- [ ] Món nhà nấu luôn có nhãn ước tính ở Ghi món, nhật ký, Chi tiết chất.
- [ ] Nâng lược đồ: CSDL cũ mở được; sao lưu rồi khôi phục giữ món nhà nấu.
- [ ] Tìm "canh" ra món nhà nấu tên "Canh chua nhà mình" (tìm không dấu như thư viện).
- [x] 100 g cơm `usda:2708403` và 10 g dầu đậu phộng: bản cũ `usda:1750348` ra "ít nhất 129 kcal", bản đủ số `usda:2710187` ra 219 kcal.
- [x] Món có nguyên liệu thiếu số: lưu rồi đọc lại, sửa số phần, ghi lại món, ghi lại bữa đều giữ "ít nhất"; Hôm nay và CSV đếm là món chưa rõ hết năng lượng.
- [x] Nguồn ghi rõ 0 (nước lọc 0 kcal, dầu ăn 0 g đạm) vẫn là đủ số.

## Ngoài phạm vi

- Hệ số hao hụt khi nấu, cân món sau khi nấu.
- Dùng món tự nhập theo nhãn làm nguyên liệu (câu hỏi 2, đã chốt).
- Chia sẻ, nhập công thức từ bên ngoài; ảnh món.
- Thêm tên tiếng Việt cho thực phẩm USDA (thư viện đã có `name_vi`, `aliases_vi`); bổ sung bí danh là việc riêng của thư viện món.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 11/12/2026, chốt theo đề xuất:

1. **Ghi theo gam:** tính trên tổng gam nguyên liệu sống.
2. **Nguyên liệu là món tự nhập theo nhãn:** chưa cho lần này.
3. **Tên gọi trong app:** "Món nhà nấu".
