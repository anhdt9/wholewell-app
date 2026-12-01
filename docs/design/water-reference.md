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
│ (💧)  Nước uống                     ›  │  ← hàng chính: giống hệt khi không có dòng tham chiếu
│       Đã uống 1.350 ml                 │
│                                        │  ← cách 8 dp
│       Tham chiếu tổng nước: 2,7 L/ngày,│  ← phần chân: bodySmall, xám; thẳng lề chữ "Nước uống",
│       gồm cả nước trong thức ăn        │     rộng tới mép phải thẻ (qua cả cột mũi tên)
└────────────────────────────────────────┘
```

- Icon, tên, lượng và mũi tên luôn ở cùng vị trí, dù có hay không có dòng tham chiếu; dòng tham chiếu chỉ thêm phần chân bên dưới (chủ dự án yêu cầu thẻ cân ở cả hai trạng thái, 01/12/2026).

### Thẻ Nước uống (ngày cũ)

```
┌────────────────────────────────────────┐
│ (💧)  Nước uống                         │  ← không mũi tên (ui-fixes-batch-2)
│       Chưa ghi nước                    │  ← không có dòng tham chiếu
└────────────────────────────────────────┘
```

- Dòng tham chiếu chỉ là chữ: không thanh, không phần trăm, không đổi màu theo lượng đã uống.
- Nhãn trợ năng của thẻ đọc cả dòng tham chiếu.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ Nước uống | "Chưa ghi nước hôm nay" + dòng tham chiếu; ngày cũ không có dòng tham chiếu | — | Chưa có hồ sơ: không có dòng tham chiếu | Không có (kể cả uống nhiều hay ít) |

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
