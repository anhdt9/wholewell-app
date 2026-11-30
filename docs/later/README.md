# Việc để sau

Chủ dự án ghi khi dùng thử bản dev ngày 30/11/2026. Mỗi việc khi làm cần đặc tả và thiết kế, trừ khi chỉ là sửa lỗi nhỏ không đổi giao diện.

Ảnh chụp nằm trong thư mục này. Tất cả là bản dev với dữ liệu giả lập; thanh trạng thái đã được cắt.

## 1. Sửa bố cục màn Ghi nước

![Màn Ghi nước](2026-11-30-water-log-layout.png)

Tệp: `app/lib/ui/log/widgets/water_log_screen.dart`.

- Nút Lưu nằm ngay dưới các ô, nửa dưới màn trống; cân nhắc ghim nút ở đáy (trên bàn phím khi đang nhập).
- Ba nút chọn nhanh 150/250/500 ml chưa giãn đều; lề chưa khớp với ô "Số khác".
- Dòng "Đang ghi cho {ngày}" và nhãn "Chọn nhanh" chưa rõ thứ bậc.
- Từ PR #98, ghi nước luôn đi qua màn này.

(Trước ghi ở issue #99, đã đóng.)

## 2. Đóng góp hôm nay ở Chi tiết chất (màn vi chất)

![Đóng góp hôm nay](2026-11-30-nutrient-contributions.png)

- Mỗi lần uống là một dòng riêng; ví dụ kẽm có 6 dòng giống hệt nhau. Hướng sửa:
  - gộp theo sản phẩm hoặc món, ví dụ "Sản phẩm X · 3 lần · 45 mg";
  - chạm để xem từng lần;
  - sắp theo lượng góp.
- Tên rỗng thì lấy tên sản phẩm theo `productId`, thay cho "Bổ sung".
- Bỏ đường kẻ giữa các dòng; giữ phân biệt tính và không tính vào giới hạn.

(Trước ghi ở issue #100, đã đóng.)

## 3. Khẩu phần món USDA hiện "1 1 cup", "1 100 g", "1 1 RACC"

![Khẩu phần USDA](2026-11-30-usda-portion-label.png)

Nguyên nhân: đơn vị lưu là nhãn khẩu phần đã có sẵn số (`FoodPortionViewModel.unitLabel`), nên số lượng bị lặp.

## 4. Florua, clorua hiện "0 / … · 0%"

![Florua 0%](2026-11-30-fluoride-chloride-zero.png)

Thư viện món không có số liệu hai chất này. Nên ghi "chưa có số liệu" thay cho 0%.

## 5. Hiệu năng khi dữ liệu lớn

- Lần đầu chuyển tab có một khung tới 41 ms.
- Mỗi lần lùi ngày ở Hôm nay, Nhật ký có 1–2 khung 11–15 ms.

Số đo: `docs/perf/2026-11-30-s24-big-data.json`.

## 6. Đường bổ sung từ thực phẩm bổ sung theo bữa

Đợt sửa lỗi 1 chỉ cộng đường từ thực phẩm bổ sung vào tổng trong ngày. Muốn tính cả vào giới hạn 10 g mỗi bữa thì cần quy tắc gán lần uống vào bữa theo giờ. Nguồn không nói rõ cách gán, nên chủ dự án quyết trước.
