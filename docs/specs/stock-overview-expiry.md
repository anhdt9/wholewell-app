# Đặc tả: Màn Kho, nhắc hạn dùng, lịch sử hộp

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/stock-overview-expiry.md](../design/stock-overview-expiry.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 4/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

Kho hiện nằm rải ở từng sản phẩm: số còn lại, hộp, nhãn "Sắp hết", dự báo đủ tới ngày nào, và một thông báo "Có sản phẩm sắp hết" lúc 9:00. Người dùng chưa có chỗ xem **cả kho một lần**, chưa được **nhắc trước khi hộp hết hạn**, và không xem lại được **các hộp đã dùng hết**. Đặc tả này thêm:

1. **Xem cả kho:** nhóm "Sắp hết", "Sắp hết hạn", "Đã hết hạn" (từ 20/12/2026 là bộ lọc trên danh sách Sản phẩm, xem Luồng xử lý).
2. **Nhắc hạn dùng:** thông báo lúc 9:00 khi có hộp tới tháng hết hạn.
3. **Lịch sử hộp:** mỗi sản phẩm xem được hộp đã dùng hết (ngày thêm, ngày dùng hết, số ngày dùng).

## Người dùng và tình huống

- **Trước khi đi mua:** mở Kho, thấy 2 sản phẩm còn dưới 7 ngày, 1 hộp hết hạn tháng sau.
- **Đầu tháng:** thông báo "Có hộp tới tháng hết hạn" lúc 9:00.
- **Muốn biết một hộp dùng được bao lâu:** mở lịch sử hộp của viên canxi, thấy hộp trước dùng 58 ngày.

## Ràng buộc

- **Không gợi ý mua, không gợi ý nhãn hàng, không link cửa hàng** (AGENTS.md).
- **Thông báo không có tên sản phẩm hay chất** ở dạng mặc định, như thông báo "Có sản phẩm sắp hết" hiện nay; nếu người dùng bật "Hiện tên sản phẩm trên thông báo" thì theo tùy chọn đó (quyết định 11/12/2026).
- **Không có chuẩn hay số liệu mới.** Dự báo hết dùng `StockForecast` có sẵn (gồm `expiringUnits`).
- **Hạn dùng chỉ có tháng** (`expiry_month` dạng `YYYY-MM`). App coi hộp **dùng được tới hết tháng đó**, giống cách đang tính "Đã hết hạn" hiện nay (kiểm lại ở bước code, không đổi cách tính hiện có).
- **Nhắc chạy bằng cơ chế nhắc giờ hiện có** (AlarmManager phía Android, như nhắc sắp hết), không thêm việc chạy nền mới.

## Nguồn

- Không có số liệu hay quy tắc ngoài.

## Thiết kế kỹ thuật

- **Dữ liệu:** lược đồ CSDL tăng một phiên bản:
  - `boxes.finished_at INTEGER NULL`: lúc số còn lại về 0 do trừ kho khi ghi lần uống; xóa về `NULL` khi hộp có lại số dương (xóa lần uống, sửa hộp).
  - Hộp đã dùng hết **giữ lại** trong bảng (hiện đã giữ khi về 0; kiểm lại ở bước code). Xóa hộp bằng tay vẫn xóa hẳn như hiện nay.
  - Dữ liệu cũ: hộp đang có `remaining = 0` lấy `finished_at` là thời điểm của lần trừ kho cuối vào hộp đó (`dose_box_deductions`); không có thì để `NULL` và hiện "Chưa rõ ngày dùng hết".
  - Sao lưu, khôi phục: cột mới đi cùng tệp sao lưu; khôi phục tệp cũ thì cột để `NULL`.
- **Interface:**
  - **`StockOverviewUseCase`** (mới): từ `ProductSummary` (đã có dự báo) và hộp, trả ba nhóm:
    - **Sắp hết:** `StockForecast.isLow` (quy tắc có sẵn).
    - **Sắp hết hạn:** hộp còn số dương, hạn dùng là tháng này hoặc tháng sau.
    - **Đã hết hạn:** hộp còn số dương, hạn dùng trước tháng này.
    - Còn lại: "Đủ dùng", sắp theo ngày dự kiến hết.
  - **Nhắc hạn dùng:** `ReminderSyncUseCase` thêm loại nhắc `EXPIRY` cùng chỗ với `LOW_STOCK`: ngày 1 của tháng hết hạn lúc 9:00, mỗi hộp nhắc một lần (nhớ đã nhắc như `LOW_STOCK`). Kênh thông báo dùng kênh của nhắc sắp hết. Chữ: "Có hộp tới tháng hết hạn" / "Mở app để xem kho."
  - **`JournalRepository.finishedBoxesOf(productId)`** (mới).
- **Luồng xử lý:**
  1. ~~Màn Kho riêng~~ (đổi 20/12/2026, chủ dự án chọn "Lọc ngay trên Sản phẩm"): các nhóm thành bộ lọc trên danh sách Sản phẩm của tab Bổ sung ("Tất cả", "Sắp hết", "Sắp hết hạn", "Đã hết hạn", và "Dùng chung" khi bật kho dùng chung), vì màn Kho liệt kê lại các sản phẩm đã có ở danh sách đó. Thông báo nhắc sắp hết mở tab Bổ sung lọc "Sắp hết"; nhắc hạn dùng mở tab Bổ sung lọc "Sắp hết hạn" (kênh Pigeon thêm loại `openExpiring`).
  2. Danh sách đã lọc: thẻ sản phẩm như hiện nay; lọc theo hạn thì thêm dòng hộp của nhóm đó; lọc theo kho, hạn thì chạm mở Quản lý hộp, còn lại mở chi tiết sản phẩm.
  3. Chi tiết sản phẩm, mục hộp: thêm "Hộp đã dùng hết ({n})", mở danh sách: hạn dùng, ngày thêm, ngày dùng hết, số ngày dùng.
  4. Nhắc hạn dùng: lúc 9:00 ngày 1 của tháng hết hạn, nếu hộp còn số dương.
- **Lỗi và biên:**
  - **Hộp không ghi hạn dùng:** không vào "Sắp hết hạn", không nhắc.
  - **Thêm hộp có hạn dùng là tháng này sau 9:00 ngày 1:** không nhắc lại tháng đó (tránh nhắc ngay khi vừa nhập); bộ lọc vẫn có "Sắp hết hạn".
  - **Sửa hạn dùng:** hủy nhắc cũ, đặt nhắc mới.
  - **Chưa cấp quyền thông báo:** bộ lọc vẫn đủ; không nhắc.
  - **Sản phẩm lưu trữ:** không vào bộ lọc, không nhắc.
  - **Đổi múi giờ, khởi động lại máy:** lập lại như nhắc sắp hết.

## Tiêu chí đạt

- [ ] Ghi lần uống làm hộp về 0: `finished_at` được ghi; xóa lần uống đó: `finished_at` về `NULL`, số còn lại trả lại.
- [ ] Nâng lược đồ: hộp cũ có `remaining = 0` lấy `finished_at` theo lần trừ kho cuối; CSDL cũ mở được, test di chuyển lược đồ qua.
- [ ] Bộ lọc: sản phẩm có `isLow` vào "Sắp hết"; hộp hạn tháng này vào "Sắp hết hạn"; hộp hạn tháng trước còn số vào "Đã hết hạn".
- [ ] Hộp hạn 2027-03: nhắc lúc 9:00 ngày 01/03/2027, chỉ một lần; hộp đã dùng hết trước ngày đó thì không nhắc.
- [ ] Thông báo hạn dùng không có tên sản phẩm khi tắt "Hiện tên sản phẩm trên thông báo".
- [ ] Bấm thông báo sắp hết mở tab Bổ sung lọc "Sắp hết"; thông báo hạn dùng mở lọc "Sắp hết hạn".
- [ ] Lịch sử hộp: hộp thêm 01/10, dùng hết 28/11 ghi "58 ngày".
- [ ] Sao lưu rồi khôi phục giữ `finished_at`.
- [ ] Không có chữ gợi ý mua hay tên cửa hàng (test kiểm chuỗi ARB mới).

## Ngoài phạm vi

- Giá tiền, nơi mua, danh sách mua sắm.
- Nhắc hạn dùng sớm hơn (ví dụ trước 1 tháng) hay chọn ngày nhắc.
- Thống kê mức dùng trung bình mỗi ngày từ lịch sử hộp.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 11/12/2026, chốt theo đề xuất:

1. **Ngày nhắc hạn dùng:** 9:00 ngày 1 của tháng hết hạn.
2. **Lối vào:** tab Bổ sung và từ thông báo; không thêm ở Hôm nay (từ 20/12/2026: bộ lọc trên danh sách Sản phẩm thay màn Kho).
