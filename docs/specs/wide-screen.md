# Đặc tả: Màn rộng (máy tính bảng, xoay ngang, màn gập)

Trạng thái: Nháp (chủ dự án yêu cầu "làm full tất cả" 17/12/2026: đặc tả, thiết kế và code cùng một PR; duyệt khi gộp)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/wide-screen.md](../design/wide-screen.md)
Thứ tự MVP: việc thêm, [status.md](../status.md) mục 264; rà soát Flutter 08/12/2026, mục 7.2 và 9.3

## Mục tiêu

App dùng được, không vỡ bố cục trên máy tính bảng, điện thoại xoay ngang và màn gập mở. Hiện các màn trải hết bề ngang: trên máy 1.280 dp, dòng chữ dài cả màn, thanh tiến độ và nút giãn ra, khó đọc.

## Người dùng và tình huống

- Người dùng máy tính bảng Android (thường để ngang) hoặc màn gập mở.
- Người xoay ngang điện thoại khi đang xem (app không khóa hướng xoay; app nhắm Android 16 trở lên thì trên màn từ 600 dp hệ thống cũng bỏ qua khóa hướng xoay).

## Ràng buộc

- MVP chỉ Android, mọi màn thiết kế cho điện thoại (kiểm ở 320–412 dp, chữ 100–200%).
- Không làm bố cục riêng cho màn rộng (hai cột, thanh điều hướng bên, chi tiết cạnh danh sách): mỗi màn phải thiết kế lại và kiểm lại; để sau MVP nếu có người dùng máy tính bảng.

## Nguồn

Không có số chuyên môn. Mốc 600 dp là mốc giữa màn hẹp và màn vừa của Material 3 (m3.material.io, Window size classes); không phải số của app hay chuẩn dinh dưỡng.

## Thiết kế kỹ thuật

- **Thành phần:** `ContentWidthLimit` trong `packages/design_system` (kèm test), đặt một lần ở `MaterialApp.builder`.
- **Hành vi:**
  - Bề ngang ≤ 600 dp: không đổi gì.
  - Rộng hơn: cả app (màn, hộp thoại, bảng dưới, thông báo nhỏ) nằm trong vùng giữa rộng 600 dp; hai bên là nền trơn `surfaceContainer`, giống chế độ hộp thư Android áp cho app không giãn được.
  - `MediaQuery` bên trong báo bề ngang 600 dp, nên màn nào đọc bề ngang (thanh tab nổi, biểu đồ) tự đúng.
  - Lề hệ thống trái, phải (tai thỏ, thanh điều hướng khi xoay ngang) chỉ giữ phần còn đè lên vùng giữa.
  - Bỏ vị trí bản lề của màn gập (`displayFeatures`) vì tọa độ không còn khớp vùng giữa.
- **Lỗi và biên:**
  - Lớp mờ của hộp thoại chỉ phủ vùng giữa, giống app chạy ở chế độ hộp thư của Android.
  - Màn gập có bản lề ở giữa: vùng giữa nằm đè bản lề (Galaxy Z Fold dùng màn liền, không có khe).

## Tiêu chí đạt

- [x] 412 × 900: không đổi (test `design_system`, test cả app).
- [x] 1.280 × 800, 800 × 1.280, 800 × 360: màn Hôm nay rộng 600 dp, nằm giữa; mở được tab Bổ sung, Tôi; không tràn.
- [x] Xoay ngang có tai thỏ 200 dp, lề hai bên 150 dp: lề trái bên trong còn 50 dp.

## Ngoài phạm vi

- Bố cục hai cột, thanh điều hướng bên, chi tiết cạnh danh sách.
- Kiểm từng màn ở chế độ ngang với bàn phím mở (màn thấp 360 dp): các màn đã cuộn được; lỗi cụ thể sửa khi gặp.
- iOS, iPad.
