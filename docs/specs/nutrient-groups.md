# Đặc tả: Vi chất theo nhóm, gập mở; đường và muối nổi bật

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/nutrient-groups.md](../design/nutrient-groups.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 07/12/2026. Phần thứ hai của đợt gộp Hôm nay và Nhật ký ([today-diary-merge](today-diary-merge.md)); làm sau [water-quick-add](water-quick-add.md).

## Mục tiêu

Chủ dự án mở app chủ yếu để **xem thiếu gì, vượt gì**, và chú ý **đường, muối** nạp vào. Danh sách "Vitamin và khoáng chất" ở Hôm nay hiện một dài phẳng (mỗi chất một dòng, hàng chục dòng): khó thấy những chất đang uống bổ sung hằng ngày. Đề xuất:

1. Danh sách **nhóm** mở mặc định 7 nhóm hay dùng: **Magie, Canxi, Vitamin D3, Vitamin tổng hợp, Vitamin C, Kẽm, Omega-3**; nút gập/mở hiện các chất còn lại.
2. Mỗi nhóm là **cây hai tầng**: dòng nhóm (tổng, so mức đủ và giới hạn) rồi từng **dạng** (magie citrate, glycinate…) kèm sản phẩm.
3. Danh sách 7 nhóm nằm trong **một hàm riêng**, thêm bớt nhóm không phải sửa màn.
4. **Đường bổ sung và muối (natri)** có thẻ riêng nổi bật.

## Người dùng và tình huống

- Uống Magie hai dạng (citrate buổi tối, glycinate buổi sáng) cùng Canxi, D3, kẽm, tổng hợp B: mở Hôm nay, thấy ngay bảy nhóm đó đạt hay thiếu hay vượt; mở nhóm Magie xem từng dạng và sản phẩm.
- Muốn biết hôm nay ăn mặn hay ngọt quá chưa: nhìn thẻ Đường và muối ở đầu màn.
- Trên điện thoại, màn Hôm nay (hoặc Hôm nay mới sau khi gộp tab).

## Ràng buộc

- Chuẩn: chỉ chuẩn Mỹ như AGENTS.md. Mức đủ, giới hạn đúng phạm vi từng chất (magie chỉ bổ sung; niacin, vitamin E chỉ bổ sung và thực phẩm tăng cường; vitamin A chỉ retinol; folate chỉ axit folic): nhóm **không đổi cách tính**, chỉ đổi cách hiện.
- Không khuyên liều. Không thêm quy tắc "chất này đi với chất kia" (nguồn không nói rõ thì không có quy tắc).
- 0 vi phạm giới hạn, 0 lỗi đơn vị: tổng ở dòng nhóm là tổng của chính chất đó (không cộng các chất khác loại).

## Nguồn

- **Giới hạn natri 2.300 mg/ngày (số mới, chủ dự án duyệt thêm 07/12/2026):** Dietary Guidelines for Americans 2025–2030 (cùng nguồn với đường bổ sung ≤ 10 g/bữa). **Phải kiểm bằng Claude in Chrome ở bước code** (đối chiếu câu gốc, ghi ngày tra, link) trước khi ghi số vào `tools/build_pack.py`; nếu bản 2025–2030 ghi số khác 2.300 thì dùng số của văn bản gốc và báo chủ dự án. Mức đủ natri 1.500 mg (AI, NASEM) đã có trong gói.
- Không có số hay quy tắc mới nào khác.

## Thiết kế kỹ thuật

- **Định nghĩa nhóm (một nơi):** `app/lib/domain/nutrient_groups.dart`, hàm thuần `nutrientGroups()` trả `List<NutrientGroupDef>`:
  `NutrientGroupDef { id, titleVi, nutrientIds (có thứ tự), extraLines (chỉ Omega-3: dòng tên tự do EPA, DHA) }`. Thêm bớt nhóm là thêm bớt phần tử của danh sách; màn không đổi. Hàm nhận danh sách tùy chọn `hidden` và `extra` để sau này cho người dùng tự chỉnh (lần này **không có màn chỉnh**).
- **Bảy nhóm mặc định:**
  1. Magie: `magnesium`
  2. Canxi: `calcium`
  3. Vitamin D3: `vitD`
  4. Vitamin tổng hợp: nhóm B trước (`thiamin`, `riboflavin`, `niacin`, `pantothenic`, `vitB6`, `biotin`, `folate`, `folicAcid`, `vitB12`, `choline`), rồi các vitamin còn lại (`vitA`, `retinol`, `vitE`, `vitK`). Không gồm `vitC`, `vitD` (đã có nhóm riêng, tránh lặp).
  5. Vitamin C: `vitC`
  6. Kẽm: `zinc`
  7. Omega-3: `ala` (có mức đủ) và các dòng tên tự do EPA, DHA (không có mức tham chiếu).
- **Các chất khác:** mọi chất vitamin và khoáng chất còn lại (sắt, kali, selen, đồng… ; **không gồm natri**, đã ở thẻ Đường và muối) hiện ở phần gập, theo danh sách phẳng và bộ lọc như hiện nay.
- **Cây hai tầng (dạng và sản phẩm):** dữ liệu lấy từ phần đóng góp của màn Chi tiết chất (`formName`, `formUncertain`, tên sản phẩm, lượng): nhóm một chất (Magie, Canxi…) mở ra các hàng **dạng**: "Từ thực phẩm {lượng}" (nếu có), "Magie citrate {lượng}" kèm tên sản phẩm bên dưới, "Dạng chưa rõ {lượng}" khi nhãn không ghi dạng. Chỉ có một nguồn thì không có tầng con (không mũi tên mở). Nhóm Vitamin tổng hợp và Omega-3 mở ra **từng chất** (mỗi chất một dòng như dòng chất hiện nay), không mở thêm tầng dạng ở lần này.
- **Dòng nhóm:** một chất: dòng như `_NutrientRow` hiện nay (tổng, thanh so mức đủ, cờ vượt giới hạn); nhiều chất (tổng hợp): tóm tắt "Đủ {a}/{n} · Thiếu {b} · Vượt {c}" kèm thanh theo số chất; Omega-3: ALA có thanh, EPA+DHA ghi "{lượng} · chưa có mức tham chiếu" không thanh.
- **Gập mở:** trạng thái từng nhóm và phần "chất khác" chỉ nhớ khi còn ở màn (không lưu CSDL). Mặc định: bảy nhóm hiện, các nhóm đóng, phần chất khác gập.
- **Bộ lọc hiện có** (Tất cả, Có bổ sung, Thiếu, Vượt): áp cho cả nhóm lẫn chất khác; nhóm hiện khi có ít nhất một chất con khớp; lọc xong thì nhóm tự mở chỉ chất khớp.
- **Thẻ Đường và muối:**
  - **Đường bổ sung:** như thẻ đường hiện nay (tổng đường bổ sung trong ngày, các bữa vượt 10 g); lên đầu nhóm số liệu.
  - **Muối (natri):** tổng natri trong ngày từ thực phẩm và bổ sung; so với mức đủ 1.500 mg (AI) và **giới hạn 2.300 mg** (số mới). Vượt giới hạn thì thành cảnh báo như các chất khác (cùng đường `UlFlag` của engine, đơn vị mg); mức tới "giới hạn" tính theo phạm vi: mọi nguồn.
- **Gói dữ liệu và engine:** thêm `ul` natri vào `tools/build_pack.py` (kèm nguồn, ô đối chiếu trong `verify_pack.py`, ca test trong `reference_engine.py` và fixtures), engine nhận `ulScope` mọi nguồn cho natri. Nâng phiên bản gói.
- **Lỗi và biên:** chưa nhập thực phẩm nào thì natri "chưa có số" (không phải 0); món thiếu số natri: dòng "n món chưa rõ natri" như thẻ đường; chất không có mức đủ (EPA, DHA): chỉ hiện lượng.

## Tiêu chí đạt

- [ ] Hôm nay hiện bảy nhóm theo đúng thứ tự; phần "chất khác" gập mặc định, nút mở hiện đủ các chất còn lại, không lặp chất đã ở nhóm.
- [ ] Danh sách nhóm nằm trong `nutrient_groups.dart`; thêm hay xóa một nhóm chỉ sửa tệp đó, có test chứng minh (nhóm thêm hiện, nhóm xóa mất, chất bị xóa khỏi nhóm rơi về "chất khác").
- [ ] Nhóm Magie hai dạng (citrate, glycinate) mở ra hai hàng dạng với đúng lượng và tên sản phẩm; một dạng thì không mũi tên mở; dạng chưa rõ ghi "Dạng chưa rõ".
- [ ] Giới hạn đúng phạm vi: magie chỉ tính phần bổ sung vào giới hạn; hàng thực phẩm và hàng bổ sung cộng đúng tổng nhóm.
- [ ] Vitamin tổng hợp: nhóm B (B1, B2, B3, B5, B6, B7, B9, B12, choline) đứng trước các vitamin còn lại (A, retinol, E, K); không có C, D.
- [ ] Omega-3: ALA có thanh; EPA+DHA ghi lượng và "chưa có mức tham chiếu", không thanh, không cờ.
- [ ] Thẻ Đường và muối: natri vượt 2.300 mg thì có cảnh báo và hiện ở "Vượt"; dưới 1.500 mg ghi chưa đủ mức đủ; đường bổ sung như cũ.
- [ ] Số natri 2.300 mg có nguồn kiểm được (link, câu gốc ngắn, ngày tra), ô đối chiếu trong `verify_pack.py`, ca engine Python và Dart khớp.
- [ ] Bộ lọc áp đúng cho nhóm và chất khác; chữ 200% ở 360 dp không tràn; vùng chạm 48 dp; nhóm có nhãn trợ năng "đang mở/đóng".
- [ ] Test hàm nhóm, ViewModel nhóm (gom, thứ tự, lọc), màn (gập mở, cây dạng), engine natri; test cũ của danh sách chất vẫn qua.

## Ngoài phạm vi

- Màn cho người dùng tự thêm xóa nhóm (hàm đã chừa chỗ, chưa làm màn).
- Cây ba tầng (dạng rồi sản phẩm rồi từng lần uống).
- Mức tham chiếu cho EPA, DHA (chuẩn Mỹ không có); khuyên dùng dầu cá.
- Giới hạn natri theo bữa; nhắc ăn nhạt.

## Câu hỏi còn mở

Không còn. Đã chốt (chủ dự án 07/12/2026): thêm giới hạn natri 2.300 mg từ Dietary Guidelines; Omega-3 hiện tổng EPA+DHA ghi "chưa có mức tham chiếu"; cây hai tầng (nhóm, dạng kèm sản phẩm).
Còn một điều mình đoán, nhờ chủ dự án xác nhận khi duyệt: nhóm Vitamin tổng hợp gồm mọi vitamin ngoài C và D, nhóm B trước (danh sách ở trên).
