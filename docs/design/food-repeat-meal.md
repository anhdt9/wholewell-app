# Thiết kế UX: Ghi lại một bữa đã ăn

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/food-repeat-meal.md](../specs/food-repeat-meal.md)

Dựa trên thiết kế [ghi nhiều món](food-multi-log.md): màn Ghi món ở lại sau khi ghi, có mục "Vừa ghi" và nút "Xong".

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay hoặc Nhật ký ngày] -- Ghi, Món ăn --> G[Ghi món, ô tìm trống]
  G -- chạm Ghi lại bữa trưa hôm qua --> L[Ghi cả bữa trong một lần; một phản hồi; các món vào Vừa ghi]
  L -- Hoàn tác --> G
  L -- vuốt xóa món không ăn --> G
  G -- đổi bữa --> G
  G -- Xong --> H
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món | Thêm dòng "Ghi lại bữa …" ở đầu danh sách khi ô tìm trống và tìm được bữa nguồn | Ghi → Món ăn | Ở lại Ghi món (thiết kế ghi nhiều món) |

Không có màn mới.

## Wireframe

### Ghi món, có bữa nguồn

```
┌──────────────────────────────────┐
│ ←  Ghi món                       │
│ [Sáng] [Trưa ✓] [Tối] [Phụ]      │
│ [ 🔍 Tìm món...                ] │
├──────────────────────────────────┤
│ ⊕ Ghi lại 3 món bữa trưa hôm qua │
│   Cơm trắng, Canh chua cá,       │
│   Cá kho tộ              495 kcal│
│ Gần đây                          │
│ ⊕ Cơm trắng · 1 bát      195 kcal│
│ ⊕ Trà đá · 1 cốc                 │
│ …                                │
└──────────────────────────────────┘
```

- **Vị trí:** đầu danh sách, trên Gần đây. Nếu mục "Vừa ghi" đang có món thì dòng này nằm ngay dưới mục đó. Không có tiêu đề mục riêng.
- **Dòng:**
  - ⊕ ở đầu dòng, vì chạm là ghi ngay (ui-dong-bo, "Nhận ra chỗ bấm được").
  - Tiêu đề "Ghi lại {n} món bữa {bữa} hôm qua" khi bữa nguồn là hôm qua (tính theo ngày thật, không theo ngày đang xem); ngày khác thì "Ghi lại {n} món bữa {bữa} {d/m}". Số món thêm 21/12/2026 ([ux-ra-soat-21-12](ux-ra-soat-21-12.md), mục A).
  - Dòng phụ là tên các món theo giờ ghi, cách nhau bằng dấu phẩy, tối đa hai dòng, cắt bằng "…". Bữa nguồn có món lặp thì tên lặp như nguồn.
  - Tổng kcal của bữa nguồn ở bên phải, ẩn khi bật "Ẩn số calo".
- **Chỉ hiện khi** ô tìm trống và tìm được bữa nguồn: bữa cùng loại gần nhất trong 7 ngày trước ngày đang xem. Đang đọc bữa nguồn thì chưa hiện gì, không có khung chờ, để danh sách không nhảy.
- **Đổi bữa (chip):** dòng đổi theo bữa mới, hoặc ẩn nếu bữa đó không có trong 7 ngày trước.
- **Ngày đang xem đã có món ở bữa đang chọn:** vẫn hiện dòng (câu 3 của đặc tả).

### Ghi món, sau khi chạm "Ghi lại bữa trưa hôm qua"

```
┌──────────────────────────────────┐
│ ←  Ghi món                  Xong │
│ [Sáng] [Trưa ✓] [Tối] [Phụ]      │
│ [ 🔍 Tìm món...                ] │
├──────────────────────────────────┤
│ Vừa ghi (3)                      │
│ 🍴 Cơm trắng                12:00│
│    1 bát · bữa trưa      195 kcal│
│ 🍴 Canh chua cá             12:00│
│    1 bát · bữa trưa      120 kcal│
│ 🍴 Cá kho tộ  ước tính      12:00│
│    1 khúc · bữa trưa     180 kcal│
│ Gần đây                          │
│ …                                │
└──────────────────────────────────┘
 ┌────────────────────────────────┐
 │ Đã ghi 3 món vào bữa trưa      │
 │                   Hoàn tác   ✕ │
 └────────────────────────────────┘
```

