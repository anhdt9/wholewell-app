# Thiết kế UX: Chất của sản phẩm đang dùng lên danh sách vi chất

Trạng thái: Đã duyệt (11/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrient-groups-from-products.md](../specs/nutrient-groups-from-products.md)

> **Đổi 11/12/2026 (chủ dự án yêu cầu):** màn Hôm nay chỉ hiện thẳng bảy nhóm mặc định. Khi không lọc, mọi dòng sau Omega-3 (chất của kho, "Không có mức khuyến nghị", chất còn lại) nằm trong dòng gập "Các chất khác ({n})", theo đúng thứ tự trong tệp này; {n} đếm mọi chất bên trong. Khi lọc thì vẫn hiện thẳng như cũ. Phần dưới giữ nguyên để tra lịch sử.

Ảnh mẫu dựng bằng chính danh sách vi chất của app, số do engine tính. Kho giả: magie glycinate, vitamin tổng hợp, creatine.

![Hiện nay, sau khi đổi, mở dòng Không có mức khuyến nghị, nền tối](nutrient-groups-from-products/danh-sach.png)

![Máy hẹp 320 dp, chữ 200%](nutrient-groups-from-products/kiem-co-chu.png)

## Khác đặc tả bản đầu (chủ dự án duyệt 11/12/2026, đã ghi vào đặc tả)

1. **Chất không có mức khuyến nghị (creatine, inositol, CoQ10…) cũng lên danh sách**, gom vào một dòng gập "Không có mức khuyến nghị (n)". Đặc tả bỏ qua các chất này. Làm đúng đặc tả thì thêm creatine vào kho, danh sách không hiện gì, trái với yêu cầu liệt kê tất cả những chất sẽ uống.
   - Tên và lượng trong ngày hiện ngay ở dòng phụ, không cần mở.
   - Chỉ ghi lượng: không thanh, không phần trăm, vì chuẩn Mỹ không có mức cho các chất này.
2. **Bo, niken, vanadi nằm trong dòng đó**, kèm "Giới hạn 20 mg/ngày". Chuẩn Mỹ chỉ có giới hạn, không có mức khuyến nghị cho ba chất này. Hiện nay chúng chỉ hiện khi đã vượt giới hạn.

## Luồng người dùng

```mermaid
flowchart LR
  T[Thêm sản phẩm vào kho] --> H[Hôm nay: chất mới có dòng riêng]
  L[Lưu trữ sản phẩm] --> K[Chất về lại Các chất khác]
  H -->|chạm dòng một nguồn| C[Chi tiết chất]
  H -->|chạm dòng nhiều nguồn| M[Mở từng nguồn] --> C
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, mục Vi chất (đã có) | Thêm dòng cho chất của sản phẩm trong kho | Thanh dưới | Chi tiết chất |

## Wireframe

```
│ Vi chất                 (Hôm nay|7 ngày) │
│ ┌──────────────────────────────────────┐ │
│ │ Magie             410/420 mg · 98% ⌄ │ │
│ │ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░          │ │
│ │ … Canxi, Vitamin D, Vitamin tổng hợp,│ │
│ │   Vitamin C, Kẽm, Omega-3            │ │
│ │ Crom · ước tính    35/35 µg · 100% › │ │  mới
│ │ Iốt               190/150 µg · 127% ⌄ │ │  mới
│ │ Selen              96/55 µg · 175% ⌄ │ │  mới
│ │ Không có mức khuyến nghị (3)        ⌄ │ │  mới
│ │ Creatine 5 g · Inositol 50 mg · Bo … │ │
│ │ Các chất khác (6)                  ⌄ │ │
│ └──────────────────────────────────────┘ │
```

**Chất có mức khuyến nghị**

- Mỗi chất của sản phẩm trong kho, chưa thuộc bảy nhóm, có một dòng sau Omega-3, theo thứ tự của "Các chất khác". Dòng giống dòng Magie: lượng trên mức, phần trăm, thanh hai màu, mở ra từng nguồn.
- Kể cả sản phẩm chưa đặt lịch hay đã hết kho. Chưa uống thì ghi 0.
- "Các chất khác" bớt đúng các chất đã lên trên. Hết chất thì dòng này mất.
- Vitamin (trừ C, D) vẫn nằm trong nhóm "Vitamin tổng hợp", không tách ra.
- Natri giữ chỗ cũ.

**Dòng "Không có mức khuyến nghị (n)"**

- Nằm ngay trên "Các chất khác". Đang đóng: dòng phụ liệt kê tên và lượng, tối đa hai dòng chữ, dài thì cắt "…". Mở ra: mỗi chất một dòng, lượng bên phải. Chạm từng chất không mở gì.
- Lượng là tổng các lần uống bổ sung trong ngày, theo đơn vị trên nhãn. Chưa uống thì ghi "0 g". Hai sản phẩm cùng tên chất thì cộng lại.
- Bo, niken, vanadi có dòng phụ "Giới hạn {số} {đơn vị}/ngày". Vượt thì số màu đỏ và có nhãn "Vượt", như mọi chất khác.
- Không gồm: EPA, DHA (đã ở Omega-3); dòng calo, chất béo, đường, cholesterol trên nhãn; chất mà nhãn không ghi lượng.

**Bộ lọc và 7 ngày**

| | Chất có mức khuyến nghị | Dòng "Không có mức khuyến nghị" |
|---|---|---|
| Tất cả | Hiện | Hiện |
| Có bổ sung | Hiện khi có lượng từ bổ sung | Chỉ các chất có lượng hôm nay |
| Dưới mức khuyến nghị | Như mọi chất | Không hiện |
| Vượt giới hạn an toàn | Như mọi chất | Chỉ bo, niken, vanadi khi vượt |
| 7 ngày | Trung bình 7 ngày như mọi chất | Chỉ bo, niken, vanadi (chất ghi theo tên chỉ có số của một ngày, như EPA + DHA) |

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Danh sách vi chất | Kho không có chất ngoài bảy nhóm: như hiện nay | Như hiện nay | Như hiện nay | Chất vượt giới hạn: số đỏ, nhãn "Vượt" |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng chất mới | Như các dòng đang có: "{tên}", "{lượng}/{mức} {đơn vị} · {phần trăm}%" |
| Dòng gập mới | "Không có mức khuyến nghị ({n})"; dòng phụ "{tên} {lượng} · {tên} {lượng}" |
| Dòng con | "{tên}", "{lượng} {đơn vị}"; bo, niken, vanadi thêm "Giới hạn {số} {đơn vị}/ngày" |

## Thành phần

Dùng lại `NutrientRow`, `ListSubRow` và khung dòng gập của danh sách hiện có. Không thêm thành phần mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không nói chất không có mức là tốt hay cần
- [x] Ẩn số calo được tôn trọng (danh sách không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (xem là thấy ngay)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (ảnh thứ hai)
- [x] Không quảng cáo ở màn cảnh báo
