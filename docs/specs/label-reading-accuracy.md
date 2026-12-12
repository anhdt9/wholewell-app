# Đặc tả: Đọc nhãn bổ sung chính xác và giữ dạng của chất

Trạng thái: Nháp
Thiết kế UX: [docs/design/label-reading-accuracy.md](../design/label-reading-accuracy.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: mục mới trong docs/status.md (chủ dự án báo lỗi 12/12/2026)

## Mục tiêu

Ngày 12/12/2026 chủ dự án thử chụp nhãn B-complex (Sports Research) trên S24. Kết quả có ba loại lỗi:

- **Số sai.** Vitamin B12 nhận 300 µg, trong khi nhãn ghi 12 mcg (300 là số của biotin). Riboflavin nhận 65 mg, nhãn ghi 6,5 mg.
- **Thiếu dòng.** Mất vitamin B6 và biotin.
- **Không có dạng.** Không dòng nào ghi dạng của chất (thiamine HCl, methylcobalamin, pyridoxal 5'-phosphate, L-5-MTHF…).

Chọn sản phẩm bổ sung thì dạng rất quan trọng, ví dụ B dạng hoạt động đắt hơn nhiều so với dạng thường. Folate còn liên quan đến an toàn: giới hạn an toàn chỉ áp cho axit folic. Đọc sai dạng folate thì app tính giới hạn thận trọng, tức cảnh báo sai.

Mục tiêu:

1. Mỗi dòng trên nhãn ra đúng chất, đúng lượng. Chỗ không chắc thì đánh dấu cần kiểm, **không bao giờ lặng lẽ gán số của chất này cho chất khác**.
2. Giữ và hiện **dạng trên nhãn** ở mọi nơi có dòng thành phần.
3. Không bỏ sót dòng có lượng: dòng không nhận ra vẫn hiện để người dùng thêm.

## Kết quả dựng lại lỗi (máy ảo, 12/12/2026)

Đã chạy ML Kit trên máy ảo với hai ảnh chủ dự án gửi, rồi đưa chữ đọc được qua bộ đọc nhãn hiện tại.

**Nguyên nhân 1, ghép dòng sai.** `MlKitOcrService` gom các dòng chữ thành hàng theo tọa độ dọc trên **ảnh chưa xoay thẳng**, rồi nối từ trái sang phải.

- Ảnh hơi nghiêng nên hai hàng của bảng thành một dòng: `amin B12 (as methvcobalamin) Biotin 300mcg 10003 2mcg 503`. Bộ đọc lấy số đầu tiên nên B12 thành 300 µg, còn biotin mất.
- Pantothenic acid và choline cũng dính nhau: `… Choine lcos choline bitartrate) 25 mg 5` + `25mg`.
- Với nhãn hai cột, cột trái và cột phải trộn vào nhau, nên số gán sai hẳn chất:
  - i-ốt 450 µg RAE (đây là số của vitamin A);
  - kẽm 90 mg (số của vitamin C);
  - thiamin 120 µg (số của vitamin K).

**Nguyên nhân 2, mất dấu thập phân.** Dấu chấm nhỏ mất khi OCR: `6.5 mg` thành `65 mg`, `8.5 mg` thành `85 mg`. Hiện không có bước nào bắt được lỗi này. Riêng dòng niacin có cảnh báo "số khá lớn", nhưng đó là vì niacin có giới hạn an toàn.

**Nguyên nhân 3, không có chỗ giữ dạng.** Trường `form` hiện chỉ giữ vài dạng mà engine cần để tính giới hạn hay đổi đơn vị:
- vitamin A: retinol, beta-caroten;
- vitamin E: tự nhiên, tổng hợp, este;
- folate: axit folic, tự nhiên;
- một số hợp chất canxi, sắt.

Chữ "(as …)" trên nhãn bị bỏ đi. Dạng folate cũng hỏng khi OCR đọc sai một chữ: `methytetrahydrofolic` không khớp mẫu methylfolate, nên folate thành "dạng chưa rõ" và tính giới hạn thận trọng.

**Thư viện nhãn DSLD** cũng không có dạng: cột tên chất chỉ ghi "Vitamin B12", không ghi methylcobalamin.

## Người dùng và tình huống

- Người mua bổ sung muốn biết sản phẩm dùng dạng nào, và so hai sản phẩm theo dạng.
- Người chụp nhãn bằng điện thoại, ảnh hơi nghiêng, nhãn cong trên lọ, bảng một hoặc hai cột.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md: OCR và AI chạy trên máy, người dùng xác nhận từng dòng, engine quyết định mọi số và cảnh báo.
- Dạng trên nhãn là **chữ để xem**, không đổi cách tính. Cách tính vẫn chỉ theo các dạng engine đã biết, như hiện nay.
- Không gợi ý dạng nào tốt hơn, không so giá, không gợi ý nhãn hàng.
- Sản phẩm đã lưu không tự đổi. Muốn có dạng thì người dùng sửa dòng hoặc chụp lại.

## Nguồn

- Không có số dinh dưỡng mới, trừ câu hỏi mở 1 (%DV để kiểm số).
- Dạng nào vào giới hạn an toàn: giữ đúng quy tắc đã duyệt ở [label-scan-inventory](label-scan-inventory.md).

## Thiết kế kỹ thuật

### 1. Dựng bảng từ OCR (sửa lỗi, không đổi giao diện)

- **Xoay thẳng.** Ước góc nghiêng từ `TextLine.angle` (lấy trung vị) hoặc từ `cornerPoints`. Xoay mọi tọa độ về thẳng rồi mới gom hàng.
- **Tách cột.** Bảng hai cột (các khối chữ chia hai nhóm theo trục ngang, có khoảng trống dọc giữa) thì đọc hết cột trái rồi tới cột phải. Không nối chữ ngang qua hai cột.
- **Gom hàng theo đường cơ sở**, không theo dòng đầu tiên của hàng. Hàng có hai tên chất mà chỉ có một lượng thì tách lại theo vị trí.
- **Tên xuống dòng.** Dòng chỉ có tên (vd. `Folate`) mà dòng sau bắt đầu bằng `(as …)` và có lượng thì ghép làm một.
- `OcrService` trả thêm cấu trúc hàng gồm chữ và hộp tọa độ, không chỉ danh sách chuỗi. Các bước trên đặt ở `domain/`, thuần Dart, để test được bằng dữ liệu tọa độ ghi sẵn.

### 2. Bộ đọc nhãn: một hàng ra một dòng

- Mỗi hàng tách thành: tên chất, phần dạng, lượng, đơn vị, %DV.
  - Phần dạng là chữ trong `(as …)`, `(from …)`, `as …`, hoặc tên hợp chất đứng ngay sau tên chất.
  - %DV giữ nếu có, để kiểm số (mục 4).
- **Hàng có từ hai tên chất trở lên:**
  - ghép từng tên với lượng theo thứ tự vị trí sau khi đã xoay thẳng;
  - số lượng không khớp số tên thì mọi dòng của hàng đó là "cần kiểm", không gán.
- Khớp mờ tên dạng, như đang làm với tên chất. Vd. `methytetrahydrofolic` vẫn là methylfolate. Giữ quy tắc an toàn: không chắc thì thận trọng.
- Ngoài ra sửa khớp đơn vị và tên bị lỗi OCR nhẹ: `80 ma` là mg, `Nacin` là niacin. Sửa theo danh sách cố định có test, không đoán rộng.

### 3. Lưu và hiện dạng trên nhãn

- **Dữ liệu:**
  - `product_ingredients` thêm cột `label_form TEXT NULL`, lược đồ v11 lên v12;
  - `IngredientDraft`, `ProductIngredient`, `EditableIngredient` thêm `labelForm`;
  - tệp sao lưu và bản xuất đọc được (JSON) mang theo trường này, tệp cũ không có thì để trống;
  - lần uống đã ghi không đổi.
- **Hiện ở:**
  - Xác nhận thành phần: dòng phụ ghi "6 mg · thiamine HCl";
  - bảng Sửa dòng: ô chữ "Dạng trên nhãn". Ô chọn dạng tính giới hạn hiện có đổi tên để khỏi trùng;
  - Chi tiết sản phẩm: danh sách thành phần;
  - Chi tiết chất: phần "đóng góp theo nguồn".
- **DSLD:**
  - nếu bản CSV của DSLD có cột dạng (chưa kiểm, xem câu hỏi mở 2) thì `build_dsld.py` đưa vào `facts` và bộ ánh xạ điền `labelForm`;
  - nếu không có, dòng từ DSLD để trống dạng, người dùng tự điền.

### 4. Bắt số nghi sai

- **Dòng có %DV và chất có Daily Value của FDA:**
  - tính lượng mà %DV ngụ ý;
  - nếu lệch với số đọc được từ khoảng 3 lần trở lên (vd. 65 mg so với 6,5 mg ngụ ý từ 500%) thì dòng là "cần kiểm", kèm câu gợi ý số ngụ ý;
  - app không tự sửa số.
  - Cách này cần bảng Daily Value (câu hỏi mở 1).
- **Không có %DV:** giữ các kiểm tra hiện có (số khá lớn, số mơ hồ `1.000`).

### 5. Không bỏ sót

- Hàng có lượng và đơn vị mà không thành dòng thành phần thì hiện ở cuối màn Xác nhận, mục "Chưa nhận ra", mỗi hàng một nút "Thêm". Chạm "Thêm" mở bảng Sửa dòng điền sẵn chữ và lượng.
- Mục "Chữ đã đọc từ ảnh" giữ như hiện nay.

### 6. Bộ ảnh thử

- Tạo bộ dữ liệu hồi quy `app/test/fixtures/labels/`. Mỗi nhãn một tệp JSON gồm khối, dòng, chữ, hộp tọa độ, góc mà ML Kit trả, kèm danh sách dòng đúng: chất, lượng, đơn vị, dạng.
  - Chỉ lưu chữ và tọa độ, không lưu ảnh.
  - Ghi bằng một công cụ chạy trên máy ảo hoặc máy thật (dev).
- Bắt đầu với hai nhãn chủ dự án gửi 12/12/2026, thêm các nhãn đang có trong tủ trên S24. Cần ảnh gốc độ phân giải đầy đủ (câu hỏi mở 3).

## Tiêu chí đạt

- [ ] Nhãn B-complex (một cột): đủ 10 dòng, đúng chất và lượng (6,5 mg riboflavin, 8,5 mg B6, 12 µg B12, 300 µg biotin), có dạng của 9 dòng. Riêng 6,5 và 8,5: nếu OCR vẫn mất dấu chấm thì dòng là "cần kiểm" có số ngụ ý, không được hiện như đã đúng.
- [ ] Folate L-5-MTHF ghi µg DFE (kể cả khi OCR đọc sai một chữ trong tên dạng) là folate tự nhiên, không vào giới hạn axit folic.
- [ ] Nhãn hai cột: không dòng nào nhận số của chất khác mà không đánh dấu cần kiểm.
- [ ] Mọi hàng có lượng và đơn vị đều thành dòng thành phần hoặc nằm trong "Chưa nhận ra".
- [ ] Dạng trên nhãn lưu, sửa, hiện được ở các màn đã nêu; sao lưu rồi khôi phục vẫn còn; nâng lược đồ từ v11 giữ nguyên dữ liệu cũ.
- [ ] Bộ ảnh thử chạy trong CI. Mỗi nhãn đo số dòng đúng hoàn toàn trước và sau, ghi vào status.

## Ngoài phạm vi

- Gợi ý, xếp hạng hay so dạng tốt, xấu; so giá.
- Đổi cách tính giới hạn hay mức khuyến nghị theo dạng mới (vd. B12 methylcobalamin so với cyanocobalamin): nguồn không đặt số khác nhau.
- Tự tải mô hình AI; đổi cách dùng AI trên máy (vẫn chỉ gợi ý, đối chiếu với chữ OCR như hiện nay).
- Tự cập nhật sản phẩm đã lưu.

## Chia PR

1. Bộ ảnh thử, dựng bảng từ OCR, bộ đọc một hàng ra một dòng (mục 1, 2, 6). Sửa lỗi, không đổi giao diện.
2. Dạng trên nhãn: lược đồ, màn, sao lưu (mục 3), sau khi thiết kế UX được duyệt.
3. "Chưa nhận ra" và kiểm %DV (mục 4, 5).

## Câu hỏi còn mở

1. **Kiểm số bằng %DV.** Cần bảng Daily Value của FDA (21 CFR 101.9(c)(8)(iv) và 101.36) đặt trong `build_pack.py`, có nguồn, câu gốc, ô đối chiếu. Bảng này **chỉ dùng để bắt lỗi đọc số**, không hiện, không so với mức khuyến nghị.
   - AGENTS.md hiện chỉ cho dùng FDA để đổi đơn vị, nên cần anh duyệt thêm việc này.
   - Không duyệt thì bỏ mục 4. Khi đó lỗi mất dấu thập phân chỉ bắt được nhờ người dùng so với nhãn.
2. **Dạng trong DSLD.** Cần tải lại bản CSV đầy đủ của NIH DSLD (vài trăm MB, đã dùng trước đây) để xem có cột dạng không. Nếu có thì thư viện nhãn lớn thêm một ít, ngược với hướng lọc DSLD đã bàn.
3. **Ảnh gốc.** Anh gửi ảnh gốc độ phân giải đầy đủ (không qua chat nén) của vài nhãn đang dùng, để làm bộ ảnh thử. Ảnh trong chat đã bị thu nhỏ, kết quả OCR có thể khác ảnh chụp thật.
