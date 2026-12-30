# Đặc tả: Đọc nhãn bổ sung chính xác và giữ dạng của chất

Trạng thái: Đã duyệt (chủ dự án 13/12/2026)
Thiết kế UX: [docs/design/label-reading-accuracy.md](../design/label-reading-accuracy.md) (đã duyệt 13/12/2026)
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

**Thư viện nhãn DSLD** đang đóng gói cũng không có dạng: cột tên chất chỉ ghi "Vitamin B12", không ghi methylcobalamin. API của DSLD thì có (mục 6).

## Đo trên nhãn thật của NIH DSLD (máy ảo, 12/12/2026)

Vài nhãn của chủ dự án không đủ đại diện cho mọi kiểu nhãn. Vì vậy đo thêm trên nhãn thật của DSLD:
- lấy ngẫu nhiên 40 sản phẩm, có phân tầng theo dạng bào chế;
- lấy ảnh nhãn trong tệp PDF của DSLD;
- chạy ML Kit trên máy ảo, so kết quả của đường đọc hiện tại với dữ liệu NIH nhập tay.

Kết quả:
- Có 38 nhãn lấy được ảnh. Hai PDF không có ảnh JPEG nhúng.
- 16 nhãn có chất app theo dõi, tổng 77 dòng. Trong 77 dòng đó:

| | Tỷ lệ |
|---|---|
| Đúng chất, đúng lượng, đúng đơn vị | 41,6% |
| Sai mà không báo (sai lượng hoặc sai đơn vị) | 6,5% |
| Bỏ sót | 51,9% |

- App còn ra thêm 11 dòng gán nhầm chất. Chỉ 4 trên 16 nhãn đúng hết.

Nguyên nhân chính là chung cho mọi nhãn, không riêng nhãn nào:
- **Không tách khung Supplement Facts.** Ảnh DSLD là nhãn trải phẳng cả vòng lọ. App gom chữ theo hàng ngang trên toàn ảnh, nên chữ quảng cáo, cảnh báo ở các mặt bên trộn vào hàng của bảng. Ví dụ: `Zinc may support a healthy immune … Selenium (as …) Zinc (as …)`.
- **Lượng tách khỏi tên.** Số nằm ở cột phải, thường thành hàng riêng (`6`, `8`, `42 mcg 70%`), nên tên chất không có lượng đi kèm.
- **OCR đọc sai tên.** Vd. `Cacum`, `Naçnesium`, `Chromun`, `Vanadum`, `Pctassun`. Khớp mờ hiện tại chưa bắt được.

## Người dùng và tình huống

