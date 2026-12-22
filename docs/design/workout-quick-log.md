# Thiết kế UX: Ghi nhanh buổi tập từ "Gần đây"

Trạng thái: Đã duyệt (chủ dự án gộp PR #306 ngày 18/12/2026)
Đặc tả: [docs/specs/workout-quick-log.md](../specs/workout-quick-log.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay / Nhật ký] -->|Ghi| S[Bảng Ghi]
  S -->|Buổi tập| A[Thêm buổi tập]
  A -->|nút Ghi trên dòng Gần đây| N[Màn trước + thông báo: Đã ghi Đi bộ · 45 phút · Hoàn tác]
  A -->|chạm dòng| F[Chọn hoạt động, sửa phút, Lưu như hiện nay]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Thêm buổi tập | Dòng ở nhóm "Gần đây" có nút "Ghi" |

## Wireframe

```
┌────────────────────────────────┐
│ ✕  Thêm buổi tập         Lưu   │
├────────────────────────────────┤
│ Giờ                    19:30 › │
│                                │
│ Gần đây                        │
│ ○ Đi bộ               ┌──────┐ │
│   45 phút · 150 kcal  │ + Ghi│ │  ← nút tông nhạt, cao 48 dp
│                       └──────┘ │
│ ○ Đạp xe              ┌──────┐ │
│   30 phút · 210 kcal  │ + Ghi│ │
│                       └──────┘ │
│ Hoạt động của bạn              │
│ …                              │
└────────────────────────────────┘
```

- **Dòng phụ** của dòng có nút: "{phút} phút lần trước" thêm calo của số phút đó, ví dụ "45 phút · 150 kcal". Đang ẩn calo thì chỉ "45 phút".
- **Nút "Ghi":** giống nút ghi nhanh ở Ghi bổ sung (tông nhạt, biểu tượng dấu cộng). Trình đọc màn hình đọc "Ghi Đi bộ 45 phút". Đang ghi: mọi nút tắt, nút vừa bấm hiện vòng quay.
- **Chạm phần còn lại của dòng:** chọn hoạt động như hiện nay (ô phút điền số lần trước, sửa được, rồi Lưu).
- **Giờ chưa tới** (nút Lưu đổi thành "Đặt lịch"): không có nút "Ghi"; dòng phụ trở về như cũ.
- **Chữ từ 130%:** nút xuống dưới tên.
- **Sau khi ghi:** đóng màn, thông báo nhỏ "Đã ghi Đi bộ · 45 phút" kèm "Hoàn tác". Lần ghi đánh dấu buổi theo lịch (lệch không quá 2 giờ) thì "Đã ghi Đi bộ · 45 phút, tính cho buổi 18:00 theo lịch" ([kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 9). Hoàn tác xóa buổi tập vừa ghi (nếu buổi đó đánh dấu một buổi theo lịch thì buổi theo lịch trở về chưa đánh dấu).
- **Lỗi ghi:** ở lại màn, thông báo "Chưa lưu được".

## Nội dung chữ

| Chỗ | Chữ |
|---|---|
| Nút | Ghi |
| Trình đọc màn hình | Ghi {tên} {phút} phút |
| Dòng phụ | {phút} phút · {kcal} kcal / {phút} phút |
| Thông báo | Đã ghi {tên} · {phút} phút |
| Thông báo, có đánh dấu buổi theo lịch | Đã ghi {tên} · {phút} phút, tính cho buổi {giờ} theo lịch |
