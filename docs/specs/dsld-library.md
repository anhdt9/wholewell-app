# Đặc tả: Thư viện thực phẩm bổ sung NIH DSLD (mã vạch & tìm kiếm offline)

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dsld-library.md](../design/dsld-library.md)
Thứ tự MVP: Bổ sung sau Việc 5 trong [docs/status.md](../status.md)

## Mục tiêu
Cho phép người dùng quét mã vạch (hoặc tìm theo tên) các sản phẩm thực phẩm bổ sung bán tại Mỹ từ cơ sở dữ liệu mở **NIH Dietary Supplement Label Database (DSLD)** hoàn toàn offline trên máy, tự động điền bảng thành phần chuẩn hóa và khẩu phần vào màn xác nhận trước khi lưu vào tủ thuốc cá nhân.

## Người dùng và tình huống
- Người dùng mở tab **Bổ sung → Thêm sản phẩm**, đưa mã vạch UPC/EAN trên lọ thực phẩm bổ sung (hàng Mỹ như Sports Research, NOW Foods, Nature Made, Kirkland, Doctor's Best…) vào khung quét.
- Thay vì phải chụp ảnh nhãn và chỉnh sửa từng dòng OCR, app tra ra ngay tên sản phẩm, khẩu phần, đơn vị đếm và danh sách thành phần từ gói `dsld_library.db` đi kèm bản cài.

## Ràng buộc
- **Nguồn hợp pháp & miễn phí (CC0):** Chỉ dùng dữ liệu từ **NIH DSLD** (`https://dsld.od.nih.gov/`, `https://dsldapi.od.nih.gov/`, giấy phép CC0 1.0 Universal). Không dùng Open Food Facts hay nguồn cộng đồng/trả phí.
- **Đóng gói sẵn trong bản cài (`AGENTS.md`):** Dữ liệu đi kèm bản cài đã ký, chạy 100% offline, không tải ngầm từ máy chủ.
- **Kiểm soát dung lượng APK/AAB:** Lọc chỉ giữ `Market Status = On Market` có mã vạch hợp lệ (8–14 chữ số). Giữ các cột cần cho tra cứu, tính toán và tham khảo nhãn (`dsld_id`, `barcode`, `product_name`, `brand_name`, `serving_size`, `supplement_form`, `suggested_use`, `other_ingredients`, và bảng `facts`; từ 15/12/2026 bỏ `net_contents`, `facts.dv_percent` vì app không đọc, loại và nhóm giá trị hằng ngày lưu mã số: [dsld-slim](dsld-slim.md)); loại bỏ `LabelStatements` (tuyên bố pháp lý), `CompanyInformation` (địa chỉ công ty). Đóng gói dạng nén `app/assets/dsld_library.db.gz`, giải nén 1 lần vào bộ nhớ ứng dụng khi khởi động.
- **Tá dược (`other_ingredients`):** Chỉ hiển thị nguyên văn mục *"Thành phần khác (theo nhãn)"* để người dùng tự đọc và tham khảo; tuyệt đối **không** tự suy diễn hay gắn cảnh báo độc tính/y tế (vì không thuộc chuẩn NASEM/UL).
- **An toàn & xác nhận:** Mọi thành phần nạp từ DSLD vẫn đi qua `UnitConverter.convertIntakeLine`, kiểm tra hợp lý (`checkIngredientSanity`) và màn **Xác nhận thành phần** để người dùng kiểm tra trước khi lưu (không tự động lưu mù vào kho).

## Nguồn
- **NIH Office of Dietary Supplements — Dietary Supplement Label Database (DSLD):**
  - Trang chủ & Bulk Download (JSON/CSV): `https://dsld.od.nih.gov/`
  - REST API tham chiếu: `https://dsldapi.od.nih.gov/`
  - Giấy phép: CC0 1.0 Universal (Public Domain).

## Thiết kế kỹ thuật

### 1. Bộ dựng gói Python (`tools/build_dsld.py`)
- Tải và đọc bản bulk JSON/CSV chính thức từ NIH DSLD (lưu cache cục bộ ngoài git hoặc trong thư mục tạm khi build).
- Chuẩn hóa mã vạch (`upc`/`barcode`): bỏ khoảng trắng, gạch ngang, chuẩn hóa cả dạng 12 số (UPC-A) và 13 số (EAN-13 thêm `0` đầu) để quét mã nào cũng khớp.
- Ánh xạ tên chất DSLD → `nutrient_id` của `reference_pack.json` (tái sử dụng từ điển ánh xạ chuẩn, tách `Vitamin A` / `beta-caroten` / `retinol`, `Folate` µg DFE vs `Folic Acid` µg, `Vitamin E` d-alpha vs dl-alpha, hợp chất canxi/sắt). Chất không có trong gói giữ `free_name`.
- Xuất `app/assets/dsld_library.db.gz` (nén gzip từ SQLite chỉ đọc có index trên `barcode`, `facts(dsld_id)` và `FTS5` trên `product_name`, `brand_name`) và `app/assets/dsld_library_manifest.json` (chứa `sha256` bản nén và bản giải nén, số lượng sản phẩm, ngày dữ liệu DSLD).
- Theo khảo sát thực tế bản CSV ngày 16/01/2026: `94.612` sản phẩm `On Market` có mã vạch 8–14 số, `819.817` dòng thành phần, `88.160` dòng `other_ingredients` → file SQLite chưa nén `107,68 MB`.
- Cột `facts.form` (thêm 13/12/2026, [label-reading-accuracy](label-reading-accuracy.md) mục 3): dạng trên nhãn của từng dòng lấy từ bản JSON đầy đủ cùng đợt (`ingredientRows[].forms[].name`, kể cả dòng con), ghép với dòng CSV theo tên, lượng, đơn vị, nhóm giá trị hằng ngày, đúng thứ tự (từ 26/12/2026; trước đó chỉ theo tên nên hàng trùng tên đứng liền nhau lấy nhầm dạng của hàng đầu); nhiều dạng nối bằng dấu phẩy; vitamin A, E giữ thêm phần nhãn ghi (mục 5). Ghép được 819.817/819.817 dòng, 233.919 dòng có dạng; tệp nén 23,8 → 25,3 MB. Không có CSV thì `python tools/build_dsld.py --forms-only` lấy thư viện đang đóng gói (kiểm mã băm theo manifest) rồi điền lại mọi thứ lấy từ JSON.
- **Cấp của hàng và khẩu phần của từng lượng** (thêm 26/12/2026, mục 6), cũng lấy từ JSON vì CSV bỏ mất:
  - `facts.level`: 0 là hàng chính, từ 1 là hàng con của hàng gần nhất phía trên có cấp nhỏ hơn (293.540 dòng). Trống là lượng khác của cùng hàng với dòng đứng trước: cột khẩu phần khác, nhóm giá trị hằng ngày khác (38.435 dòng).
  - `facts.serving_id`: khẩu phần của lượng này, chỉ có khi bảng ghi nhiều cột (59.165 dòng). `products.amount_serving_id`: khẩu phần mà cả bảng tính theo, chỉ có khi khác `serving_size` (11.933 sản phẩm). Cả hai trỏ tới bảng `servings`.
  - `fact_percents` (thêm 29/12/2026, [dong-nhan-khong-ghi-luong](dong-nhan-khong-ghi-luong.md)): số % của 6.162 dòng mà nhãn không ghi lượng. App chỉ dùng để báo chất đó không được tính.
  - Các dòng của một sản phẩm xếp theo thứ tự trên nhãn, hàng con ngay dưới hàng tổng. DSLD để lệch ở 621 sản phẩm.
  - Tệp nén 22,9 → 23,3 MB; tệp trên máy 86,0 → 88,0 MB.

### 2. Gói Dart `packages/dsld_library`
- Tương tự `packages/food_library`: kiểm tra `SHA-256` từ `dsld_library_manifest.json` trước khi mở chỉ đọc (`OpenMode.readOnly`).
- API chính:
  - `Future<DsldProduct?> findByBarcode(String barcode)` (tra cả `barcode`, `0 + barcode`, hoặc bỏ `0` đầu nếu dài 13 ký tự).
  - `Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30})`.
  - `Future<DsldProductDetail?> getDetail(int dsldId)`. Mỗi `DsldFact` có `level`, `sameRow` (lượng khác của hàng trước), `serving`; `DsldProductDetail.amountServing` là khẩu phần của cả bảng khi khác `servingSize` (mục 6).

### 3. Luồng tra cứu trong `app/`
- Tại `ScanProductScreen`:
  1. Quét mã vạch → kiểm `diary.findProductByBarcode(code)` (sản phẩm đã lưu trong máy) → nếu có, mở thẳng `ProductDetailScreen`.
  2. Nếu chưa có trong máy → kiểm `dsldLibrary?.findByBarcode(code)` → nếu tìm thấy, chuyển sang `ConfirmIngredientsScreen` điền sẵn đầy đủ thành phần, tên sản phẩm, đơn vị đếm, `unitsPerServing`, `barcode` (và nút `[Xác nhận tất cả]` để duyệt nhanh trong 1 chạm).
  3. Nếu chưa có trong DSLD → tiếp tục chụp ảnh nhãn (Document Scanner + OCR) hoặc nhập tay như hiện tại.

### 4. Lỗi và biên
- Tệp `dsld_library.db` hỏng / sai SHA-256: báo trạng thái nhẹ không mở thư viện DSLD, app vẫn chạy bình thường với OCR và nhập tay (không crash).
- Mã vạch có nhiều phiên bản/lô `On Market` trên DSLD (cùng UPC): cho chọn phiên bản trên sheet (toàn bộ `dsld_library.db.gz` chỉ chứa `On Market`, loại bỏ hoàn toàn `Off Market`).
- Sản phẩm DSLD có chất không rõ dạng (`vitE`, `calcium` dạng chưa rõ...): giữ `form = unknown` để engine tính thận trọng và đánh dấu trên màn xác nhận. Khi nào thì coi là rõ dạng: mục 5.

### 5. Dạng chất để tính (thêm 24/12/2026, kiểm toán dinh dưỡng D02)

Trước đó app hiện đúng dạng DSLD ghi nhưng phép tính luôn dùng "chưa rõ dạng". Viên chỉ có beta-caroten bị tính hết là vitamin A có sẵn (retinol), có thể báo vượt giới hạn nhầm.

- **Chất dùng dạng:** vitamin A, vitamin E, folate (phần tính vào giới hạn, hệ số đổi đơn vị), canxi (lời nhắc uống canxi carbonat cùng bữa), sắt (tên dạng ở nguồn của chất). Chất khác: dạng chỉ là chữ để xem.
- **Cách đọc:** ghép tên, dạng, lượng, đơn vị của dòng thành chữ như nhãn in, vd. "Vitamin A (as Beta-Carotene) 7500 mcg RAE", rồi đọc bằng chính bộ đọc nhãn. Cùng một chữ nhãn thì quét mã vạch và chụp ảnh cho cùng dạng. Lần đọc này chỉ lấy dạng; chất, lượng, đơn vị giữ như trước.
- **Vẫn là "chưa rõ dạng"**, giới hạn tính thận trọng, khi:
  - tên dòng không phải tên chất, vd. "Quatrefolic" mà trường dạng ghi "Folic Acid";
  - nhãn chỉ nêu một phần ("60% Beta-Carotene") hoặc có thêm nguồn retinol;
  - đọc lại ra chất, lượng hay đơn vị khác;
  - folate ghi theo µg DFE và có axit folic; methylfolate ghi theo khối lượng.
- **Chữ dạng của vitamin A, E giữ thêm phần nhãn ghi mà tên dạng của DSLD bỏ mất.** `tools/build_dsld.py` lấy từ `forms[].percent`, `notes`, `description`:
  - vitamin A: số phần trăm khác 100%, nguồn retinol chỉ có trong ghi chú, và chữ nối ("and Beta Carotene" thành "Vitamin A and Beta-Carotene");
  - vitamin E: nhãn ghi "DL-Alpha" mà tên dạng ghi "D-Alpha" thì theo nhãn.
- **Dòng trùng:** một dòng rõ dạng và một dòng chưa rõ dạng của cùng chất cũng phải kiểm, vì có thể là cùng một lượng ([audit-logic-2026-12](audit-logic-2026-12.md), mục 3). Tổng và phần nằm trong tổng thì ghép trước khi tới đây (mục 6).
- **Tên dòng là tên hợp chất khoáng** ("Magnesium Oxide 500 mg", thêm 25/12/2026, D04): số có thể là của cả hợp chất nên dòng phải kiểm, tên hợp chất hiện ở chỗ dạng trên nhãn. Quy tắc chung với ảnh nhãn ở [label-scan-inventory](label-scan-inventory.md), mục B1.8. Có 1.818 dòng như vậy ở 1.361 sản phẩm.
- **Tên dòng là tocopherol khác alpha hay hỗn hợp** ("Gamma-Tocopherol 270 mg", "Mixed Tocopherols 60 mg", thêm 25/12/2026, D04): là thành phần khác, không cộng vào vitamin E. Quy tắc cũng ở mục B1.8 nói trên. Có 692 dòng như vậy ở 509 sản phẩm.
- **Tên dòng là beta-caroten, ghi mg hay µg** ("Beta-Carotene 15 mg", thêm 25/12/2026, D04): là khối lượng beta-caroten, 2 µg tính là 1 µg vitamin A. Quy tắc cũng ở mục B1.8 nói trên. Có 70 dòng như vậy ở 68 sản phẩm.
- **Tên dòng là chất khác có tên gần giống vi chất** ("Zembrin (Sceletium tortuosum)", "Nicotinamide Riboside", thêm 25/12/2026): là thành phần khác, không cộng vào vi chất. Quy tắc cũng ở mục B1.8 nói trên. Có 448 dòng như vậy ở 412 sản phẩm.
- **App dùng thêm nhóm mà DSLD xếp cho mỗi hàng** (vitamin, khoáng, chất béo, thực vật, hỗn hợp…; thêm 25/12/2026):
  - Tên sai một, hai chữ ("Magnesuim", "Phosphorous") chỉ nhận là vi chất khi DSLD xếp hàng vào vitamin, khoáng, chất xơ hay đường. Ở nhóm khác, tên phải đúng chữ.
  - Hàng ở nhóm khác có tên một vi chất, mà nhãn **đã ghi lượng ở hàng của chính chất đó**, thì không cộng thêm. Hợp chất là thành phần khác: "Calcium HMB 1.5 g" cạnh "Calcium 330 mg", "Phosphatidylcholine 25 mg" cạnh "Choline 41 mg" (624 dòng ở 542 sản phẩm). Tổng của hỗn hợp thì bỏ như các tiêu đề hỗn hợp khác: "Velositol Amylopectin Chromium Complex 2 g" cạnh "Chromium 1000 mcg".
  - Nhãn **không có hàng của chính chất đó** thì số vẫn là lượng của chất như trước, nhưng dòng phải kiểm và hiện tên trên nhãn: "Phosphatidylcholine 420 mg". Thêm 794 dòng phải kiểm ở 718 sản phẩm.
  - Nguồn (nhãn A): 21 CFR 101.36. Theo (b)(2)(ii)(B), lượng vitamin, khoáng ghi trên nhãn là "the amount of the vitamin or mineral included in one serving of the product". Theo (c)(1), vitamin, khoáng nằm trong hỗn hợp cũng phải ghi ở hàng riêng. Tra 25/12/2026 bằng Claude in Chrome ở [GovInfo](https://www.govinfo.gov/content/pkg/CFR-2023-title21-vol2/xml/CFR-2023-title21-vol2-sec101-36.xml) (bản in 2023; mục này sửa lần cuối 21/12/2018, giống bản hiện hành đã tra 28/11/2026).
- **Tên dòng là tên khác hay tên dạng của vi chất** ("Vitamin B9", "Nicotinic Acid", "Coenzyme B12", "Vit. C", thêm 26/12/2026): là vi chất đó. Quy tắc cũng ở mục B1.8 nói trên. Riêng "Vitamin H" là biotin chỉ khi lấy từ DSLD.
- **Tên dòng là tên thương mại** ("PureWay-C", "ChromeMate", "OptiZinc", thêm 26/12/2026). Nhãn in "Vitamin C (as PureWay-C) 250 mg" thì DSLD ghi hàng "PureWay-C 250 mg", dạng "Vitamin C". App không giữ danh sách tên thương mại mà chỉ dựa vào dữ liệu của chính hàng đó:
  - **Nhận khi đủ các điều kiện:** DSLD xếp hàng vào vitamin hay khoáng; hàng có nhóm giá trị hằng ngày (`dvGroup`); đơn vị không phải gam; trường dạng nêu đúng một vi chất, cùng nhóm với hàng. Tên thương mại hiện ở chỗ dạng trên nhãn.
  - **Phải kiểm** khi trường dạng chỉ ghi hợp chất khoáng: "MOXiO3 1035 mg" dạng "ozonated Magnesium Oxides". Số có thể là của cả hợp chất.
  - **Vẫn là thành phần khác** khi tên hàng là phần còn lại của hợp chất ("Sulfur" dạng "Magnesium Sulfate", "Silicon" dạng "Calcium Silicate"), khi chất thuộc nhóm khác ("Cobalt" ở nhóm khoáng, dạng "Vitamin B12"), hay khi hàng ghi theo gam ("Magtein 2 g").
  - **Không cộng thêm** khi hàng khác đã ghi lượng của chính chất (mục 6).
  - Đối chiếu với dữ liệu gốc của NIH: 386 dòng ở 345 sản phẩm nay nhận đúng nhóm chất của NIH. Trong 347 dòng có in số %, 327 dòng khớp số %; 20 dòng còn lại lệch vì DSLD gõ sai số, sai đơn vị ("ChromeMate 120 mg 100%") hay nhãn tính % theo mức khác.
- **Dấu `;` trong tên DSLD** thay cho dấu phẩy ("Vitamin E; Natural", "Chondroitin Sulfate; Sodium"), nên không tách thành hai chất. Riêng ở tên hỗn hợp thì `;` ngăn các chất.
- **Sản phẩm đã lưu không tự đổi.** Sửa dạng ở thành phần của sản phẩm.
- **Giới hạn đã biết:** ở 814 sản phẩm, dòng beta-caroten trong DSLD không có số phần trăm lẫn ghi chú. Nếu nhãn thật ghi "một phần" thì app không biết. "Thành phần khác" của các sản phẩm này không nhắc nguồn retinol nào.
- **Vi chất chưa nhận ra (rà 26/12/2026, trước khi dựng lại thư viện ở mục 6):** còn 73 sản phẩm, trước là 365. Nhiều nhất là tên thương mại mà DSLD xếp vào nhóm khác ("Ferrochel", "OptiZinc" ở 22 sản phẩm). Ngoài ra có hàng không ghi dạng ("Quali-C 1005 mg"). Các dòng này hiện là thành phần khác, không tính vào vi chất.

### 6. Dựng lại bảng thành phần: mỗi chất tính một lần (thêm 26/12/2026, kiểm toán dinh dưỡng D03)

CSV của DSLD tách mỗi hàng của nhãn thành nhiều dòng (mỗi cột khẩu phần, mỗi nhóm giá trị hằng ngày một dòng) và bỏ mất chỗ thụt vào của hàng con. Trước đó app lấy mọi dòng, nên 3.774 sản phẩm có một vi chất ở từ hai dòng, đa số là tính hai lần. Nay `DsldLabelTable` (`app/lib/domain/dsld_label_table.dart`) dựng lại bảng của nhãn từ cấp của hàng và khẩu phần của từng lượng (mục 1), rồi `DsldIngredientMapper` ghép các hàng của cùng một chất. App chỉ dùng tên, dạng, lượng và cấu trúc của nhãn, không thêm tỷ lệ hợp chất nào.

**Khẩu phần điền sẵn** là của các lượng trong bảng, không phải của khẩu phần nhãn in đầu tiên. Nhãn ghi "uống 1–3 viên" thì `serving_size` là "1 Tablet(s)", còn lượng là của 3 viên (DSLD 253002).
- DSLD ghi số viên cạnh mỗi lượng. Kiểm bằng hộp (số lượng tịnh chia số khẩu phần mỗi hộp) ở 8.174 nhãn mà số đó khác khẩu phần in đầu tiên: 7.858 nhãn (96%) đúng theo số cạnh lượng.
- Hộp lại khớp một khẩu phần khác in trên nhãn thì giữ cả hai số, và app để trống cho người dùng nhập.
- Trước đó app điền sai số viên ở 2.770 trong 43.178 sản phẩm có ghi lượng vi chất. Ở 2.685 sản phẩm, mỗi viên bị tính cao hơn thật, thường gấp 2–3 lần.

**Nhiều cột khẩu phần** (1.760 nhãn) thường là nhiều cách uống một thứ: "1 viên" và "2 viên", trẻ em và người lớn. Lấy một cột, xét lần lượt:
1. cột ghi "Adults"; cột mà hơn nửa số dòng so với giá trị hằng ngày của người lớn và không ghi cho trẻ em; các cột còn lại;
2. cột ghi "từ … tuổi trở lên" ("Ages 4+", "4 years of age and older");
3. cột ghi nhiều vi chất nhất; khẩu phần nhãn in; khẩu phần nhỏ nhất.

Bộ nhiều loại viên uống cùng nhau, mỗi cột một loại, thì lấy mọi cột và để trống số viên. Nhận ra khi hai cột không có chất chung ("1 viên vitamin", "1 viên DHA"), hay lượng các chất chung không theo một tỷ lệ. Có 9 sản phẩm.

**Nhóm người.** Hàng chỉ ghi cho trẻ dưới 4 tuổi hay thai phụ thì bỏ khi chất đó đã có hàng của người lớn. Một hàng có nhiều lượng khác nhau (pha nước, pha sữa) thì lấy lượng nhỏ nhất và phải kiểm.

**Hàng con cùng chất với hàng tổng** là một phần của tổng, nên mỗi tổng chỉ giữ một bên. Tên và dạng của bên kia đưa vào chỗ dạng trên nhãn.
- Thường giữ hàng tổng: "Vitamin B6 6.6 mg" gồm "Pyridoxal 5-Phosphate 3.96 mg" và "Pyridoxine Hydrochloride 2.64 mg".
- Giữ hàng con khi lượng của chất nằm ở đó: hàng tổng không ghi lượng; hàng tổng là khối lượng hợp chất ("Magnesium 2000 mg" dạng "Magnesium Orotate" gồm "Magnesium 126 mg"); số % in ở hàng con ("Magnesium 1000 mg" gồm "Magtein 72 mg 17%").
- Vitamin A gồm beta-caroten và retinol cộng lại đúng bằng tổng (sai không quá 5%): giữ hai hàng con, vì chỉ retinol tính vào giới hạn an toàn. Không cộng đủ thì giữ tổng, tính cả vào giới hạn.
- Folate µg DFE gồm axit folic µg: một dòng, kèm lượng axit folic để so với giới hạn. Axit folic ghi mg mà lớn hơn cả tổng là gõ nhầm đơn vị ("Folate 400 mcg DFE" gồm "Folic Acid 120 mg"), không lấy.

**Hàng ngang cấp mang tên của chất đã có hàng ghi lượng** thì không cộng khi:
- là tên hợp chất, vì số là khối lượng của cả hợp chất: "Iron 65 mg" và "Ferrous Sulfate 325 mg";
- là nguồn mà hàng của chất nêu ở chỗ dạng: "Choline 200 mg" dạng "Choline Bitartrate" và "Choline Bitartrate 500 mg"; "Vitamin C 1000 mg" dạng "PureWay-C" và "PureWay-C 1111 mg";
- nằm trong hỗn hợp, không có giá trị hằng ngày riêng: "Vitamin D 25 mcg" và "Vitamin D3 1000 IU" trong hỗn hợp.

Hai lượng riêng thì giữ cả hai để người dùng kiểm: "Iodide 7.5 mg" và "Iodine 5 mg", vitamin K1 và K2, "MecobalActive 1000 mcg" và "Vitamin B12 1000 mcg" dạng khác (DSLD 320976).

**Hàng vi chất DSLD gõ hai lần liền nhau**, giống hệt nhau: lấy một (28 hàng).

Nguồn (nhãn A): 21 CFR 101.36(b)(2)(ii)(B) và (c)(1), đã dẫn ở mục 5: hàng của chất ghi lượng có trong cả khẩu phần, kể cả phần nằm trong hỗn hợp.

**Kết quả trên cả thư viện** (94.612 sản phẩm). Hàng thứ hai là kiểm độc lập: số % in trên nhãn có trong bản JSON gốc, không dùng trong các quy tắc trên.

| | Trước | Nay |
|---|---|---|
| Sản phẩm có một vi chất ở từ hai dòng (nay đa số là hai lượng riêng thật, vd. vitamin K1 và K2) | 3.774 | 740 |
| Tổng của một chất cao hơn 1,4 lần số tính từ % in trên nhãn | 6.253 | 2.422 |
| Sản phẩm vượt một giới hạn khi uống một khẩu phần (nam 30 tuổi) | 6.088 | 5.540 |

Có 685 sản phẩm hết báo vượt ở ít nhất một chất (magie 200, folate 157, niacin 101, vitamin A 99, kẽm 81, canxi 45…); không sản phẩm nào báo thêm. Trong 8.468 tổng đổi, số % in trên nhãn khớp số mới ở 6.502 chỗ, chỉ khớp số cũ ở 467 chỗ. Phần lớn 467 chỗ này là nhãn ghi nhiều lượng (pha nước, pha sữa), nên dòng đều phải kiểm. Phần còn lại đã xem: nhãn tính % theo chuẩn khác, hay hai cách đổi đơn vị.

**Giới hạn đã biết:**
- DSLD gõ sai thì app sai theo: sai số ("Folic Acid 100 mcg" dưới "Folate 1667 mcg DFE", 264194), sai đơn vị (folate "5 mcg DFE" gồm 3 mg methylfolate, 291788; "Vitamin D3 13.5 mg", 317594), đảo hai cột (12227), đảo hàng tổng với hàng con ("Calcium 1200 mg" gồm "Calcium Citrate 252 mg", 4954).
- Hàng tổng không ghi lượng, hai hàng con là khối lượng của hai hợp chất: vẫn là hai dòng phải kiểm (sắt ở 264205, 278684).
- Hai lượng riêng của vitamin A mà DSLD ghi một hàng làm con của hàng kia: chỉ còn một (14494, 177596).
- Lượng ghi ở bảng và ghi lại trong hỗn hợp, cả hai đều có giá trị hằng ngày: vẫn là hai dòng phải kiểm (axit folic 200 µg ở 58343).
- Ba sản phẩm trẻ em không có vitamin D, vì DSLD chỉ ghi ở cột của trẻ nhỏ: 277408, 277411, 291224.

## Tiêu chí đạt
- [ ] `tools/build_dsld.py` dựng được `dsld_library.db` + `dsld_library_manifest.json` từ dữ liệu bulk NIH DSLD thật, kèm script kiểm tra mẫu ngẫu nhiên.
- [ ] `packages/dsld_library` kiểm `SHA-256`, tra cứu `findByBarcode` (UPC-A 12 số & EAN-13 13 số) và `searchByName`, có unit test pass.
- [ ] `ScanProductScreen` tra tuần tự: máy → DSLD → OCR → nhập tay, có widget test với `FakeDsldLibrary` / DB mẫu nhỏ.
- [ ] Toàn bộ CI (`dart analyze/test`, `flutter analyze/test`) pass và dung lượng APK nằm trong giới hạn hợp lý.
- [x] Mục 5: cùng chữ nhãn cho cùng dạng dù quét mã vạch hay đọc ảnh. Nhãn chỉ nêu một phần là beta-caroten hoặc có thêm nguồn retinol vẫn tính cả vào giới hạn.
- [x] Mục 6: hàng con, nhiều cột khẩu phần, tên hợp chất không làm một chất bị tính hai lần; số viên điền sẵn khớp với lượng. Kiểm trên thư viện thật ở `dsld_real_library_serving_test`.

## Ngoài phạm vi
- **Gọi API mạng `dsldapi.od.nih.gov` lúc chạy app:** App giữ 100% offline ở MVP (nếu muốn tra API online khi không có trong gói sẽ bàn riêng).
- **Hàng Úc / Nhật / Việt Nam không có trong DSLD:** Vẫn dùng OCR + nhập tay (hoặc bổ sung bảng riêng ở bước sau).

## Quyết định đã chốt (26/11/2026)
1. **Phạm vi lọc dữ liệu (Phương án B):** Chỉ giữ các sản phẩm **`onMarket = true` có mã vạch hợp lệ (8–14 chữ số)** (`94.612` sản phẩm, `819.817` dòng thành phần từ bản CSV ngày 16/01/2026).
2. **Giữ `other_ingredients`:** Giữ cột `other_ingredients` (`+9,35 MB` chưa nén) để hiển thị nguyên văn *"Thành phần khác (theo nhãn)"*, không gắn cảnh báo y tế.
3. **Nén gói tài sản:** Đóng gói `app/assets/dsld_library.db.gz` và giải nén 1 lần sang thư mục dữ liệu ứng dụng khi mở lần đầu.
4. **Thứ tự Git:** PR #17 đã gộp vào `main`; triển khai trên nhánh mới `feat/dsld-library`.
