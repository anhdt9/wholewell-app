# Thiết kế UX: tỷ lệ đạm, béo, carb của ngày có rượu, bia

Trạng thái: Đã duyệt (chủ dự án, 27/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ruou-bia-nang-luong.md](../specs/ruou-bia-nang-luong.md)

Chỉ đổi phần "Năng lượng đến từ" của thẻ Năng lượng ở Hôm nay. Không có màn mới, nút mới hay bước mới.

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi món có rượu, bia] --> B[Hôm nay, thẻ Năng lượng]
  B --> C{Đạm, béo, carb<br>đều 0%?}
  C -- Không --> D[Thanh và số có thêm phần Cồn]
  C -- Có --> E[Một câu, không có thanh]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, thẻ Năng lượng | Xem năng lượng của ngày đến từ đâu | Tab Hôm nay | Như hiện nay (dòng chất xơ mở Chi tiết chất) |

## Wireframe

### 1. Có cồn, cả ba chất trong khoảng, thu gọn (mặc định)

1.800 kcal thức ăn và 3 lon bia:

```
│ Năng lượng đến từ                │
│ [■■■■▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘▥▥▥]     │  ← Cồn luôn ở cuối thanh
│ ■ Đạm 15%  ▨ Béo 22%  ⁘ Carb 51% │
│ ▥ Cồn 12%                        │  ← tự xuống dòng khi hết chỗ
│ ✓ Đạm, béo, carb trong khoảng  ⌄ │
│   khuyến nghị                    │
│ □ Chất xơ  12 g  ≥ 38 g  ↓       │  ← như hiện nay
```

**Dòng ✓ đổi chữ khi có cồn.** Hiện nay dòng này ghi "Trong khoảng khuyến nghị". Đứng ngay dưới "Cồn 12%", câu đó dễ bị hiểu là lượng cồn cũng đạt khuyến nghị. App không có mức khuyến nghị nào cho cồn, nên ngày có cồn dòng này nêu rõ ba chất được xét. Ngày không có cồn giữ chữ cũ.

### 2. Có cồn, bảng đầy đủ

Bảng hiện khi chạm dòng ✓, hoặc khi có chất ngoài khoảng. Ví dụ 1.800 kcal thức ăn và 2 ly vang đỏ:

```
│ Năng lượng đến từ                │
│ [■■■▨▨▨▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘▥▥▥]     │
│                 Khuyến nghị      │
│ ■ Đạm      13%  10–35%       ✓   │
│ ▨ Béo      32%  20–35%       ✓   │
│ ⁘ Carb     44%  45–65%       ↓   │
│ ▥ Cồn      11%                   │  ← hai cột sau để trống
│ □ Chất xơ  12 g  ≥ 38 g      ↓   │
```

- Dòng Cồn không chạm được, cao bằng ba dòng trên.
- Không có biểu tượng cảnh báo, không đổi màu theo lượng.

### 3. Chữ lớn (trên 130%)

```
│ ⁘ Carb                       44% │
│ Khuyến nghị 45–65% · ↓           │
│ ▥ Cồn                        11% │  ← không có dòng phụ
```

### 4. Ngày có món nhưng không có đạm, béo, carb

Chỉ ghi nước lọc, trà không đường hoặc rượu mạnh:

```
│ Năng lượng đến từ                │
│ Món đã ghi không có đạm, béo,    │
│ carb.                            │
```

- Không có thanh, bảng hay dòng ✓. Phần calo phía trên giữ nguyên, vd. rượu mạnh vẫn có calo.
- Ngày chỉ có rượu mạnh cũng dùng câu này, không vẽ thanh 100% cồn: thẻ này để so đạm, béo, carb.
- Áp dụng cả khi ba chất chỉ có vết, làm tròn ra 0% (vd. một món rượu mạnh của USDA ghi 0,1 g carb).
- Có uống chất xơ thì dòng chất xơ vẫn hiện ở dưới, như ngày chưa ghi món.

### Màu và họa tiết của phần Cồn

- Màu xám trung tính của theme (`textSecondary`). Không dùng đỏ, cam hay hổ phách, vì đây không phải cảnh báo.
- Họa tiết mới là vạch đứng, thêm vào `BarPattern`, để không chỉ phân biệt bằng màu. Ba chất kia đang dùng đặc, sọc chéo, chấm.
- Tương phản với nền thẻ: 6,6:1 ở chế độ sáng, 6,7:1 ở chế độ tối (cần ít nhất 3:1).

## Trạng thái

| Tình huống trong ngày | Thẻ hiện |
|---|---|
| Không có cồn | Giống hệt hiện nay |
| Có cồn, làm tròn từ 1% | Hình 1 hoặc 2 |
| Có cồn, làm tròn ra 0% (vd. một lon bia không cồn trong ngày ăn đủ) | Giống hiện nay, không có phần Cồn; cồn vẫn vào tổng |
| Có món mà đạm, béo, carb đều bằng 0, hoặc đều làm tròn ra 0% | Hình 4 |
| Có món chưa rõ đủ đạm, béo, carb | Câu "Chưa đánh giá tỷ lệ…" như hiện nay, ưu tiên hơn hình 4 |
| Chưa ghi món | "Chưa ghi bữa ăn nào hôm nay." như hiện nay |
| Tắt "Hiện số calo" | Phần calo ẩn như hiện nay; tỷ lệ Cồn vẫn hiện như ba chất kia |

Thẻ tính trên máy nên không có trạng thái đang tải hay lỗi riêng. Không có trạng thái cảnh báo.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Chú thích và bảng | Cồn |
| Dòng ✓ khi có cồn | Đạm, béo, carb trong khoảng khuyến nghị |
| Ngày không có đạm, béo, carb | Món đã ghi không có đạm, béo, carb. |
| Trình đọc màn hình, thanh | Năng lượng đến từ: đạm 15%, béo 22%, carb 51%, cồn 12% |
| Trình đọc màn hình, dòng Cồn trong bảng | Cồn 11% |

Nhãn đọc của dòng ✓ giữ như hiện nay: "Đạm 15%, béo 22%, carb 51%, cả ba trong khoảng khuyến nghị". Các chữ khác giữ nguyên.

Màn Nguồn số liệu có thêm một dòng cho hệ số mới: "NASEM – Dietary Reference Intakes for Energy (2023), năng lượng của 1 gam đạm, béo, carb, cồn", kèm câu gốc, ngày tra và nút mở trang, cùng kiểu các dòng khác.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không khuyên, không phán xét việc uống rượu, bia
- [x] Ẩn số calo được tôn trọng
- [x] Tối đa 3 lần chạm cho thao tác chính (không thêm lần chạm nào)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
