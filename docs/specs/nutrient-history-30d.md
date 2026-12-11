# Đặc tả: Lịch sử 30 ngày của từng chất

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/nutrient-history-30d.md](../design/nutrient-history-30d.md) (chưa viết)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 1/7, "làm 30 ngày thôi, không làm 90 ngày"); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

Chi tiết chất hiện chỉ có "Hôm nay" và "7 ngày". Người dùng muốn biết một chất **trong tháng qua** ra sao: ngày nào đủ, ngày nào thiếu, ngày nào vượt giới hạn an toàn, và vì sao. Đặc tả này thêm chế độ **"30 ngày"** vào Chi tiết chất: biểu đồ theo ngày, trung bình các ngày có ghi, số ngày vượt giới hạn, chạm một ngày để xem đóng góp của ngày đó.

## Người dùng và tình huống

- **Người uống vitamin D đều:** mở Chi tiết vitamin D, chọn "30 ngày", thấy 4 ngày vượt giới hạn, đều là ngày uống thêm viên ngoài lịch.
- **Người ăn ít cá:** xem omega-3 hay vitamin B12 trong 30 ngày, thấy trung bình 30 ngày dưới mục tiêu dù có vài ngày đủ.
- **Người vừa đổi sản phẩm:** so nửa tháng trước và nửa tháng sau trên biểu đồ.

## Ràng buộc

- **Không có số liệu, chuẩn hay quy tắc mới.** Mỗi ngày tính bằng `dailyReport` có sẵn; trung bình tính bằng `averageReport` có sẵn, chia cho số ngày có ghi (như 7 ngày, [plan.md](../plan.md) mục 4).
- **Không có cảnh báo mới.** Không thêm cờ "trung bình 30 ngày vượt giới hạn". Cảnh báo theo ngày và theo trung bình 7 ngày giữ nguyên; màn này chỉ đếm và chỉ ra ngày nào đã vượt (cờ theo ngày có sẵn).
- **Chỉ 30 ngày.** Không có 90 ngày, không có khoảng tự chọn (chủ dự án chốt 11/12/2026).
- **Không nhận xét.** Không có câu kiểu "bạn thường thiếu…", "nên ăn thêm…". Chỉ số, biểu đồ và chữ mô tả cách tính.
- **Chế độ thận trọng:** dòng nhắc chung vẫn hiện; mục tiêu ghi "mức tham chiếu" như hiện nay.
- **Giao diện:** biểu đồ là thành phần mới của `packages/design_system` (`data_viz.dart`), có test, không dùng thư viện biểu đồ bên ngoài.

## Nguồn

- **Mức khuyến nghị, giới hạn an toàn, phạm vi tính giới hạn:** gói dữ liệu hiện có (NASEM; natri theo Dietary Guidelines), không đổi.
- **Trung bình chia cho số ngày có ghi:** [plan.md](../plan.md) mục 4 (đã duyệt).
- **Không có số liệu mới.**

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ CSDL. Đọc 30 ngày bằng `foodsBetween`, `dosesBetween` có sẵn (2 truy vấn), gom dòng chất theo ngày như `loadDayJournalData` đang làm cho 7 ngày.
- **Interface:**
  - **Engine:** không có hàm mới. Không đổi `tools/reference_engine.py`.
  - **`NutrientHistoryUseCase`** (mới, `app/lib/domain/use_cases/`): nhận hồ sơ, mã chất và danh sách 30 ngày (mỗi ngày một `List<IntakeItem>`), trả `NutrientHistory`:
    - `days`: 30 phần tử, mỗi phần tử `{day, logged, total, fromFood, fromSupplement, ulAmount, overUl}`. `ulAmount` là phần tính vào giới hạn theo phạm vi của chất. `overUl` lấy từ cờ theo ngày của `dailyReport`.
    - `loggedDays`, `average` (từ `averageReport` trên các ngày có ghi), `target`, `ul`, `overUlDays`.
  - **`JournalDayRepository`:** thêm `loadWindow(DateTime endDay, int days)` trả dòng chất theo ngày; không giữ cache 30 ngày (chỉ đọc khi người dùng chọn "30 ngày").
  - **`NutrientDetailViewModel`:** chế độ thứ ba `NutrientMode.days30`; đọc lười khi chọn; tính trong isolate nền nếu đo thấy quá 16 ms trên máy tầm trung (tiêu chí bên dưới).
  - **Route:** `nutrient/:id?mode=30d`.
