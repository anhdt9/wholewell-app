# Đặc tả: Dạng chất trong viên bổ sung (hấp thu, hoạt tính)

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dang-chat-hap-thu.md](../design/dang-chat-hap-thu.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 23/12/2026 sau khi đối chiếu bảng "25 vi chất chuẩn" với NIH ODS (22/12/2026).

## Mục tiêu

Cho người dùng xem NIH ODS nói gì về các dạng của một vitamin hay khoáng chất trong viên bổ sung: dạng nào hấp thu tốt hơn, dạng nào có hoạt tính cao hơn, dạng nào như nhau, chất nào chưa có dữ liệu so sánh. Thông tin chỉ để tham khảo, không phải lời khuyên chọn hay bỏ sản phẩm.

## Người dùng và tình huống

- Người đang uống magie, mở Chi tiết chất "Magie": thấy mục "Dạng trong viên bổ sung" ghi magie citrat, aspartat, lactat, clorid hấp thu tốt hơn magie oxid và sulfat, kèm nguồn.
- Người đang uống vitamin B5 mở Chi tiết chất: thấy NIH ODS chưa có nghiên cứu so sánh các dạng, nên không có dạng nào được xếp trên.

## Ràng buộc

- **Chỉ thuật lại nguồn, không khuyên.** AGENTS.md: không gợi ý hay quảng cáo nhãn hàng; nguồn không nói rõ thì không có quy tắc. Không dùng chữ "nên chọn", "nên tránh", "chuẩn", "tốt nhất"; không có cột chứng nhận (USP, NSF, IFOS). Không gắn dạng với nhãn hàng.
- **Chỉ những câu NIH ODS so sánh rõ hai dạng** (hoặc nói rõ là như nhau, hoặc chưa có dữ liệu). Chất không có trang NIH ODS (CoQ10, NMN, glutathione, inositol, silic, axit amin) thì không có mục này.
- Không đổi cách tính: mức khuyến nghị, giới hạn an toàn, hệ số quy đổi giữ nguyên. Dạng "hấp thu tốt hơn" không làm tăng hay giảm lượng app tính.
- **Quy tắc là dữ liệu** trong `tools/build_pack.py`, mỗi câu có nguồn, link, câu gốc ngắn, ngày tra; lời hiện cho người dùng tự viết, không chép văn bản NIH ODS. Thêm hay đổi câu thì kiểm lại bằng Claude in Chrome.
- Dữ liệu ở máy, đi kèm bản cài; không AI tạo sinh; không quảng cáo (Chi tiết chất không bao giờ có quảng cáo).

## Nguồn

Đối chiếu bằng Claude in Chrome ngày 22/12/2026, trang Health Professional Fact Sheet của NIH ODS. Bảng dưới là nội dung dự kiến, chủ dự án duyệt từng dòng.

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
| Vitamin B12 | xem Câu hỏi 2 | Methylcobalamin, adenosylcobalamin là dạng hoạt động; cyanocobalamin, hydroxocobalamin được cơ thể chuyển sang dạng hoạt động; NIH ODS không nói dạng nào hấp thu tốt hơn | Vitamin B12 (02/07/2025) |

Không đưa vào: kẽm, B1, B2, vitamin A, chất không có trang NIH ODS. Các trang này không so sánh hấp thu giữa các dạng. Riêng vitamin A, NIH ODS chỉ ghi kết quả thử nghiệm CARET ở người hút thuốc, không phải so sánh dạng.

## Thiết kế kỹ thuật

- **Dữ liệu (gói):** thêm `FORM_NOTES` vào `tools/build_pack.py`, sinh khóa `formNotes` trong `reference_pack.json`. Mỗi mục:
  `{ "id", "nutrient", "kind": "absorption" | "activity" | "same" | "no_data", "higher": [mẫu tên dạng], "lower": [mẫu tên dạng], "textVi", "source", "url", "accessedDate", "quote" }`.
  `higher`, `lower` là mẫu chữ thường để nhận dạng trên nhãn (vd. `"citrate"`, `"oxide"`); để trống với `same`, `no_data`.
- **`verify_pack.py`:** mỗi mục có đủ nguồn, link, câu gốc ngắn (≤ 200 ký tự), ngày tra; `nutrient` có trong gói; `kind` hợp lệ; `absorption`/`activity` phải có cả `higher` và `lower`; mỗi chất tối đa một mục mỗi loại.
- **Engine:** `ReferencePack` đọc `formNotes` thành `List<FormNote>` (model viết tay, không codegen). Không có phép tính mới, không đổi `reference_engine.py` hay fixtures (chỉ thêm dữ liệu).
- **Màn Chi tiết chất** (`NutrientDetailScreen`): thêm mục "Dạng trong viên bổ sung" khi chất có `formNotes`; mỗi dòng một câu `textVi` và nút "Nguồn" mở trang NIH ODS qua `WebLinkService`. ViewModel lấy dữ liệu từ gói, không qua repository mới.
- **Dòng gợi nhớ ở sản phẩm (xem Câu hỏi 3):** nếu làm, Chi tiết sản phẩm so `labelForm` của từng dòng thành phần với `lower`/`higher` (không phân biệt hoa thường, bỏ dấu) và hiện một dòng trung tính, vd. "Magie oxid: NIH ODS ghi dạng này hấp thu kém hơn citrat", kèm "Nguồn". Không nhận ra dạng thì không hiện gì.
- **Lỗi và biên:** gói cũ không có `formNotes` thì không hiện mục; `labelForm` trống hoặc lạ thì không hiện dòng ở sản phẩm; một dòng khớp cả `higher` và `lower` (vd. "magnesium oxide, citrate") thì không hiện dòng nào.

## Tiêu chí đạt

- [ ] `build_pack.py` có `formNotes` cho đúng các chất chủ dự án duyệt; `verify_pack.py` báo lỗi khi thiếu link, câu gốc, ngày tra hoặc `kind` sai.
- [ ] Chi tiết chất "Magie" hiện mục "Dạng trong viên bổ sung" với câu về citrat và oxid, nút "Nguồn" mở trang Magnesium của NIH ODS.
- [ ] Chất không có mục (vd. Kẽm) không hiện phần này, không có khoảng trống.
- [ ] Không chuỗi nào trong mục chứa "nên chọn", "nên tránh", "chuẩn", "tốt nhất", tên nhãn hàng hay tên tổ chức chứng nhận (test quét chuỗi ARB và `textVi`).
- [ ] Mức khuyến nghị, giới hạn an toàn, lượng tính của mọi ca test hiện có không đổi (fixtures giữ nguyên).
- [ ] Nếu làm dòng ở sản phẩm: "Magnesium oxide" hiện dòng gợi nhớ; "Magnesium citrate" hiện dòng "hấp thu tốt hơn oxid, sulfat"; dạng không nhận ra không hiện; trợ năng đọc đủ câu.

## Ngoài phạm vi

- Xếp hạng sản phẩm, gợi ý mua, chứng nhận chất lượng, so sánh giá.
- Chất không có trang NIH ODS; nguồn khác ngoài NIH ODS (LPI chỉ dùng cho ODA).
- Đổi lượng tính theo dạng (ngoài hệ số đã có: vitamin E, hợp chất canxi, sắt).
- Tác dụng phụ theo dạng (vd. canxi carbonat gây đầy hơi, sắt chelat có thể ít tác dụng phụ): là tính năng khác nếu cần.

## Câu hỏi còn mở

1. **Folate:** hiện cả hai câu (5-MTHF hấp thu bằng hoặc hơn; CDC vẫn khuyên axit folic cho người có thể mang thai), hay bỏ hẳn folate? Đề xuất: **hiện cả hai câu cùng một mục**, vì chỉ hiện câu đầu dễ khiến người dùng bỏ axit folic.
2. **Vitamin B12:** câu "dạng hoạt động" dễ bị hiểu là methylcobalamin tốt hơn, dù NIH ODS không nói vậy. Đề xuất: **bỏ B12** trong lần này.
3. **Dòng gợi nhớ ở Chi tiết sản phẩm:** chỉ hiện ở Chi tiết chất, hay cả ở từng dòng thành phần của sản phẩm người dùng đang có? Đề xuất: **chỉ Chi tiết chất** trước. Dòng ở sản phẩm gần với chấm điểm sản phẩm của người dùng, cần cân nhắc riêng.
4. **Tên mục:** "Dạng trong viên bổ sung" hay "Các dạng và hấp thu"?
