# Đặc tả: Quét lại mã vạch, icon buổi tập, đơn vị vitamin D

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/ui-batch-3.md](../design/ui-batch-3.md)
Thứ tự MVP: mục 83 trong docs/status.md

## Mục tiêu

Ba việc chủ dự án nêu ngày 01/12/2026:

- **A.** Quét được mã vạch không có trong dữ liệu thì quét lại ngay mã khác, không phải thoát màn.
- **B.** Buổi tập có icon theo loại hoạt động cho dễ nhìn.
- **C.** Vitamin D hiển thị được theo mcg hoặc IU, tùy người dùng.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi engine, CSDL (lược đồ), gói dữ liệu. Engine vẫn tính vitamin D theo mcg.
- C chỉ cho vitamin D: hệ số cố định 1 IU = 0,025 mcg (FDA). Vitamin A, E, folate, niacin không đổi được vì IU hoặc đơn vị khác phụ thuộc dạng chất; lượng gộp nhiều nguồn không có một hệ số đúng (chủ dự án chốt 01/12/2026).

## Nguồn

- Hệ số vitamin D: `unitConversions.vitD_IU_to_ug = 0.025` đã có trong gói (FDA 2019 Bảng 3, 21 CFR 101.9). Không thêm số mới.
- Icon buổi tập là cách trình bày của app, không phải chuẩn; nhóm theo mã hoạt động của 2024 Adult Compendium đã có trong gói.

## Thiết kế kỹ thuật

### A. Quét lại mã vạch

- Hiện nay khi mã không có trong sản phẩm đã lưu và thư viện nhãn: màn giữ mã (`heldBarcode`), báo "Chưa thấy trong thư viện nhãn…", và khung camera bỏ qua mọi mã sau đó.
- Thêm nút **"Quét mã khác"** (`LucideIcons.refreshCw`) ngay dưới dòng "Mã vạch đã quét: {mã}", chỉ khi đang giữ mã và chưa có ảnh nhãn.
- `ScanProductViewModel.rescan()`: bỏ mã đang giữ và câu báo; khung camera nhận mã mới ngay. Vẫn bỏ qua đúng mã vừa quét (`lastHandledCode`) để máy còn hướng vào mã cũ thì không báo lại; mã khác thì tra ngay.
- Bản có nút "Quét mã vạch" (không có khung camera): nút "Quét mã khác" mở quét một lần như nút cũ.

### B. Icon buổi tập

- Hàm `activityIcon(code)` (`ui/core/`), bảng theo mã hoặc nhóm mã (xem thiết kế); mã không có trong bảng dùng icon chung `LucideIcons.activity`.
- Dùng ở: dòng buổi tập trong Nhật ký (thay icon bàn chân chung), danh sách chọn hoạt động ở màn Ghi buổi tập.

### C. Đơn vị vitamin D

- Trạng thái giao diện khóa mới `unit_vitD` (`iu` hoặc `ug`; **chưa chọn thì mặc định IU**, chủ dự án chốt 02/12/2026), đọc qua `SettingsData.uiState`; ghi qua `SettingsRepository.setVitaminDUnit`. Không đổi lược đồ.
- **Tôi → Hiển thị:** thêm dòng "Đơn vị vitamin D" với hai lựa chọn "µg" / "IU" (cùng ký hiệu µg như mọi chỗ khác trong app).
- Hàm hiển thị dùng chung `NutrientDisplay` (`domain/`): từ lượng theo đơn vị gói và cài đặt, trả số và nhãn đơn vị để hiện; chỉ đổi khi chất là `vitD` và cài đặt là `iu` (chia cho 0,025 của gói). Không đổi số lưu, số so sánh, cờ.
- Áp dụng mọi chỗ hiện lượng vitamin D: danh sách vi chất ở Hôm nay, Chi tiết chất (tổng, mức khuyến nghị, giới hạn an toàn, đóng góp, cột 7 ngày), thẻ vượt giới hạn, bảng chuông, khung báo trước khi ghi bổ sung, bảng phản hồi sau khi ghi. Màn nhập nhãn và ghi một lần giữ như cũ (đã cho chọn IU khi nhập).

### Lỗi và biên

- A: mã mới cũng không có: lại giữ mã mới, nút "Quét mã khác" vẫn hiện.
- C: làm tròn theo `fmt` như hiện nay (vd. 15 mcg = 600 IU, 100 mcg = 4000 IU). Ghi cài đặt lỗi: vẫn đổi trong phiên.

## Tiêu chí đạt

- [x] A: quét mã 222 không có: hiện "Mã vạch đã quét: 222" và nút "Quét mã khác"; bấm nút: mất dòng mã và câu báo; khung camera báo lại mã 222 thì bỏ qua; mã 333 có trong thư viện thì mở kết quả (test ViewModel và màn).
- [x] B: buổi tập "Đi bộ vừa" có icon bàn chân, "Đạp xe 16–19 km/h" có icon xe đạp, "Bơi ếch" có icon sóng nước; mã lạ có icon chung (test đơn vị và màn).
- [x] C: mặc định (chưa chọn): vitamin D 15 µg hiện "600 IU" ở Hôm nay và Chi tiết chất, mức khuyến nghị và giới hạn cũng theo IU; chọn µg thì về µg; chất khác không đổi (test đơn vị và màn).
- [x] Engine, gói dữ liệu, fixtures không đổi.

## Ngoài phạm vi

- Đổi đơn vị cho chất khác vitamin D; đổi đơn vị khi nhập nhãn.

## Câu hỏi còn mở

- Không (chủ dự án chốt theo đề xuất 01/12/2026).
