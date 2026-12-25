# Đặc tả: Tên tiếng Việt cho thư viện món

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Duyệt: chủ dự án, 12/12/2026 (làm 600 món; tên chính và cách duyệt theo đề xuất)
Thiết kế UX: không cần (không đổi màn nào, chỉ đổi dữ liệu tên; xem mục "Thiết kế kỹ thuật")
Thứ tự MVP: việc tiếp theo sau mục 216 trong [status.md](../status.md); rà soát tính năng 11/12/2026, mục 1.1

## Mục tiêu

Người dùng gõ tên món, nguyên liệu bằng tiếng Việt (có dấu, không dấu, cách gọi Bắc hay Nam) và tìm thấy ngay. Hiện chỉ 90 trên 7.553 món có tên tiếng Việt. Món còn lại hiện tên tiếng Anh của USDA, nên gõ "rau muống", "cá basa", "thịt lợn" thường không ra hoặc ra món không liên quan. Món nhà nấu cũng cần việc này, vì nguyên liệu phải tìm được bằng tiếng Việt.

## Người dùng và tình huống

- Người dùng mở Ghi → Món ăn sau bữa, gõ "rau muong" hay "thịt lợn luộc", chọn món, chọn khẩu phần.
- Người dùng tạo món nhà nấu, tìm từng nguyên liệu ("sườn heo", "bí đao", "nước mắm").
- Người miền Bắc gõ "lạc", "dứa", "ngô"; người miền Nam gõ "đậu phộng", "thơm", "bắp": cả hai cùng ra một món.

## Ràng buộc

- **Số liệu không đổi:** chỉ thêm tên. Mọi con số vẫn từ USDA FoodData Central (CC0). Không dùng bảng thành phần thực phẩm Việt Nam (AGENTS.md: không dùng dữ liệu Việt Nam).
- **Tên là bản dịch tự viết**, không chép từ nguồn có bản quyền. Không cần nguồn cho từng tên, vì tên không phải con số hay quy tắc.
- **Không đoán món:** chỉ gán tên Việt khi món USDA đúng là loại đó (cùng loài, cùng phần, cùng trạng thái sống hay chín, có muối hay không). Món Việt không có bản tương ứng trong USDA (vd. rau ngót, rau đay, cá lóc nếu USDA không có) thì **không** gán vào món gần giống. Những món này ghi vào danh sách "chỉ có ở Việt Nam" (`tools/data/vn_only_foods.json`) để biết còn thiếu, người dùng dùng "Nhập theo nhãn" hoặc món nhà nấu.
- Gói thư viện vẫn đi kèm bản cài, không tải từ máy chủ.
- Không đổi lược đồ thư viện, không đổi engine, không đổi `journal_db`.

## Nguồn

- Số liệu: USDA FoodData Central, các bản đang dùng (Foundation 2026-10, SR Legacy 2018-04, FNDDS 2021-2023), không đổi.
- Tên tiếng Việt và tên gọi khác: agent tự viết, đối chiếu mô tả tiếng Anh của USDA (và tên khoa học khi USDA ghi) để chắc đúng loài, đúng trạng thái.

## Thiết kế kỹ thuật

### Dữ liệu

- Chuyển từ điển `COMMON_VI_NAMES` (83 mục, viết trong `tools/build_food_library.py`) ra tệp dữ liệu `tools/data/vi_food_names.json`. Mỗi mục:

  ```json
  { "fdcId": 168462, "usda": "Water spinach, raw", "group": "rau", "name": "Rau muống (sống)", "aliases": ["rau muong"] }
  ```

  - `usda`: mô tả USDA lúc dịch. Lúc build, script so với mô tả trong bản USDA đang dùng; lệch thì dừng build (bắt trường hợp đổi bản USDA làm `fdcId` chỉ sang món khác).
  - `group`: nhóm để rà và đếm (tinh bột, thịt, cá và hải sản, trứng sữa, đậu và hạt, rau, trái cây, gia vị và nước chấm, dầu mỡ, đồ uống, bánh kẹo).
  - `aliases`: tên gọi khác (Bắc/Nam, tên thường gọi), viết có dấu; script tự thêm bản không dấu vào `search_ascii` như hiện nay.
