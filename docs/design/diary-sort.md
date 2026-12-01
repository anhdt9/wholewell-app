# Thiết kế UX: Nhật ký xếp theo giờ, và sửa chữ khẩu phần thừa số

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/diary-sort.md](../specs/diary-sort.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Nhật ký] -- chạm ⇅ --> B[Menu dưới nút: Theo bữa / Theo giờ]
  B -- Theo giờ --> C[Một danh sách theo giờ; ⇅ tô màu]
  B -- Theo bữa --> A
  C -- chạm dòng --> D[Màn sửa của mục đó, như cũ]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Nhật ký | Xem các mục của ngày theo bữa hoặc theo giờ | Thanh dưới | Màn sửa từng mục |
| Menu cách xếp (bật ra dưới nút ⇅) | Chọn Theo bữa / Theo giờ | Nút ⇅ | Tab Nhật ký |

## Wireframe

### Tab Nhật ký, hàng lọc

```
┌────────────────────────────────────────────┐
│        ( ‹   Hôm nay, 1/12   › )      🔔   │
│ [✓ Tất cả] [Món ăn] [Bổ sung] [Nư…  │  ⇅  │  ← chip cuộn ngang 1 hàng; ⇅ đứng yên
├────────────────────────────────────────────┤
```

### Chế độ "Theo bữa" (mặc định, như hiện nay)

```
│ Món ăn                                     │
│ Bữa sáng                                   │
│ ┌────────────────────────────────────────┐ │
│ │ 🍴 Rau chân vịt luộc          07:00    │ │
│ │    1 × 1 (cup) · bữa sáng    41 kcal   │ │  ← sửa B: "1 × 1 (cup)" thay "1 1 (cup)"
│ │ 🍴 Bún chả  ước tính          07:12    │ │
│ │    1 Suất · bữa sáng        734 kcal   │ │
│ └────────────────────────────────────────┘ │
│ Bổ sung …  Nước …  Buổi tập …              │
```

### Chế độ "Theo giờ"

```
│ [✓ Tất cả] [Món ăn] [Bổ sung] [Nư…  │ (⇅) │  ← ⇅ nền màu nhấn
│ ┌────────────────────────────────────────┐ │
│ │ 🍴 Rau chân vịt luộc          07:00    │ │
│ │    1 × 1 (cup) · bữa sáng    41 kcal   │ │
│ │ 💊 Sản phẩm thử 1             07:30    │ │
│ │    1 khẩu phần · 4 chất                │ │
│ │ 💧 250 ml                     08:05    │ │
│ │    Nước uống                           │ │
│ │ 👣 Đi bộ nhanh                17:00    │ │
│ │    30 phút                  120 kcal   │ │
│ └────────────────────────────────────────┘ │
```

- Một thẻ liền, không tiêu đề nhóm. Mỗi dòng y như ở "Theo bữa" (chạm sửa, vuốt xóa ở lần uống và buổi tập).

### Menu cách xếp (bật ra ngay dưới nút ⇅)

```
│ [✓ Tất cả] [Món ăn] [Bổ sung] [Nư…  │  ⇅  │
│                          ┌────────────────┐│
│                          │ ✓ Theo bữa     ││  ← menu canh lề phải theo nút, ngay dưới nút
│                          │   Theo giờ     ││
│                          └────────────────┘│
```

- Menu bật ra tại chỗ nút ⇅ (không phải bảng ở đáy màn; chủ dự án góp ý 01/12/2026). Chọn một mục: menu đóng, danh sách đổi ngay, app nhớ cho lần sau. Chạm ra ngoài: đóng, không đổi.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Nhật ký, Theo giờ | "Chưa ghi gì trong ngày này." | — | Ghi lựa chọn lỗi: vẫn đổi trong phiên | — |
| Nhật ký, Theo bữa | Như hiện nay | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nhãn trợ năng nút ⇅ | Sắp xếp: {Theo bữa / Theo giờ} |
| Mục menu | Theo bữa / Theo giờ |
| Trống, Theo giờ | Chưa ghi gì trong ngày này. |
| Khẩu phần có số ở đầu | {số phần} × {tên khẩu phần} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính (2 lần: ⇅, chọn)
- [x] Cỡ chữ 200%, vùng chạm 48 dp
- [x] Ẩn số calo được tôn trọng (dòng giữ như cũ)
- [x] Không quảng cáo