- Người mua bổ sung muốn biết sản phẩm dùng dạng nào, và so hai sản phẩm theo dạng.
- Người chụp nhãn bằng điện thoại, ảnh hơi nghiêng, nhãn cong trên lọ, bảng một hoặc hai cột.
- Nhãn hàng Mỹ theo khuôn Supplement Facts của FDA (21 CFR 101.36). Nhãn Nhật, Hàn, châu Âu, Việt Nam có khuôn khác.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md: OCR chạy trên máy, không dùng AI tạo sinh (đã bỏ Gemini Nano ở PR #255), người dùng xác nhận từng dòng, engine quyết định mọi số và cảnh báo.
- Dạng trên nhãn là **chữ để xem**, sửa chữ này không đổi cách tính. Cách tính vẫn chỉ theo các dạng engine đã biết, như hiện nay. Quét mã vạch: app đọc dạng DSLD ghi để chọn sẵn cách tính, như khi đọc ảnh (sửa 24/12/2026, [dsld-library](dsld-library.md) mục 5).
- Không gợi ý dạng nào tốt hơn, không so giá, không gợi ý nhãn hàng.
- Sản phẩm đã lưu không tự đổi. Muốn có dạng thì người dùng sửa dòng hoặc chụp lại.

## Nguồn

- Không có số dinh dưỡng mới.
- **Daily Value của FDA** (21 CFR 101.9(c)(8)(iv), 101.36):
  - chỉ dùng để bắt lỗi đọc số, không hiện cho người dùng, không so với mức khuyến nghị (chủ dự án duyệt 12/12/2026);
  - đặt trong `build_pack.py` kèm nguồn, câu gốc, ngày tra và ô đối chiếu;
  - tra bằng Claude in Chrome trên eCFR.
- Bộ thử: nhãn và dữ liệu của NIH DSLD (CC0), qua API chính thức `api.ods.od.nih.gov/dsld` (chủ dự án duyệt tải 12/12/2026).
- Dạng nào vào giới hạn an toàn: giữ đúng quy tắc đã duyệt ở [label-scan-inventory](label-scan-inventory.md).

## Thiết kế kỹ thuật

### 1. Dựng bảng từ OCR (sửa lỗi, không đổi giao diện)

Dựa vào khuôn chung của bảng Supplement Facts: tiêu đề, khẩu phần, "Amount Per Serving", rồi mỗi hàng gồm tên (kèm dạng), lượng và đơn vị, %DV, cuối bảng là chú thích Daily Value. Không viết luật riêng cho từng nhãn.

- **Tìm khung bảng.**
  - Đầu khung: dòng tiêu đề "Supplement Facts" hoặc "Nutrition Facts", có khớp mờ.
  - Cuối khung: chú thích "Daily Value" / "not established", hoặc "Other ingredients".
  - Bề ngang khung lấy theo dòng tiêu đề và các khối chữ thẳng hàng với nó.
  - Chữ ngoài khung bỏ qua.
  - Không thấy tiêu đề (nhãn không theo khuôn FDA, hoặc ảnh chỉ chụp phần bảng) thì dùng cả ảnh như hiện nay.
- **Xoay thẳng.** Ước góc nghiêng từ `TextLine.angle` (lấy trung vị) hoặc từ `cornerPoints`. Xoay mọi tọa độ về thẳng rồi mới gom hàng.
- **Nắn bảng cong** (thêm 24/12/2026, sửa D19 của [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md)).
  - Lý do: nhãn dán quanh lọ hay ảnh chụp chéo làm hàng chữ thành đường cong. Xoay thẳng chỉ sửa được góc nghiêng chung, nên cột số vẫn lệch lên hay xuống cả một hàng so với tên chất.
  - Các hàng trong một bảng cong gần giống nhau, nên ước **một độ cong chung cho cả bảng** từ vị trí từng từ (ML Kit báo hộp từng từ), rồi trừ đi trước khi gom hàng. Không kéo dài từng hàng theo góc riêng: cách đó đã thử và bỏ (mục "Đo lại và ảnh chụp có phối cảnh").
  - Bước 1: ước theo các dòng chữ dài (tên chất, khẩu phần, chú thích). Cụm ngắn như "30 mg" không dùng, vì ML Kit báo nghiêng 2–4° dù nhãn phẳng.
  - Bước 2: nối lượng rồi số % vào hàng tên gần nhất, ước lại trên cả hàng. Vòng đầu chỉ nối cột số gần tên nhất. Số nằm giữa hai hàng tên thì không nối.
  - Bước 3: chọn lại khung bảng sau khi nắn, vì số lệch hàng đã bị bỏ ra ngoài khung ở lần chọn đầu.
  - **Bảng phẳng giữ nguyên:** ít hơn 4 dòng chữ dài, cả bảng lệch chưa tới 1/4 chiều cao chữ, hay độ cong không rõ hơn sai số vị trí từ thì không nắn.
  - Hàng nào nhận lượng nào chỉ quyết định bằng vị trí. Không dùng Daily Value để chọn hàng: Daily Value chỉ để bắt số đọc sai (mục 4).
  - Dải ảnh hàng vẫn cắt từ ảnh chưa nắn, nên hàng cong thì dải ảnh cao hơn và có thể thấy cả chữ hàng bên cạnh.
- **Tách cột.** Bảng hai cột (các khối chữ chia hai nhóm theo trục ngang, có khoảng trống dọc giữa) thì đọc hết cột trái rồi tới cột phải. Không nối chữ ngang qua hai cột.
- **Gom hàng theo đường cơ sở**, không theo dòng đầu tiên của hàng. Hàng có hai tên chất mà chỉ có một lượng thì tách lại theo vị trí.
- **Cột số.** Gom tọa độ ngang của các cụm "số + đơn vị" và "số %" thành cột lượng và cột %DV. Mỗi lượng gán cho tên gần nhất ở bên trái, cùng hàng sau khi xoay thẳng. Lượng không có tên cùng hàng thì lấy tên ở hàng ngay trên còn thiếu lượng.
- **Tên xuống dòng.** Dòng chỉ có tên (vd. `Folate`) mà dòng sau bắt đầu bằng `(as …)` và có lượng thì ghép làm một.
- `OcrService` trả thêm cấu trúc hàng gồm chữ và hộp tọa độ, không chỉ danh sách chuỗi. Các bước trên đặt ở `domain/`, thuần Dart, để test được bằng dữ liệu tọa độ ghi sẵn.
- **Đọc lần hai vùng bảng** (thêm 14/12/2026).
  - Lý do: ML Kit thu nhỏ ảnh lớn trước khi đọc, và đọc kém chữ thấp dưới khoảng 20 điểm ảnh. Phần lớn dòng còn sót là do OCR không đọc ra chữ.
  - Cách làm:
    - Sau lần đọc cả ảnh, lấy vùng quanh khung bảng: nới lề, bên phải nới thêm nửa bề ngang khung để lấy cột phải. Không thấy tiêu đề bảng thì lấy quanh mọi chữ.
    - Cắt vùng đó từ ảnh gốc (Android, chỉ giải mã vùng cần cắt). Phóng để chữ trong bảng cao khoảng 32 điểm ảnh: tối đa 4 lần, cạnh dài không quá 4.096 điểm ảnh.
    - Đọc lại vùng đã cắt.
  - Bỏ lần hai khi vùng gần bằng cả ảnh mà không cần phóng.
  - Gộp hai lần đọc:
    - Lần đầu làm gốc.
    - Chất chỉ lần hai đọc ra thì thêm các hàng của lần hai làm ra dòng đó. Chất mà lần đầu chỉ đọc ra tên, lần hai đọc ra cả lượng, cũng vậy (thêm 26/12/2026).
    - Chất cả hai lần cùng đọc ra mà lượng khác nhau thì dòng cần kiểm, trừ khi lượng khớp số % trên nhãn.
  - Dải ảnh hàng của các hàng lấy từ lần hai cắt từ ảnh vùng bảng. Ảnh này chỉ giữ trong bộ nhớ như ảnh nhãn; tệp tạm xóa ngay sau khi đọc.

### 2. Bộ đọc nhãn: một hàng ra một dòng

- Mỗi hàng tách thành: tên chất, phần dạng, lượng, đơn vị, %DV.
  - Phần dạng là chữ trong `(as …)`, `(from …)`, `as …`, hoặc tên hợp chất đứng ngay sau tên chất.
  - %DV giữ nếu có, để kiểm số (mục 4).
- **Hàng có từ hai tên chất trở lên:**
  - ghép từng tên với lượng theo thứ tự vị trí sau khi đã xoay thẳng;
  - số lượng không khớp số tên thì mọi dòng của hàng đó là "cần kiểm", không gán.
- Khớp mờ tên dạng, như đang làm với tên chất. Vd. `methytetrahydrofolic` vẫn là methylfolate. Giữ quy tắc an toàn: không chắc thì thận trọng.
- **Nhìn lại chữ "d-alpha" trên ảnh** (thêm 24/12/2026; lỗi tìm ra khi sửa D02 của [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md)).
  - Lý do: vitamin E ghi "d-alpha" là tự nhiên, "dl-alpha" là tổng hợp, hai loại tính vào giới hạn an toàn khác nhau. ML Kit hay làm mất chữ "l" gầy của "dl-alpha". Khi đó vitamin E tổng hợp thành tự nhiên mà không báo gì, và với nhãn ghi mg thì phần so với giới hạn chỉ còn khoảng một nửa.
  - Chữ ML Kit trả về không cho biết chữ "l" có bị mất hay không, nên app phải nhìn lại ảnh.
  - Cách làm:
    - Mỗi chỗ ML Kit đọc ra "d-alpha", cắt riêng từ đó trong ảnh rồi đếm nét đứng ngay trước dấu gạch nối. Một nét kèm bụng chữ là "d", hai nét sát nhau là "dl". Chữ hoa thì xem chữ sát gạch nối là "D" hay "L".
    - Nhìn rõ thì sửa chữ thành "d-alpha" hay "dl-alpha" trước khi dựng bảng. Hai lần đọc đều làm vậy, mỗi lần trên ảnh của lần đó.
    - Nhìn không rõ (ảnh mờ, nét dính nhau, không cắt được ảnh) thì dòng là **chưa rõ dạng**, tính thận trọng như vitamin E không ghi dạng. Nếu lần đọc hai nhìn rõ thì theo lần hai. Lần đầu ra "d" mà lần hai ra "dl" thì cũng là chưa rõ dạng.
    - ML Kit đọc ra "di-alpha", "d1-alpha", "d|-alpha" thì coi là "dl-alpha", không cần nhìn ảnh. Trong hơn 200 lần đọc, chưa nhãn "d-alpha" nào bị đọc như vậy.
  - Không thêm chữ hay màn mới: dòng chưa rõ dạng hiện "tính thận trọng" như trước, và vẫn đổi được ở ô "Vitamin E tính theo".
  - Chỉ áp cho ảnh nhãn. Quét mã vạch và gõ tay không đổi.
  - Ô chữ cắt ra là tệp tạm, xóa ngay sau khi nhìn.
- **Dạng in ở hàng dưới lượng** (thêm 24/12/2026, chủ dự án yêu cầu sửa).
  - Nhiều nhãn in "Vitamin E 90 mg 600%" rồi xuống hàng "(as dl-alpha tocopheryl acetate)". Trước đây hàng dưới chỉ được giữ làm chữ để xem, còn cách tính vẫn là chưa rõ dạng. Nay tính như in cùng hàng, cho vitamin E, folate, vitamin A, canxi, sắt.
  - Chỉ nhận khi hàng ngay dưới nêu tên của đúng chất đó, và hàng có lượng chưa nêu dạng. Hàng dưới có tên chất khác đứng trước ("Silicon (as Choline-…"), hay có lượng riêng, thì không nhận.
  - Phần nêu dạng chưa có dấu đóng ngoặc thì đọc tiếp tối đa hai hàng.
  - Dạng tính nhẹ hơn "chưa rõ" (vitamin E tự nhiên, methylfolate, beta-caroten) cần chắc hơn. Ngoặc mở từ hàng có lượng, hay gần đó có nhắc "dl-alpha" hoặc axit folic, thì vẫn là chưa rõ dạng. Beta-caroten còn phải nằm trọn trong ngoặc mở và đóng ở các hàng dưới, không có chữ đứng trước.
  - Lần đọc hai có hàng dạng nằm chung với lượng của chất khác thì không ghép hàng đó, để chất kia không thành hai dòng.
- Khớp mờ tên chất và đơn vị theo độ dài từ, có danh sách lỗi OCR hay gặp lấy từ bộ thử: `80 ma` là mg, `Nacin` là niacin, `Cacum` là calcium, `Naçnesium` là magnesium. Danh sách có test, không đoán rộng: tên không đủ giống thì thành tên tự do, hoặc thành hàng trong mục "Chưa nhận ra".

### 3. Lưu và hiện dạng trên nhãn

- **Dữ liệu:**
  - bảng `ingredients` và bảng lần uống `intake_lines` thêm cột `label_form TEXT NULL`, cùng một lần nâng lược đồ v11 lên v12;
  - `IngredientDraft`, `ProductIngredient`, `EditableIngredient` thêm `labelForm`;
  - tệp sao lưu và bản xuất đọc được (JSON) mang theo trường này, tệp cũ không có thì để trống;
  - lần uống mới lưu dạng trên nhãn kèm các số của lần đó; lần uống đã ghi không đổi.
- **Hiện ở:**
  - Xác nhận thành phần: dòng phụ ghi "6 mg · thiamine HCl";
  - bảng Sửa dòng: ô chữ "Dạng trên nhãn". Ba ô chọn cách tính hiện có đổi tên để khỏi trùng: "Số trên nhãn tính theo", "Vitamin E tính theo", "Vitamin A tính theo". Thêm 17/12/2026 (chủ dự án duyệt, [cho-quyet-2026-12-17](../cho-quyet-2026-12-17.md) mục 6): ô "Folate tính theo" cho dòng folate: "Axit folic (tính giới hạn)", "Folate tự nhiên, methylfolate (không tính giới hạn)", "Chưa rõ dạng (tính thận trọng)"; dùng đúng ba dạng engine đã có (`folic_acid`, `natural_folate`, `unknown`). Chọn dạng khác dạng ban đầu thì bỏ lượng axit folic đọc từ nhãn. Thêm 25/12/2026 (kiểm toán dinh dưỡng D04, duyệt cùng PR): ô "Vitamin A tính theo" có thêm "Khối lượng beta-caroten (2 µg = 1 µg vitamin A)" với đơn vị mg, µg, g ([label-scan-inventory](label-scan-inventory.md), mục B1.8);
  - Chi tiết sản phẩm: danh sách thành phần;
  - Chi tiết chất: phần "đóng góp theo nguồn", lấy dạng từ lần uống.
- **Ảnh hàng trên nhãn:** dưới mỗi dòng đọc từ ảnh (màn Xác nhận, bảng Sửa dòng, mục "Chưa nhận ra") có dải ảnh cắt đúng vùng của hàng sau khi xoay thẳng, lấy từ bước dựng bảng (mục 1). Ảnh chỉ trong bộ nhớ tới khi rời màn, không lưu.
- **DSLD:**
  - Bản ghi nhãn của API DSLD có sẵn dạng cho từng dòng (`ingredientRows[].forms[].name`, vd. Vitamin C: "Calcium L-Ascorbate").
  - `build_dsld.py` đưa dạng vào `facts`, bộ ánh xạ điền `labelForm`, nên quét mã vạch ra luôn dạng chuẩn.
  - Nguồn hàng loạt: bản JSON đầy đủ của DSLD (584 MB, cùng đợt phát hành 16/01/2026 với bản đang đóng gói). Chủ dự án chọn 13/12/2026: phải có dạng của mọi chất, vì đây là điểm khác biệt chính của app.
  - Gọi API cho từng sản phẩm thì quá chậm: tối đa 1.000 yêu cầu mỗi giờ.
  - Thư viện nhãn lớn thêm khoảng vài MB.

### 4. Bắt số nghi sai

- **Dòng có %DV và chất có Daily Value của FDA** (bảng DV, xem mục Nguồn):
  - tính lượng mà %DV ngụ ý (beta-caroten ghi theo khối lượng thì đổi sang µg vitamin A trước khi so);
  - nếu lệch với số đọc được từ khoảng 3 lần trở lên (vd. 65 mg so với 6,5 mg ngụ ý từ 500%) thì dòng là "cần kiểm", kèm câu gợi ý số ngụ ý;
  - **chọn cách đọc khớp với %** (chủ dự án duyệt 13/12/2026): khi số lệch như trên, bộ đọc thử các cách đọc khác của **cùng chữ số trên nhãn**: thêm dấu thập phân bị mất ("65" thành 6,5 hay 0,65), bỏ dấu chấm đầu số không có số 0 (".25" thành 25). Đúng **một** cách đọc khớp chặt với % (chỉ lệch do làm tròn số %) thì dòng lấy số đó, vẫn là "cần kiểm", kèm câu nói rõ số đã đọc theo % trên nhãn. Không cách nào khớp, hay khớp nhiều cách, thì giữ số đọc được và câu gợi ý như trên. App không tạo số ngoài các cách đọc của chữ số trên nhãn, không đổi đơn vị.
  - số đọc được không lệch mà một cách đọc khác của cùng chữ số cũng khớp chặt với % (nhãn "Iron 1.4 mg 7%", OCR "Iron 14 ma 70": dấu % đọc thành 0, nên 14 mg gần 70% và 1,4 mg khớp 7%) thì không biết cách nào đúng: dòng "cần kiểm" với câu số có thể thiếu dấu thập phân, giữ số đọc được (15/12/2026).
  - người dùng sửa dòng thì bỏ cả hai câu: người dùng đã so với nhãn.
- **Không có %DV:** giữ các kiểm tra hiện có (số khá lớn, số mơ hồ `1.000`).

### 5. Không bỏ sót

- Hàng có lượng và đơn vị mà không thành dòng thành phần thì hiện ở cuối màn Xác nhận, mục "Chưa nhận ra", mỗi hàng một nút "Thêm". Chạm "Thêm" mở bảng Sửa dòng điền sẵn chữ và lượng.
- Mục "Chữ đã đọc từ ảnh" giữ như hiện nay.

### 6. Bộ thử từ nhãn thật của NIH DSLD

- **Lấy mẫu** (`tools/label_corpus/fetch_dsld_labels.py`):
  - khoảng 1.500 sản phẩm ngẫu nhiên, có phân tầng theo dạng bào chế (viên, nang, bột, nước, kẹo dẻo…);
  - mỗi sản phẩm lấy bản ghi nhãn từ API v9 làm đáp án (tên, dạng, lượng, đơn vị, %DV) và ảnh JPEG trong PDF nhãn;
  - nghỉ giữa các yêu cầu để không quá giới hạn của API (khoảng 3 giờ cho 1.500 nhãn);
  - ảnh chỉ để trong `tools/.cache`, không commit. Ngoại lệ (24/12/2026): `app/test/fixtures/dl_alpha/` có 26 ô ảnh nhỏ, mỗi ô chỉ gồm chữ quanh "d-alpha" hay "dl-alpha", và chữ ML Kit đọc ra của bốn nhãn, để test bước nhìn lại ở mục 2.
- **Ảnh như chụp điện thoại.** Nhãn DSLD phẳng và rõ, còn ảnh người dùng chụp thì không. Mỗi nhãn tạo thêm vài bản bằng Pillow:
  - cắt quanh khung bảng (như người dùng chỉ chụp phần bảng);
  - nghiêng 3–10°;
  - phối cảnh;
  - cong như lọ tròn;
  - mờ;
  - hạ độ phân giải (cạnh dài khoảng 1.000 px);
  - chói sáng.
- **Chạy OCR** (`tools/label_corpus/run_ocr_eval.py`):
  - một bản dev riêng cho công cụ đọc ảnh chạy ML Kit trên máy ảo, ghi khối, dòng, chữ, tọa độ, góc ra JSON;
  - script chấm từng dòng: đúng, sai lọt, sót, thừa.
- **Trong repo:**
  - một tập con khoảng 300 nhãn × 2 bản (phẳng, giống chụp), mỗi nhãn là JSON đã nén gồm chữ, tọa độ và đáp án, cỡ vài MB, đặt ở `app/test/fixtures/labels/`;
  - test Dart chạy bộ đọc mới trên tập con này ở CI;
  - bộ đầy đủ chạy tay trước mỗi PR đổi bộ đọc, kết quả ghi vào status.
- **Nhãn của chủ dự án** (B-complex, multi hai cột) dùng để thử lần cuối trên S24.

## Đo ảnh chụp (16/12/2026)

Bản giống chụp đọc hai lần như app (`photo+pcs`, 69 nhãn, 298 dòng): đúng 50,7%, sai lọt 1,3% (4 dòng), bỏ sót theo đặc tả 26,2%. Bản phẳng (`flat+crop2`) đạt cả hai ngưỡng (sai lọt 0,4%, bỏ sót 9,4%).

- Bỏ sót của ảnh chụp chủ yếu do OCR: trong 83 dòng sót, 43 dòng OCR không đọc ra số, 20 dòng có số mà mất hay sai đơn vị (bộ đọc không đoán mg hay µg). Chỉ khoảng 20 dòng còn đủ chữ để bộ đọc sửa; sửa hết thì bỏ sót vẫn khoảng 21%. Ngưỡng 10% cho ảnh chụp không đạt được chỉ bằng bộ đọc.
- Sai lọt còn lại chủ yếu do ảnh nghiêng làm hàng lệch một (tên chất nhận lượng và % của hàng dưới).
- **Đã thử và bỏ** (chủ dự án duyệt thử 16/12/2026): đánh dấu "cần kiểm" mọi dòng mà lượng không khớp chặt với số % trên nhãn. Trên ảnh chụp chỉ bắt thêm 1 dòng sai, trên bản phẳng thêm 71 dòng đúng phải kiểm; nới thành lệch từ 1,5 lần vẫn chỉ bắt 1 dòng, thêm 41 dòng đúng phải kiểm. Giữ luật lệch từ 3 lần ở mục 4. Hàng lệch có lượng khớp Daily Value cũ của chất khác cùng số (đồng và mangan đều 2 mg theo bảng cũ) thì không kiểm % nào bắt được.
- Đã sửa trong bộ đọc: gộp "Vitamin B 12" bị tách chữ, nhận "niacin" đọc sai một chữ.

## Đo lại và ảnh chụp có phối cảnh (16/12/2026, tối)

- Đo đúng đường đọc của app (đọc hai lần, `flat+crop2`) trên 629 nhãn: đúng 2567 (78,6%), **sai lọt 14 (0,4%)**, cần kiểm 346, **bỏ sót theo mục 5: 309 (9,5%)**. Hai tiêu chí dưới đạt trên bộ ảnh phẳng. Số "chưa đạt" ghi trước đây là của một lần đọc (`flat`: sai lọt 1,1%).
- Bộ giống chụp (`photo+pcs`, 69 nhãn): sai lọt 4 (1,3%), bỏ sót 26,2%, vẫn chưa đạt.
- Lỗi tìm ra ở bộ giống chụp: tên nghiêng khác cột số (phối cảnh), gom hàng theo đáy chữ thì cả dãy tên nhận lượng của hàng ngay dưới, không bị đánh dấu (nhãn 56187).
- Thử kéo dài từng hàng tên theo độ nghiêng riêng để ghép lại: bộ giống chụp tốt lên (sai lọt 4 → 2) nhưng bộ phẳng kém đi (14 → 18), vì trên nhãn cong ML Kit báo góc dòng tên lệch dù nhãn phẳng. Bỏ cách này.
- Giữ cách ghép cũ, chỉ thêm đánh dấu "cần kiểm" khi kéo dài hàng tên (cụm tên dài, không có lượng) theo độ nghiêng riêng mà lượng gần hàng tên khác hơn. Sai lọt: `flat+crop2` 14 → 14, `photo+pcs` 4 → 3, `flat` 37 → 36, `photo` 7 → 6; số dòng đúng không đổi.
- Còn lọt ở nhãn 56187: đồng nhận "10 mg 500%" của mangan, và % đó vẫn khớp vì đồng và mangan cùng mức 2 mg trong bảng Daily Value trước năm 2016, nên dòng được coi là đã đối chiếu. Không tách được bằng số %; từ 24/12/2026 đọc đúng nhờ nắn bảng cong (mục dưới).

## Nắn bảng cong (24/12/2026)

Đo trên cùng bộ ảnh, theo đường đọc của app (đọc hai lần), trước và sau khi thêm bước nắn:

| Bộ đo | Dòng đúng | Sai lọt | Cần kiểm | Bỏ sót theo mục 5 |
|---|---|---|---|---|
| Phẳng `flat+crop2`, 629 nhãn, 3.267 dòng | 2.567 → 2.616 (80,1%) | 14 → 9 (0,28%) | 346 → 313 | 309 → 304 (9,3%) |
| Giống chụp `photo+pcs`, 69 nhãn, 298 dòng | 151 → 178 (59,7%) | 3 → **0** | 63 → 43 | 78 → 74 (24,8%) |

- Ba dòng lấy nhầm số hàng dưới trong báo cáo kiểm toán nay đọc đúng và không cần kiểm: magie 133 mg (nhãn 273642), đồng 2 mg và kali 99 mg (nhãn 56187).
- Chín dòng còn lọt ở bộ phẳng là loại lỗi khác, không dòng nào lấy số của hàng dưới. Sáu dòng do OCR đọc sai chữ số hay mất dấu thập phân ("6,3 mg" thành "63 mg"). Ba dòng còn lại: mất đơn vị ở bảng có hai cột khẩu phần, dòng dạng bị nhận thành tên chất, và câu quảng cáo ngoài bảng.
- Thử thêm bằng cách uốn tọa độ OCR của khoảng 600 nhãn phẳng thành nhãn dán quanh lọ (3 lần mỗi mức, cùng bộ số ngẫu nhiên cho hai bản). Dòng đúng / sai lọt:

| Mức uốn | Trước | Sau |
|---|---|---|
| Chỉ nghiêng tới 12° | 78,9% / 1,6% | 81,6% / 1,2% |
| Cong nhẹ (lệch tới 1,5 lần chiều cao chữ) | 68,6% / 2,8% | 81,5% / 1,2% |
| Cong vừa (tới 3 lần) | 57,1% / 4,8% | 81,1% / 1,2% |
| Cong mạnh (tới 5 lần) | 48,9% / 7,2% | 79,5% / 1,5% |

- So mọi trường của mọi dòng trước và sau: 3.294 dòng giữ nguyên lượng, dạng và lượng tính vào giới hạn an toàn. Hai dòng cùng lượng mà đổi dạng hay phần axit folic, cả hai vẫn tính vào giới hạn. Tám chất không còn đọc ra vốn là dòng sai hay không có số, trước đó đã bị đánh dấu cần kiểm.
- Kém đi ở hai nhãn phẳng: magie (nhãn 259923) và axit pantothenic (nhãn 322955) trước đọc đúng, nay thiếu lượng và bị đánh dấu cần kiểm.
- Bộ giống chụp vẫn chưa đạt ngưỡng bỏ sót 10%: phần lớn do OCR không đọc ra chữ (mục "Đo ảnh chụp"). Ảnh giống chụp là ảnh mô phỏng, còn phải đo trên nhãn chụp thật.
- Giới hạn: bảng cong mạnh mà tên chất ngắn, cột số ở rất xa thì vẫn có thể lệch hàng.

## Nhìn lại "d-alpha" trên ảnh (24/12/2026)

Đáp án là dạng vitamin E mà DSLD ghi cho nhãn đó.

**Dạng của dòng vitamin E**, đường đọc của app, bộ phẳng `flat+crop2`, các nhãn đọc đúng lượng, trước và sau khi thêm bước nhìn lại:

| Nhãn in | Ra tự nhiên | Ra tổng hợp | Chưa rõ dạng (tính thận trọng) |
|---|---|---|---|
| "dl-alpha", 25 nhãn | 4 → **0** | 7 → 17 | 14 → 8 |
| "d-alpha", 54 nhãn | 42 → 43 | 0 → **0** | 12 → 11 |

- Ngoài dạng và chữ của vitamin E, không dòng nào trong 1.418 nhãn đổi lượng, đơn vị hay dấu "cần kiểm". Hai nhãn đổi tên sản phẩm gợi ý, vì tên đó lấy từ chữ có "d-alpha".

**Riêng bước nhìn ảnh**, ở mọi chỗ ML Kit đọc ra "d-alpha" trong bộ nhãn:

| Nhãn in | Số chỗ | Nhìn ra "d" | Nhìn ra "dl" | Không rõ |
|---|---|---|---|---|
| "dl-alpha", ảnh phẳng | 29 | **0** | 27 | 2 |
| "d-alpha", ảnh phẳng | 209 | 203 | **0** | 6 |
| "d-alpha", ảnh giống chụp | 24 | 19 | **0** | 5 |
| DSLD không ghi dạng, xem bằng mắt | 48 | 19 | 12 | 17 |

- Các ngưỡng đặt theo ba hàng đầu. Hàng cuối không dùng để đặt ngưỡng: cả 31 chỗ nhìn ra "d" hay "dl" đều đúng với chữ trên ảnh.
- Thử thêm 2.433 ảnh chữ tự vẽ (khoảng 60 phông, chữ nhỏ, mờ, nhiễu, nghiêng): "dl" nhìn nhầm thành "d" 3 trên 1.360, "d" nhầm thành "dl" 8 trên 1.073.

**Trên máy ảo**, bằng ML Kit và bước cắt ảnh thật của app. Bộ thử chỉ có hai nhãn "dl-alpha" ở bản giống chụp, nên tạo thêm bản này cho cả 30 nhãn "dl-alpha", cùng cách với bộ thử (mục 6):

| Nhãn in | Ảnh | Ra tự nhiên | Ra tổng hợp | Chưa rõ dạng | Không ra dòng vitamin E |
|---|---|---|---|---|---|
| "dl-alpha", giống chụp | 30 | **0** | 10 | 12 | 8 |
| "dl-alpha", phẳng | 10 | **0** | 7 | 3 | 0 |
| "d-alpha", giống chụp | 18 | 8 | **0** | 5 | 5 |
| "d-alpha", phẳng | 9 | 7 | **0** | 2 | 0 |

- Trong 30 ảnh giống chụp của nhãn "dl-alpha", ML Kit đọc ra "d-alpha" ở 9 ảnh. App sửa 5 ảnh thành tổng hợp, để 4 ảnh là chưa rõ dạng.
- Cái giá: hai ảnh nhãn "d-alpha" (331109 và ảnh giống chụp của 74834) trước đây ra đúng tự nhiên, nay thành chưa rõ dạng vì chữ mờ.
- Mỗi chỗ nhìn lại thêm khoảng 0,15 giây, lâu nhất 0,3 giây. Đọc cả ảnh trên máy ảo này thường mất 3–20 giây.
- Ảnh giống chụp là ảnh mô phỏng, còn phải đo trên nhãn chụp thật.

## Dạng in ở hàng dưới lượng (24/12/2026)

So mọi dòng của 1.418 nhãn trong bộ thử, trước và sau, theo đường đọc của app (bản phẳng và bản giống chụp):

- 28 dòng từ chưa rõ dạng thành có dạng, đều khớp dạng NIH DSLD ghi: vitamin E 14 (8 tự nhiên, 6 tổng hợp), folate 3, vitamin A 3, canxi 6, sắt 2.
- 10 dòng khác có thêm chữ dạng để xem.
- Vitamin E bản phẳng, các dòng đọc đúng lượng: đúng tự nhiên 43 → 51, đúng tổng hợp 18 → 24, chưa rõ dạng dù DSLD có ghi 19 → 5. Không dòng nào ra ngược loại.
- Không dòng nào đổi lượng, đơn vị hay dấu "cần kiểm"; số dòng không đổi.
- Quét mã vạch: 94.612 sản phẩm, 0 sản phẩm đổi.
- Thử 16.104 cách ngắt hàng của nhãn trộn nguồn, có dấu ngoặc bị đọc sai hay mất: quy tắc mới không làm thêm cách nào ra dạng tính nhẹ hơn.

Chưa làm: phần nêu dạng bắt đầu ở hàng có lượng rồi tràn xuống dưới (folate ở nhãn 249760, 320533).

## Đo trên ảnh chụp thật (30/12/2026)

Chủ dự án chụp 30 ảnh của 14 sản phẩm trên S24: nhãn Mỹ, Canada (song ngữ), Úc (bảng in thành đoạn văn), hộp và vỉ thuốc Việt Nam; nhiều lọ cong, có vệt lóa. Ảnh chỉ dùng để đo trên máy, không đưa vào repo. Chạy ML Kit và đường đọc thật của app trên máy ảo, ảnh thu về cạnh dài 2.500 điểm như khi chọn từ thư viện. Chấm 16 ảnh có bảng thành phần, trong đó 14 ảnh có chất app theo dõi (67 dòng):

| | Dòng đúng | Sai lọt | Cần kiểm | Không đọc ra | Trong đó sót theo mục 5 |
|---|---|---|---|---|---|
| Trước khi sửa | 50 (75%) | 3 | 3 | 11 | 10 (15%) |
| Sau khi sửa | 58 (87%) | 1 | 6 | 2 | 1 (1,5%) |

Bộ đọc được sửa dựa trên chính các ảnh này, nên số "sau" cho biết lỗi đã hết, chưa phải độ chính xác trên nhãn mới. Muốn có số đó phải chụp thêm sản phẩm khác.

**Đã sửa** (mọi chỗ phải đoán đều đánh dấu cần kiểm):

- Số % của cột bên trái dính đầu hàng ("125% Chloride 72 mg") làm clorua thành chất khác, còn selen thì mất.
- "10G mg" từng thành 10 g magie; nay là 100 mg.
- "Micrograms" mất hay thừa chữ ("micogams", "icrograms"), "25my", "1.4n9".
- Lượng IU không gán cho chất ngoài vitamin A, D, E.
- Bảng in thành đoạn văn: tên và phần nguồn ở hàng trên, lượng ở hàng dưới; chất mất lượng ra dòng để nhập.
- "Calcium pantothenate 2.18 mg, equiv. to pantothenic acid 2 mg": lấy 2 mg, không lấy khối lượng muối.
- Câu cảnh báo "in excess of 3000 micrograms retinol" từng thành 3.000 µg vitamin A.
- Hai dạng ngắt hai hàng ("magnesium bisglycinate," rồi "magnesium oxide) 200 mg") giữ đủ cả hai.
- Hàng mất chữ cái của vitamin ("Vtamin 25 mcg") vào "Chưa nhận ra", hay bỏ khi trùng dòng đã đọc.

**Chạy lại bộ mô phỏng**, trước và sau: `flat+crop2` đúng 2.695 → 2.699, sai lọt 9 → 9, sót 323 → 318, thừa 179 → 171, không nhãn nào mất dòng đúng; `photo+pcs` đúng 180, sai lọt 0.

**Còn lại:**

- Một dòng sai không có dấu cần kiểm: vanadi 10 mcg đọc thành 10 mg. Màn Xác nhận vẫn hiện câu nhắc kiểm lại đơn vị mg/µg, vì lượng này vượt giới hạn an toàn.
- Vỉ nhôm in chữ lên mặt dập nổi (vitamin C 500 mg): OCR không đọc ra chữ nào dùng được, phải nhập tay.
- Chữ bị vệt lóa che thì OCR đọc sai hay mất số: B12 2 µg thành 22 µg, iot, đồng và vitamin A mất lượng. Các dòng này đều bị đánh dấu cần kiểm.
- Đọc ảnh gốc 4.000 điểm không tốt hơn (đúng 52 so với 50, trước khi sửa), nên giữ cỡ 2.500.

Test: `app/test/domain/label_ocr/real_photo_rows_test.dart` (chỉ chép hàng chữ OCR).

### Thử trên S24 (30/12/2026)

Bản cài từ `main` sau PR #388, chọn ảnh từ thư viện: 6 lượt đọc, 8 ảnh của 6 sản phẩm. Ba ảnh của một lọ đọc trong khoảng 7 giây. Ảnh đi qua bộ chọn ảnh của máy nên chữ OCR khác lần đo trên máy ảo, lộ thêm các lỗi sau, đã sửa:

- **Lần đọc thứ hai mang theo chất đã đọc:** một hàng của lần hai được lấy vì chất còn thiếu, nhưng hàng đó hay hàng bên cạnh có cả chất lần đầu đã đọc đúng, nên sắt, kẽm, biotin ra hai dòng. Nay hàng của lần hai được đánh dấu (`SecondReadMerge.rereadLines`); cùng chất, cùng lượng, cùng đơn vị với dòng của lần đầu thì chỉ giữ một dòng. Hai hàng của cùng một lần đọc, hai ảnh khác nhau, hay lượng khác nhau vẫn giữ cả hai để người dùng so với nhãn.
- **Đơn vị chỉ còn chữ "m"** ("Selenium 55 m 100%"): chất mà nhãn luôn in bằng µg, hay luôn in bằng mg, thì ra lượng với đơn vị đó và cần kiểm (khớp số % thì không). Hàng phải mở đầu bằng đúng tên chất. Chất in bằng cả hai (đồng, mangan) vẫn để trống lượng.
- Câu cảnh báo quá liều có số lạ dính trước lượng ("in excess of 3 3000 micrograms retinol") từng thành 3.000 µg vitamin A.
- "Thiamine nitrate 700 micrograms equiv. to Thiamine" mà mất lượng tương đương: từng ghi 700 µg (khối lượng muối), nay để trống lượng. Lượng ở hàng dưới thì lấy lượng đó.
- "Vtarnin E" (chữ m đọc thành "rn") là vitamin E. Tên chỉ là phần cuối của ngoặc ở hàng trên ("terahydrate) 5 micrograms") thì cần kiểm. Khối lượng muối đọc hỏng không thành dạng của vitamin.
- Quay lại từ màn Xác nhận, màn quét không còn ghi "Đang đọc chữ trên ảnh…".

Chấm lại ảnh thật: đúng 59 trên 67 dòng, sai lọt 1. Bộ mô phỏng `flat+crop2`: đúng 2.700, sai lọt 9, sót 317, thừa 164, không nhãn nào mất dòng đúng; `photo+pcs` không đổi. Bản sửa chấm lại trên PC từ chữ OCR đã lưu, chưa cài lại lên S24.

Test: `app/test/domain/label_ocr/real_photo_s24_test.dart`.

## Tiêu chí đạt

- [ ] Nhãn B-complex (một cột): đủ 10 dòng, đúng chất và lượng (6,5 mg riboflavin, 8,5 mg B6, 12 µg B12, 300 µg biotin), có dạng của 9 dòng. Riêng 6,5 và 8,5: nếu OCR vẫn mất dấu chấm thì dòng là "cần kiểm" có số ngụ ý, không được hiện như đã đúng.
- [ ] Folate L-5-MTHF ghi µg DFE (kể cả khi OCR đọc sai một chữ trong tên dạng) là folate tự nhiên, không vào giới hạn axit folic.
- [ ] Nhãn hai cột: không dòng nào nhận số của chất khác mà không đánh dấu cần kiểm.
- [ ] Mọi hàng có lượng và đơn vị đều thành dòng thành phần hoặc nằm trong "Chưa nhận ra".
- [ ] Dạng trên nhãn lưu, sửa, hiện được ở các màn đã nêu; sao lưu rồi khôi phục vẫn còn; nâng lược đồ từ v11 giữ nguyên dữ liệu cũ.
- [ ] Trên bộ thử DSLD (bản phẳng và bản giống chụp), tính trên các dòng của chất app theo dõi:
  - **Sai lọt ≤ 0,5%.** Sai lọt là dòng sai chất, sai lượng hay sai đơn vị mà không bị đánh dấu "cần kiểm". Hiện là 6,5%.
  - **Bỏ sót ≤ 10%.** Không tính hàng nằm trong "Chưa nhận ra". Hiện là 51,9%.
  - Tỷ lệ dòng đúng hoàn toàn báo con số trước và sau, không đặt ngưỡng.
- [ ] Tập con của bộ thử chạy trong CI, không được tụt so với lần ghi trước.
- [ ] Vitamin E (24/12/2026): trên bộ thử DSLD, không nhãn "dl-alpha" nào ra dạng tự nhiên, không nhãn "d-alpha" nào ra dạng tổng hợp. Nhìn ảnh không rõ thì dòng là chưa rõ dạng.
- [ ] Dạng ở hàng dưới lượng (24/12/2026): ra cùng dạng như in cùng hàng. Nhãn trộn hai nguồn, ngắt hàng ở chỗ nào cũng không thành dạng tính nhẹ hơn.

## Ngoài phạm vi

- Gợi ý, xếp hạng hay so dạng tốt, xấu; so giá.
- Đổi cách tính giới hạn hay mức khuyến nghị theo dạng mới (vd. B12 methylcobalamin so với cyanocobalamin): nguồn không đặt số khác nhau.
- Tự cập nhật sản phẩm đã lưu.

## Chia PR

1. Bộ ảnh thử, dựng bảng từ OCR, bộ đọc một hàng ra một dòng (mục 1, 2, 6). Sửa lỗi, không đổi giao diện.
2. Dạng trên nhãn: lược đồ, màn, sao lưu (mục 3), sau khi thiết kế UX được duyệt.
3. "Chưa nhận ra", kiểm %DV, ảnh hàng trên nhãn (mục 3, 4, 5).

## Đã chốt (chủ dự án 12/12/2026)

- Dùng %DV của FDA chỉ để bắt lỗi đọc số. Cần thêm một dòng vào bảng chuẩn tham chiếu trong AGENTS.md, ghi rõ phạm vi này. Mở rộng 13/12/2026: được dùng để chọn giữa các cách đọc của cùng chữ số trên nhãn, dòng vẫn cần kiểm (mục 4).
- Tải dữ liệu và nhãn NIH DSLD làm bộ thử và nguồn dạng; dạng hàng loạt lấy từ bản JSON đầy đủ (13/12/2026).
- Bộ thử chính là nhãn DSLD (nhãn thật, có đáp án), không dựa vào vài nhãn của chủ dự án.
- Duyệt cùng thiết kế UX (13/12/2026): ảnh hàng trên nhãn, lần uống lưu dạng trên nhãn, đổi tên ba ô chọn cách tính.

## Câu hỏi còn mở

Không còn. Nguồn dạng hàng loạt: bản JSON đầy đủ của DSLD (chủ dự án chọn 13/12/2026).
