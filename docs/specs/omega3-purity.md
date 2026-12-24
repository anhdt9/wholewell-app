# Đặc tả: Độ tinh khiết dầu cá (Omega-3) của sản phẩm

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/omega3-purity.md](../design/omega3-purity.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 07/12/2026. Liên quan nhóm Omega-3 ở [nutrient-groups](nutrient-groups.md) nhưng độc lập, làm riêng.

## Mục tiêu

Với sản phẩm dầu cá, cho xem **EPA + DHA chiếm bao nhiêu phần trăm tổng lượng dầu** trên nhãn, để người dùng so các nhãn với nhau. Chỉ là một phép tính trên số liệu nhãn, không phải khuyên chọn hay bỏ sản phẩm.

## Người dùng và tình huống

- Người đang uống một hộp dầu cá (nhãn ghi EPA, DHA, Fish Oil, Total Fat): mở Chi tiết sản phẩm, thấy "EPA + DHA chiếm 60% lượng dầu (600 mg trong 1.000 mg)".
- Trên điện thoại, màn Chi tiết sản phẩm.

## Ràng buộc

- **Chỉ tính toán, không đánh giá.** AGENTS.md: không khuyên, không gợi ý hay xếp hạng nhãn hàng bổ sung; nguồn không nói rõ thì không có quy tắc; chuẩn chỉ theo cơ quan Mỹ. Cách tính nhận được từ một hướng dẫn cá nhân (bác sĩ Trần Văn Phúc), **không phải nguồn trong danh sách được dùng**, và **không có cơ quan Mỹ nào nêu mốc "tinh khiết" hay "nên chọn"**. Vì vậy bản này **chỉ hiện phần trăm**, không hiện nhãn "nên chọn", "nên cân nhắc", "đạt chuẩn", không mốc 50%.
- Không đổi cách tính giới hạn an toàn (EPA, DHA không có mức tham chiếu của chuẩn Mỹ).
- Dữ liệu ở máy; không AI mới (dùng các dòng thành phần đã có).

## Nguồn

- Không có số liệu hay quy tắc mới: phép chia số trên nhãn. Cách chọn mẫu số ("lấy số lớn hơn giữa Total Fat và Fish Oil") là quy ước tính của hướng dẫn trên, ghi rõ trong màn là "cách tính của app", không gán cho chuẩn nào.

## Thiết kế kỹ thuật

- **Hàm thuần** `omega3Purity(List<ProductIngredient> lines, ...)` trong `app/lib/domain/` trả `Omega3Purity { epaDhaMg, oilMg, ratio, oilSource }` hoặc lý do không tính được.
- **Nhận dòng theo tên** (không phân biệt hoa thường, bỏ dấu): EPA ("epa", "eicosapentaenoic"), DHA ("dha", "docosahexaenoic"), dầu cá ("fish oil", "dầu cá"), tổng chất béo ("total fat", "tổng chất béo", "chất béo tổng"). Dòng tên tự do là dòng có `freeName`.
- **Số dùng để tính:** số **đúng như trên nhãn** (`labelAmount`, `labelUnit`) của từng dòng, vì dòng tên tự do không có lượng quy đổi mỗi khẩu phần (`amountPerServing` trống); mọi dòng cùng một khẩu phần trên nhãn nên tỷ lệ không đổi. Thiếu số nhãn thì mới dùng `amountPerServing`. (Sửa 07/12/2026 sau khi chủ dự án thử nhãn thật trên S24: bản đầu chỉ đọc `amountPerServing` nên báo "chưa đổi được ra mg".)
- **Tử số:** tổng EPA và DHA, đổi về mg (g × 1.000; µg ÷ 1.000). Tên hóa học đầy đủ (Eicosapentaenoic Acid, Docosahexaenoic Acid) nhận như EPA, DHA. Chỉ có EPA hay chỉ có DHA thì tính phần có và ghi chú "chỉ có {EPA/DHA} trên nhãn".
- **Dòng ghi cả hai tên** (bổ sung 17/12/2026, rà soát logic các luồng, mục 8; vd. "Total EPA + DHA 600 mg"): nhãn có đủ dòng EPA riêng và dòng DHA riêng thì chỉ cộng hai dòng riêng; thiếu một trong hai, hoặc dòng riêng sai đơn vị, thì dùng dòng ghi cả hai tên (nhiều dòng thì lấy số lớn nhất). Không cộng dòng tổng với dòng riêng. Ưu tiên dòng riêng vì có nhãn ghi "Omega-3 khác (không gồm EPA, DHA)", tên cũng có cả hai chữ mà không phải dòng tổng. Dòng ghi cả hai tên mà nhỏ hơn các dòng riêng cộng lại thì cũng không phải dòng tổng: giữ dòng riêng (bổ sung 25/12/2026).
- **Dòng EPA + DHA ở Hôm nay** dùng cùng cách chọn dòng này trong từng lần uống, rồi cộng các lần uống (bổ sung 25/12/2026, kiểm toán dinh dưỡng D07); dòng không đổi được ra mg thì bỏ qua.
- **Mẫu số:** số **lớn hơn** giữa Dầu cá và Tổng chất béo (mg mỗi khẩu phần); chỉ có một trong hai thì dùng nó.
- **Kết quả:** `ratio = tử số / mẫu số`, hiện làm tròn số nguyên (%).
- **Không tính được** khi: thiếu EPA và DHA; thiếu cả Dầu cá lẫn Tổng chất béo; mẫu số bằng 0; đơn vị lạ. Khi tử số lớn hơn mẫu số (số nhãn không khớp): không hiện phần trăm, hiện "Số trên nhãn chưa khớp, kiểm lại thành phần".
- **Hiện ở:** Chi tiết sản phẩm, ngay dưới mục Thành phần, chỉ với sản phẩm có dòng EPA hoặc DHA: **một dòng** "EPA + DHA: 58% (870/1.500 mg)", dài thì cắt "…" (chủ dự án gọn lại 07/12/2026, bỏ thẻ nhiều dòng và nút "Cách tính"). Không đổi màn Xác nhận thành phần.
- **Lỗi và biên:** nhãn ghi theo "mỗi 2 viên" mà khẩu phần app là 1 viên: các dòng đã quy về mỗi khẩu phần của app nên tỷ lệ không đổi; số có dấu "<" hoặc "~" trên nhãn: bỏ dấu, ghi "ước tính" như các dòng khác.

## Tiêu chí đạt

- [ ] Sản phẩm có EPA 360 mg, DHA 240 mg, Fish Oil 1.000 mg, Total Fat 1.200 mg: hiện 50% (600 trong 1.200: mẫu số là số lớn hơn).
- [ ] Nhãn thật (Total Fat 1,5 g, Fish Oil 1.360 mg, Eicosapentaenoic Acid 625 mg, Docosahexaenoic Acid 245 mg, các dòng omega-3 khác bỏ qua), dòng chỉ có số trên nhãn: hiện 58% (870 mg trong 1.500 mg).
- [x] "Total EPA + DHA 600 mg", EPA 360 mg, DHA 240 mg, Fish Oil 2.000 mg: hiện 30% (600 mg), không phải 60%.
- [x] Cùng nhãn đó ở Hôm nay: uống một lần là 600 mg, hai lần là 1.200 mg.
- [ ] Đơn vị g và mg lẫn lộn (EPA 0,36 g, Fish Oil 1.000 mg) vẫn ra đúng.
- [ ] Chỉ có Fish Oil hoặc chỉ có Total Fat: dùng cái có; thiếu cả hai: không hiện phần trăm, ghi "chưa đủ số liệu trên nhãn".
- [ ] Tử số lớn hơn mẫu số: ghi "Số trên nhãn chưa khớp".
- [ ] Không có chữ "nên chọn", "nên cân nhắc", "đạt chuẩn" hay mốc 50% ở bất cứ đâu trong app.
- [ ] Tên dòng tiếng Việt và tiếng Anh đều nhận; sản phẩm không có dòng EPA, DHA: không có thẻ.
- [ ] Chữ 200% ở 360 dp không tràn. Test hàm thuần (các ca trên), màn.

## Ngoài phạm vi

- Nhãn "tinh khiết cao", "dầu thô", "nên chọn" kèm mốc (xem câu hỏi còn mở).
- Tự chọn tay dòng nào là EPA, DHA, mẫu số khi tên không nhận ra được.
- Xếp hạng, so sánh hai sản phẩm, gợi ý nhãn hàng.
- Hàm lượng thủy ngân, độ oxy hóa, dạng (triglyceride, ethyl ester).

## Câu hỏi còn mở

Không còn. Đã chốt (chủ dự án chọn phương án A, 07/12/2026): chỉ hiện phần trăm, không có nhãn đánh giá, không mốc 50%. Hướng dẫn kèm phần đánh giá (từ 0,5 là "nên chọn") **không đưa vào** vì nguồn là ý kiến cá nhân và nhãn "nên chọn" là gợi ý nhãn hàng, trái AGENTS.md. Muốn thêm sau này thì chủ dự án phải chủ động đổi quy tắc nguồn và ghi vào AGENTS.md.