- **Luồng xử lý:**
  1. Chi tiết chất có nút chọn ba phần: "{ngày đang xem} | 7 ngày | 30 ngày".
  2. Chọn "30 ngày": cửa sổ là 30 ngày kết thúc ở ngày đang xem.
  3. Phần đầu: "Trung bình {n} ngày có ghi trong 30 ngày: {lượng}", phần trăm mục tiêu như chế độ 7 ngày; nếu chất có giới hạn: "Vượt giới hạn an toàn {k} ngày".
  4. Biểu đồ cột theo ngày: mỗi cột là tổng mọi nguồn của ngày, chia màu thực phẩm và bổ sung như thanh tiến độ hiện nay; vạch ngang mục tiêu; vạch ngang giới hạn nếu có. Ngày không ghi để trống (không vẽ cột 0). Cột của ngày vượt giới hạn có dấu riêng (không chỉ dựa vào màu).
  5. Với chất có phạm vi giới hạn hẹp (magie chỉ bổ sung; vitamin A chỉ retinol; folate chỉ axit folic; niacin, vitamin E chỉ bổ sung và thực phẩm tăng cường): vạch giới hạn so với **phần tính vào giới hạn**, không so với tổng. Thiết kế chọn cách vẽ (ví dụ cột phụ, hay biểu đồ thứ hai "Phần tính vào giới hạn") để không gây hiểu nhầm.
  6. Chạm một cột: hiện "Đóng góp {ngày}" của ngày đó (dùng phần đóng góp có sẵn của Chi tiết chất).
  7. Danh sách "Ngày vượt giới hạn" bên dưới biểu đồ (ngày, lượng tính giới hạn, % vượt), chạm để mở ngày đó.
- **Lỗi và biên:**
  - **0 ngày có ghi:** chỉ hiện chuẩn, không vẽ biểu đồ, chữ "Chưa có ngày nào được ghi trong 30 ngày".
  - **Hồ sơ đổi trong 30 ngày** (tuổi qua mốc nhóm, đổi giới): mục tiêu và giới hạn lấy theo hồ sơ hiện tại, giống chế độ 7 ngày hiện nay; ghi điều này trong câu hỏi mở 2.
  - **Gói dữ liệu đổi phiên bản trong 30 ngày:** dòng chất đã lưu kèm số tại lúc ghi, không tính lại (như hiện nay).
  - **Chất không có mục tiêu** (ví dụ chỉ có giới hạn): không vẽ vạch mục tiêu.
  - **Natri:** chỉ vạch giới hạn 2.300 mg; không có "dưới mức".

## Tiêu chí đạt

- [ ] Có 12 ngày có ghi trong 30 ngày: trung bình bằng tổng 12 ngày chia 12, khớp `averageReport`; chữ ghi "12 ngày có ghi trong 30 ngày".
- [ ] Ngày không ghi không có cột và không làm giảm trung bình.
- [ ] Xem ngày 15/12 rồi chọn 30 ngày: cửa sổ là 16/11–15/12.
- [ ] Số "Vượt giới hạn an toàn {k} ngày" bằng số ngày có cờ vượt theo ngày của `dailyReport` cho chất đó.
- [ ] Magie: ngày ăn nhiều magie từ thực phẩm nhưng bổ sung dưới 350 mg không bị tính là ngày vượt.
- [ ] Chạm cột ngày 3/12: phần đóng góp khớp phần đóng góp khi xem riêng ngày 3/12.
- [ ] Đổi giữa ba chế độ không làm sai số của chế độ ngày và 7 ngày (test hiện có vẫn qua).
- [ ] Chỉ đọc CSDL khi chọn "30 ngày"; mở Chi tiết chất ở chế độ ngày không đọc thêm.
- [ ] 30 ngày, mỗi ngày 10 món và 8 lần uống: tính xong dưới 100 ms trên S24 (đo bằng bản profile).
- [ ] Trình đọc màn hình đọc được từng cột: ngày, lượng, "vượt giới hạn" nếu có; biểu đồ có bản tóm tắt dạng chữ.
- [ ] Chế độ thận trọng: dòng nhắc chung vẫn hiện.

## Ngoài phạm vi

- 90 ngày, khoảng ngày tự chọn, so tuần này với tuần trước.
- Lịch sử 30 ngày cho cả danh sách vi chất ở Hôm nay (chỉ Chi tiết chất).
- Năng lượng, đạm, béo, bột đường theo 30 ngày.
- Cảnh báo theo trung bình 30 ngày.

## Câu hỏi còn mở

1. **Ngày nào vào biểu đồ:** đề xuất 30 ngày kết thúc ở ngày đang xem (giống 7 ngày), không phải "tháng này".
2. **Hồ sơ đổi trong 30 ngày:** đề xuất dùng mục tiêu và giới hạn của hồ sơ hiện tại cho cả 30 ngày, như 7 ngày hiện nay, không lưu lịch sử hồ sơ.
3. **Có thêm lối vào từ Hôm nay không:** đề xuất không; chỉ ở Chi tiết chất (nút chọn ba phần). Hôm nay vẫn hai phần "Hôm nay | 7 ngày".
