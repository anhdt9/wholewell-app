# Kiểm toán dinh dưỡng WholeWell ngày 24/12/2026

**Bản kiểm tra** `2ea691e` trên `main` · Flutter 3.50.1 · Windows · [Mã và truy vấn tái hiện](audit-dinh-duong-2026-12-24-tai-hien.md)

**Khuyến nghị tạm hoãn mở rộng thử nghiệm bên ngoài.** Có hai đường bỏ sót cảnh báo cần xử lý trước. Bộ đọc có thể bỏ hết retinol trên nhãn vitamin A hỗn hợp. Trong bộ ảnh mô phỏng chụp, một dòng magie 133 mg bị nhận thành 5 mg, đúng bằng lượng kẽm ở dòng kế tiếp. Ở chiều ngược lại, 11 nhãn một thành phần ghi beta-caroten bị tính thành retinol khi giữ cách tính mặc định. Chưa đạt tiêu chí của dự án về cảnh báo và đơn vị. Đây là đánh giá rủi ro sản phẩm, không phải kết luận y khoa về người dùng.

## Thứ tự xử lý đề xuất

| Ưu tiên | Việc | Điều kiện để đóng |
|---|---|---|
| P0 | D01 · Bỏ sót vitamin A dạng có sẵn | Nhãn hỗn hợp không thể thành beta-caroten thuần. Lịch, xem trước, sau ghi và lịch sử đều giữ đúng phần retinol. |
| P0 | D19 · Có thể lấy nhầm lượng từ hàng kế tiếp | Đo riêng ảnh phẳng và giống chụp, kiểm thêm dạng chất và lượng thực sự đi vào cảnh báo. |
| P1 | D02–D07 · Nhãn, đổi đơn vị, chất trùng, EPA + DHA | Cùng nhãn và khẩu phần cho cùng kết quả dù nhập tay, đọc chữ hay dùng mã vạch. Không cộng đồng thời tổng và phần đã nằm trong tổng. |
| P1 | D08–D12 · Thư viện món, đường bổ sung, tỷ lệ năng lượng, CSV | Mọi phần đã biết được giữ lại. Tổng chưa đầy đủ phải nhận ra được ở nơi người dùng quyết định. |
| P2 | D13–D18 · Dữ liệu chưa đủ, sai số, lịch và các nhánh ít gặp | Tái kiểm bằng các ca bên dưới sau khi thống nhất cách hiển thị và xử lý. |
| Cần quyết định | Q1–Q4 · Chuyển tuổi, phạm vi nguồn, độ tuổi vận động, truy vết | Chủ dự án đối chiếu các điểm đã chốt với quy định chung. Không tự thay chuẩn. |

Các ví dụ hàm lượng cao dùng để kiểm biên, không phải liều dùng. Với OCR và mã vạch, **người dùng vẫn phải xác nhận**. Các kết quả bên dưới mô tả điều xảy ra nếu giữ nguyên dữ liệu app đã đọc. Chưa có bằng chứng người dùng thật bị ảnh hưởng.

## Phạm vi và kết quả kiểm độc lập

