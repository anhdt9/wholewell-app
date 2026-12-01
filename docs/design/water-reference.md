# Thiết kế UX: Mức tham chiếu tổng nước trên thẻ Nước uống

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/water-reference.md](../specs/water-reference.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Hôm nay] --> B[Thẻ Nước uống: đã uống + dòng tham chiếu]
  B -- chạm, chỉ hôm nay --> C[Ghi nước]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Tab Hôm nay, thẻ Nước uống | Thêm dòng tham chiếu tổng nước dưới lượng đã uống |

## Wireframe

### Thẻ Nước uống (hôm nay)

```
┌────────────────────────────────────────┐
│ (💧)  Nước uống                     ›  │
│       Đã uống 1.350 ml                 │
│       Tham chiếu tổng nước: 2,7 L/ngày,│  ← bodySmall, xám; tự xuống dòng
│       gồm cả nước trong thức ăn        │
└────────────────────────────────────────┘
```

### Thẻ Nước uống (ngày cũ, chưa ghi)

```
┌────────────────────────────────────────┐
│ (💧)  Nước uống                         │  ← không mũi tên (ui-fixes-batch-2)
│       Chưa ghi nước                    │
│       Tham chiếu tổng nước: 2,7 L/ngày,│
│       gồm cả nước trong thức ăn        │
└────────────────────────────────────────┘
```

- Dòng tham chiếu chỉ là chữ: không thanh, không phần trăm, không đổi màu theo lượng đã uống.
- Nhãn trợ năng của thẻ đọc cả dòng tham chiếu.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ Nước uống | "Chưa ghi nước hôm nay" + dòng tham chiếu | — | Chưa có hồ sơ: không có dòng tham chiếu | Không có (kể cả uống nhiều hay ít) |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ Nước uống | Tham chiếu tổng nước: {lít} L/ngày, gồm cả nước trong thức ăn |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không hiện "AI"; ghi "tham chiếu", không ghi "mục tiêu")
- [x] Ẩn số calo được tôn trọng (không liên quan)
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200% (dòng tự xuống hàng), vùng chạm 48 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
