# Thiết kế UX: Bố cục thẻ lần uống kế tiếp

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/next-dose-card.md](../specs/next-dose-card.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Hôm nay] -- chạm hàng đầu thẻ --> B[Lần uống hôm nay]
  A -- Đã uống --> C[Ghi lần uống, bảng phản hồi như cũ]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Hôm nay, thẻ lần uống kế tiếp | Xem lần uống sắp tới, đánh dấu | Tab Hôm nay | Lần uống hôm nay |

## Wireframe

### Hiện nay

```
┌────────────────────────────────────────┐
│ (💊) Lần uống 21:00   Xem tất cả ›     │  ← icon 32, nút chữ lơ lửng
│ Sản phẩm thử 4                         │  ← không thẳng lề với tiêu đề
│ [ ✓✓ Đã uống ]                          │
└────────────────────────────────────────┘
```

### Mới (cùng bố cục thẻ Nước uống)

```
┌────────────────────────────────────────┐
│ ( 💊 )  Lần uống 21:00               › │  ← icon 40; chạm cả hàng mở "Lần uống hôm nay"
│         Sản phẩm thử 4                 │  ← dòng 2, thẳng lề với tiêu đề
│                                        │
│         [ ✓✓ Đã uống                 ] │  ← thẳng lề chữ, rộng tới lề phải, cao 44
└────────────────────────────────────────┘

So với thẻ Nước uống ngay trên:
┌────────────────────────────────────────┐
│ ( 💧 )  Nước uống                    › │
│         1,2 L                          │
│         Tham chiếu tổng nước: 2,7 L/…  │
└────────────────────────────────────────┘
```

Đã đánh dấu hết:

```
┌────────────────────────────────────────┐
│ ( ✓ )   Lần uống hôm nay             › │
│         Đã hoàn tất các lần uống theo  │
│         lịch hôm nay.                  │
└────────────────────────────────────────┘
```

- Nền, viền nhấn của thẻ còn lần uống giữ như hiện nay; thẻ đã xong dùng nền thường.

### Ngoài khung giờ (chủ dự án yêu cầu 04/12/2026)

Hàng riêng cho nút chữ bỏ phí nửa thẻ, nên chưa tới giờ và quá giờ chỉ còn một dòng, nút thay mũi tên ở đuôi:

```
┌────────────────────────────────────────┐
│ ( 💊 )  Lần uống 21:00      ‹Uống sớm?›│  ← quá giờ: ‹Đánh dấu›
│         Sản phẩm thử 4                 │
└────────────────────────────────────────┘
```

Giờ uống không nằm trọn một dòng, hoặc tên sản phẩm quá hai dòng cạnh nút (chữ lớn, màn hẹp, tên dài): giữ mũi tên ›, nút xuống dưới, thẳng lề chữ. Chạm cả hàng hay nút đều mở "Lần uống hôm nay". Trong khung giờ giữ như trên.

### "Đã uống" chỉ từ đúng giờ uống (chủ dự án duyệt 05/12/2026)

Nút "Đã uống" ở Hôm nay mang nghĩa "đã uống rồi mà quên đánh dấu", nên không mời bấm trước giờ. Với lần uống lúc T:

| Lúc | Thẻ | Nút |
|---|---|---|
| Sớm hơn T − 1 giờ | Một dòng, mũi tên › | Không có nút |
| T − 1 giờ đến T | Một dòng | Uống sớm? |
| T đến T + 2 giờ | Thẻ nhấn, nút lớn | Đã uống / Đã uống cả {n} |
| Sau T + 2 giờ | Một dòng | Đánh dấu |

Thẻ tự đổi khi tới giờ. Màn "Lần uống hôm nay" giữ khung ±2 giờ. "Đã uống" vẫn ghi theo giờ bấm.

"Uống sớm?" chỉ trong 1 giờ trước giờ uống: chủ dự án yêu cầu 05/12/2026.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ lần uống | Không có lịch: không có thẻ (như cũ) | Đang ghi: nút mờ (như cũ) | Như cũ | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề | Lần uống {giờ} (như cũ) |
| Nút | Đã uống / Đã uống cả {n} / Uống sớm? / Đánh dấu (như cũ) |
| Bỏ | Xem tất cả › (thay bằng mũi tên › và chạm cả hàng) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp (hàng đầu), nút cao 44 dp như nút hiện nay
- [x] Không quảng cáo
