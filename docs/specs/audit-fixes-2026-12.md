# Đặc tả: Sửa các lỗi của đợt kiểm toán 02/12/2026

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/audit-fixes-2026-12.md](../design/audit-fixes-2026-12.md)
Thứ tự MVP: mục 87 trong docs/status.md
Báo cáo gốc: [docs/audit-2026-12-02.md](../audit-2026-12-02.md) (agent đã đối chiếu với `main` ở `16a1112`: mọi mục đúng, trừ mục nhắc giờ đã sửa ở PR #116)

## Mục tiêu

Sửa mọi lỗi kiểm toán còn mở trước khi thử với người ngoài: **0 vi phạm UL, 0 lỗi đơn vị** trên mọi đường nhập thật (OCR, AI nhãn, DSLD, Ghi một lần, nhãn món, thư viện món), không mất nhật ký khi bị ngắt lúc nâng lược đồ hay khôi phục, không xóa nhầm bản sao lưu Drive của tài khoản khác.

## Ràng buộc

- Quy tắc trong AGENTS.md: chỉ chuẩn Mỹ, nguồn kiểm được; dạng chưa rõ thì tính giới hạn theo cách thận trọng nhất; engine quyết định mọi số; số liệu chỉ sửa trong `tools/`.
- Mỗi phần là **một PR riêng**, làm lần lượt (một PR mở một lúc), thứ tự A → E. Mỗi lỗi có ít nhất một test đi qua **đường nhập thật** (từ chữ nhãn hoặc dữ liệu đóng gói tới dòng nhật ký / lượng tính giới hạn), không chỉ test engine.

## Nguồn

- Vitamin A chỉ tính retinol vào UL; vitamin E UL theo dạng; folate UL chỉ axit folic: NASEM (đã có trong gói, không thêm số).
- Đường bổ sung của nguyên liệu: USDA FPED (đã dùng). Không thêm hệ số mới.
- Hệ số đổi IU, DFE, NE, RAE: FDA (đã có).
- Phần E (bằng chứng nguồn): trang NASEM EER 2023, NASEM AMDR, 2024 Adult Compendium, mở bằng Claude in Chrome để ghi ngày tra và câu gốc ngắn; trang Google "ML Kit Android data disclosure" cho phần quyền riêng tư.

## Thiết kế kỹ thuật

### Phần A: Số liệu khi nhập nhãn bổ sung và món (PR 1)

1. **Số có dấu phân cách** (`SupplementLabelParser._parseNumber`, cả nhánh OCR và AI):
   - Phần nguyên là `0` (`0.025`, `0,025`): luôn là số thập phân.
   - Dạng `1–3 chữ số` + `.` hoặc `,` + đúng 3 chữ số, phần nguyên khác 0 (`1.000`, `2,500`): giữ cách đọc hàng nghìn như hiện nay nhưng đánh dấu dòng **cần kiểm** (`needsCheck`, như dòng AI chưa khớp): người dùng phải mở bảng sửa dòng trước khi lưu.
   - (Tái kiểm `2462660`) Nhiều nhóm hàng nghìn cùng một dấu (`1,234,567`, `1.000.000`): đọc đủ số, không cần kiểm; bộ tìm số không bắt đầu giữa một số khác. (Kiểm lại `f2ccbf7`) Số thiếu số 0 đầu (`.025`, `,025`) là số thập phân.
   - Còn lại như hiện nay.
2. **Vitamin A hỗn hợp:** chữ trên dòng có cả từ chỉ retinol (`retinyl`, `retinol`, `preformed`) **và** `beta`: dạng `unknown` (engine tính toàn bộ vào giới hạn, cách thận trọng). Chỉ `beta`: beta-caroten; chỉ retinol: retinol. Áp dụng cả nhánh OCR và nhánh JSON của AI. (Tái kiểm `2462660`) Không tách dòng tại dấu phẩy nằm trong ngoặc (`(as retinyl palmitate, beta-carotene)`); dòng AI khớp ảnh lấy dạng theo cả AI lẫn chữ trên dòng ảnh chứa số đó, hai bên khác nhau thì là dạng chưa rõ. (Kiểm lại `f2ccbf7`) Đoạn không có số nêu vitamin A nối với đoạn sau cùng chất (`Vitamin A as retinyl palmitate, beta-carotene 5000 mcg RAE`); dạng xét cả dòng nhãn gốc.
   (Kiểm toán dinh dưỡng 24/12/2026, D01) Không thấy từ chỉ retinol thì **chưa đủ** để xếp là beta-caroten. Chỉ xếp khi đọc được trọn phần nêu dạng của lượng đó và phần đó chỉ nói về caroten. Dạng `unknown` khi:
   - có chữ khác cạnh beta-caroten, kể cả chữ OCR đọc hỏng (`as beta-carotene and vitamin A acetate`, `… and vitomin A odmitute`). Chữ được phép là tên caroten khác, nguồn thực vật và chữ nối có trong trường dạng của NIH DSLD;
   - nhãn chỉ nêu một phần: phần trăm khác 100 (`43% as beta-carotene`) hay một lượng riêng (`5,000 IU as beta-carotene`). Số % giá trị hằng ngày đứng sau lượng không tính;
   - beta-caroten là phần thêm vào (`Vitamin A/Beta Carotene`, `with beta-carotene`);
   - phần nêu dạng còn dang dở (`as beta-carotene and`), hay phần tràn xuống tối đa ba hàng dưới nêu nguồn khác.

   Chữ của chất khác trên hàng ghép hai cột (`tocopheryl acetate` của vitamin E) không xét. `beta` của chất khác (`Beta-Alanine`) không phải beta-caroten.
3. **Folate kèm axit folic trong ngoặc:** dòng folate (µg DFE) có đoạn axit folic cùng dòng nhãn, dù chữ đứng trước hay sau số, chỉ cho **một** dòng folate, dạng `unknown` (engine tính phần giới hạn theo cách thận trọng như hiện nay với dòng `680 mcg DFE (400 mcg folic acid)`). Hai thứ tự chữ cho cùng kết quả. (Tái kiểm `2462660`) Nhánh AI: dòng axit folic mà số trên ảnh nằm cùng dòng nhãn với số µg DFE, và bộ đọc chữ không đọc ra dòng axit folic đó, thì bỏ (không cộng hai lần). (Kiểm lại `f2ccbf7`) Phần ngoặc bị OCR tách sang dòng ngay sau vẫn là phần ghi lại; đuôi ngoặc `folic acid)` không làm ngữ cảnh cho số ở dòng sau. Nhánh AI bỏ dòng axit folic mà bộ đọc chữ không đọc ra khi có dòng folate µg DFE dạng chưa rõ chứa đủ lượng đó (µg axit folic × 1,7 ≤ DFE, chừa 5%): folate dạng chưa rõ đã tính phần giới hạn thận trọng nhất nên bỏ không làm thiếu.
4. **Vitamin E ở Ghi một lần:** thêm lựa chọn "Nhãn không ghi" (`NutrientForm.unknown`), là **mặc định** khi thêm dòng; khi điền sẵn từ sản phẩm có dạng chưa rõ cũng chọn "Nhãn không ghi" (hiện điền thành tự nhiên). Engine giữ cách tính thận trọng sẵn có.
5. **DSLD nhiều nhóm giá trị hằng ngày** (`DsldIngredientMapper`): khi các dòng của sản phẩm có từ 2 `dvGroup` khác rỗng trở lên:
   - Chọn nhóm người lớn: tên nhóm chứa `adult` và không chứa `pregnan`, `lactat`, `less than 4`; giữ các dòng có `dvGroup` rỗng.
   - Không xác định được nhóm người lớn: gộp các dòng trùng (chất, lượng, đơn vị); dòng cùng chất mà khác lượng giữa các nhóm thì giữ một dòng và đánh dấu cần kiểm.
   - Dữ liệu DSLD đóng gói không đổi (đã có `dv_group`).
6. **Khẩu phần DSLD theo thìa:** khẩu phần ghi theo thìa (`teaspoon`, `tablespoon`, `tsp`, `tbsp`) hoặc muỗng (`scoop`) mà không ghi khối lượng trong chuỗi (vd. `[3 g]`): không gợi ý số đơn vị mỗi khẩu phần (ô để trống, bắt buộc nhập), kèm dòng nhắc. Có khối lượng ghi rõ thì dùng số gam đó. (Tái kiểm `2462660`) Đọc số thập phân thiếu số 0 (`.46 g`); chỉ điền khi có đúng một số gam (hoặc mL), không phải khoảng (`6-18 g`); số và chữ đứng đầu mỗi khẩu phần quyết định đơn vị (`15 Gram(s) [1 packet]` là 15 g, `30 Drop(s)` là 30 giọt, `1 fl. Oz. [30 mL]` là 30 mL, `275 mg [...]` là 0,275 g); nhiều khẩu phần khác lượng (`1 Capsule(s); 2 Capsule(s)`) thì để người dùng nhập. (Kiểm lại `f2ccbf7`) Một phần đứng đầu là thìa, muỗng, ounce mà ghi khoảng gam hay mL thì để trống, kể cả khi phần khác ghi một số (DSLD 13892, 26281). (29/12/2026) Bột, nước mà số đứng đầu đếm lần xịt, lần bơm, lọ (`8 Spray(s)`, `1 Vial(s)`) hay nhãn không ghi khẩu phần: để trống, không lấy số đó làm mL hay gam. Có ghi kèm một lượng của cả khẩu phần (`7 Spray(s) [… 0.98 mL]`) thì dùng lượng đó; lượng của một lần xịt (`.16 mL/spray`) hay của ấm trà pha ra (`Makes … 240 mL`) thì không. `50 Milligram(s)` là 0,05 g.
7. **Đơn vị niacin ở nhãn món:** chất có đơn vị `mg_NE` chỉ cho chọn `mg` (bỏ µg). Ô chọn đơn vị và bộ đổi đơn vị dùng chung một danh sách đơn vị hỗ trợ cho từng chất; test mọi lựa chọn hiển thị đi tới bước lưu không lỗi.
8. **Câu "vẫn vượt giới hạn" sau khi ghi món:** repository trả mã chất và lượng (không ghép chuỗi), giao diện định dạng theo `NutrientUnits` (vitamin D theo tùy chọn µg/IU, `ug` hiện là `µg`).

### Phần B: Đường bổ sung trong công thức món Việt (PR 2)

- `tools/build_food_library.py`: công thức chỉ `added_sugar_known = 1` khi **mọi** nguyên liệu đã biết đường bổ sung; lượng đường bổ sung của công thức = tổng phần đường bổ sung của nguyên liệu theo gam (như các chất khác). Nguyên liệu chưa rõ thì công thức "chưa rõ đường bổ sung" (giao diện sẵn có). Từ 25/12/2026 phần đã biết vẫn được giữ, xem [food-library.md](food-library.md).
- Đường cát và nguyên liệu khác chưa có FPED: thay bằng món FNDDS tương ứng có số FPED khi có món tương đương (vd. đường trắng hạt), ghi trong `tools/data/vn_recipes.json`; không có món tương đương thì để "chưa rõ".
- Sinh lại `app/assets/food_library.db` và manifest (cần tải lại bộ dữ liệu USDA FDC và FPED vào `tools/.cache`, đều CC0 / U.S. Public Domain). Thêm kiểm trong CI hoặc `tools/check_vietnamese_foods.py`: công thức có nguyên liệu chưa rõ thì không được đánh dấu đã biết.

### Phần C: An toàn tệp nhật ký và sao lưu (PR 3, `journal_db`)

1. **Nâng lược đồ:** sao vào tên tạm `.pre-vN.tmp` (luồng phục hồi bỏ qua và xóa tệp `.tmp`), `flush`, kiểm kích thước khớp, rồi mới đổi tên thành `.pre-vN`.
2. **Khôi phục không có khoảng trống:**
   - Đổi tên CSDL cũ (cùng `-wal`, `-shm` sau khi đóng) thành `wholewell.db.old` trước khi đổi tên bản mới vào; mở được bản mới thì xóa `.old`.
   - Lúc mở app: thiếu `wholewell.db` mà còn `.old` thì trả `.old` về (trước bước dọn tệp tạm).
   - Nhánh không có CSDL mở (Chào mừng, mất khóa…): tạo khóa mới chỉ sau khi tệp tạm hợp lệ (như hiện nay); bị ngắt giữa chừng thì lần mở sau vẫn có ít nhất một tệp và không tự xóa.
   - **Chỉ báo thành công khi mở được bản mới:** `open()` không trả `Opened` thì trả `RestoreFailed(kết quả mở)`.
   - (Tái kiểm `2462660`) Bản tạm đã mã hóa và kiểm xong thì đổi tên thành `wholewell.db.restore-ready` rồi mới thay vào; lúc mở app còn `restore-ready` thì thay nốt (khóa trong kho có thể đã là khóa mới). (Kiểm lại `f2ccbf7`) Bị ngắt khi bản tạm đã mã hóa xong mà chưa đổi tên: lúc mở, bản tạm không phải SQLite chữ rõ và không còn `-journal` thì giữ tới khi đọc được khóa; mở được bằng khóa hiện tại, `integrity_check` đạt thì thay nốt như `restore-ready`, không thì xóa. Bản tạm chữ rõ hay mã hóa dở xóa ngay; `-journal` của tệp tạm nằm trong danh sách dọn.
   - (Tái kiểm `2462660`) Lúc mở app còn `.old` mà bản ở tên chính không mở được (không đọc được, cần nâng lược đồ mà nâng lỗi, hỏng mã hóa): bỏ bản đó cùng bản sao `.pre-vN` của nó, trả `.old` về rồi mở lại. `.old` chỉ bị xóa khi bản ở tên chính đã mở và đọc được.
3. **Tệp SQLite chưa mã hóa:** bước ghi tệp tạm và kiểm tệp nằm trong cùng `try/finally` xóa tệp tạm; mọi đường trả về lỗi đều không còn tệp rõ.
4. **Giới hạn tài nguyên khi nhập tệp:** trước khi dẫn xuất khóa, kiểm tham số Argon2 trong khoảng cho phép (`memoryKiB` ≤ 262.144 tức 256 MiB, `iterations` ≤ 10, `parallelism` ≤ 4; bản sao lưu đã phát hành dùng 19.456 / 2 / 1). Giải nén theo luồng, dừng khi quá 512 MiB.
5. **Một thao tác người dùng là một giao dịch:** `JournalRepository.transaction<T>(Future<T> Function() action)` (drift: `db.transaction`; bản bộ nhớ: chạy thẳng). Dùng cho: thêm sản phẩm + thành phần + hộp; lưu món dùng lại + thêm món vào nhật ký; các đường ghi nhiều bước khác do test kiểm toán liệt kê.

### Phần D: Xóa bản trên Drive đúng tài khoản (PR 4)

- Cờ chờ xóa lưu thêm **mã tài khoản Google** (`GoogleAuthAccount.id`, không phải email, không có dữ liệu sức khỏe): `{"pendingDelete": true, "accountId": "..."}`.
- Thử lại (im lặng hay đăng nhập lại): chỉ `deleteAll()` khi tài khoản đang đăng nhập có cùng mã. Khác mã: không xóa, giữ cờ, đăng xuất tài khoản vừa đăng nhập, báo "Đây không phải tài khoản đã yêu cầu xóa".
- Cờ cũ không có mã: khi đăng nhập lại để xóa, hỏi xác nhận kèm email tài khoản trước khi xóa; đường thử lại im lặng không xóa với cờ cũ.
- Cập nhật `docs/privacy-policy.md` (dấu cờ có thêm mã tài khoản, không có dữ liệu sức khỏe).

### Phần E: Bằng chứng nguồn và quyền riêng tư (PR 5)

- Mở bằng Claude in Chrome trang nguồn EER 2023, AMDR, 2024 Compendium; thêm `retrieved` và câu gốc ngắn vào `SOURCES` (`tools/build_pack.py`).
- `tools/verify_pack.py`: **mọi** nguồn phải có `url` và `retrieved`; mỗi nhóm số (mức khuyến nghị, giới hạn, EER, AMDR, MET, PAG, quy tắc lịch, hệ số đổi) phải trỏ tới nguồn có câu gốc ngắn và ngày tra; thiếu thì CI thất bại (thêm test âm trong `verify_pack`).
- Quyền riêng tư: đối chiếu trang Google về dữ liệu ML Kit (và Google Play services cho trình chụp tài liệu); sửa `docs/privacy-policy.md` mục 6 và `docs/legal-checklist.md` cho đúng (SDK của Google có thể gửi số liệu kỹ thuật như phiên bản app, độ trễ API; không có ảnh, chữ trên nhãn, dữ liệu sức khỏe).

### Lỗi và biên

- Nhãn ghi số kiểu châu Âu `1.000 mg` mà thực là 1 mg: dòng bị đánh dấu cần kiểm, người dùng sửa được.
- Sản phẩm DSLD chỉ có nhóm trẻ em hoặc mang thai: gộp dòng trùng, đánh dấu cần kiểm (MVP chỉ người lớn).
- Bộ nhớ đầy giữa lúc khôi phục: vẫn còn CSDL cũ hoặc bản mới mở được; báo "Bộ nhớ máy đầy" như hiện nay.

## Tiêu chí đạt

- [x] A1: `Vitamin D 0.025 mg` và `0,025 mg` → 0,025 mg = 25 µg qua tới dòng nhật ký; `Vitamin D 1.000 IU` → 1.000 IU, dòng cần kiểm.
- [x] A2: nhãn vitamin A chỉ beta / chỉ retinyl / có cả hai → beta-caroten / retinol / chưa rõ; lượng tính giới hạn sau khi lưu đúng (OCR và AI).
- [x] A2, D01: nhãn có beta-caroten cùng nguồn khác, hay chỉ nêu một phần, không bao giờ thành beta-caroten, dù hàng bị ngắt ở đâu trong phần nêu dạng; lưu rồi xem trước 9.000 µg RAE có cảnh báo vượt. Nhãn chỉ có beta-caroten vẫn không tính vào giới hạn.
- [x] A3: `Folate 680 mcg DFE (folic acid 400 mcg)` và `(400 mcg folic acid)` cho cùng một dòng, cùng lượng tính giới hạn.
- [x] A4: Ghi một lần 1.200 IU vitamin E giữ mặc định → 1.090,91 mg tính vào giới hạn, có cảnh báo khi giới hạn 1.000 mg; xem trước và nhật ký khớp đường qua kho.
- [x] A5: DSLD 2870 → một dòng vitamin C 90 mg; sản phẩm có từ hai nhóm trở lên mà không có nhóm người lớn → gộp và đánh dấu cần kiểm dòng khác lượng giữa các nhóm. Nhãn chỉ có một nhóm: giữ nguyên các dòng (lượng là lượng của một khẩu phần ghi trên nhãn, không có gì để gộp).
- [x] A6: `0.25 Teaspoon(s) [1/4 teaspoon]` dạng bột → ô số đơn vị trống, có dòng nhắc; `1 Scoop(s) [30 g]` → 30 g. Bản ghi thật: DSLD 4518 → 0,46 g; 27785, 27787, 56107 → 0,75 g; 26736 (`6-18 g; 12 g SS`) → để trống; 53439 (`8 Spray(s)`) → để trống; 326089 → 0,98 mL; 330391 (`50 Milligram(s)`) → 0,05 g.
- [x] A7: nhãn món, niacin chỉ có `mg`; mọi lựa chọn đơn vị hiển thị lưu được.
- [x] A8: món làm vitamin D vẫn vượt: câu báo theo IU khi bật IU, theo µg khi tắt.
- [x] B: chè đậu xanh 220 g → đường bổ sung lớn hơn 10 g, có cảnh báo bữa; công thức có nguyên liệu chưa rõ → "chưa rõ đường bổ sung"; kiểm dữ liệu chặn công thức đánh dấu sai.
- [x] C1: ngắt khi đang sao trước nâng lược đồ → mở lại đọc đủ nhật ký cũ.
- [x] C2: ngắt ở từng bước thay tệp khi khôi phục → luôn mở được bản cũ hoặc bản mới; `open()` lỗi sau khôi phục → báo thất bại.
- [x] C3: mọi đường lỗi khôi phục → không còn tệp SQLite rõ ngay sau khi hàm trả về.
- [x] C4: tham số Argon2 quá giới hạn → "tệp hỏng" trước khi dẫn xuất khóa; giải nén quá 512 MiB → "tệp hỏng".
- [x] C5: lỗi đầy bộ nhớ ở bước thêm hộp / thêm món → không còn sản phẩm / món dùng lại dở; thử lại thành công không tạo bản trùng.
- [x] D: A mất mạng khi xóa, B đăng nhập thử lại → bản của B còn nguyên, cờ của A vẫn chờ; cờ cũ không mã → hỏi xác nhận kèm email.
- [x] E: thiếu `retrieved` ở một nguồn hay thiếu câu gốc ở một nhóm số → `verify_pack.py` thất bại; chính sách quyền riêng tư nêu đúng dữ liệu kỹ thuật của SDK Google.

## Ngoài phạm vi

- Đổi chuẩn, thêm chất, thêm hệ số.
- Thử ngắt điện thật trên thiết bị (test dùng ngắt giả lập ở từng bước), thử Drive với hai tài khoản thật (test dùng bản giả hai tài khoản).
- Golden Linux, ký bản phát hành.

## Câu hỏi đã chốt

- **Phần B, công thức chưa rõ đường:** theo đề xuất (chủ dự án duyệt 02/12/2026): thay nguyên liệu có món FNDDS tương đương rõ ràng có số FPED (đường, nước mắm, nước tương…), còn lại để "chưa rõ"; tải bộ dữ liệu USDA (CC0) về `tools/.cache` để sinh lại thư viện.