- Bảng `foods` giữ nguyên cột: `name_vi` lấy `name`, `aliases_vi` lấy các tên gọi khác nối bằng khoảng trắng, `name_en` giữ mô tả USDA. Món chưa dịch giữ như hiện nay (`name_vi` = mô tả tiếng Anh).
- `library_version` tăng, manifest (`sha256`, số món) sinh lại như mọi lần build thư viện.

### Chọn món nào để dịch (mục tiêu 600, ít nhất 500)

1. **Giữ và rà lại 83 mục hiện có.** Một số tên chưa khớp trạng thái USDA (vd. 170050 ghi "Cà chua chín (nấu)"), sửa cho đúng mô tả.
2. **Nguyên liệu người Việt hay mua**, mỗi loại lấy bản sống và bản chín hay dùng (luộc, hấp, chiên, nướng) nếu USDA có, theo nhóm:
   - Tinh bột: gạo, cơm, nếp, bún, phở, miến, mì, bánh mì, khoai, sắn, ngô.
   - Thịt: heo (nạc, ba chỉ, sườn, chân giò, gan, tim, xay), bò, gà (ức, đùi, cánh, lòng), vịt, dê nếu có.
   - Cá và hải sản: cá basa / cá tra, rô phi, thu, ngừ, hồi, nục / bạc má nếu có, tôm, cua, mực, nghêu, sò, hàu.
   - Trứng sữa: trứng gà, trứng vịt, trứng cút, sữa tươi, sữa chua, phô mai.
   - Đậu và hạt: đậu phụ, đậu xanh, đậu đen, đậu đỏ, đậu nành, lạc, vừng, hạt điều.
   - Rau và củ: rau muống, cải các loại, bắp cải, su hào, súp lơ, bí đao, bí đỏ, mướp, mướp đắng, cà tím, đậu cô ve, cà chua, dưa chuột, giá, hành, tỏi, gừng, sả, nấm các loại.
   - Trái cây: chuối, cam, quýt, bưởi, xoài, đu đủ, dứa, dưa hấu, thanh long, ổi, nhãn, vải, chôm chôm, mít, sầu riêng, măng cụt, táo, nho, lê, mận nếu USDA có.
   - Gia vị, nước chấm, dầu mỡ: nước mắm, xì dầu, dầu ăn, mỡ heo, đường, muối, bột ngọt, tương ớt.
   - Đồ uống: cà phê, trà, nước dừa, nước cam, sữa đậu nành, nước ngọt có ga, bia.
3. **Món ăn sẵn trong FNDDS có ở Việt Nam** (vd. bánh bao, chả giò, cơm chiên, mì xào) khi mô tả USDA đúng món; không gán món Mỹ "gần giống" cho món Việt.
4. Mỗi loại chỉ dịch các bản khác nhau rõ (sống/chín, có muối/không muối, có da/bỏ da); bỏ bản trùng lặp hay hiếm gặp ở Việt Nam (đồ đóng hộp kiểu Mỹ, món có nhãn hiệu).

### Quy ước viết tên

- Tên chính ngắn, tên loại trước, trạng thái trong ngoặc: "Thịt heo ba chỉ (sống)", "Cá rô phi (hấp)", "Cơm gạo tẻ (nấu không muối)".
- Trạng thái dùng một bộ chữ cố định: sống, luộc, hấp, chiên, nướng, xào, nấu chín, đóng hộp, sấy khô, có muối, không muối.
- Tên gọi miền khác đưa vào `aliases`, không ghép vào tên chính, trừ khi tên chính dễ hiểu lầm (xem "Câu hỏi còn mở").
- Không thêm nhãn hiệu, không thêm lời khuyên hay đánh giá ("tốt cho tim mạch"…).

### Kiểm tra

- `tools/check_food_library.py` (chạy trong CI) kiểm thêm:
  - mỗi `fdcId` trong `vi_food_names.json` có trong thư viện, mô tả USDA khớp `usda`;
  - không hai món tìm được trùng tên Việt (kể cả sau khi bỏ dấu). Món không có số năng lượng không tìm được, giữ tên cho món đã lưu, và phải có bản đủ số cùng tên (25/12/2026, [food-library.md](food-library.md));
  - tên chính và tên gọi khác không rỗng, không chứa chữ tiếng Anh thừa;
  - số món có tên Việt ≥ 500.
