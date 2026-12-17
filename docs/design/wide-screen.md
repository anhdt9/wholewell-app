# Thiết kế UX: Màn rộng

Trạng thái: Nháp (làm cùng code theo yêu cầu "làm full tất cả" 17/12/2026; duyệt khi gộp PR)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/wide-screen.md](../specs/wide-screen.md)

## Luồng người dùng

Không có luồng mới: mọi màn giữ nguyên, chỉ đổi chỗ đặt trên màn rộng.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Mọi màn | Rộng tối đa 600 dp, nằm giữa | — | — |

## Wireframe

### Máy tính bảng để ngang (1.280 × 800)

```
┌────────────┬──────────────────────────────┬────────────┐
│            │ Hôm nay              ⚙       │            │
│            │ ┌──────────────────────────┐ │            │
│   nền      │ │ Năng lượng               │ │   nền      │
│   trơn     │ └──────────────────────────┘ │   trơn     │
│            │ ┌──────────────────────────┐ │            │
│            │ │ Vi chất                  │ │            │
│            │ └──────────────────────────┘ │            │
│            │      ( Hôm nay · Bổ sung · Tôi )      (+)  │
└────────────┴──────────────────────────────┴────────────┘
   340 dp              600 dp                  340 dp
```

### Điện thoại xoay ngang (800 × 360)

```
┌──────┬──────────────────────────────┬──────┐
│ nền  │ Hôm nay (cuộn được)          │ nền  │
│ trơn │                              │ trơn │
└──────┴──────────────────────────────┴──────┘
 100 dp           600 dp             100 dp
```

- Hai bên là màu nền `surfaceContainer` của theme (theo chế độ sáng, tối), không có chữ hay hình.
- Hộp thoại, bảng dưới, thông báo nhỏ, thanh tab nổi, nút ghi nằm trong vùng giữa.
- Điện thoại dọc (≤ 600 dp): không đổi gì.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Mọi màn | như hiện tại | như hiện tại | như hiện tại | như hiện tại |

## Nội dung chữ

Không có chữ mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không có chữ mới)
- [x] Ẩn số calo được tôn trọng
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (vùng giữa giống điện thoại 600 dp)
- [x] Không quảng cáo ở màn cảnh báo
