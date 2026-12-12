# Đặc tả: Chỉnh món Việt mẫu thành Món nhà nấu, nhân bản Món nhà nấu

Trạng thái: Đã duyệt (chủ dự án 12/12/2026)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/home-recipe-from-template.md](../design/home-recipe-from-template.md)
Thứ tự MVP: việc thêm, chủ dự án chọn 12/12/2026 từ đề xuất mở rộng (mục A3.1, gộp nút nhân bản của A2.2); mở rộng [home-recipes](home-recipes.md).

## Mục tiêu

Thư viện có 34 món Việt mẫu (phở bò, bún chả, cơm tấm…) với công thức cố định. Bát phở nhà mỗi người khác nhau: nhiều thịt hơn, ít bánh hơn. Người dùng chép công thức mẫu sang Món nhà nấu, sửa gam rồi lưu, không phải thêm lại từng nguyên liệu. Món nhà nấu đã lưu cũng nhân bản được để làm biến thể (canh chua cá lóc → canh chua cá basa).

## Người dùng và tình huống

- Ghi bữa sáng: chọn "Phở bò", thấy bát nhà mình nhiều thịt hơn. Chạm "Chỉnh nguyên liệu cho nhà mình", tăng thịt bò từ 75 g lên 120 g, lưu "Phở bò nhà mình", từ đó ghi món này.
- Đã có "Canh chua nhà mình", muốn thêm bản nấu với cá khác: nhân bản, đổi nguyên liệu cá, lưu thành món mới.

## Ràng buộc

- **Không có số liệu mới.** Công thức mẫu (nguyên liệu USDA và gam) đã có trong `tools/data/vn_recipes.json`, đang dùng để dựng số của món mẫu. Món nhà nấu tính như hiện nay ([home-recipes](home-recipes.md)): cộng theo gam nguyên liệu sống, luôn là "ước tính".
- Không gợi ý món, không gợi ý chỉnh công thức; app chỉ chép, người dùng tự sửa.
- Món gốc (món mẫu, món nhà nấu được nhân bản) và các lần ghi cũ không đổi.
- Không đổi CSDL nhật ký, engine, gói dữ liệu.

## Nguồn

- Công thức mẫu: `tools/data/vn_recipes.json` (đã có, mục "Công thức món Việt" trong [food-library.md](food-library.md)); số nguyên liệu: USDA FoodData Central (CC0). Không thêm nguồn.
- Cả 34 món: tổng gam nguyên liệu bằng đúng khẩu phần mặc định của món (vd. phở bò 6 nguyên liệu, 550 g = "Bát vừa"), nên chép sang với "chia 1 phần" thì một phần bằng khẩu phần mặc định.

## Thiết kế kỹ thuật

- **Thư viện món (`tools/build_food_library.py`, `packages/food_library`):**
  - Bảng mới `recipe_ingredients (food_id TEXT NOT NULL, position INTEGER NOT NULL, ingredient_id TEXT NOT NULL, grams REAL NOT NULL, PRIMARY KEY (food_id, position))`, ghi từ `vn_recipes.json` (171 dòng cho 34 món). `ingredient_id` dạng `usda:<fdcId>`.
  - Phiên bản thư viện mới. Bảng món, khẩu phần, chất giữ nguyên so với bản trước (so từng dòng).
  - `check_food_library.py` kiểm: mỗi món `recipe:` có ít nhất một dòng; mỗi `ingredient_id` có trong `foods`; tổng gam bằng khẩu phần mặc định; số mỗi 100 g tính lại từ bảng này khớp `food_nutrients_per_100g` của món mẫu (trong sai số làm tròn).
  - Thư viện thiếu bảng thì mở báo lỗi toàn vẹn, như khi thiếu `foods_fts_vi`.
  - `FoodLibraryRepository.recipeIngredients(String foodRef)` trả danh sách (mã nguyên liệu, tên tiếng Việt, gam) theo thứ tự; món không phải `recipe:` trả rỗng. Bản giả `FakeFoodLibraryRepository` thêm cùng hàm.
