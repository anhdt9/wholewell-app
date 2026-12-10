# Thiết kế UX: Nhật ký xếp theo giờ, và sửa chữ khẩu phần thừa số

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/diary-sort.md](../specs/diary-sort.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Nhật ký, Theo bữa] -- chạm ⇅ --> C[Theo giờ: một danh sách; ⇅ tô màu]
  C -- chạm ⇅ --> A
  C -- chạm dòng --> D[Màn sửa của mục đó, như cũ]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Nhật ký | Xem các mục của ngày theo bữa hoặc theo giờ | Thanh dưới | Màn sửa từng mục |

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
│ │ 🍴 Bún chả  ước tính          07:12    │ │  ← mới nhất ở trên
│ │    1 Suất                   734 kcal   │ │
│ │ 🍴 Rau chân vịt luộc          07:00    │ │
│ │    1 × 1 (cup)               41 kcal   │ │  ← sửa B: "1 × 1 (cup)" thay "1 1 (cup)"
│ └────────────────────────────────────────┘ │
│ Bổ sung …  Nước …  Buổi tập …              │
```

Dưới tiêu đề bữa, dòng phụ món chỉ ghi lượng; nước dưới tiêu đề Nước không có dòng phụ ([rà soát UX 04/12/2026](../audit-ux-2026-12-04.md), mục 24).

### Chế độ "Theo giờ"

```
│ [✓ Tất cả] [Món ăn] [Bổ sung] [Nư…  │ (⇅) │  ← ⇅ nền màu nhấn
│ ┌────────────────────────────────────────┐ │
│ │ 👣 Đi bộ nhanh                17:00    │ │  ← mới nhất ở trên
│ │    30 phút                  120 kcal   │ │
│ │ 💧 250 ml                     08:05    │ │
│ │    Nước uống                           │ │
│ │ 💊 Sản phẩm thử 1             07:30    │ │
│ │    1 khẩu phần · 4 chất                │ │
│ │ 🍴 Rau chân vịt luộc          07:00    │ │
│ │    1 × 1 (cup) · bữa sáng    41 kcal   │ │
│ └────────────────────────────────────────┘ │
```

- Một thẻ liền, không tiêu đề nhóm. Mỗi dòng y như ở "Theo bữa" (chạm sửa, vuốt xóa ở lần uống và buổi tập).
- Ở cả hai chế độ, mục mới nhất ở trên (chủ dự án yêu cầu 10/12/2026; trước đây sớm trước). "Theo bữa": trong mỗi nhóm mới nhất ở trên; các bữa xếp theo món ghi gần nhất, bữa mới nhất ở trên, kể cả bữa phụ (chủ dự án chọn 11/12/2026; trước đây Sáng, Trưa, Tối, Phụ). Bổ sung, Nước, Buổi tập vẫn dưới phần món ăn.

### Nút ⇅ (bật/tắt)

- Chạm là đổi ngay Theo bữa ⇄ Theo giờ, không menu, không bảng (chủ dự án góp ý 01/12/2026). App nhớ cho lần sau.
- Tắt (Theo bữa): icon xám, không nền. Bật (Theo giờ): nền màu nhấn.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Nhật ký, Theo giờ | "Chưa ghi gì trong ngày này." | — | Ghi lựa chọn lỗi: vẫn đổi trong phiên | — |
| Nhật ký, Theo bữa | Như hiện nay | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nhãn trợ năng nút ⇅ | Đang xếp theo bữa. Chạm để xếp theo giờ / Đang xếp theo giờ. Chạm để xếp theo bữa |
| Trống, Theo giờ | Chưa ghi gì trong ngày này. |
| Khẩu phần có số ở đầu | {số phần} × {tên khẩu phần} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính (1 lần: ⇅)
- [x] Cỡ chữ 200%, vùng chạm 48 dp
- [x] Ẩn số calo được tôn trọng (dòng giữ như cũ)
- [x] Không quảng cáo
