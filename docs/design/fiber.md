# Thiết kế UX: Chất xơ

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/fiber.md](../specs/fiber.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Hôm nay] --> B[Thẻ Chất xơ dưới Vitamin và khoáng chất]
  B -- chạm --> C[Chi tiết chất: Chất xơ]
  D[Quét nhãn bổ sung / DSLD] --> E[Xác nhận thành phần: có dòng Chất xơ]
  F[Nhập nhãn thực phẩm] --> G[Ô Chất xơ g]
  E --> A
  G --> A
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Tab Hôm nay | Thẻ Chất xơ mới dưới thẻ vitamin và khoáng chất |
| Chi tiết chất | Không đổi; mở được cho chất xơ (đã có sẵn) |
| Xác nhận thành phần, Sửa thành phần (bổ sung) | Có thêm "Chất xơ" trong ô chọn chất; nhãn có "Dietary Fiber" thì tự điền |
| Ghi một lần uống | Có thêm "Chất xơ" trong ô chọn chất |
| Nhập nhãn dinh dưỡng thực phẩm | Ô "Chất xơ (g)" dưới "Carb" |
| Chọn khẩu phần món | Dòng "Chất xơ: … g" trong khung xem trước |

## Wireframe

### Tab Hôm nay

**Từ 07/12/2026 (chủ dự án chọn):** chất xơ là dòng cuối bảng đạm, béo, carb trong thẻ Năng lượng và đa lượng, cùng cột với ba dòng trên. Wireframe dưới là bản cũ.

```
Năng lượng đến từ
[▓▓▓▓▓▓▒▒▒▒▒▒▒▒░░░░░░]
                  Khuyến nghị
■ Đạm      22%    10–35%    ✓ Trong khoảng
▨ Béo      45%    20–35%    ↑ Cao hơn
⁘ Carb     33%    45–65%    ↓ Thấp hơn
□ Chất xơ  15 g   ≥ 25 g    ↓ Thấp hơn      ← ô rỗng viền mảnh thay ô màu (không trong thanh), tên thẳng lề; chạm mở Chi tiết chất
Chất xơ tính theo gam, so với mức ước tính.
```

```
Vitamin và khoáng chất
[Tất cả] [Có bổ sung] [Chưa đủ] [Vượt giới hạn an toàn]
■ Thực phẩm  ▨ Bổ sung
┌────────────────────────────────────┐
│ Vitamin A        620 / 700 µg      │
│ …                                  │
└────────────────────────────────────┘
                                         ← cách 16 dp
┌────────────────────────────────────┐
│ Chất xơ (ước tính)    15 / 25 g    │  ← cùng kiểu dòng vi chất: thanh thực phẩm + bổ sung
│ [■■■■■■■■■■▨▨▨▨▨       |      ]    │     vạch mốc = mức khuyến nghị
└────────────────────────────────────┘
                                         ← tiếp theo: thẻ mẹo (nếu có), dòng miễn trừ
```

- Thẻ chất xơ không có tiêu đề riêng, vì tên chất đã nằm trong dòng.
- Bộ lọc phía trên chỉ áp cho thẻ vitamin và khoáng chất. Thẻ chất xơ luôn hiện, kể cả khi lọc ra danh sách trống.
- Chạm vào dòng mở Chi tiết chất của chất xơ, giống các vi chất khác.
- Xem ngày cũ: thẻ vẫn hiện số của ngày đó.

### Nhập nhãn dinh dưỡng thực phẩm

```
Năng lượng (kcal)   [      ]
Đạm (g)             [      ]
Béo (g)             [      ]
Carb (g)            [      ]
Chất xơ (g)         [      ]   ← mới
Tổng đường (g)      [      ]
Đường bổ sung (g)   [      ]
Natri (mg)          [      ]
```

### Chọn khẩu phần món (khung xem trước)

```
≈ 320 kcal
Đạm 12 g · Béo 9 g · Carb 45 g
Chất xơ: 6 g                       ← mới, chỉ khi > 0
Đường bổ sung: 4 g
```

### Xác nhận thành phần bổ sung (nhãn "Dietary Fiber 5 g")

```
┌────────────────────────────────────┐
│ Chất xơ                 5 g    ✎   │
└────────────────────────────────────┘
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ chất xơ | 0 / 25 g, thanh trống (như vi chất chưa ăn) | — | — | Không có (chất xơ không có giới hạn an toàn) |
| Ô Chất xơ (g) ở nhãn thực phẩm | Bỏ trống là không ghi | — | Số không hợp lệ: lỗi như các ô khác | — |
| Thành phần chất xơ (bổ sung) | — | — | Đơn vị khác g/mg: "Chưa rõ đơn vị" như hiện nay | Gấp 10 lần mức khuyến nghị: nhắc kiểm đơn vị như hiện nay |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tên chất | Chất xơ (đã có trong gói) |
| Ô nhãn thực phẩm | Chất xơ (g) |
| Xem trước khẩu phần | Chất xơ: {g} g |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không hiện "AI"; dùng "ước tính" như các chất khác)
- [x] Ẩn số calo được tôn trọng (chất xơ không phải calo)
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (dùng lại dòng vi chất đã kiểm)
- [x] Không quảng cáo ở màn cảnh báo