- **Khi chạm:** dòng có vòng xoay ở bên phải, các dòng khác tắt (như khi ghi món Gần đây). Ghi xong cả bữa thì:
  - dòng "Ghi lại bữa …" ẩn trong lần mở màn này, để không ghi hai lần;
  - các món vào mục "Vừa ghi" theo thứ tự của bữa nguồn, cùng giờ ghi;
  - hiện một phản hồi cho cả bữa.
- **Phản hồi:**
  - Thông báo nhỏ "Đã ghi {n} món vào bữa {bữa}" có "Hoàn tác" và ✕, tự đóng sau 3 giây (ui-dong-bo, C1). "Hoàn tác" xóa cả bữa vừa ghi; các dòng rời khỏi "Vừa ghi" và dòng "Ghi lại bữa …" hiện lại.
  - Có chất mới vượt giới hạn: một bảng cảnh báo cho cả bữa (cùng nội dung bảng hiện nay; câu "đã ghi" là "Đã ghi {n} món vào bữa {bữa}"). "Hoàn tác lần ghi" xóa cả bữa vừa ghi.
- **Bỏ một món lần này không ăn:** vuốt xóa dòng đó trong "Vừa ghi", như thiết kế ghi nhiều món.
- **Ghi lại xong bữa trưa, đổi sang bữa tối:** dòng hiện "Ghi lại bữa tối …" nếu có. Quay lại bữa trưa: dòng của bữa trưa vẫn ẩn tới khi rời màn.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi món, dòng "Ghi lại bữa …" | Không có bữa nguồn trong 7 ngày: không có dòng | Đang đọc bữa nguồn: chưa hiện dòng. Đang ghi: vòng xoay ở dòng, các dòng khác tắt | Ghi lỗi: không món nào được ghi; thông báo "Chưa lưu được. Thử lại"; dòng vẫn hiện để thử lại. Đọc bữa nguồn lỗi: không có dòng | Một bảng cảnh báo cho cả bữa |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề dòng, nguồn là hôm qua | Ghi lại {n} món bữa {bữa} hôm qua |
| Tiêu đề dòng, nguồn là ngày khác | Ghi lại {n} món bữa {bữa} {d/m} |
| Dòng phụ | {món 1}, {món 2}, {món 3}… (tối đa hai dòng) |
| Thông báo sau khi ghi | Đã ghi {n} món vào bữa {bữa} · Hoàn tác |
| Câu "đã ghi" trong bảng cảnh báo | Đã ghi {n} món vào bữa {bữa} |
| Ghi lỗi | Chưa lưu được. Thử lại (như hiện nay) |
| Nhãn trợ năng của dòng | Ghi lại {n} món bữa {bữa} {hôm qua hoặc ngày}: {tên các món} |

{bữa} dùng chữ thường như trong câu: sáng, trưa, tối, phụ. Không dùng từ "gợi ý" ở bất cứ chỗ nào.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ chép nhật ký của người dùng; không gợi ý món hay thực đơn.
- [x] Ẩn số calo được tôn trọng: tổng kcal của dòng và kcal ở "Vừa ghi" ẩn khi bật.
- [x] Tối đa 3 lần chạm cho thao tác chính: cả bữa lặp lại là 3 lần chạm (Ghi → Món ăn → Ghi lại bữa).
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA: dòng là `ListTile` hai dòng; chữ 200% thì dòng phụ vẫn tối đa hai dòng, kcal xuống dưới như dòng Gần đây.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
