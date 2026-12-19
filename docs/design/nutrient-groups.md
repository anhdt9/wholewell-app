# Thiết kế UX: Vi chất theo nhóm, gập mở; đường và muối nổi bật

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrient-groups.md](../specs/nutrient-groups.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay] --> DM[Thẻ Đường và muối]
  H --> N[Vitamin và khoáng chất: 7 nhóm]
  N -- chạm nhóm --> M[Mở nhóm: từng dạng hoặc từng chất]
  N -- Các chất khác (N) --> K[Các chất khác]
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
[Tất cả][Có bổ sung][Dưới mức][Vượt]            ← bộ lọc như hiện nay
┌──────────────────────────────────┐
│ Magie                  350 / 420 ⌄│  ← nhóm đóng: tổng, thanh, mũi tên mở
│ ▓▓▓▓▓▓▓▓░░                       │
├──────────────────────────────────┤
│ Canxi                1220/1000 mg ⌃│  ← nhóm mở
│ ▓▓▓▓▓▓▓▓▓▓                       │
│   Từ thực phẩm            420 mg │
│   Thorne Calcium          500 mg │  ← mỗi sản phẩm một hàng (khi làm, 07/12)
│   Canxi carbonat (40%)           │  ← dạng ở dòng phụ khi gói có tên dạng
│   Windmill Multi Vitamin  300 mg │
│   Dạng chưa rõ                   │
│   Xem chi tiết ›                 │  ← mở Chi tiết chất
├──────────────────────────────────┤
│ Vitamin D3            50 / 15 µg ⌄│
│ Vitamin tổng hợp                 ⌄│
│ Đủ 6/12 · 5 dưới mức · Vượt 1    │  ← tóm tắt dưới tên (khi làm, 07/12; "Thiếu" đổi thành "dưới mức" 11/12)
│ ▮▮▮▮▮▮▯▯▯▯▯▮                     │  ← mỗi chất một ô: đủ xanh, vượt đỏ
│ Vitamin C                ...     ›│  ← một nguồn: không mở, sang Chi tiết chất
│ Kẽm                      ...     ⌄│
│ Omega-3                          ⌄│
│ Đủ 0/1 · 1 dưới mức · EPA + DHA 600 mg│
└──────────────────────────────────┘
│ Các chất khác (11)               ⌄│  ← dòng gập mở như "Thành phần mỗi khẩu phần"
```

- **Dòng nhóm** là dòng chất hiện nay (tên, lượng/mức, thanh, cờ vượt giới hạn) cộng mũi tên mở/đóng ở cuối; chạm cả dòng để mở hoặc đóng. Khi mở, hàng tiêu đề nhóm (cả `Vitamin tổng hợp`, `Omega-3`, nhóm một chất nhiều nguồn và `Không có mức khuyến nghị`) tô nền chọn nhạt kèm chữ/mũi tên màu thương hiệu đồng bộ với `Các chất khác ({n})` (chủ dự án duyệt 19/12/2026). Chạm **tên chất** (nhóm một chất) mở Chi tiết chất qua một dòng "Xem chi tiết" ở cuối phần mở, để vùng chạm của dòng nhóm dành cho mở/đóng.
- **Hàng nguồn** (tầng con) thụt vào, chữ nhỏ hơn: "Từ thực phẩm" rồi **mỗi sản phẩm một hàng** (khi làm 07/12/2026: app không lưu dạng của magie, nên hai dạng magie là hai hàng theo tên sản phẩm), lượng bên phải; dạng có tên trong gói (canxi, sắt) hoặc "Dạng chưa rõ" ở dòng phụ, một dòng, cắt "…". Chỉ một nguồn thì dòng nhóm không mở, chạm sang Chi tiết chất như trước (mũi tên sang phải).
- **Vitamin tổng hợp** mở ra từng chất, nhóm B trước: B1, B2, B3, B5, B6, B7, B9, B12, choline, rồi A, retinol, E, K. Mỗi chất một dòng như dòng chất hiện nay, chạm mở Chi tiết chất.
- **Omega-3** mở ra: ALA (có thanh) và dòng "EPA + DHA {lượng} · chưa có mức tham chiếu" (không thanh).
- **Chất khác:** dòng gập mở "Các chất khác ({n})" cùng kiểu "Thành phần mỗi khẩu phần ({n})" ở Chi tiết sản phẩm (không viền, mũi tên ở đuôi, chạm cả dòng để mở hay đóng; chủ dự án yêu cầu 07/12/2026, thay nút "Hiện thêm {n} chất" và "Thu gọn"). Mở thì là danh sách phẳng như hiện nay.
- Mặc định tất cả nhóm đóng. Khi bật bộ lọc (Dưới mức, Vượt…) thì nhóm nhiều chất có chất khớp tự mở, chỉ hiện các chất khớp; nhóm một chất giữ đóng; chất khác khớp lọc hiện luôn, không có dòng gập.

### Khung "Cảnh báo hôm nay" (thay thẻ Đường và muối)

Chủ dự án chọn 08/12/2026; gọn lại sau rà M3 cùng ngày. Luôn ở trên cùng tab Hôm nay, chỉ khi xem hôm nay và còn mục chưa đọc.

```
┌──────────────────────────────────┐  nền hổ phách nhạt (thẻ phẳng)
│ Cảnh báo hôm nay (3)          ✕  │
│ ⚠ Kẽm                      30 mg │  tên chất, lượng đỏ
│   Giới hạn 40 mg · vượt 10 mg (25%)│
│   Từ bổ sung 30 mg · từ món ăn 0 mg│
│                      Xem chi tiết │
│ ──────────────────────────────── │
│ ⚠ Natri                 2.900 mg │
│   …                               │
│ ──────────────────────────────── │
│ ⚠ Đường bổ sung                   │
│   Bữa phụ 32 g (quá 10 g)         │
│ ──────────────────────────────── │
│ Xem lại liều bổ sung…             │  câu khuyên một lần cho cả khung
└──────────────────────────────────┘
```

- Mỗi mục bắt đầu bằng tên chất và lượng đỏ, **không** lặp tiêu đề "Vượt giới hạn an toàn" và không lặp câu khuyên ở từng mục.
- Câu khuyên ghi một lần ở cuối khung: có chất có phần từ bổ sung thì "Xem lại liều bổ sung…", chỉ từ món ăn thì câu về món ăn. Chỉ có mục đường thì không có câu cuối.
- Số và đơn vị nối bằng khoảng trắng không ngắt, không tách dòng giữa "200" và "mg".
- ✕ đóng cả khung, xem lại ở chuông; có cảnh báo mới thì khung hiện lại.

### Thẻ Đường và muối

**Từ 08/12/2026 (chủ dự án chọn):** thẻ chỉ hiện khi có gì vượt, là thẻ cảnh báo, chỉ có dòng đang vượt; không còn dòng "Dưới mức khuyến nghị", "Chưa có số liệu". Natri xem ở "Các chất khác". Wireframe dưới là bản cũ.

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
- Natri: dòng ghi "{tổng} / {giới hạn} mg"; dưới mức khuyến nghị ghi "Dưới mức khuyến nghị 1.500 mg" (chữ nhạt); vượt giới hạn: thẻ thành thẻ cảnh báo (biểu tượng cảnh báo đầu thẻ), lượng đậm, dòng phụ "Vượt giới hạn {x} mg".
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
| Tóm tắt nhóm nhiều chất | Đủ {a}/{n} · {b} dưới mức · Vượt {c} |
| Hàng thực phẩm | Từ thực phẩm |
| Hàng sản phẩm | {tên sản phẩm}; dòng phụ: tên dạng trong gói, hoặc "Dạng chưa rõ" |
| Dạng chưa rõ | Dạng chưa rõ |
| EPA, DHA | EPA + DHA · chưa có mức tham chiếu |
| Dòng gập chất khác | Các chất khác ({n}) |
| Thẻ | Đường và muối · Đường bổ sung · Muối (natri) |
| Natri vượt | Vượt giới hạn {x} mg |
| Natri dưới mức khuyến nghị | Dưới mức khuyến nghị {y} mg (thận trọng: Dưới mức tham chiếu {y} mg) |
| Món chưa rõ natri | Chưa tính natri của {n} món (nhãn không ghi). |
| Nhãn trợ năng nhóm | {tên nhóm}, đang đóng/đang mở |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không "AI", "UL", "CDRR" cho người dùng)
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (xem nhóm: 1 chạm; xem chi tiết chất: 2 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