| Hạng mục | Kết quả |
|---|---|
| Mức theo tuổi và giới | Đối chiếu từng ô theo đúng thứ tự nhóm, đơn vị và loại RDA/AI ở 16 nhóm, gồm cả 6 nhóm chưa mở cho người dùng MVP. **560/560** ô mục tiêu, **360/360** ô có giới hạn, **136/136** ô chưa xác định khớp [NASEM, Phụ lục J](https://www.ncbi.nlm.nih.gov/books/NBK545442/). Dùng bảng 2, 3, 4, 8, 9. Không đếm lặp retinol và axit folic. Natri kiểm riêng. Đây là bảng trong pack trước khi áp dụng chuyển tuổi, đạm theo cân nặng và các quy tắc của app. |
| Năng lượng | 8 phương trình người lớn khớp hệ số [NASEM 2023](https://www.nationalacademies.org/read/26818/chapter/2). 664 tổ hợp tuổi 18–100, hai giới, bốn mức vận động đều đúng điều kiện có mục tiêu từ tuổi 19. Chưa đánh giá độ chính xác dự đoán cho từng cá nhân. |
| Đường và natri | [Dietary Guidelines 2025–2030](https://www.realfood.gov/documents/DGA.pdf) nêu tối đa 10 g đường bổ sung/bữa và dưới 2.300 mg natri/ngày từ tuổi 14. App dùng quy ước đã duyệt chỉ báo **lớn hơn** 2.300. Ở đúng mốc không nên diễn đạt là đã đạt yêu cầu “dưới”. Giới hạn natri do dự án chọn từ hướng dẫn này. |
| Phạm vi giới hạn | 107.568 phép so với ngưỡng có hiệu lực, mỗi lần một chất, ba nguồn, ba mức 99,9%, 100%, 100,1%, ở ngày, lịch và trung bình hai ngày giống nhau. Không sai ca nào. Đã kiểm riêng magie, niacin, vitamin E, retinol và axit folic. Phép thử này không bảo đảm dữ liệu đầu vào, phép cộng nhiều dòng hay cách trình bày đúng. |
| Vận động | 57/57 cặp mã và MET khớp bảng trực tuyến của [2024 Adult Compendium](https://pacompendium.com/adult-compendium/). Mốc tuần, quy tắc phút mạnh và ngày tăng cơ phù hợp khung [HHS, bản 2](https://odphp.health.gov/sites/default/files/2019-09/Physical_Activity_Guidelines_2nd_edition.pdf). Xem Q3 về phạm vi tuổi và bài tự thêm. |
| Thực phẩm | 7.553 món gồm 7.519 món USDA và 34 công thức mẫu, 17.757 khẩu phần, 203.757 dòng chất. So ba tệp USDA đã lưu tại máy với 27 mã ánh xạ trực tiếp trong `tools/build_food_library.py:130–158`. **140.070/140.070** dòng dương khớp trị số sau đổi đơn vị. Phép so này chưa xác nhận ý nghĩa sinh học của mã nguồn, phần tăng cường hoặc công thức. Nguồn [USDA FoodData Central](https://fdc.nal.usda.gov/download-datasets/). |
| Thư viện nhãn | 94.612 sản phẩm, 819.817 dòng, 6 sản phẩm không có dòng. Đã quét dữ liệu đóng gói, kiểm các điều kiện nghi vấn bằng truy vấn và đưa mẫu chọn có chủ đích qua bộ ánh xạ Dart. Không suy tỷ lệ lỗi chung từ mẫu. [NIH DSLD](https://ods.od.nih.gov/research/Dietary_Supplement_Label_Database.aspx) lưu nội dung nhãn, không xác nhận hàm lượng bằng xét nghiệm. |
| Toàn vẹn và kiểm thử | Hai bản `reference_pack.json` giống nhau. Hai CSDL qua `integrity_check`, khớp mã băm trong manifest, cả tệp DSLD nén. `python tools/verify_pack.py` qua. 505 test engine, 10 thư viện món, 8 thư viện nhãn, 306 nhật ký và 1.765 app qua, tổng **2.594**, 4 bỏ qua. App chạy `flutter test --no-pub -r expanded --exclude-tags golden`. |

Đã lần theo luồng khai báo, hồ sơ và thận trọng, nhập món, công thức, quét và nhập bổ sung, khẩu phần, lịch và tính trùng, lịch dùng chung, ghi từ nhắc giờ, nhật ký, Hôm nay, chi tiết, lịch sử, nước, buổi tập, báo cáo. Kiểm ở mức mã nguồn, dữ liệu, test có sẵn và phép thử bổ sung. Chưa thử camera, máy thật, thông báo hệ điều hành, khôi phục trên thiết bị hay ảnh golden Linux. Không kiểm toán bảo mật, pháp lý hoặc điều trị. Chưa đối chiếu từng ảnh nhãn, tên dịch món hoặc từng dòng DSLD với bao bì. Việc kiểm nguồn ngoài ngày 24/12 dùng web và tệp công khai, chưa làm vòng Claude in Chrome khi sửa chuẩn. Không thay số, quy tắc hoặc mã ứng dụng.

## Phát hiện cần ưu tiên

### D01 · P0 · Nhãn vitamin A hỗn hợp có thể mất toàn bộ retinol

> **Đã sửa 24/12/2026**, xem mục 326 trong [status.md](status.md). Phần bên dưới mô tả bản `2ea691e` trước khi sửa. Sản phẩm đã lưu trước đó không tự đổi.

**Đã tái hiện từ văn bản, không cần chữ OCR bị sai.** Hồ sơ nam 30 tuổi, một khẩu phần. Dòng thử `Vitamin A (50% as beta-carotene and 50% as vitamin A palmitate) 9000 mcg RAE` cho `beta_carotene`, lượng vitamin A 9.000 µg RAE, không có khóa retinol, không đánh dấu chưa chắc và không có cờ. Phần dạng có sẵn theo tỷ lệ này là 4.500 µg, vượt mức 3.000 µg. Nếu đổi chữ thành `retinyl palmitate`, app lại đếm toàn bộ 9.000 µg vào giới hạn theo cách thận trọng.

- `app/lib/domain/supplement_label_parser.dart:441–494,1178–1179` nhận biết retinyl, retinol, preformed nhưng bỏ sót một số cách ghi ester. `packages/health_engine/lib/src/units.dart:147–176` loại toàn bộ phần được gắn beta-caroten. [NIH ODS về vitamin A](https://ods.od.nih.gov/factsheets/VitaminA-HealthProfessional/) hướng dẫn dùng tỷ lệ vitamin A có sẵn khi nhãn có nhiều nguồn.
- Chỉ phân loại beta-caroten thuần khi nhãn đủ rõ. Nếu chưa xác định phần còn lại, phải yêu cầu kiểm dạng và giữ ước tính thận trọng. Phân biệt phần trăm nguồn với phần trăm giá trị hằng ngày. Kiểm thêm trường hợp tách dòng, acetate, palmitate, chỉ ghi một phần trăm và 100% beta-caroten.
- Kiểm lại sản phẩm cũ nếu còn chữ dạng. Khi không còn bằng chứng gốc, cần người dùng xác nhận lại thay vì tự sửa lịch sử.

### D02 · P1 · Luồng mã vạch hiện tên dạng nhưng phép tính vẫn dùng dạng chưa rõ

> **Đã sửa 24/12/2026**, xem mục 328 trong [status.md](status.md). Phần bên dưới mô tả bản `2ea691e` trước khi sửa. Sản phẩm đã lưu trước đó không tự đổi.

`app/lib/domain/dsld_ingredient_mapper.dart:65–96` và `_mapFact` tạo dòng giả từ tên, số và đơn vị, lưu riêng `f.form` để hiển thị. Có xử lý riêng cho methylfolate DFE. Các ví dụ dưới đã chạy bằng dữ liệu đóng gói, một khẩu phần mỗi nhãn.

| Mã DSLD và trường dạng | Kết quả mặc định | Điểm cần kiểm |
|---|---|---|
| 202268 · Beta-Carotene, 7.500 µg RAE | Tính cả 7.500 µg retinol, đánh dấu chưa chắc | Nếu chỉ có beta-caroten thì phần retinol bằng 0. |
| 72967 · Folic Acid, 400 µg | 400 µg DFE và 400 µg axit folic | Cùng chữ dạng ở dòng OCR cho 680 µg DFE và 400 µg axit folic theo hệ số nhãn. |
| 201672 · D-Alpha-Tocopherol, 268 mg | 132,66 mg so mục tiêu, 541,41 mg so giới hạn | Nếu xác nhận đây là lượng alpha-tocopherol tự nhiên thì cả hai là 268 mg. |
| 925 · Calcium Carbonate, 1.200 mg canxi | Giữ đúng 1.200 mg nguyên tố nhưng dạng nội bộ chưa rõ | Quy tắc uống cùng bữa theo dạng carbonat không nhận ra. Không nhân lại tỷ lệ hợp chất khi nhãn ghi canxi nguyên tố. |

**Đã kiểm cả 11/11** sản phẩm chỉ có một dòng Vitamin A, trường dạng đúng `Beta-Carotene`, đơn vị `mcg RAE` và lượng trên 3.000. Tất cả đều đưa toàn bộ lượng vào retinol trước khi sửa tay. Có 428 sản phẩm với dạng và đơn vị này ở mọi mức dương, gồm cả nhãn nhiều dòng. Con số 428 là phạm vi rà lại. [FDA về đổi đơn vị](https://www.fda.gov/media/129863/download) và [NIH ODS về canxi](https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/).

**Cách kiểm khi sửa** Cho hai luồng dùng chung cách nhận dạng. Khi chữ tên, dạng và đơn vị mâu thuẫn, phải giữ nguyên văn và yêu cầu so nhãn. Chỉ ghép dữ liệu khi chắc cùng chất, cùng khẩu phần và đúng đối tượng.

### D03 · P1 · Một nhãn có thể bị tính cả dòng tổng lẫn thành phần con

> **Đã sửa 26/12/2026** cho quét mã vạch, xem mục 341 trong [status.md](status.md). Thư viện DSLD ghi thêm hàng nào là hàng con, lượng nào của khẩu phần nào, nên app dựng lại được bảng của nhãn. DSLD 272971 nay còn hai dòng: beta-caroten 4.500 µg và vitamin A palmitate 3.000 µg; tổng 7.500, phần so giới hạn 3.000. Hai lượng riêng của một chất vẫn là hai dòng phải kiểm. Phần bên dưới mô tả bản trước khi sửa. Sản phẩm đã lưu trước đó không tự đổi.

DSLD 272971 có Vitamin A 7.500 µg, Beta-Carotene 4.500 µg, Vitamin A Palmitate 3.000 µg. Bộ ánh xạ trả ba dòng vitamin A. Nếu giữ cả ba thì tổng là **15.000**, phần so giới hạn là **10.500**. Hai số thành phần cộng đúng bằng tổng là tín hiệu phải kiểm, chưa chứng minh đơn vị của mọi dòng giống nhau. Giao diện có kiểm trùng cùng chất và cùng dạng, nên có thể yêu cầu duyệt riêng, nhưng xác nhận cả ba dòng vẫn cộng cả ba.

`app/lib/domain/dsld_ingredient_mapper.dart:65–125`, `app/lib/ui/supplements/view_models/confirm_ingredients_view_model.dart:144–193`. Cần xử lý quan hệ tổng và phần con như đã làm cho folate, giữ khả năng có hai dòng độc lập thật. Không tự xóa dựa vào phép cộng gần đúng.

### D04 · P1 · Nhầm khối lượng chất hoặc hợp chất với lượng tương đương

> **Đã sửa 25/12/2026**, xem mục 335, 337 và 338 trong [status.md](status.md). Khoáng: nhãn có ghi lượng của chính chất thì app lấy số đó; chỉ ghi tên hợp chất thì dòng phải kiểm, app không tự quy đổi. Vitamin E: tocopherol khác alpha và hỗn hợp tocopherol là thành phần khác, không cộng vào vitamin E. Beta-caroten: hàng mang tên beta-caroten ghi mg hay µg là khối lượng beta-caroten, 2 µg tính là 1 µg vitamin A. Phần bên dưới mô tả bản trước khi sửa. Sản phẩm đã lưu trước đó không tự đổi.

| Văn bản thử riêng lẻ | Kết quả | Rủi ro |
|---|---|---|
| `Beta-Carotene 6000 mcg` | 6.000 µg RAE, chắc chắn | Nếu là khối lượng beta-caroten bổ sung thì theo FDA là 3.000 µg RAE. Nhãn ghi sẵn µg RAE cần được giữ nguyên. |
| `Magnesium oxide 600 mg` và `Zinc gluconate 100 mg` | 600 mg magie và 100 mg kẽm nguyên tố, chắc chắn | Không đủ căn cứ khi chữ chỉ cho biết lượng hợp chất. Nhãn `Magnesium (as magnesium oxide)` lại là trường hợp công bố nguyên tố. |
| `Mixed Tocopherols 100 mg` | 49,5 mg vitamin E, 202,02 mg tính giới hạn, có cờ chưa chắc | Tổng tocopherol không xác định được lượng alpha-tocopherol. Có thể cộng tiếp dòng tổng với vitamin E như DSLD 10854. |

Kiểm `supplement_label_parser.dart:180–201,700–768`, `edit_ingredient_screen.dart:145–151,267–285`, `units.dart:152–155,204–229,290–294`. Tách tên, cơ sở công bố và đơn vị. Không tự thêm tỷ lệ nguyên tố khi gói chưa có. Giữ lý do chưa tính và cho sửa riêng phần cần xác minh. Tham chiếu [FDA](https://www.fda.gov/media/129863/download), [NIH ODS về magie](https://ods.od.nih.gov/factsheets/Magnesium-HealthProfessional/), [kẽm](https://ods.od.nih.gov/factsheets/Zinc-HealthProfessional/) và [vitamin E](https://ods.od.nih.gov/factsheets/VitaminE-HealthProfessional/).

### D05 · P1 · Vitamin E tổng hợp theo mg có thể báo vượt ngay tại ngưỡng

> **Đã sửa 26/12/2026**, xem mục 344 trong [status.md](status.md). Dòng ghi mg đổi thẳng 1 mg trên nhãn = 2 mg dạng tổng hợp; 500 mg ra đúng 1.000 mg, chưa vượt. Phần bên dưới mô tả bản trước khi sửa. Câu `todayUlScopeSynthetic` và ngưỡng 1.500 IU của vitamin E tự nhiên đã sửa 27/12/2026, mục 348. Lần uống đã ghi giữ số cũ.

[Hướng dẫn FDA, chú thích 6](https://www.fda.gov/media/129863/download) và [NIH ODS](https://ods.od.nih.gov/factsheets/VitaminE-HealthProfessional/) cho quan hệ trực tiếp giữa 1 mg alpha-tocopherol công bố và 2 mg all-rac. Với dòng `Vitamin E (as dl-alpha tocopheryl acetate) 500 mg` trên bảng công bố, app đi vòng qua IU, tính `500 / 0,45 × (1000 / 1100)` thành **1.010,10 mg**, báo vượt. Quan hệ trực tiếp ra **1.000 mg**, bằng ngưỡng người lớn. Cả 216 dòng vitamin E tăng cường trong thư viện món dùng hệ số 2.

`packages/health_engine/lib/src/units.dart:232–294`, `tools/build_food_library.py:231–243`, `tools/build_pack.py:509–519`. Dùng quan hệ đúng với đơn vị gốc và cơ sở công bố, kiểm riêng mg trên nhãn, khối lượng este, IU và dạng không rõ. Câu `todayUlScopeSynthetic` ở `app/lib/l10n/app_vi.arb:4591` còn nói “chỉ tính dạng tổng hợp” trong khi engine tính cả alpha-tocopherol tự nhiên bổ sung. Kiểm cả chữ ở thẻ vượt.

### D06 · P1 · Chất trùng dùng sai đơn vị cho giới hạn và có thể mất dòng axit folic

> **Đã sửa 25/12/2026**, xem mục 336 trong [status.md](status.md). Tổng và giới hạn hiện theo axit folic, retinol; phần tính vào giới hạn của từng sản phẩm cộng lại đúng bằng tổng, cho cả vitamin E tổng hợp, canxi và sắt chưa rõ dạng. Phần bên dưới mô tả bản trước khi sửa.

Hai sản phẩm, mỗi sản phẩm 600 µg axit folic. `byNutrient` trả hai lượng **1.020 µg DFE**, tổng tính giới hạn **1.200 µg axit folic** và giới hạn **1.000 µg axit folic**. `supplement_overlap_screen.dart:65–111` lấy cùng đơn vị của folate cho tất cả, khiến hai số cuối mang nhãn µg DFE. `forProduct` còn trả rỗng khi hai dòng gốc là `folicAcid`, nhưng trả folate khi ghi cùng lượng bằng `folate` dạng axit folic.

`app/lib/domain/use_cases/supplement_overlap_use_case.dart:94–130,161–198,212–236` tính từng sản phẩm theo tổng dinh dưỡng và cộng theo phạm vi giới hạn. Với 1.800 µg RAE retinol và 1.800 µg RAE beta-caroten, tổng theo lịch hiện 1.800. Cần ghi rõ đại lượng mỗi dòng, nhóm theo chất sau chuyển đổi, lấy đơn vị của khóa giới hạn và trình bày sao cho các phần cộng lại đúng tổng được ghi tên.

### D07 · P1 · Hôm nay cộng EPA và DHA hai lần

> **Đã sửa 25/12/2026**, xem mục 331 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa. Tổng tính lại từ lần uống đã ghi nên các ngày cũ cũng hiện đúng.

Nhãn giả có 1.000 mg dầu cá, tổng EPA + DHA 600 mg, EPA 360 mg và DHA 240 mg. Chi tiết sản phẩm lấy **600 mg** và hiện 60%, Hôm nay lấy **1.200 mg** cho đúng một lần uống. Quét theo tên dòng tìm thấy 36 nhãn có cả dòng chung và hai thành phần riêng, cần kiểm từng nhãn trước khi kết luận. Ví dụ DSLD 64203 có tổng 1.000 và hai phần 734, 267 mg.

`omega3_purity.dart:118–160` đã tách dòng chung, `nutrient_groups.dart:239–249,480` cộng tất cả. Dùng cùng cách chọn dòng trong từng lần uống, rồi mới cộng các lần. Tỷ lệ trên nhãn chỉ mô tả hàm lượng, không đánh giá chất lượng sản phẩm.

## Thực phẩm, năng lượng và báo cáo

### D08 · P1 · Mất phần đường đã biết trong công thức mẫu

> **Đã sửa 25/12/2026**, xem mục 331 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa. Món và lần uống đã ghi không tự đổi.

Một bát `recipe:canh-chua-ca` 300 g gồm 6 g đường trắng USDA 2710258, tương ứng **5,9976 g đường bổ sung**. Nước dùng USDA 171609 chưa rõ đường bổ sung. `tools/build_food_library.py:356–419` xóa toàn bộ dòng đường của công thức khi một nguyên liệu thiếu số. Hai bát cùng bữa đã có ít nhất **11,9952 g** từ đường trắng. App báo chưa rõ nhưng không phát cờ vượt 10 g từ hai bát đó. Chép thành món nhà nấu lại giữ phần đường đã biết theo `app/lib/domain/home_recipe_food.dart:37–67`.

Cần giữ đồng thời tổng tối thiểu đã biết và cờ còn thiếu. Nếu phần đã biết vượt mốc thì vẫn phải báo. Nếu phần đã biết chưa vượt thì không kết luận cả bữa dưới mốc. Thử một bát kèm 5 g đã biết từ món khác, hai bát, món nhà nấu và ghi lại bữa. [Hướng dẫn về đường bổ sung](https://www.realfood.gov/documents/DGA.pdf) và [phương pháp FPED của USDA](https://www.ars.usda.gov/ARSUserFiles/80400530/pdf/fped/FPED_1718.pdf#page=52).

### D09 · P1 · Có retinol nhưng tổng vitamin A bằng 0

> **Đã sửa 25/12/2026**, xem mục 331 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa. Món và lần uống đã ghi không tự đổi.

Có **26 món USDA** chứa retinol dương, thiếu dòng vitamin A tổng. Ví dụ `usda:2346386` kem tươi béo có 327 µg retinol/100 g, chỉ sinh khóa `retinol`. Engine đưa 327 vào giới hạn mà tổng vitamin A là 0. Khi đây là nguồn duy nhất, phần đóng góp ở Chi tiết còn bỏ món do tổng khóa `vitA` bằng 0.

Kiểm `tools/build_food_library.py:145–146,204–215`, `packages/food_library/lib/src/repository.dart:33–52`, `nutrient_detail_view_model.dart:649–660`. [FDA](https://www.fda.gov/media/129863/download) quy đổi 1 µg retinol thành 1 µg RAE. Khi thiếu tổng, phần đã biết ít nhất bằng lượng retinol tương đương. Không cộng lại retinol khi USDA đã có tổng. Chiều ngược lại, 43 món có vitamin A dương và thiếu trường retinol trong tệp gốc, cần phân biệt với trường đo bằng 0.

### D10 · P1 · Món nhà nấu có thể hiện đủ calo dù thiếu nguyên liệu

> **Đã sửa 25/12/2026**, xem mục 333 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa. Áp dụng cho năng lượng, đạm, béo, bột đường; vi chất chưa phân biệt được 0 với thiếu số. Lần ghi cũ giữ số cũ.

Ghép 100 g cơm `usda:2708403` (129 kcal) với 10 g dầu đậu phộng `usda:1750348` (93,4 g béo/100 g, thiếu trường năng lượng). Khẩu phần trọn món có thêm 9,34 g béo nhưng báo **129 kcal, đã biết năng lượng**. Có 50 món USDA thiếu dòng năng lượng. Dùng cùng nguyên liệu trên đường công thức mẫu thì script bỏ tổng năng lượng chưa đủ.

`home_recipe_food.dart:37–78` cộng trường nào có rồi giữ dấu đầy đủ riêng cho đường. `packages/journal_db/lib/src/models.dart:157–165` suy có năng lượng từ việc tồn tại một dòng và mặc định món thư viện đủ ba chất. Cần truyền trạng thái từng thành phần qua lưu, sửa, chép bữa và CSV. Giữ riêng trường hợp nguồn công bố 0. Không tự điền số thiếu. [Tài liệu Foundation Foods](https://fdc.nal.usda.gov/Foundation_Foods_Documentation/).

### D11 · P1 · Phần trăm đạm, béo, bột đường có thể đảo kết luận

> **Đã sửa 26–27/12/2026**, xem mục 343 và 346 trong [status.md](status.md): ngày chỉ ghi viên bổ sung không còn hiện ba tỷ lệ 0%; năng lượng của cồn vào mẫu số; ngày chỉ có món không có đạm, béo, carb không còn bị so. Còn lại: rượu, bia nhập theo nhãn chưa có ô cồn. Phần bên dưới mô tả bản trước khi sửa.

`packages/health_engine/lib/src/assessment.dart:173–208` dùng mẫu số là tổng của ba chất quy đổi 4/9/4. Màn Hôm nay so các tỷ lệ đó với khoảng theo **tổng năng lượng**. Với 100 g `usda:2710618`, USDA công bố 58 kcal, 0,9 g đạm, 0,27 g bột đường, 0 g béo, 7,7 g cồn. App xếp đạm **76,92%**, trong khi 3,6/58 là **6,21%**. Tỷ lệ đạm chuyển từ dưới sang trên khoảng. Có 108 món trong tập USDA đã chọn có cồn dương.

Khi tổng năng lượng bằng 0, hàm còn trả ba tỷ lệ 0 và trạng thái dưới khoảng. Ngày chỉ ghi viên kẽm vẫn qua điều kiện `hasIntake` (`today_view_model.dart:521`, `today_screen.dart:274`, `energy_macro_card.dart:141–150,216–246`). Cần xác định rõ mẫu số, phần năng lượng khác và điều kiện không đánh giá. Không đồng nhất chênh lệch giữa 4/9/4 và kcal công bố với lượng cồn. Xem [NASEM về khoảng phân bố năng lượng](https://www.nationalacademies.org/read/10872/chapter/7) và [bảng khoảng theo nhóm tuổi](https://www.ncbi.nlm.nih.gov/books/NBK545442/).

### D12 · P1 · CSV biến dữ liệu chưa biết thành 0 hoặc “không vượt”

> **Đã sửa 25/12/2026**, xem mục 332 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa. Màn Hôm nay không đổi. Phần tăng cường chưa tách (D13) vẫn vào tệp như trong app.

**Đã xuất CSV bằng hàm thật với nhật ký giả.** Nam 30 tuổi, có một món chỉ khai retinol và 1.500 ml nước. Phần vi chất ghi tổng nước 0 L, mức 3,7 L, đạt 0%, trong khi phần Nước ghi 1.500 ml. Phần năng lượng ra 0 kcal. Không có dữ liệu natri vẫn ra 0 mg và “không” vượt. Tổng nước trong bảng NASEM bao gồm nước từ thức ăn. Nhật ký nước uống riêng không đủ để tính tỷ lệ này.

`app/lib/domain/report_builder.dart:155–173,194–260,285–296` duyệt cả nhóm đa lượng trong phần vi chất, ghi tổng và tỷ lệ mà không truyền đủ cờ dữ liệu. Cần loại phép so tổng nước khỏi bảng này, giữ ml đã ghi ở phần nước, phân biệt trống, 0, tổng từng phần và chưa xác định vượt. Đổi tên đơn vị nội bộ như `ug_DFE` sang ký hiệu người đọc hiểu. Thử cả chế độ thận trọng, ẩn calo và ngày chỉ uống bổ sung. [Đặc tả nước](specs/water-reference.md) và [báo cáo](specs/report-export.md).

## Các phát hiện cần sửa tiếp

### D13 · P2 · Cùng chất có thể được tính khác nhau tùy đường ghi món

> **Đã xử lý 27/12/2026**, xem mục 348 trong [status.md](status.md). Bảng Cảnh báo không còn khẳng định trong ngày có món chưa tách axit folic và ghi số món; Chi tiết niacin và màn nhập theo nhãn nói rõ phần nào tính vào giới hạn. Số liệu USDA vẫn không tách được.

- **Niacin và vitamin E.** Thư viện gán toàn bộ 6.995 dòng niacin dương, kể cả công thức, vào nguồn thực phẩm. Không dòng nào tính giới hạn niacin. Ngược lại, `label_food_builder.dart:160–174` mặc định cả niacin và vitamin E nhập theo nhãn là tăng cường. Người dùng không có trường tách lượng vốn có và lượng được thêm. Mẫu 36 mg niacin nhập tay vào giới hạn đủ 36 mg. Không thể suy ra 36 mg niacin tổng đều được bổ sung chỉ từ tên dòng.
- **Folate.** 162 món USDA chỉ còn folate tổng không tách nguồn, cộng 7 công thức bị ảnh hưởng. Bánh mì gối trắng 2758993 ghi 157 µg tổng/100 g. App đưa vào 157 µg DFE và không có axit folic để xét giới hạn. Chưa thể kết luận món này có bao nhiêu axit folic.
- **Phạm vi nguy cơ.** Nhãn nhắc ở `food_portion_screen.dart:165–166` là hợp lý. Khi gom ngày lại mất tình trạng chưa tách nguồn, trong khi `todayAlertsUlEmpty` khẳng định không có chất nào vượt. Cần phân biệt “Chưa thấy vượt trong phần đã tính” với “Còn món chưa tách được phần tăng cường”. Không tự đếm mọi niacin thực phẩm vào ngưỡng. [NASEM về phạm vi giới hạn](https://www.ncbi.nlm.nih.gov/sites/books/NBK545442/table/appJ_tab8/?report=objectonly).

### D14 · P2 · Một số chất được hiển thị chính xác hơn khả năng dữ liệu

> **Đã xử lý 27/12/2026**, xem mục 348 trong [status.md](status.md). Chi tiết niacin, ALA, omega-6 nói số liệu món ăn thiếu phần nào; iốt, biotin, molypden không còn bị xếp "dưới mức". Florua không lấy (chủ dự án chọn).

| Trường nguồn | Cách xử lý và phạm vi |
|---|---|
| Niacin USDA 1167 | `build_food_library.py:151` gán mg niacin thành mg NE. 945 món có cả niacin và tryptophan dương. Ví dụ 174276 có 1,44 mg niacin và 1,12 g tryptophan/100 g. Theo quy ước 60 mg tryptophan tương đương 1 mg NE, tổng lý thuyết xấp xỉ 20,11 mg NE. Đây là minh họa chênh lệch định nghĩa. Không dùng con số đó để so giới hạn niacin hoặc suy ra lượng hấp thu thực tế. [NIH ODS về niacin](https://ods.od.nih.gov/factsheets/Niacin-HealthProfessional/). |
| PUFA 18:3 và 18:2 | `build_food_library.py:198–199` dùng trường không phân loại thay cho ALA và axit linoleic khi thiếu trường đặc hiệu. Có 6.166 món chỉ có 1270 dương và thiếu 1404, 6.470 món có 1269 dương và thiếu 1316. Không đồng nhất toàn bộ đồng phân với một dạng cụ thể. [NIH ODS về ALA](https://ods.od.nih.gov/factsheets/Omega3FattyAcids-HealthProfessional/) và [bộ dữ liệu USDA](https://fdc.nal.usda.gov/download-datasets/). |
| Florua, iốt, biotin và molypden | Có 100 món SR Legacy đã chọn có lượng florua dương ở mã 1099, đơn vị µg, nhưng không đưa vào app. Iốt, biotin, molypden lần lượt có 48, 112, 69 dòng dương trong thư viện. Cảnh báo thiếu dữ liệu toàn thư viện không xác định được mức đủ của từng ngày. Không đổi thẳng µg thành mg theo tỷ lệ 1:1. |

Các số đếm dựa trên tệp gốc trước khi loại dòng 0. Ưu tiên nêu rõ phần có dữ liệu và giới hạn của phép so. Nếu bổ sung hệ số, thực hiện theo quy trình kiểm nguồn của dự án.

### D15 · P2 · Thiếu kiểm tra quan hệ giữa các số cùng khẩu phần

> **Đã sửa 27/12/2026**, xem mục 348 trong [status.md](status.md). Phần bên dưới mô tả bản trước khi sửa.

Trong cùng 100 g, nhập 8 g bột đường, 2 g đường tổng, 12 g đường bổ sung. Hàm dựng món vẫn đưa 12 g vào nhật ký. Nhập 400 µg DFE kèm 400 µg axit folic thì hàm tự đẩy tổng thành **680 µg DFE** do lấy phần tự nhiên tối thiểu bằng 0. Không có cảnh báo mâu thuẫn cho hai ca này. Trong ví dụ gộp ở phụ lục, cảnh báo duy nhất là niacin.

`app/lib/ui/food/widgets/label_food_screen.dart:313–319,446–498`, `app/lib/domain/label_food_builder.dart:230–260,267–313,468–519`. Cần yêu cầu kiểm lại các trường xung đột, có xét làm tròn hợp lý. Giữ tổng DFE công bố và lượng axit folic riêng khi có thể. Tránh làm mất lượng so giới hạn.

### D16 · P2 · Đúng ngưỡng vẫn có thể báo vượt do sai số số thực

> **Đã sửa 26/12/2026**, xem mục 344 trong [status.md](status.md). Mọi chỗ so với giới hạn dùng chung một phép so, bỏ phần dư của phép cộng số thực và vẫn giữ lượng vượt thật rất nhỏ. Phần bên dưới mô tả bản trước khi sửa. Các ngày cũ cũng hiện đúng, vì cờ tính lại từ lần uống đã ghi. Phép so với mức khuyến nghị có cùng phần dư (đúng bằng mức vẫn bị ghi "dưới mức"), đã sửa 27/12/2026, mục 347.

Ba dòng niacin bổ sung `0,1 + 32,2 + 2,7` mg bằng đúng 35 mg. Dart tính 35,00000000000001. `dri.dart:94–102,137–154` sinh cờ vượt khoảng 7,1 × 10⁻¹⁵ mg. `ul_flag_views.dart:36–41` làm tròn thành vượt 0 mg, 0%. Cần so nhất quán trên độ chính xác đầu vào giữa Dart và Python. Không làm tròn đến số hiển thị trước khi kiểm. Giữ ca thực sự vượt rất nhỏ, thử nhiều thứ tự cộng, đổi khẩu phần, tính trung bình và đường bổ sung.

### D17 · P2 · Lịch có thể gộp các lần uống cách nhau hai giờ thành “cùng lúc”

> **Đã sửa 26/12/2026**, xem mục 345 trong [status.md](status.md). Sắt chỉ cộng khi các lần sắt và lần kẽm nằm gọn trong một khung 60 phút. Câu gốc của cả năm quy tắc lịch đã đối chiếu lại và thay bằng nguyên văn NIH ODS. Phần bên dưới mô tả bản trước khi sửa. Phần hai bên nửa đêm (vd. 23:55 và 00:05 cùng thứ hai) đã sửa 27/12/2026, xem mục 347. Còn lại: hai lịch không chạy chung ngày nào (23:55 chỉ thứ hai, 00:05 chỉ thứ ba) chưa được nhắc; khoảng 60 phút vẫn là quy ước đã duyệt của app.

Với sắt 13 mg lúc 8 giờ, kẽm 8 mg lúc 9 giờ, sắt 12 mg lúc 10 giờ, engine cộng sắt thành 25 mg và đưa ra câu khẳng định làm giảm hấp thu kẽm. Hai lần sắt cách nhau 120 phút. Cặp 00:05 và 23:55 cùng ngày cũng bị coi là cách nhau 10 phút do tính theo mặt đồng hồ.

[NIH ODS về kẽm](https://ods.od.nih.gov/factsheets/Zinc-HealthProfessional/) mô tả khả năng ảnh hưởng khi dùng đồng thời. Khoảng 60 phút và cộng dồn qua hai phía là quy ước của app. `schedule.dart:74–77,188–230`, `tools/build_pack.py:670–685`. Tách lưu ý giờ gần nhau khỏi khẳng định dùng đồng thời, kiểm ngày liền kề thật với lịch một lần hoặc các thứ khác nhau. Đối chiếu riêng các câu về [sắt và canxi](https://ods.od.nih.gov/factsheets/Iron-HealthProfessional/), [canxi mỗi lần](https://ods.od.nih.gov/factsheets/Calcium-HealthProfessional/) và [vitamin D cùng thức ăn](https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/). Không coi 60 phút là khoảng cách y khoa bắt buộc.

### D18 · P2 · Bộ kiểm lịch bỏ dòng chỉ có lượng để so giới hạn

> **Đã sửa 27/12/2026**, xem mục 347 trong [status.md](status.md). Kiểm lịch, xem trước khi lưu, phần chưa uống của hôm nay và bảng chất trùng đều giữ dòng này. Phần bên dưới mô tả bản trước khi sửa.

**Đã tái hiện từ mô hình, chưa chứng minh đường tạo qua giao diện hiện tại.** Truyền một sản phẩm chỉ có magie 400 mg, dạng chưa rõ, `isCompound=true`. Engine trả `amounts={}`, `ulAmounts={magnesium:400}`. Kiểm lịch trả 0 cờ, kiểm ngày trả 1. `schedule_safety_use_case.dart:134–145` bỏ mục khi bảng lượng thường rỗng. `supplement_overlap_use_case.dart:201–209` có cùng điều kiện. Màn sửa hiện giới hạn chất có tùy chọn hợp chất, không có lựa chọn này cho magie.

Kiểm khả năng đi vào từ dữ liệu cũ và bản khôi phục. Khi mô hình hợp lệ có `ulAmounts`, phải giữ phần này qua lịch, xem trước, sau ghi và chi tiết. Không nâng mức ưu tiên như một ca mất cảnh báo thực tế trước khi xác nhận đường vào.

### D19 · P0 · Ảnh mô phỏng chụp có thể ghép nhầm lượng giữa các hàng

> **Đã sửa phần lấy nhầm hàng 24/12/2026** (magie nhãn 273642, đồng và kali nhãn 56187), xem mục 327 trong [status.md](status.md). Dòng niacin 6,3 mg thành 63 mg (nhãn 319134) do OCR mất dấu thập phân, chưa sửa. Ảnh giống chụp vẫn chưa đạt ngưỡng bỏ sót và chưa đo trên nhãn chụp thật. Phần bên dưới mô tả bản `2ea691e` trước khi sửa.

Đã chạy riêng `label_corpus_eval_test.dart`, ca bị bỏ qua khi chạy test mặc định. Dùng dữ liệu OCR lưu sẵn trong `tools/.cache/label_corpus`, ghép lần đọc thứ hai khi có. [Đặc tả đọc nhãn](specs/label-reading-accuracy.md#L221) đặt ngưỡng tối đa 0,5% dòng sai không bị đánh dấu cần kiểm và 10% dòng bỏ sót sau khi trừ các dòng đã hiện ở mục Chưa nhận ra.

| Bộ đo | Nhãn được chấm | Dòng đúng theo bộ chấm | Sai lọt | Sót theo đặc tả | Kết quả |
|---|---:|---:|---:|---:|---|
| Ảnh phẳng `flat+crop2` | 629 | 2.567/3.267 (78,6%) | 14 (0,43%) | 309 (9,46%) | Đạt hai ngưỡng |
| Giống chụp `photo+pcs` | 69 | 151/298 (50,7%) | 3 (1,01%) | 78 (26,17%) | Chưa đạt cả hai |

Đây là giới hạn đã biết, đo lại tại bản kiểm toán. Hai tập không ghép cặp đầy đủ. Không suy ra tỷ lệ cho máy thật hay mọi nhãn DSLD. Ở tập giống chụp còn 63 dòng sai đã được đánh dấu cần kiểm, 6 dòng thừa, 8 nhãn không đủ chữ bị loại. Chỉ 39/69 nhãn khớp toàn bộ dòng và không thừa theo bộ chấm. Dòng được tính đúng vẫn có thể bị yêu cầu kiểm.

**Đã xem lại ảnh gốc phần bảng trong bộ thử** tại `tools/.cache/label_corpus/<id>/crop.jpg`. Bốn dòng sau khớp với đáp án lưu trong bộ thử và khác kết quả đọc. Ba dòng đầu là toàn bộ lỗi sai lọt ghi nhận trên ảnh giống chụp.

| Mã và chất | Số trên ảnh | Kết quả đọc | Dấu hiệu |
|---|---:|---:|---|
| 273642 · magie | 133 mg | 5 mg | Hàng kế tiếp là kẽm 5 mg. Dòng kẽm bị mất. Canxi 333 mg bị đọc thành 133 mg và được đánh dấu cần kiểm. |
| 56187 · đồng | 2 mg | 10 mg | Hàng kế tiếp là mangan 10 mg, 500%. Bộ đọc ghép cả 10 mg và 500% vào đồng. |
| 56187 · kali | 99 mg | 100 mg | Hàng kế tiếp là inositol 100 mg. |
| 319134 · niacin, ảnh phẳng | 6,3 mg | 63 mg | Mất dấu thập phân, lẫn chữ cột bên cạnh. |

**Tác động giả lập.** Nếu nhật ký người lớn đã có 250 mg magie bổ sung và người dùng xác nhận số mặc định của nhãn 273642, tổng thành 255 mg thay vì 383 mg. Như vậy sẽ mất cảnh báo trên mức 350 mg từ bổ sung. [Phạm vi magie theo NIH ODS](https://ods.od.nih.gov/factsheets/Magnesium-HealthProfessional/). Kiểm lại liên kết giữa tên và cột số theo vị trí hàng, cả khi lượng và phần trăm nhìn có vẻ nhất quán. Không tự chuyển số từ hàng khác. Thử lại với nhãn cong, nhiều cột và ảnh camera thật.

**Điểm mù của phép đo.** `app/test/domain/label_ocr/label_corpus_scoring.dart:208,287–299,327–356` ghép theo mã chất và lượng với dung sai, gộp axit folic vào folate. Dạng không quyết định dòng đúng. Sai sang mã khác có thể thành một dòng sót và một dòng thừa. D01 có thể đúng tên và lượng mà mất cờ retinol. Nên kiểm thêm kết quả sau chuyển đổi, nhất là dòng có thể đổi trạng thái vượt ngưỡng. Bài đo chỉ in chỉ số, kết quả chạy test thành công không chứng nhận đã đạt hai tiêu chí.

## Các quyết định cần xem lại

### Q1 · Ngưỡng chuyển tuổi và cách đọc trung bình

> **Đã chọn và sửa 27/12/2026**, xem mục 348 trong [status.md](status.md). Vanadi để trống ở tuổi 18; canxi, phốt pho giữ; số trung bình ghi thêm số ngày có món ăn.

[Đặc tả engine dòng 188](specs/engine-v2.md#L188) chủ động lấy ngưỡng duy nhất hiện có nếu nhóm liền kề còn trống. **Đây là quy tắc đã duyệt.** `dri.dart:56–69` và `tools/reference_engine.py:709` làm đúng đặc tả. Riêng vanadi, [NASEM, chú thích d](https://www.ncbi.nlm.nih.gov/sites/books/NBK545442/table/appJ_tab9/?report=objectonly) chưa đặt mức cho người 14–18 tuổi. App dùng 1,8 mg ở đúng tuổi 18. Cần quyết định giữ trống hay ghi rõ đây là quy ước của app, tránh gán cho nhóm 14–18 của NASEM. Ba trường hợp khác có đủ hai ngưỡng nhưng app dùng mức thấp hơn sớm một năm là canxi tuổi 18 và 50, phốt pho tuổi 70.

Trung bình 7 ngày, lịch sử 30 ngày và CSV dùng hồ sơ hiện tại và các ngày có món hoặc bổ sung. Một ngày ghi 2.100 kcal, 70 g đạm và sáu ngày chỉ ghi kẽm cho kết quả engine trung bình **300 kcal, 10 g đạm/ngày**. Đây là trung bình của lượng ghi nhận, không thể suy ra khẩu phần thường lệ. Đặc biệt khi đánh giá chất chỉ có mức ước tính, tránh suy ra thiếu chất từ số dưới mốc. Cân nhắc hiện số ngày có ghi món và số ngày chỉ ghi viên cạnh số trung bình. Xem `assessment.dart:444–470`, `nutrient_history_use_case.dart:64–100` và [NASEM về đánh giá khẩu phần cá nhân](https://www.nationalacademies.org/read/9956/chapter/3).

### Q2 · Dạng chất, chuyển đổi và giới hạn nội dung

> **Đã chọn và sửa 27/12/2026**, xem mục 348 trong [status.md](status.md). Hai câu về 5-MTHF và axit folic là ngoại lệ trong AGENTS.md; FMN, FAD bỏ chữ "dạng hoạt động"; 5-MTHF ghi theo µg có câu vì sao tính như axit folic.

- [Đặc tả dạng chất](specs/dang-chat-hap-thu.md#L133) yêu cầu hiển thị cả câu về 5-MTHF và câu về 400 µg axit folic, người có thể mang thai và MTHFR. [CDC có nêu khuyến nghị này](https://www.cdc.gov/folic-acid/data-research/mthfr/index.html). Tuy nhiên `tools/build_pack.py:895–899` và `nutrient_detail_view_model.dart:441–455` đưa nội dung vào Chi tiết chất, trong khi AGENTS.md hạn chế lời khuyên liều và nội dung theo gen. Cần thống nhất phạm vi. Nếu bỏ, nên xem lại **cả cặp câu** để tránh tạo ấn tượng 5-MTHF thay thế được axit folic cho mọi mục đích.
- [NIH ODS về folate](https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/) chưa xác lập hệ số chuyển đổi chính thức giữa khối lượng 5-MTHF trong viên và DFE. Cùng dạng nhưng công bố khác đơn vị đang tạo hai cách hiểu. `L-5-MTHF 1200 mcg` vào cả 1.200 µg DFE và 1.200 µg axit folic có đánh dấu chưa chắc, còn dạng được nhận ra với đơn vị DFE không vào axit folic. Đặc tả đã chọn cách thận trọng. Đề nghị phân biệt **chưa đổi được đơn vị** với **chưa biết dạng** và nêu giả định ngay ở cảnh báo.
- Gói có 12 mục làm nổi bật, 14 câu so sánh dạng, 1 câu chuyển đổi. Ngoại lệ chọn tên dạng theo chủ dự án đã được giữ. Với FMN và FAD, trích dẫn đang lưu gọi hai dạng là coenzym, còn cờ `active` là đúng. Theo quy định cần đúng cách gọi của nguồn, nên đối chiếu lại cụm “dạng hoạt động” trước khi giữ nhãn này. [NIH ODS về B2](https://ods.od.nih.gov/factsheets/Riboflavin-HealthProfessional/). Không suy diễn dạng được tô nổi là tốt hơn hoặc cần bổ sung.

### Q3 · Phạm vi tuổi của MET và bài tập tự thêm

> **Đã chọn và sửa 27/12/2026**, xem mục 348 trong [status.md](status.md). Người 18 tuổi và từ 60 tuổi thấy số calo là của người 19–59 tuổi; hoạt động tự thêm chỉ tập tăng cơ không cộng phút.

[Compendium người lớn 2024](https://pacompendium.com/adult-compendium/) nêu tuổi 19–59. `energy.dart:68–75,105–146` áp dụng cùng MET ở tuổi 18 và từ 60. Cần ghi rõ phạm vi ước tính hoặc giới hạn phần tính này ngoài nhóm nguồn. Không tự thêm bộ chuẩn khác. Mức vận động gợi ý vẫn cần người dùng xác nhận, calo tập không cộng trở lại vào mục tiêu giữ cân.

Bài tạ có sẵn được loại khỏi phút aerobic. Bài tự nhập có đánh dấu tăng cơ vẫn mặc định `aerobic=true`. Cùng 30 phút tập tạ mức mạnh, hai đường có thể lệch 60 phút tương đương vừa trong tuần. Cần xác định khi nào một bài thực sự có cả hai phần trước khi tính mục tiêu tuần và gợi ý mức vận động.

### Q4 · Không nhận diện được phiên bản quy tắc từ báo cáo

> **Đã sửa 27/12/2026**, xem mục 347 trong [status.md](status.md). Gói lên `2026.12.27-1`; `tools/pack_history.json` ghi lịch sử và `verify_pack.py` dừng nếu nội dung đổi mà phiên bản không đổi. Lần ghi cũ giữ phiên bản và số đã lưu, không tính lại.

`tools/build_pack.py:17–18` vẫn ghi `2026.11.25-2`, ngày 25/11, dù có thay đổi natri, hoạt động và dạng chất đến 23/12. `report_builder.dart:177–185` xuất phiên bản này. Hai báo cáo có thể cùng mã nhưng áp dụng quy tắc khác nhau. Cần tăng phiên bản khi đổi nội dung ảnh hưởng phép tính, kèm lịch sử thay đổi. Trước khi tính lại dữ liệu cũ, tách dòng có thể tái lập từ nhãn gốc khỏi dòng thiếu thông tin. Không âm thầm thay lịch sử.

## Điểm cần giữ khi sửa

- Điều kiện MVP chặn hồ sơ chưa đủ tuổi và tình trạng chưa hỗ trợ ở bước khai báo. Người 18 tuổi có nhóm vi chất phù hợp và chưa có mục tiêu calo. Chế độ thận trọng dùng lời nhắc chung. Không thêm mục tiêu giảm cân, gợi ý liều, tương tác thuốc hoặc chuẩn ngoài danh sách đã duyệt.
- Giữ hai bảng lượng cho mục tiêu và giới hạn. Giữ phép so nghiêm ngặt khi vượt, không biến chạm ngưỡng thành vượt. Phân biệt thực phẩm, tăng cường và bổ sung. Giữ số in trên nhãn, dạng đã xác nhận, đơn vị gốc và trạng thái chưa chắc.
- Giữ việc người dùng xác nhận nhãn. Phần trăm trên nhãn chỉ phục vụ kiểm đọc số. Không dùng để suy ra dạng hóa học, khối lượng nguyên tố hoặc mục tiêu của người dùng.
- Kiểm từ nhập liệu đến xem trước, lịch, ghi thực tế, sửa, xóa, lịch sử và xuất tệp với cùng bản ghi giả. Với lỗi đơn vị, thêm ca đối chứng đổi đơn vị và nguồn. Với thay đổi engine, kiểm cả triển khai Python, fixtures và Dart. Cần kiểm độc lập vì hai bản có thể cùng triển khai một giả định sai.

**Trạng thái** · Đã kiểm toán và ghi lại bằng chứng ở bản `2ea691e`. Phát hiện nào đã sửa thì ghi ở bảng đầu [status.md](status.md).