- **App:**
  - `HomeRecipeViewModel` thêm cách mở "tạo từ bản có sẵn": tên, số phần, danh sách nguyên liệu điền sẵn; màn ở chế độ Tạo (tiêu đề "Tạo món nhà nấu"). Lưu tạo một món mới, không sửa món gốc.
  - `AddFoodViewModel` dựng bản có sẵn từ món mẫu (đọc `recipeIngredients`) hoặc từ món nhà nấu (nguyên liệu đã lưu).
- **Luồng xử lý:**
  1. **Từ món mẫu:** Ghi món → chọn món mẫu → màn Chọn khẩu phần có dòng "Chỉnh nguyên liệu cho nhà mình" (chỉ món `recipe:`). Chạm thì đóng màn khẩu phần (không ghi), mở Tạo món nhà nấu điền sẵn: tên "{tên món mẫu} nhà mình", nguyên liệu và gam như món mẫu, chia 1 phần.
  2. **Nhân bản:** ⋮ của dòng món nhà nấu ở Ghi món → "Nhân bản" → Tạo món nhà nấu điền sẵn: tên "{tên} (bản sao)", nguyên liệu, gam, số phần như món gốc.
  3. Người dùng sửa rồi Lưu: như tạo mới hiện nay, lưu xong mở màn ghi món vừa tạo. Đóng không lưu: không tạo gì (hỏi bỏ thay đổi như hiện nay chỉ khi đã sửa so với bản điền sẵn).
- **Lỗi và biên:**
  - Đọc nguyên liệu lỗi: báo "Chưa đọc được món này" (chuỗi có sẵn), không mở màn tạo.
  - Nhân bản món có nguyên liệu không còn trong thư viện: vẫn chép đủ; màn tạo hiện nguyên liệu đó như màn Sửa món đang hiện, Lưu chỉ được khi đã bỏ nguyên liệu đó (cách hiện tại).
  - Trùng tên với món đã có: cho phép, như hiện nay.

## Tiêu chí đạt

- [ ] Thư viện mới: 34 món mẫu, 171 dòng nguyên liệu; mỗi món tổng gam bằng khẩu phần mặc định; số tính lại khớp số món mẫu; bảng món, khẩu phần, chất giống bản trước.
- [ ] Thư viện thiếu `recipe_ingredients`: mở báo lỗi toàn vẹn.
- [ ] `recipeIngredients('recipe:pho-bo')` trả 6 nguyên liệu đúng thứ tự và gam; `recipeIngredients('usda:…')` trả rỗng.
- [ ] Chọn Phở bò → "Chỉnh nguyên liệu cho nhà mình" → màn Tạo có tên "Phở bò nhà mình", 6 nguyên liệu, chia 1 phần; không ghi gì vào nhật ký.
- [ ] Lưu ngay không sửa: một phần của món mới có năng lượng, đạm, béo, bột đường và từng chất bằng món mẫu "Bát vừa" (trong sai số làm tròn); nhãn ước tính.
- [ ] Đóng màn Tạo không sửa: không hỏi, không có món mới. Đã sửa: hỏi bỏ thay đổi.
- [ ] Món USDA thường, món tự nhập theo nhãn, món nhà nấu: màn Chọn khẩu phần không có dòng chỉnh.
- [ ] Nhân bản "Canh chua nhà mình" (4 phần): màn Tạo có tên "Canh chua nhà mình (bản sao)", cùng nguyên liệu, gam, 4 phần; lưu ra món mới, món gốc và lần ghi cũ không đổi.
- [ ] Nhân bản món có nguyên liệu không còn trong thư viện: nguyên liệu đó hiện như màn Sửa món, chưa bỏ thì không lưu được.

## Ngoài phạm vi

- Thêm món mẫu mới (từ 34 lên nhiều hơn).
- Cân cả nồi sau khi nấu, đổi thứ tự nguyên liệu, mẫu bữa hay ăn.
- Nguyên liệu là món tự nhập theo nhãn.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 12/12/2026: tên điền sẵn "{tên món mẫu} nhà mình" (vd. "Phở bò nhà mình"), để không trùng với món mẫu trong kết quả tìm; người dùng sửa được.
