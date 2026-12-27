# Đặc tả: Xem vi chất trung bình 7 ngày ở Hôm nay

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/nutrients-7-day-view.md](../design/nutrients-7-day-view.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 09/12/2026; mục 161 trong [docs/status.md](../status.md). Nguồn yêu cầu: [rà soát Flutter best practices 08/12/2026](../audit-flutter-best-practices-2026-12-08.md) ("tổng quan 7 ngày"). Độc lập với hai đặc tả ghi món cùng đợt.

## Mục tiêu

Mức khuyến nghị (RDA, AI) là mức nạp **trung bình mỗi ngày** qua một thời gian, không phải mức mỗi ngày đều phải đạt. Màn Hôm nay chỉ cho thấy một ngày, nên ngày ăn ít một chất sẽ trông như "dưới mức" dù cả tuần vẫn đủ.

Chi tiết chất đã có chế độ "7 ngày", nhưng chỉ xem được từng chất một. Đặc tả này cho xem **cả danh sách vi chất theo trung bình 7 ngày** ngay ở mục "Vitamin và khoáng chất" của Hôm nay. Trung bình tính trên các ngày có ghi trong 7 ngày.

## Người dùng và tình huống

- **Hôm nay chưa ăn cá.** Vitamin D đang "dưới mức". Người dùng chuyển sang "7 ngày" và thấy trung bình 5 ngày có ghi đạt 90% mục tiêu.
- **Cuối tuần xem lại.** Người dùng lọc "Dưới mức" ở chế độ 7 ngày để biết chất nào thường thiếu.
- **Người uống bổ sung đều.** Người dùng xem trung bình kẽm của 7 ngày so với giới hạn an toàn. Cảnh báo theo trung bình 7 ngày đã có sẵn trong khung cảnh báo và không đổi.

## Ràng buộc

- **Không có số liệu, chuẩn hay quy tắc mới.**
  - Dùng hàm `averageReport` có sẵn của engine (đã có ca trung bình trong fixtures Python).
  - Trung bình chia cho số ngày có ghi và ghi rõ số ngày đó, theo [plan.md](../plan.md) mục 4.
- **Cảnh báo không đổi theo chế độ xem.** Khung "Cảnh báo hôm nay", chuông và bảng phản hồi giữ nguyên. Chúng vẫn gồm cảnh báo trong ngày và cảnh báo theo trung bình 7 ngày như hiện nay.
- **Chế độ thận trọng:** dòng nhắc chung vẫn hiện như hiện nay.
- **Không có ngày nào được ghi trong 7 ngày:** chỉ hiện chuẩn, không ước tính lượng nạp (plan.md, mục 4).
- **Theo các thiết kế đã duyệt:**
  - Dùng `SegmentedButton` như Chi tiết chất (không dùng `ChoiceChip`).
  - Hôm nay giữ bố cục ba phần; thẻ Năng lượng vẫn nằm dưới mục vi chất.
- **Không thêm lần đọc CSDL.** `DayJournalData` của ngày đang xem đã có `last7`.

## Nguồn

- **Trung bình 7 ngày chia cho số ngày có ghi:** [plan.md](../plan.md), mục 4 (đã duyệt). Engine đã có `averageReport` và `checkUlAverage`; `tools/reference_engine.py` đã có ca trung bình.
- **Không có số liệu mới.**
- **Câu giải thích "mức khuyến nghị là mức trung bình mỗi ngày":** nếu thiết kế UX có câu này, phải đối chiếu định nghĩa RDA và AI trên trang NIH ODS bằng Claude in Chrome trước, và ghi ngày tra. Câu ở mục "Mục tiêu" bên trên chỉ để giải thích quyết định, chưa phải chữ trong app.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. Chế độ đang chọn chỉ nằm trong trạng thái của mục vi chất, cùng chỗ với bộ lọc. Có nhớ chế độ hay không là câu hỏi 3.
- **Interface:** không có hàm engine mới.
  - **`TodayViewModel`:**
    - Thêm `period`: `PeriodReport` của ngày đang xem, lấy từ `DailyReportUseCase.period7(profile, data)` có sẵn.
    - `period` tính lười, chỉ khi người dùng chọn "7 ngày", và nhớ theo `_data` như `report`. Màn Hôm nay đang được đo số khung hình (mục 4 của bảng "Đang mở"), nên không tính `period` khi chưa cần.
    - `nutrientGroupsView(filter, sevenDays: true)` dựng danh sách từ `period.nutrients`. Các chất bị đánh dấu vượt lấy từ `period.ulFlags`, tức cờ theo trung bình.
  - **`buildNutrientGroups`:** ở chế độ 7 ngày thì không dựng dòng nguồn theo món và không dựng dòng EPA + DHA, vì hai loại dòng này tính từ món và lần uống của một ngày.
  - **Chi tiết chất:** route `nutrient/:id` nhận thêm `?mode=7d` để mở thẳng chế độ 7 ngày.
- **Luồng xử lý:**
  1. **Nút chọn:** mục "Vitamin và khoáng chất" có nút chọn hai phần, đặt trên hàng bộ lọc. Phần thứ nhất ghi "Hôm nay", "Hôm qua" hoặc "{d/m}" theo ngày đang xem; phần thứ hai ghi "7 ngày". Nhãn giống Chi tiết chất.
  2. **Chọn "7 ngày":** mỗi dòng hiện lượng trung bình mỗi ngày của các ngày có ghi, trong 7 ngày kết thúc ở ngày đang xem. Thanh tiến độ, phần trăm mục tiêu, phần từ thực phẩm và phần từ bổ sung đều theo số trung bình. Có một dòng phụ: "Trung bình {n} ngày có ghi trong 7 ngày".
  3. **Bộ lọc** giữ nguyên tên và áp vào số trung bình:
     - "Có bổ sung": phần bổ sung trung bình lớn hơn 0.
     - "Dưới mức": trung bình dưới mục tiêu. Natri không bao giờ tính là dưới mức, như hiện nay.
     - "Vượt giới hạn an toàn": trung bình vượt giới hạn, theo `PeriodReport.ulFlags`.
  4. **Chạm một chất** ở chế độ 7 ngày: mở Chi tiết chất ở chế độ 7 ngày. Nhóm một chất không mở ra danh sách nguồn ở chế độ này.
  5. **Đổi ngày** (‹ ›) thì vẫn giữ chế độ đang chọn; mục tính lại theo cửa sổ 7 ngày của ngày mới.
  6. **Ghi thêm món hay bổ sung:** số trung bình cập nhật như hiện nay, vì cache đang theo dõi nhật ký.
- **Lỗi và biên:**
  - **0 ngày có ghi trong 7 ngày:** hiện như ngày trống hiện nay, chỉ có chuẩn.
  - **Chỉ 1 ngày có ghi:** trung bình bằng số của ngày đó; vẫn ghi "Trung bình 1 ngày có ghi trong 7 ngày".
  - **Chưa có hồ sơ:** như hiện nay.
  - **"Chưa có số liệu từ món ăn":** giữ quy tắc hiện tại, xét trên cả 7 ngày.
  - **Có ngày vượt giới hạn nhưng trung bình không vượt:** ở chế độ 7 ngày, dòng chất đó không bị đánh dấu vượt. Cảnh báo của ngày đó vẫn nằm trong khung "Cảnh báo hôm nay" khi xem ngày đó.
  - **Đường bổ sung:** không nằm trong danh sách này (giới hạn tính theo bữa), không đổi.
  - **Ngày chỉ ghi viên** (27/12/2026, [kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md), mục 6): cách chia không đổi; số ngày có món ít hơn số ngày có ghi thì dòng phụ thêm "Có món ăn: {n} ngày.", cả ở Chi tiết chất chế độ 7 và 30 ngày.

## Tiêu chí đạt

- [ ] Chế độ mặc định là ngày đang xem: danh sách giống hệt hiện nay, ảnh golden hiện có không đổi.
- [ ] Chọn "7 ngày" khi có 3 ngày có ghi trong 7 ngày:
  - lượng mỗi chất bằng tổng 3 ngày chia 3, khớp `averageReport` (cùng fixtures Python);
  - dòng phụ ghi "Trung bình 3 ngày có ghi trong 7 ngày".
- [ ] Ngày không ghi gì không làm giảm trung bình.
- [ ] Lọc "Dưới mức" ở chế độ 7 ngày xét theo trung bình: chất thiếu hôm nay nhưng trung bình vẫn đủ thì không hiện.
- [ ] Lọc "Vượt giới hạn an toàn" ở chế độ 7 ngày chỉ hiện chất có trung bình vượt. Khung "Cảnh báo hôm nay" không đổi khi đổi chế độ.
- [ ] Xem ngày 5/12 rồi chọn 7 ngày: cửa sổ tính là 29/11–5/12.
- [ ] Đổi ngày thì vẫn giữ chế độ đang chọn.
- [ ] Chạm một chất ở chế độ 7 ngày: Chi tiết chất mở ở chế độ 7 ngày, số trên hai màn khớp nhau.
- [ ] Chế độ thận trọng: dòng nhắc chung vẫn hiện ở cả hai chế độ.
- [ ] Đổi chế độ không đọc thêm CSDL.
- [ ] Trình đọc màn hình đọc được nhãn của nút chọn và phần đang chọn.

## Ngoài phạm vi

- Năng lượng và tỷ lệ đạm, béo, bột đường theo trung bình 7 ngày ở thẻ Năng lượng (xem câu hỏi 2).
- Biểu đồ theo ngày, 30 ngày, xu hướng; so tuần này với tuần trước.
- Đổi cách tính trung bình (ví dụ chia cho 7) hay thêm chuẩn khác (EAR…).
- Cảnh báo mới; thay đổi khung cảnh báo, chuông hay thông báo.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 09/12/2026, chốt câu 1–3 theo đề xuất:

1. **Dùng nút chọn "Hôm nay | 7 ngày"** trong mục vi chất, không thêm thẻ "Tổng quan 7 ngày".
2. **Thẻ Năng lượng giữ theo ngày** lần này.
3. **Nhớ chế độ khi app còn mở,** như bộ lọc; mở lại app thì về ngày đang xem.
4. **Không thêm câu giải thích.** Câu này đặc tả không có đề xuất; thiết kế chọn cách không thêm chữ nào cần kiểm nguồn, vì dòng "Trung bình {n} ngày có ghi trong 7 ngày" đã nói cách tính. Chủ dự án muốn thêm thì sửa thiết kế, và câu đó phải đối chiếu định nghĩa trên NIH ODS bằng trình duyệt trước.
