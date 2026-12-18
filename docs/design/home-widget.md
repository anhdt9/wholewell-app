# Thiết kế UX: Widget lần uống

Trạng thái: Đã duyệt

Đặc tả: [Widget màn hình chính](../specs/home-widget.md)

## Luồng người dùng và màn hình

Người dùng thêm widget “Lần uống hôm nay” từ bộ chọn tiện ích Android. Widget 4×1 hiển thị khung sớm nhất trong ngày còn sản phẩm chưa đánh dấu. Chạm giờ để mở màn Lần uống hôm nay. Chạm nút để ghi các lần còn chờ của đúng khung đang xem.

## Wireframe và nội dung chữ

```text
┌─────────────────────────────────────┐
│ Lần uống tiếp theo                  │
│ 08:00 · 3 sản phẩm   [Đã uống cả 3] │
└─────────────────────────────────────┘
```

| Trạng thái | Chữ và thao tác |
|---|---|
| Một sản phẩm | “08:00 · 1 sản phẩm”, nút “Đã uống” |
| Đã qua giờ | Tiêu đề “Chưa đánh dấu”. Giữ giờ của khung còn chờ. |
| Đang ghi | Giữ khung cho tới khi có kết quả. Bấm lại chỉ ghi một lần. |
| Ghi thành công | Hiện khung kế tiếp. Khi mọi lần đã ghi hoặc bỏ qua, hiện “Đã xong hôm nay”. |
| Có lịch, hôm nay nghỉ | “Hôm nay không có lần uống”. Chạm mở Lần uống hôm nay. |
| Chưa có lịch | “Chưa có lịch · Chạm để đặt lịch uống”. Chạm mở tab Bổ sung. |
| Đổi ngày, chưa có dữ liệu mới | “Mở app để xem lịch hôm nay”. Chạm mở Lần uống hôm nay. |
| Máy khóa hoặc Android 9–11 | Nút mở bảng “Đến giờ uống” trong app sau khi mở khóa. Người dùng kiểm tra và xác nhận. |
| Ghi lỗi hoặc cần xem cảnh báo | Dùng phản hồi của luồng ghi nhắc giờ hiện có. Chỉ chuyển khung theo kết quả ghi thực tế. Chi tiết sản phẩm và cảnh báo xem trong app. |

## Kiểm theo nguyên tắc

TalkBack có hai điểm chạm riêng cho nội dung và nút ghi. Đọc đủ giờ, số sản phẩm và phạm vi nút ghi. Ở cỡ chữ 200%, cho phép tăng chiều cao widget để chữ xuống dòng. Kiểm vùng chạm ít nhất 32 dp và tương phản AA ở giao diện sáng, tối. Widget không hiển thị calo hay quảng cáo.
