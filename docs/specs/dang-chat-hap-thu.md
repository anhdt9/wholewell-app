# Đặc tả: Dạng chất trong viên bổ sung (hấp thu, hoạt tính)

Trạng thái: Đã duyệt (chủ dự án 23/12/2026; sửa danh sách dạng theo chủ dự án cùng ngày)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dang-chat-hap-thu.md](../design/dang-chat-hap-thu.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 23/12/2026 sau khi đối chiếu bảng "25 vi chất chuẩn" với NIH ODS (22/12/2026). Phần "Dạng hoạt động" thêm cùng ngày: chủ dự án muốn người dùng biết lọ của mình có dạng hoạt động như các video về vitamin B nêu, chỉ liệt kê, không lấy lời khuyên. Cùng ngày chủ dự án đổi: làm nổi bật **đúng mọi dạng video nêu**, kể cả dạng NIH ODS không gọi là dạng hoạt động, vẫn không kèm lời khuyên (ngoại lệ ghi ở AGENTS.md).

## Mục tiêu

Hai phần, không phải lời khuyên chọn hay bỏ sản phẩm:

1. **Dạng được làm nổi bật:** ở Hôm nay, nhóm "Vitamin tổng hợp", dưới mỗi dòng chất có các dòng phụ **thụt vào**, mỗi dòng một **tên dạng** trên nhãn của sản phẩm đã ghi uống, kèm **lượng** nếu nhà sản xuất ghi lượng riêng cho dạng đó (vd. "Methylcobalamin 300 µg"); tên nào thuộc **danh sách dạng được làm nổi bật** (chủ dự án chọn theo video, xem Nguồn) thì **chữ đó được làm nổi bật**. Chỉ dạng NIH ODS gọi là dạng hoạt động mới được gọi "dạng hoạt động". Chi tiết chất cũng làm nổi bật tên dạng như vậy ở phần đóng góp.
2. **So sánh dạng:** chỉ thuật lại NIH ODS. Chi tiết chất cho xem NIH ODS nói gì về các dạng trong viên bổ sung: dạng nào hấp thu tốt hơn, có hoạt tính cao hơn, như nhau, hay chưa có dữ liệu so sánh.

## Người dùng và tình huống

- Người đã ghi uống một viên B-complex hôm nay, mở Hôm nay, nhóm "Vitamin tổng hợp": dưới dòng "Vitamin B12" có dòng thụt vào "**Methylcobalamin** 300 µg" (tên nổi bật); dưới "Vitamin B6" có "**Pyridoxal 5'-phosphate** · Pyridoxine HCl 75 mg" (nhãn ghi chung một lượng cho hai dạng, nên một dòng, chỉ tên đầu nổi bật); dưới "Vitamin B3 (niacin)" có "**Niacinamide** 20 mg"; dưới "Vitamin B5 (axit pantothenic)" có "**D-Calcium Pantothenate** 25 mg"; dưới "Vitamin B1" có "Thiamine HCl 75 mg" chữ thường. Bấm "Vitamin B12" mở Chi tiết chất: dòng đóng góp "Methylcobalamin" cũng nổi bật.
- Hôm chưa ghi uống gì, hay chỉ uống viên không có dạng nào trong danh sách: nhóm và Chi tiết chất giữ nguyên như hiện tại.
- Người đang uống magie, mở Chi tiết chất "Magie": thấy mục "Dạng trong viên bổ sung" ghi magie citrat, aspartat, lactat, clorid hấp thu tốt hơn magie oxid và sulfat, kèm nguồn.
- Người đang uống vitamin B5 mở Chi tiết chất: thấy NIH ODS chưa có nghiên cứu so sánh các dạng, nên không có dạng nào được xếp trên.

## Ràng buộc

- **Chỉ thuật lại nguồn, không khuyên.** AGENTS.md: không gợi ý hay quảng cáo nhãn hàng; nguồn không nói rõ thì không có quy tắc. Không dùng chữ "nên chọn", "nên tránh", "chuẩn", "tốt nhất"; không có cột chứng nhận (USP, NSF, IFOS). Không gắn dạng với nhãn hàng.
- **Chỉ những câu NIH ODS so sánh rõ hai dạng** (hoặc nói rõ là như nhau, hoặc chưa có dữ liệu). Chất không có trang NIH ODS (CoQ10, NMN, glutathione, inositol, silic, axit amin) thì không có mục này.
- Không đổi cách tính: mức khuyến nghị, giới hạn an toàn, hệ số quy đổi giữ nguyên. Dạng "hấp thu tốt hơn" không làm tăng hay giảm lượng app tính.
- **Quy tắc là dữ liệu** trong `tools/build_pack.py`, mỗi câu có nguồn, link, câu gốc ngắn, ngày tra; lời hiện cho người dùng tự viết, không chép văn bản NIH ODS. Thêm hay đổi câu thì kiểm lại bằng Claude in Chrome.
- **Danh sách dạng được làm nổi bật là ngoại lệ đã chốt trong AGENTS.md:** chủ dự án chọn theo video; app không nêu tên người hay video, không ghi lời khuyên của video ("ưu tiên", "bắt buộc", "tránh", lời khuyên theo bệnh); chỉ gọi "dạng hoạt động" khi NIH ODS gọi vậy; câu kèm theo chỉ lấy từ NIH ODS, dạng không có câu NIH ODS thì không có câu, không có nút "Nguồn".
- Dữ liệu ở máy, đi kèm bản cài; không AI tạo sinh; không quảng cáo (Chi tiết chất không bao giờ có quảng cáo).

## Nguồn

Đối chiếu bằng Claude in Chrome, trang Health Professional Fact Sheet của NIH ODS. Hai bảng dưới là nội dung dự kiến, chủ dự án duyệt từng dòng.

### Dạng được làm nổi bật (chủ dự án chọn 23/12/2026)

Danh sách đúng theo video số 141 và 144 của kênh bác sĩ Trần Văn Phúc, qua bản Gemini tóm tắt chủ dự án gửi 23/12/2026 (https://share.gemini.google/ZxdtQkUj13cN). Tên người, video và link chỉ ghi ở tệp này, không vào gói hay app. Cột "NIH ODS" là phần app được phép nói thêm, tra bằng Claude in Chrome 22–23/12/2026.

| Chất | Dạng làm nổi bật | Mẫu trên nhãn (chữ thường, bỏ dấu, bỏ ' ’ -) | Câu NIH ODS app hiện kèm (trang, cập nhật) | Gọi "dạng hoạt động" |
|---|---|---|---|---|
| B1 | Thiamin pyrophosphat | `thiamine pyrophosphate`, `thiamin pyrophosphate`, `thiamine diphosphate`, `thiamin diphosphate`, `cocarboxylase` | Dạng hoạt động chính trong cơ thể (Thiamin, 09/02/2023) | Có |
| B1 | Benfotiamin | `benfotiamin` | Dạng tổng hợp, cơ thể chuyển thành thiamin (Thiamin) | Không |
| B2 | Riboflavin 5'-phosphat (FMN) | `riboflavin 5`, `riboflavin5`, `flavin mononucleotide` | Một trong hai dạng coenzyme (Riboflavin, 11/05/2022) | Không (từ 27/12/2026; NIH ODS chỉ gọi là coenzyme, app chỉ hiện tên) |
| B2 | Flavin adenin dinucleotit (FAD) | `flavin adenine dinucleotide`, `fad` (cả từ) | Một trong hai dạng coenzyme (Riboflavin) | Không (từ 27/12/2026; NIH ODS chỉ gọi là coenzyme, app chỉ hiện tên) |
| B3 | Nicotinamid | `nicotinamide`, `niacinamide`; trừ `nicotinamide riboside`, `nicotinamide mononucleotide`, `nicotinamide adenine` | Không gây đỏ bừng da (Niacin, 18/11/2022) | Không (dạng hoạt động là NAD, NADP) |
| B5 | Đồng phân D (D-pantothenat, D-panthenol) | `dpantothen`, `dcalcium pantothen`, `calcium dpantothen`, `dpanthenol`, `dexpanthenol`; không khớp `dl…` | — (NIH ODS không nói về đồng phân) | Không |
| B6 | Pyridoxal 5'-phosphat (P5P, PLP) | `pyridoxal 5`, `pyridoxal5`, `pyridoxal phosphate`, `p5p`, `plp` (cả từ) | Dạng coenzyme hoạt động (Vitamin B6, 16/06/2023) | Có |
| B7 | D-biotin | `dbiotin` | — (NIH ODS không nói về đồng phân) | Không |
| B8 | Myo-inositol, chiro-inositol | `myoinositol`, `myo inositol`, `chiroinositol`, `chiro inositol` | — (NIH ODS không có trang) | Không |
| B9 | 5-MTHF (L-methylfolat) | `methyltetrahydrofol`, `methylfolate`, `5mthf` | Một trong các dạng hoạt động (Folate, 30/11/2022) | Có |
| B12 | Methylcobalamin | `methylcobalamin`, `mecobalamin` | Dạng hoạt động (Vitamin B12, 02/07/2025) | Có |
| B12 | Adenosylcobalamin | `adenosylcobalamin`, `dibencozide`, `cobamamide` | Dạng hoạt động (Vitamin B12) | Có |

- Mẫu dùng gốc từ vì nhãn ghi cả dạng muối, dạng axit (vd. "L-5-methyltetrahydrofolic acid, calcium salt"); `fad`, `plp` so cả từ để không khớp nhầm chữ khác. Mẫu chỉ là tên hóa học chung, không tên thương mại.
- Không làm nổi bật: pyridoxamin 5'-phosphat (PMP; NIH ODS gọi là dạng hoạt động nhưng video không nêu), inositol không ghi myo hay chiro, inositol hexanicotinat, nicotinamide riboside.
- **Không lấy từ video:** "dùng đảo cho nhau", "ưu tiên cho người có mỡ máu", "thể hoạt động duy nhất có hiệu quả cao", "tránh dạng phải qua gan", "bắt buộc chọn", "quay trái, quay phải".
- **Câu chuyển đổi (giữ như đã duyệt, NIH ODS):** cyanocobalamin, hydroxocobalamin: cơ thể chuyển sang dạng hoạt động (Vitamin B12). Dòng này không làm nổi bật.

### So sánh dạng (tra 22/12/2026)

| Chất | Loại | Nội dung (tự viết, theo nguồn) | Trang NIH ODS (cập nhật) |
|---|---|---|---|
| Magie | hấp thu | Aspartat, citrat, lactat, clorid hấp thu tốt hơn oxid và sulfat | Magnesium (06/01/2026) |
| Vitamin D | hoạt tính | D3 làm tăng và giữ nồng độ vitamin D trong máu tốt hơn D2; cả hai đều hấp thu tốt | Vitamin D (27/06/2025) |
| Vitamin E | hoạt tính | Dạng tự nhiên (d-, RRR-) có hoạt tính gấp khoảng hai lần dạng tổng hợp (dl-, all-rac-) cùng số mg | Vitamin E (19/10/2026) |
| Omega-3 (chưa làm: EPA, DHA không có Chi tiết chất) | hấp thu | Triglycerid tự nhiên, triglycerid tái ester hóa, axit béo tự do hấp thu tốt hơn ethyl ester một chút; mọi dạng đều làm tăng EPA, DHA rõ rệt | Omega-3 (22/08/2025) |
| Niacin | hấp thu | Inositol hexanicotinat hấp thu trung bình kém hơn khoảng 30% so với axit nicotinic và nicotinamid | Niacin (18/11/2022) |
| Sắt | hấp thu | Sắt hai (ferrous) hấp thu tốt hơn sắt ba (ferric) | Iron (04/09/2025) |
| Vitamin K | như nhau | K1 và MK-7 đều hấp thu tốt; MK-7 lưu trong máu lâu hơn | Vitamin K (22/10/2026) |
| Canxi | như nhau | Carbonat hấp thu tốt nhất khi uống cùng bữa; citrat uống lúc đói hay no đều được (đã có quy tắc lịch `ca_carbonate_with_meal`) | Calcium (22/06/2026) |
| Vitamin C | như nhau | Axit ascorbic trong viên hấp thu như vitamin C trong thực phẩm | Vitamin C (31/07/2025) |
| Selen | như nhau | Selenomethionin, men giàu selen, selenit, selenat: cơ thể hấp thu tới khoảng 90% | Selenium (04/09/2025) |
| Vitamin B6 | như nhau | Hấp thu từ viên tương tự từ thực phẩm, không khác nhiều giữa các dạng | Vitamin B6 (16/06/2023) |
| Biotin | như nhau | Biotin tự do hấp thu gần như hoàn toàn | Biotin (10/01/2022) |
| Axit pantothenic | chưa có dữ liệu | Chưa có nghiên cứu so sánh các dạng | Pantothenic Acid (01/05/2026) |
| Boron | chưa có dữ liệu | Chưa có dữ liệu so sánh các dạng | Boron (09/06/2022) |
| Folate | bằng hoặc hơn, lưu `kind: same` để không xếp dạng nào trên; kèm câu CDC | 5-MTHF hấp thu bằng hoặc hơn axit folic; CDC vẫn khuyên người có thể mang thai dùng 400 µg axit folic, kể cả khi có đột biến MTHFR | Folate (30/11/2022) |

Không đưa vào: kẽm, B1, B2, vitamin A, chất không có trang NIH ODS. Các trang này không so sánh hấp thu giữa các dạng. Riêng vitamin A, NIH ODS chỉ ghi kết quả thử nghiệm CARET ở người hút thuốc, không phải so sánh dạng.

## Thiết kế kỹ thuật

- **Dữ liệu (gói), dạng được làm nổi bật:** thêm `HIGHLIGHT_FORMS` vào `tools/build_pack.py`, sinh `highlightForms` trong gói. Mỗi mục: `{ "id", "nutrient", "nameVi", "patterns": [...], "wholeWord": [...]?, "exclude": [...]?, "active": bool, "noteVi"?, "source"?, "url"?, "accessedDate"?, "quote"?, "selectedBy": "chủ dự án 23/12/2026" }`. `active: true` hay có `noteVi` thì bắt buộc đủ `source`, `url`, `accessedDate`, `quote` của NIH ODS; mục không có câu NIH ODS (B5, B7, B8) không có các trường này. `nutrient` của B8 là `inositol` (chưa có trong gói chất, xem Ngoài phạm vi). Mục `conversions` riêng (sinh `formConversions`) cho câu "cơ thể chuyển sang dạng hoạt động" của B12 cyanocobalamin, hydroxocobalamin, cùng các trường nguồn.
- **Dữ liệu (gói), so sánh dạng:** thêm `FORM_NOTES` vào `tools/build_pack.py`, sinh khóa `formNotes` trong `reference_pack.json`. Mỗi mục:
  `{ "id", "nutrient", "kind": "absorption" | "activity" | "same" | "no_data", "higher": [mẫu tên dạng], "lower": [mẫu tên dạng], "textVi", "source", "url", "accessedDate", "quote" }`.
  `higher`, `lower` là mẫu chữ thường để nhận dạng trên nhãn (vd. `"citrate"`, `"oxide"`); để trống với `same`, `no_data`.
- **`verify_pack.py`:** mục làm nổi bật có `selectedBy`, ít nhất một mẫu, `nutrient` có trong gói (trừ `inositol`); `active` hay `noteVi` thì đủ nguồn, link, câu gốc, ngày tra; mục chuyển đổi đủ nguồn; không mẫu nào trùng giữa làm nổi bật và chuyển đổi; `noteVi` không chứa chữ cấm. Mục so sánh có đủ nguồn, link, câu gốc ngắn (≤ 200 ký tự), ngày tra; `nutrient` có trong gói; `kind` hợp lệ; `absorption`/`activity` phải có cả `higher` và `lower`; mỗi chất tối đa một mục mỗi loại.
- **Engine:** `ReferencePack` đọc `highlightForms`, `formConversions` và `formNotes` thành `List<HighlightForm>`, `List<FormConversion>`, `List<FormNote>` (model viết tay, không codegen). Không có phép tính mới, không đổi `reference_engine.py` hay fixtures (chỉ thêm dữ liệu).
- **Nhận dạng:** hàm thuần `highlightFormOf(nutrientId, labelForm, freeName)` trong `app/lib/domain/` so mẫu (chữ thường, bỏ dấu, bỏ ký tự ' ’ -) với chữ dạng trên nhãn (`labelForm`, kể cả tên trong ngoặc như "Vitamin B12 (as methylcobalamin)"). Một chữ dạng có thể chứa nhiều tên (vd. "Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride"): tách theo dấu phẩy, "and", "&", "/" thành từng tên, rồi trả mỗi tên kèm cờ làm nổi bật, cờ dạng hoạt động và cờ chuyển đổi (mẫu `exclude` thắng mẫu thường), để màn chỉ làm nổi bật đúng tên đó.
- **Hôm nay, nhóm "Vitamin tổng hợp":** dưới mỗi dòng chất thêm các **dòng phụ thụt vào** (thụt so với tên chất, cỡ chữ phụ), mỗi dòng ứng với một chữ dạng (`labelForm`) của các dòng lượng nạp từ bổ sung trong ngày (hay khoảng 7 ngày) đang xem:
  - **Tên:** đúng chữ dạng trên nhãn; tên khớp danh sách được làm nổi bật bằng thành phần mới của `design_system` (chữ đậm hơn và màu nhấn của theme; không viết tay màu, độ đậm). Trợ năng đọc "Methylcobalamin, dạng hoạt động, 300 microgam" (mục `active`) hoặc "Niacinamide, dạng được làm nổi bật, 20 miligam" (mục khác) để không chỉ dựa vào màu.
  - **Lượng:** lượng của dòng thành phần đó trong ngày (lượng mỗi khẩu phần × số khẩu phần đã uống, cộng mọi lần uống), theo đơn vị của dòng chất, cùng số với phần đóng góp ở Chi tiết chất. Chỉ ghi lượng khi nhà sản xuất ghi lượng cho dòng có **một** dạng; một dòng nhãn ghi nhiều dạng chung một lượng (vd. "Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride 75 mg") thì vẫn là một dòng phụ, các tên nối bằng " · " và lượng chung đặt cuối, không tự chia cho từng dạng. Dòng thành phần không có lượng thì chỉ ghi tên.
  - **Gộp:** cùng chữ dạng (so không phân biệt hoa thường, bỏ dấu) từ nhiều sản phẩm thì một dòng, cộng lượng. Thứ tự: lượng lớn trước. Nhiều hơn 3 dòng thì hiện 3 dòng và "+{n} dạng khác" (đủ ở Chi tiết chất). Tên dài cắt ở một dòng bằng "…".
  - **Giữ như cũ:** phần chỉ từ thực phẩm hay nhãn không ghi dạng không có dòng phụ; chất không có dòng phụ nào thì dòng giữ như hiện tại. Thanh tiến độ, số, màu cảnh báo không đổi. Lịch chưa đánh dấu đã uống không tính. Dòng nhóm khi gập không đổi.
  - **Dữ liệu:** thêm hàm thuần trong `app/lib/domain/` (cạnh `nutrientSources`) trả danh sách `FormLine { names: [(tên, cờ làm nổi bật, cờ dạng hoạt động)], amount? }` từ các dòng lượng nạp của ngày; `labelForm` đã lưu ở mỗi dòng (`dose_lines.dart`), không đổi CSDL.
- **Chi tiết chất, phần đóng góp:** tên dạng ở dòng đóng góp theo dạng và sản phẩm (`formName` lấy từ `labelForm`) khớp danh sách thì được làm nổi bật bằng cùng thành phần; khớp `conversions` có dòng phụ nhạt "Cơ thể chuyển sang dạng hoạt động". Tên khác giữ như hiện tại: không chữ "không hoạt động", không chữ chê.
- **Chi tiết chất, mục tham khảo** (`NutrientDetailScreen`): thêm mục "Dạng được làm nổi bật" khi chất có `highlightForms`: mỗi dạng một dòng tên (`nameVi`, cùng kiểu nổi bật), dưới là "Dạng hoạt động" (mục `active`) hoặc `noteVi`, nút "Nguồn" chỉ khi mục có nguồn NIH ODS; và mục "Dạng trong viên bổ sung" khi chất có `formNotes`; mỗi dòng một câu `textVi` và nút "Nguồn" mở trang NIH ODS qua `WebLinkService`. ViewModel lấy dữ liệu từ gói, không qua repository mới.
- **Lỗi và biên:** gói cũ không có `formNotes` thì không hiện mục; `labelForm` trống hoặc lạ thì không có nhãn; một dòng khớp cả `higher` và `lower` (vd. "magnesium oxide, citrate") thì không hiện dòng nào.

## Tiêu chí đạt

- [x] Hôm nay đã ghi uống một khẩu phần viên có B12 "methylcobalamin" 300 µg: nhóm "Vitamin tổng hợp" mở ra, dưới "Vitamin B12" có dòng thụt vào "Methylcobalamin 300 µg", tên được làm nổi bật. Uống hai khẩu phần thì "600 µg".
- [x] Viên ghi B6 "Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride" 75 mg: một dòng "Pyridoxal 5-Phosphate · Pyridoxine Hydrochloride 75 mg", chỉ tên đầu nổi bật, không chia lượng. Viên ghi B1 "thiamine HCl" 75 mg: "Thiamine HCl 75 mg" chữ thường. B3 "Niacinamide" nổi bật, "Nicotinamide Riboside" không. B5 "D-Calcium Pantothenate" nổi bật, "DL-Calcium Pantothenate" không. B6 "Pyridoxamine 5'-Phosphate" không nổi bật. B1 "Benfotiamine" nổi bật.
- [x] Hai sản phẩm cùng ghi "methylcobalamin": một dòng, lượng cộng lại. Bốn dạng: ba dòng và "+1 dạng khác".
- [x] Trợ năng đọc tên, "dạng hoạt động" hoặc "dạng được làm nổi bật" (nếu có) và lượng.
- [x] Chưa ghi uống gì, chỉ ăn thực phẩm, hay nhãn không ghi dạng: các dòng giữ đúng như hiện tại (golden test của Hôm nay không đổi).
- [x] Lịch uống chưa đánh dấu không làm hiện tên dạng.
- [x] Chi tiết chất "Vitamin B12": tên "Methylcobalamin" ở dòng đóng góp được làm nổi bật; dòng "Cyanocobalamin" có dòng phụ "Cơ thể chuyển sang dạng hoạt động".
- [x] Chữ "Pyridoxal 5'-Phosphate", "pyridoxal-5-phosphate", "P5P", "riboflavin 5'-phosphate sodium", "L-5-Methyltetrahydrofolate", "L-5-methyltetrahydrofolic acid, calcium salt", "D-Biotin", "Calcium D-Pantothenate", "Niacinamide", "Benfotiamine", "Myo-Inositol" đều nhận ra (mẫu là gốc từ, vd. `"methyltetrahydrofol"`, vì nhãn ghi cả dạng muối và dạng axit; thử với nhãn thật 23/12/2026); dạng không có trong danh sách không bị nhận nhầm (test bảng mẫu nhãn thật từ DSLD).
- [x] Chi tiết chất "Vitamin B12" liệt kê Methylcobalamin, Adenosylcobalamin, mỗi dòng ghi "Dạng hoạt động" kèm nút "Nguồn". "Vitamin B3 (niacin)" liệt kê Nicotinamid với câu "Không gây đỏ bừng da" và nút "Nguồn". "Biotin" liệt kê D-biotin, không câu, không nút "Nguồn".
- [x] `build_pack.py` có `highlightForms` đúng 12 mục của bảng trên, `formNotes` cho đúng các chất chủ dự án duyệt; `verify_pack.py` báo lỗi khi thiếu link, câu gốc, ngày tra hoặc `kind` sai.
- [x] Chi tiết chất "Magie" hiện mục "Dạng trong viên bổ sung" với câu về citrat và oxid, nút "Nguồn" mở trang Magnesium của NIH ODS.
- [x] Chất không có mục (vd. Kẽm) không hiện phần này, không có khoảng trống.
- [x] Không chuỗi nào trong mục chứa "nên chọn", "nên tránh", "chuẩn", "tốt nhất", tên nhãn hàng, tên tổ chức chứng nhận, tên người hay video nguồn của danh sách, "ưu tiên", "bắt buộc" (test quét chuỗi ARB, `textVi`, `noteVi`, `nameVi`).
- [x] Mức khuyến nghị, giới hạn an toàn, lượng tính của mọi ca test hiện có không đổi (fixtures giữ nguyên).
- [x] `pumpApp` qua kiểm trợ năng ở Hôm nay và Chi tiết chất.

## Ngoài phạm vi

- Xếp hạng sản phẩm, gợi ý mua, chứng nhận chất lượng, so sánh giá.
- Chất không có trang NIH ODS; nguồn khác ngoài NIH ODS (LPI chỉ dùng cho ODA).
- Đổi lượng tính theo dạng (ngoài hệ số đã có: vitamin E, hợp chất canxi, sắt).
- Câu so sánh dạng (vd. "magie oxid hấp thu kém hơn citrat") cạnh dòng thành phần hay dòng chất: chỉ ở mục tham khảo của Chi tiết chất.
- Làm nổi bật dạng hoạt động ở Chi tiết sản phẩm, ở các nhóm khác ngoài "Vitamin tổng hợp", ở thông báo, widget.
- **B8 inositol chưa có chỗ hiện:** app không có dòng inositol ở Hôm nay hay Chi tiết chất (chuẩn Mỹ không có mức cho inositol). Dữ liệu có sẵn trong gói, hiện khi có chỗ (vd. Chi tiết sản phẩm, tính năng khác).
- Lời khuyên trong video (ưu tiên, bắt buộc, tránh, theo bệnh) và tên người, video.
- Tác dụng phụ theo dạng (vd. canxi carbonat gây đầy hơi, sắt chelat có thể ít tác dụng phụ): là tính năng khác nếu cần.

## Đã chốt (chủ dự án, 23/12/2026)

- Liệt kê dạng hoạt động như các video về vitamin B nêu, để người dùng biết lọ của mình có dạng hoạt động; chỉ liệt kê, không lấy lời khuyên.
- Chỗ hiện: Hôm nay, nhóm "Vitamin tổng hợp": dòng phụ thụt vào dưới tên chất, ghi tên dạng của sản phẩm đã uống kèm lượng nếu nhà sản xuất ghi, tên nào thuộc danh sách thì làm nổi bật chữ đó (vd. B12 "Methylcobalamin"); không có dạng thì để như hiện tại. Chi tiết chất cũng thế. (Ý "chỉ dạng NIH ODS xác nhận" ban đầu đã thay bằng quyết định dưới.)
- Làm nổi bật **đúng mọi dạng video nêu** (bảng "Dạng được làm nổi bật"), kể cả dạng NIH ODS không gọi là dạng hoạt động, không kèm lời khuyên; PMP không nằm trong danh sách vì video không nêu. Ghi ngoại lệ vào AGENTS.md.
- Folate: hiện cả hai câu trong cùng một mục ở Chi tiết chất (5-MTHF hấp thu bằng hoặc hơn axit folic; CDC vẫn khuyên người có thể mang thai dùng 400 µg axit folic mỗi ngày, kể cả khi có đột biến MTHFR), vì chỉ hiện câu đầu dễ khiến người dùng bỏ axit folic. Từ 27/12/2026 ghi thành ngoại lệ trong AGENTS.md ([kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md), mục 7).
- Tên mục tham khảo ở Chi tiết chất: "Dạng trong viên bổ sung".
