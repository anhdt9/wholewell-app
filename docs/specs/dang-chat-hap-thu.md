# Đặc tả: Dạng chất trong viên bổ sung (hấp thu, hoạt tính)

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dang-chat-hap-thu.md](../design/dang-chat-hap-thu.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 23/12/2026 sau khi đối chiếu bảng "25 vi chất chuẩn" với NIH ODS (22/12/2026). Phần "Dạng hoạt động" thêm cùng ngày: chủ dự án muốn người dùng biết lọ của mình có dạng hoạt động như các video về vitamin B nêu, chỉ liệt kê, không lấy lời khuyên.

## Mục tiêu

Hai phần, đều chỉ thuật lại NIH ODS, không phải lời khuyên chọn hay bỏ sản phẩm:

1. **Dạng hoạt động:** người dùng biết dòng thành phần trong lọ của mình có phải dạng hoạt động trong cơ thể không (vd. "Methylcobalamin · Dạng hoạt động"), và Chi tiết chất liệt kê các dạng hoạt động của chất đó.
2. **So sánh dạng:** Chi tiết chất cho xem NIH ODS nói gì về các dạng trong viên bổ sung: dạng nào hấp thu tốt hơn, có hoạt tính cao hơn, như nhau, hay chưa có dữ liệu so sánh.

## Người dùng và tình huống

- Người đang uống B-complex mở Chi tiết sản phẩm: dòng "Vitamin B12 (methylcobalamin)" có nhãn "Dạng hoạt động"; dòng "Vitamin B6 (pyridoxine HCl)" không có nhãn, không có chữ chê.
- Người đang uống magie, mở Chi tiết chất "Magie": thấy mục "Dạng trong viên bổ sung" ghi magie citrat, aspartat, lactat, clorid hấp thu tốt hơn magie oxid và sulfat, kèm nguồn.
- Người đang uống vitamin B5 mở Chi tiết chất: thấy NIH ODS chưa có nghiên cứu so sánh các dạng, nên không có dạng nào được xếp trên.

## Ràng buộc

- **Chỉ thuật lại nguồn, không khuyên.** AGENTS.md: không gợi ý hay quảng cáo nhãn hàng; nguồn không nói rõ thì không có quy tắc. Không dùng chữ "nên chọn", "nên tránh", "chuẩn", "tốt nhất"; không có cột chứng nhận (USP, NSF, IFOS). Không gắn dạng với nhãn hàng.
- **Chỉ những câu NIH ODS so sánh rõ hai dạng** (hoặc nói rõ là như nhau, hoặc chưa có dữ liệu). Chất không có trang NIH ODS (CoQ10, NMN, glutathione, inositol, silic, axit amin) thì không có mục này.
- Không đổi cách tính: mức khuyến nghị, giới hạn an toàn, hệ số quy đổi giữ nguyên. Dạng "hấp thu tốt hơn" không làm tăng hay giảm lượng app tính.
- **Quy tắc là dữ liệu** trong `tools/build_pack.py`, mỗi câu có nguồn, link, câu gốc ngắn, ngày tra; lời hiện cho người dùng tự viết, không chép văn bản NIH ODS. Thêm hay đổi câu thì kiểm lại bằng Claude in Chrome.
- Dữ liệu ở máy, đi kèm bản cài; không AI tạo sinh; không quảng cáo (Chi tiết chất không bao giờ có quảng cáo).

## Nguồn

Đối chiếu bằng Claude in Chrome, trang Health Professional Fact Sheet của NIH ODS. Hai bảng dưới là nội dung dự kiến, chủ dự án duyệt từng dòng.

### Dạng hoạt động (tra 23/12/2026)

Chỉ những dạng NIH ODS gọi rõ là dạng hoạt động (active form, coenzyme). Danh sách vitamin B lấy theo các video chủ dự án gửi (bản Gemini tóm tắt); video không phải nguồn, từng dòng phải có câu NIH ODS.

| Chất | Dạng hoạt động (nhãn "Dạng hoạt động") | Câu đi kèm (chỉ khi NIH ODS nói rõ) | Trang NIH ODS (cập nhật) |
|---|---|---|---|
| B1 | Thiamin diphosphat (thiamin pyrophosphat, TDP, TPP) | Benfotiamin: dạng tổng hợp, cơ thể chuyển thành thiamin | Thiamin (09/02/2023) |
| B2 | Riboflavin 5'-phosphat (FMN), flavin adenin dinucleotit (FAD) | — | Riboflavin (11/05/2022) |
| B6 | Pyridoxal 5'-phosphat (PLP, P5P), pyridoxamin 5'-phosphat (PMP) | — | Vitamin B6 (16/06/2023) |
| B9 | 5-MTHF (L-methylfolat) | Xem Câu hỏi 1 | Folate (30/11/2022) |
| B12 | Methylcobalamin, adenosylcobalamin | Cyanocobalamin, hydroxocobalamin: cơ thể chuyển sang hai dạng hoạt động này | Vitamin B12 (02/07/2025) |

Không có nhãn (video có nêu, NIH ODS không xác nhận):
- **B3 nicotinamid:** dạng hoạt động là NAD và NADP do cơ thể tạo từ niacin. Nicotinamid chỉ có câu "không gây đỏ bừng da" ở bảng So sánh dạng.
- **B5 đồng phân D, B7 D-biotin:** trang NIH ODS không nói về đồng phân.
- **B8 inositol:** NIH ODS không có trang.

### So sánh dạng (tra 22/12/2026)

| Chất | Loại | Nội dung (tự viết, theo nguồn) | Trang NIH ODS (cập nhật) |
|---|---|---|---|
| Magie | hấp thu | Aspartat, citrat, lactat, clorid hấp thu tốt hơn oxid và sulfat | Magnesium (06/01/2026) |
| Vitamin D | hoạt tính | D3 làm tăng và giữ nồng độ vitamin D trong máu tốt hơn D2; cả hai đều hấp thu tốt | Vitamin D (27/06/2025) |
| Vitamin E | hoạt tính | Dạng tự nhiên (d-, RRR-) có hoạt tính gấp khoảng hai lần dạng tổng hợp (dl-, all-rac-) cùng số mg | Vitamin E (19/10/2026) |
| Omega-3 | hấp thu | Triglycerid tự nhiên, triglycerid tái ester hóa, axit béo tự do hấp thu tốt hơn ethyl ester một chút; mọi dạng đều làm tăng EPA, DHA rõ rệt | Omega-3 (22/08/2025) |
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
| Folate | xem Câu hỏi 1 | 5-MTHF hấp thu bằng hoặc hơn axit folic; CDC vẫn khuyên người có thể mang thai dùng 400 µg axit folic, kể cả khi có đột biến MTHFR | Folate (30/11/2022) |

Không đưa vào: kẽm, B1, B2, vitamin A, chất không có trang NIH ODS. Các trang này không so sánh hấp thu giữa các dạng. Riêng vitamin A, NIH ODS chỉ ghi kết quả thử nghiệm CARET ở người hút thuốc, không phải so sánh dạng.

## Thiết kế kỹ thuật

- **Dữ liệu (gói), dạng hoạt động:** thêm `ACTIVE_FORMS` vào `tools/build_pack.py`, sinh `activeForms` trong gói. Mỗi mục: `{ "nutrient", "nameVi", "patterns": [mẫu chữ thường trên nhãn], "noteVi"?, "source", "url", "accessedDate", "quote" }`. Mẫu chỉ là tên hóa học chung (vd. `"methylcobalamin"`, `"pyridoxal 5"`, `"p5p"`, `"l-methylfolate"`), không có tên thương mại. Mục `conversions` riêng cho câu "cơ thể chuyển sang dạng hoạt động" (B12 cyanocobalamin, hydroxocobalamin; B1 benfotiamin), cùng các trường nguồn.
- **Dữ liệu (gói), so sánh dạng:** thêm `FORM_NOTES` vào `tools/build_pack.py`, sinh khóa `formNotes` trong `reference_pack.json`. Mỗi mục:
  `{ "id", "nutrient", "kind": "absorption" | "activity" | "same" | "no_data", "higher": [mẫu tên dạng], "lower": [mẫu tên dạng], "textVi", "source", "url", "accessedDate", "quote" }`.
  `higher`, `lower` là mẫu chữ thường để nhận dạng trên nhãn (vd. `"citrate"`, `"oxide"`); để trống với `same`, `no_data`.
- **`verify_pack.py`:** mục dạng hoạt động và chuyển đổi có đủ nguồn, link, câu gốc, ngày tra, `nutrient` có trong gói, ít nhất một mẫu; không mẫu nào trùng giữa dạng hoạt động và chuyển đổi. Mục so sánh có đủ nguồn, link, câu gốc ngắn (≤ 200 ký tự), ngày tra; `nutrient` có trong gói; `kind` hợp lệ; `absorption`/`activity` phải có cả `higher` và `lower`; mỗi chất tối đa một mục mỗi loại.
- **Engine:** `ReferencePack` đọc `activeForms`, `formConversions` và `formNotes` thành `List<ActiveForm>`, `List<FormConversion>`, `List<FormNote>` (model viết tay, không codegen). Không có phép tính mới, không đổi `reference_engine.py` hay fixtures (chỉ thêm dữ liệu).
- **Nhận dạng:** hàm thuần `activeFormOf(nutrientId, labelForm, freeName)` trong `app/lib/domain/` so mẫu (chữ thường, bỏ dấu, bỏ ký tự ' ’ -) với chữ dạng trên nhãn (`labelForm`, kể cả tên trong ngoặc như "Vitamin B12 (as methylcobalamin)"). Trả dạng hoạt động, câu chuyển đổi, hoặc không gì. Nhãn ghi hai dạng (vd. "methylcobalamin, cyanocobalamin") thì hiện nhãn "Dạng hoạt động" kèm "một phần".
- **Chi tiết sản phẩm:** dòng thành phần khớp dạng hoạt động có nhãn nhỏ "Dạng hoạt động" (thành phần `design_system`), bấm vào thì có câu nguồn và nút "Nguồn". Dòng khớp `conversions` có dòng phụ nhạt, vd. "Cơ thể chuyển sang dạng hoạt động". Dòng khác không có gì: không nhãn "không hoạt động", không chữ chê.
- **Màn Chi tiết chất** (`NutrientDetailScreen`): thêm mục "Dạng hoạt động" (danh sách tên dạng) khi chất có `activeForms`, và mục "Dạng trong viên bổ sung" khi chất có `formNotes`; mỗi dòng một câu `textVi` và nút "Nguồn" mở trang NIH ODS qua `WebLinkService`. ViewModel lấy dữ liệu từ gói, không qua repository mới.
- **Câu so sánh ở sản phẩm (xem Câu hỏi 2):** nếu làm, Chi tiết sản phẩm so `labelForm` của từng dòng thành phần với `lower`/`higher` (không phân biệt hoa thường, bỏ dấu) và hiện một dòng trung tính, vd. "Magie oxid: NIH ODS ghi dạng này hấp thu kém hơn citrat", kèm "Nguồn". Không nhận ra dạng thì không hiện gì.
- **Lỗi và biên:** gói cũ không có `formNotes` thì không hiện mục; `labelForm` trống hoặc lạ thì không hiện dòng ở sản phẩm; một dòng khớp cả `higher` và `lower` (vd. "magnesium oxide, citrate") thì không hiện dòng nào.

## Tiêu chí đạt

- [ ] Dòng "Vitamin B12 (as methylcobalamin)" có nhãn "Dạng hoạt động"; "cyanocobalamin" có dòng "Cơ thể chuyển sang dạng hoạt động"; "pyridoxine HCl", "nicotinamide", "D-biotin" không có nhãn, không có chữ nào khác.
- [ ] Chữ "Pyridoxal 5'-Phosphate", "pyridoxal-5-phosphate", "P5P", "riboflavin 5'-phosphate sodium", "L-5-Methyltetrahydrofolate", "L-5-methyltetrahydrofolic acid, calcium salt" đều nhận ra (mẫu là gốc từ, vd. `"methyltetrahydrofol"`, vì nhãn ghi cả dạng muối và dạng axit; thử với nhãn thật 23/12/2026); dạng không có trong danh sách không bị nhận nhầm (test bảng mẫu nhãn thật từ DSLD).
- [ ] Chi tiết chất "Vitamin B12" liệt kê methylcobalamin, adenosylcobalamin kèm nút "Nguồn".
- [ ] `build_pack.py` có `activeForms`, `formNotes` cho đúng các chất chủ dự án duyệt; `verify_pack.py` báo lỗi khi thiếu link, câu gốc, ngày tra hoặc `kind` sai.
- [ ] Chi tiết chất "Magie" hiện mục "Dạng trong viên bổ sung" với câu về citrat và oxid, nút "Nguồn" mở trang Magnesium của NIH ODS.
- [ ] Chất không có mục (vd. Kẽm) không hiện phần này, không có khoảng trống.
- [ ] Không chuỗi nào trong mục chứa "nên chọn", "nên tránh", "chuẩn", "tốt nhất", tên nhãn hàng hay tên tổ chức chứng nhận (test quét chuỗi ARB và `textVi`).
- [ ] Mức khuyến nghị, giới hạn an toàn, lượng tính của mọi ca test hiện có không đổi (fixtures giữ nguyên).
- [ ] Trợ năng đọc nhãn "Dạng hoạt động" cùng tên dòng; `pumpApp` qua kiểm trợ năng.

## Ngoài phạm vi

- Xếp hạng sản phẩm, gợi ý mua, chứng nhận chất lượng, so sánh giá.
- Chất không có trang NIH ODS; nguồn khác ngoài NIH ODS (LPI chỉ dùng cho ODA).
- Đổi lượng tính theo dạng (ngoài hệ số đã có: vitamin E, hợp chất canxi, sắt).
- Tác dụng phụ theo dạng (vd. canxi carbonat gây đầy hơi, sắt chelat có thể ít tác dụng phụ): là tính năng khác nếu cần.

## Đã chốt (chủ dự án, 23/12/2026)

- Liệt kê dạng hoạt động như các video về vitamin B nêu, ở cả Chi tiết sản phẩm, để người dùng biết lọ của mình có dạng hoạt động; chỉ liệt kê, không lấy lời khuyên. Nguồn của từng dạng vẫn là NIH ODS; dạng NIH ODS không xác nhận thì không có nhãn.

## Câu hỏi còn mở

1. **Folate:** hiện cả hai câu (5-MTHF hấp thu bằng hoặc hơn; CDC vẫn khuyên axit folic cho người có thể mang thai), hay bỏ hẳn folate? Đề xuất: **hiện cả hai câu cùng một mục**, vì chỉ hiện câu đầu dễ khiến người dùng bỏ axit folic.
2. **Câu so sánh dạng ở Chi tiết sản phẩm** (vd. "Magie oxid: NIH ODS ghi hấp thu kém hơn citrat"): có hiện cạnh dòng thành phần không, hay chỉ ở Chi tiết chất? Đề xuất: **chỉ Chi tiết chất**. Nhãn "Dạng hoạt động" chỉ nói thêm điều tốt, còn câu "kém hơn" ngay trên lọ của người dùng gần với chấm điểm sản phẩm.
3. **Tên mục:** "Dạng trong viên bổ sung" hay "Các dạng và hấp thu"?
