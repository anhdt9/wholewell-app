# Thiết kế UX: Đợt sửa lỗi giao diện 1

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ui-fixes-batch-1.md](../specs/ui-fixes-batch-1.md)

Sửa phần tương ứng của [mvp-overview.md](mvp-overview.md). Mục "Lưu ý không phải cờ vượt" ở đó ghi lưu ý quy tắc 1, 3, 4 hiện ở "Đặt lịch uống, sản phẩm liên quan, Lần uống hôm nay và Hôm nay". Sau thay đổi, lưu ý không còn hiện ở Lần uống hôm nay.

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay / Bổ sung] --> LU[Lần uống hôm nay: chỉ giờ, sản phẩm, trạng thái]
  H --> LN[Thẻ Lưu ý lịch ở Hôm nay]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Lần uống hôm nay (đổi) | Đánh dấu từng lần uống | Hôm nay; Bổ sung; thông báo | Màn trước, Chi tiết sản phẩm |

## Wireframe

### Lần uống hôm nay

```
Trước                                  Sau
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ← Lần uống hôm nay           │   │ ← Lần uống hôm nay           │
│ 07:00 ✓ Sản phẩm thử 1 ·  1  │   │ 07:00 ✓ Sản phẩm thử 1 ·  1  │
│         viên  Đã uống 07:00 ›│   │         viên  Đã uống 07:00 ›│
│ 07:15 ✓ Sản phẩm thử 5 ·  1  │   │ 07:15 ✓ Sản phẩm thử 5 ·  1  │
│         viên  Đã uống 07:15 ›│   │         viên  Đã uống 07:15 ›│
│   ⓘ Canxi có thể làm giảm …  │   │ 07:30 ✓ Sản phẩm thử 9 ·  1  │
│   ⓘ Canxi có thể làm giảm …  │   │         viên  Đã uống 07:30 ›│
│   ⓘ Canxi có thể làm giảm …  │   │ …                            │
│   ⓘ Sắt từ 25 mg trở lên …   │   └──────────────────────────────┘
│ 07:30 ✓ Sản phẩm thử 9 · …   │
└──────────────────────────────┘
```

- Bỏ mọi khối lưu ý dưới từng giờ.
- Phần còn lại không đổi: giờ, trạng thái, sản phẩm, nút đánh dấu, chạm để mở Chi tiết sản phẩm.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Lần uống hôm nay | Như hiện tại | Như hiện tại | Như hiện tại | Không có lưu ý lịch |

## Nội dung chữ

Không thêm chữ.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không liên quan)
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (không đổi)
- [x] Không quảng cáo ở màn cảnh báo
