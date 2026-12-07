# Đặc tả: Độ tinh khiết dầu cá (Omega-3) của sản phẩm

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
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
- **Tử số:** tổng EPA và DHA mỗi khẩu phần, đổi về mg (g × 1.000; µg ÷ 1.000). Chỉ có EPA hay chỉ có DHA thì tính phần có và ghi chú "chỉ có {EPA/DHA} trên nhãn".
- **Mẫu số:** số **lớn hơn** giữa Dầu cá và Tổng chất béo (mg mỗi khẩu phần); chỉ có một trong hai thì dùng nó.
- **Kết quả:** `ratio = tử số / mẫu số`, hiện làm tròn số nguyên (%).
- **Không tính được** khi: thiếu EPA và DHA; thiếu cả Dầu cá lẫn Tổng chất béo; mẫu số bằng 0; đơn vị lạ. Khi tử số lớn hơn mẫu số (số nhãn không khớp): không hiện phần trăm, hiện "Số trên nhãn chưa khớp, kiểm lại thành phần".
- **Hiện ở:** Chi tiết sản phẩm, mục Thành phần, chỉ với sản phẩm có dòng EPA hoặc DHA. Không đổi màn Xác nhận thành phần.
- **Lỗi và biên:** nhãn ghi theo "mỗi 2 viên" mà khẩu phần app là 1 viên: các dòng đã quy về mỗi khẩu phần của app nên tỷ lệ không đổi; số có dấu "<" hoặc "~" trên nhãn: bỏ dấu, ghi "ước tính" như các dòng khác.

## Tiêu chí đạt

- [ ] Sản phẩm có EPA 360 mg, DHA 240 mg, Fish Oil 1.000 mg, Total Fat 1.200 mg: hiện 50% (600 trong 1.200: mẫu số là số lớn hơn).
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

**Chủ dự án quyết, vì chạm quy tắc nguồn và "không gợi ý nhãn hàng":** hướng dẫn gửi kèm có thêm phần **đánh giá** (từ 0,5 trở lên là "dầu cá cô đặc, nên chọn"; dưới 0,5 là "dầu cá thô, nên cân nhắc"). Mình **chưa đưa phần này vào**, vì nguồn là ý kiến cá nhân (AGENTS.md loại ý kiến, video) và nhãn "nên chọn" là gợi ý chọn nhãn hàng.
- **A (mặc định của bản nháp này):** chỉ hiện phần trăm, không đánh giá.
- **B:** thêm nhãn đánh giá theo mốc 50%. Cần chủ dự án **chủ động quyết định đổi quy tắc nguồn** (ghi rõ nguồn là hướng dẫn cá nhân, không phải chuẩn) và ghi quyết định vào AGENTS.md; câu chữ nên là dữ kiện ("dưới 50%: lượng dầu phụ nhiều hơn EPA + DHA") chứ không "nên chọn".