- `tools/check_vietnamese_foods.py` mở rộng danh sách truy vấn tiếng Việt (khoảng 200, có dấu và không dấu, cả tên Bắc và Nam). Mỗi truy vấn kèm `fdcId` mong đợi, phải nằm trong 5 kết quả đầu với cùng cách xếp hạng của app (`bm25` như `sqlite_repository.dart`). Thời gian truy vấn trung bình giữ dưới 20 ms như hiện nay.
- Test của `packages/food_library` (chạy trên thư viện thật): vài truy vấn đại diện ("rau muong", "thịt lợn", "đậu phộng" ra cùng món với "lạc").

### Luồng xử lý

Không đổi. App đã hiện `name_vi` làm tên chính và `name_en` làm dòng phụ khi hai tên khác nhau (Ghi món, chọn nguyên liệu món nhà nấu, màn khẩu phần). Tìm kiếm đã khớp `name_vi`, `aliases_vi`, `search_ascii` (không dấu), `name_en`.

### Lỗi và biên

- Lần ghi cũ lưu tên (`food_entries.name`) và dòng chất lúc ghi, nên đổi tên trong thư viện không làm đổi số hay tên của lần ghi cũ (vẫn hiện tên tiếng Anh). Lần ghi mới, "Ghi lại bữa" và "Món bạn đã lưu" lấy tên mới khi đọc từ thư viện; kiểm lại khi code.
- Món nhà nấu lưu "tên lúc thêm" của nguyên liệu, nên nguyên liệu đã thêm giữ tên cũ (tiếng Anh) tới khi người dùng sửa món.
- Đổi bản USDA sau này: `fdcId` lệch mô tả thì build dừng, người làm phải rà lại mục đó.

## Tiêu chí đạt

- [ ] Ít nhất 500 món có tên tiếng Việt (mục tiêu 600), phủ đủ 11 nhóm trên.
- [ ] 83 mục cũ đã rà, tên khớp trạng thái trong mô tả USDA.
- [ ] Mọi mục trong `vi_food_names.json` khớp `fdcId` và mô tả USDA của bản đang dùng; CI dừng nếu lệch.
- [ ] Không hai món tìm được trùng tên Việt.
- [ ] Khoảng 200 truy vấn tiếng Việt (có dấu, không dấu, Bắc và Nam) đều có món mong đợi trong 5 kết quả đầu.
- [ ] Truy vấn trung bình dưới 20 ms trên thư viện mới (đo như `check_vietnamese_foods.py` hiện nay).
- [ ] Số liệu chất của mọi món không đổi so với thư viện trước (so `food_nutrients_per_100g` hai bản: chỉ khác bảng `foods`, `foods_fts`, `meta`).
- [ ] `vn_only_foods.json` cập nhật các món Việt không có bản USDA tương ứng.

## Ngoài phạm vi

- Dịch toàn bộ 7.553 món.
- Thêm món Việt tự soạn từ nguyên liệu (công thức mới trong `vn_recipes.json`); làm sau, khi đã tìm được nguyên liệu bằng tiếng Việt.
- Thêm món không có trong USDA, thêm số liệu mới.
- Đổi cách xếp hạng tìm kiếm hay giao diện Ghi món. Nếu kiểm ở trên cho thấy cần đổi xếp hạng, ghi lại và đề xuất riêng.
- Dịch nhãn khẩu phần (đã có tiếng Việt).

## Đã chốt (12/12/2026)

1. **Tên chính:** cách gọi phổ biến trên bao bì và ở siêu thị; tên miền còn lại vào tên gọi khác. Ghép trong ngoặc chỉ khi tên chính dễ hiểu lầm.
2. **Duyệt danh sách:** chủ dự án chấm mẫu khoảng 50 dòng ngẫu nhiên (agent xuất kèm bảng đầy đủ theo nhóm) rồi duyệt PR.
3. **Số lượng:** làm 600 món trong lần này.
