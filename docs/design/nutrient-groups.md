# Thiết kế UX: Vi chất theo nhóm, gập mở; đường và muối nổi bật

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrient-groups.md](../specs/nutrient-groups.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay] --> DM[Thẻ Đường và muối]
  H --> N[Vitamin và khoáng chất: 7 nhóm]
  N -- chạm nhóm --> M[Mở nhóm: từng dạng hoặc từng chất]
  N -- Hiện thêm N chất --> K[Các chất khác]
  M -- chạm một chất --> D[Chi tiết chất]
  K -- chạm một chất --> D
  DM -- chạm --> D
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay (hoặc mục Vi chất trong Hôm nay mới) | Thay danh sách phẳng bằng 7 nhóm gập mở và phần "chất khác" gập; bộ lọc giữ | Tab | Chi tiết chất |
| Thẻ Đường và muối (mới) | Hai dòng: đường bổ sung, muối (natri), nổi bật | Hôm nay | Chi tiết chất (natri), chi tiết đường |

## Wireframe

### Vitamin và khoáng chất

```
Vitamin và khoáng chất
[Tất cả][Có bổ sung][Thiếu][Vượt]            ← bộ lọc như hiện nay
┌──────────────────────────────────┐
│ Magie                  350 / 420 ⌄│  ← nhóm đóng: tổng, thanh, mũi tên mở
│ ▓▓▓▓▓▓▓▓░░                       │
├──────────────────────────────────┤
│ Canxi                  1.2 g/1 g ⌃│  ← nhóm mở
│ ▓▓▓▓▓▓▓▓▓▓                       │
│   Từ thực phẩm            420 mg │
│   Canxi carbonate         500 mg │
│     Thorne Calcium               │
│   Canxi citrate           300 mg │
│     Windmill Multi Vitamin       │
├──────────────────────────────────┤
│ Vitamin D3            50 / 15 µg ⌄│
│ Vitamin tổng hợp   Đủ 8/14 · Thiếu 5 · Vượt 1 ⌄
│ Vitamin C                ...     ⌄│
│ Kẽm                      ...     ⌄│
│ Omega-3          ALA 0,9 g ✓  EPA+DHA 600 mg ⌄
└──────────────────────────────────┘
        [ Hiện thêm 9 chất ⌄ ]       ← mở phần chất khác
```

- **Dòng nhóm** là dòng chất hiện nay (tên, lượng/mức, thanh, cờ vượt giới hạn) cộng mũi tên mở/đóng ở cuối; chạm cả dòng để mở hoặc đóng. Chạm **tên chất** (nhóm một chất) mở Chi tiết chất qua một dòng "Xem chi tiết" ở cuối phần mở, để vùng chạm của dòng nhóm dành cho mở/đóng.
- **Hàng dạng** (tầng con) thụt vào, chữ nhỏ hơn: tên dạng và lượng bên phải; tên sản phẩm ở dòng phụ, một dòng, cắt "…".
- **Vitamin tổng hợp** mở ra từng chất, nhóm B trước: B1, B2, B3, B5, B6, B7, B9, B12, choline, rồi A, retinol, E, K. Mỗi chất một dòng như dòng chất hiện nay, chạm mở Chi tiết chất.
- **Omega-3** mở ra: ALA (có thanh) và dòng "EPA + DHA {lượng} · chưa có mức tham chiếu" (không thanh).
- **Chất khác:** nút "Hiện thêm {n} chất" (đóng: mũi tên xuống), mở thì thành danh sách phẳng như hiện nay và nút "Thu gọn" ở cuối.
- Mặc định tất cả nhóm đóng. Khi bật bộ lọc (Thiếu, Vượt…) thì nhóm có chất khớp tự mở, chỉ hiện các chất khớp.

### Thẻ Đường và muối

```
┌──────────────────────────────────┐
│ Đường và muối                    │
│ 🍬 Đường bổ sung   18 g          │
│    Bữa trưa vượt 10 g · Bữa tối 8 g │
│ 🧂 Muối (natri)   2.450 / 2.300 mg  ⚠ │
│    Vượt giới hạn 150 mg          │
└──────────────────────────────────┘
```

- Nằm đầu nhóm số liệu, trên Vitamin và khoáng chất. Mỗi dòng chạm mở chi tiết (natri mở Chi tiết chất; đường mở chi tiết đường như hiện nay).
- Natri: dòng ghi "{tổng} / {giới hạn} mg"; dưới mức đủ ghi "chưa đủ mức đủ 1.500 mg" (chữ nhạt); vượt giới hạn: biểu tượng và chữ màu cảnh báo, dòng phụ "Vượt giới hạn {x} mg".
- Chưa ghi món nào: "Chưa có số liệu" (không ghi 0).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Vi chất theo nhóm | Chưa có hồ sơ hay chưa có số: giữ thông báo trống hiện có | Khung chờ như hiện nay | Giữ thông báo lỗi đọc hiện có | Nhóm có chất vượt: dòng nhóm ghi biểu tượng cảnh báo |
| Thẻ Đường và muối | "Chưa có số liệu" | — | — | Natri vượt giới hạn, bữa vượt đường |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nhóm | Magie · Canxi · Vitamin D3 · Vitamin tổng hợp · Vitamin C · Kẽm · Omega-3 |
| Tóm tắt nhóm nhiều chất | Đủ {a}/{n} · Thiếu {b} · Vượt {c} |
| Hàng thực phẩm | Từ thực phẩm |
| Dạng chưa rõ | Dạng chưa rõ |
| EPA, DHA | EPA + DHA · chưa có mức tham chiếu |
| Nút mở chất khác | Hiện thêm {n} chất · Thu gọn |
| Thẻ | Đường và muối · Đường bổ sung · Muối (natri) |
| Natri vượt | Vượt giới hạn {x} mg |
| Natri thiếu mức đủ | Chưa đủ mức đủ {y} mg |
| Nhãn trợ năng nhóm | {tên nhóm}, đang đóng/đang mở |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không "AI", "UL", "CDRR" cho người dùng)
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (xem nhóm: 1 chạm; xem chi tiết chất: 2 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
