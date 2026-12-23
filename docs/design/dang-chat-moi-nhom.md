# Thiết kế UX: Dòng dạng chất ở mọi dòng chất của Hôm nay

Trạng thái: Đã duyệt (chủ dự án 23/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/dang-chat-moi-nhom.md](../specs/dang-chat-moi-nhom.md) (đã duyệt 23/12/2026)

Một chỗ đổi, không thêm màn: ở Hôm nay, **dòng dạng** của nhóm "Vitamin tổng hợp" ([thiết kế dạng chất](dang-chat-hap-thu.md)) có thêm ở mọi dòng chất có lượng từ viên bổ sung. Hình dạng, chữ, cách gộp, giới hạn 3 dòng, cỡ chữ lớn, trợ năng giữ đúng như dòng dạng đã duyệt. Thiết kế này chỉ vẽ những chỗ dòng dạng mới xuất hiện và cách nó đi cùng phần mở của nhóm một chất.

Không có tên nào được làm nổi bật ở các nhóm mới: danh sách làm nổi bật chỉ có vitamin nhóm B. Dòng dạng ở đây là chữ phụ thường.

## Luồng người dùng

```mermaid
flowchart LR
  A[Hôm nay: danh sách vi chất] --> B[Dòng chất + dòng dạng thụt vào]
  B -->|nhóm một nguồn: chạm| C[Chi tiết chất]
  B -->|nhóm từ hai nguồn: chạm| D[Nhóm mở: hàng nguồn theo sản phẩm]
  D -->|Xem chi tiết| C
```

Xem dạng của lọ mình: 0 chạm (dòng dạng hiện sẵn dưới dòng chất, không cần mở nhóm). Riêng chất ở "Các chất khác": 1 chạm (mở "Các chất khác").

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, danh sách vi chất (đã có) | Thêm dòng dạng dưới Magie, Canxi, Vitamin D3, Vitamin C, Kẽm, nhóm chất của kho, dòng ALA của Omega-3, dòng của "Các chất khác" | Tab Hôm nay | Chi tiết chất (như hiện nay) |

## Wireframe

### Hôm nay: nhóm một chất, một nguồn

Ví dụ: sáng uống 1 viên magie glycinat, 1 viên vitamin D3.

```
┌──────────────────────────────────────┐
│ Magie                   200 / 420 mg›│
│ ▓▓▓▓▓░░░░░                           │
│     Magnesium Glycinate       200 mg │ ← dòng dạng: thụt vào, chữ phụ, lượng canh phải
│ Canxi                 290 / 1000 mg ›│ ← chỉ từ thực phẩm: giữ như cũ
│ ▓▓▓░░░░░░░                           │
│ Vitamin D3             1000 / 600 IU›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     Cholecalciferol          1000 IU │ ← cùng đơn vị người dùng chọn (IU hay mcg)
│ Vitamin C                0 / 90 mg  ›│
│ ░░░░░░░░░░                           │
```

- Dòng dạng thuộc vùng chạm của dòng chất: chạm dòng chất hay dòng dạng đều mở Chi tiết chất (nhóm một nguồn không mở ra, như hiện nay).
- Thụt vào, chữ, khoảng cách, lượng: như dòng dạng ở nhóm "Vitamin tổng hợp".
- Nhãn chỉ ghi "Magnesium 200 mg" (không dạng), hay trường dạng chỉ là tên chất ("Magnesium", "Chromium"): không có dòng dạng, dòng chất giữ như cũ.

### Hôm nay: nhóm một chất, từ hai nguồn (đóng rồi mở)

Ví dụ: canxi từ hai sản phẩm (carbonat 500 mg, citrat 200 mg) và một ít từ món ăn.

```
Đóng:
┌──────────────────────────────────────┐
│ Canxi                 790 / 1000 mg ⌄│
│ ▓▓▓▓▓▓▓▓░░                           │
│     Calcium Carbonate         500 mg │ ← lượng lớn trước
│     Calcium Citrate           200 mg │
└──────────────────────────────────────┘

Mở:
┌──────────────────────────────────────┐
│░Canxi                 790 / 1000 mg ⌃│ ← nền chọn nhạt, chữ màu thương hiệu (như cũ)
│░▓▓▓▓▓▓▓▓░░                           │
│░    Calcium Carbonate         500 mg │ ← dòng dạng không đổi khi mở, nằm trên nền chọn
│░    Calcium Citrate           200 mg │   cùng dòng chất
│       Từ thực phẩm             90 mg │ ← hàng nguồn như hiện nay
│       Viên canxi A            500 mg │
│       canxi carbonat                 │
│       Viên canxi B            200 mg │
│       canxi citrat                   │
│       [Xem chi tiết]                 │
└──────────────────────────────────────┘
```

- Chạm dòng chất hay dòng dạng: mở hoặc đóng nhóm (như dòng nhóm hiện nay). Chi tiết chất mở từ "Xem chi tiết".
- Dạng hiện hai lần khi mở (chủ dự án chọn giữ cả hai, 23/12/2026): dòng dạng là chữ trên nhãn, gộp theo dạng; hàng nguồn là theo sản phẩm, dạng tiếng Việt có trong gói hay "Dạng chưa rõ". Không đổi hàng nguồn.
- Phần lượng từ thực phẩm không có dòng dạng.

### Hôm nay: Omega-3 và "Các chất khác"

```
│ Omega-3                              ⌃│
│ Đủ 1/1 · EPA + DHA 900 mg            │
│ ▮                                    │
│   ALA                  1,8 / 1,6 g  ›│
│   ▓▓▓▓▓▓▓▓▓▓                         │
│       Flaxseed Oil            1,2 g  │ ← dòng ALA có dòng dạng nếu nhãn ghi
│   EPA + DHA                   900 mg │ ← dòng tên tự do: không có dòng dạng
│ Các chất khác (17)                  ⌃│
│ Sắt                     18 / 8 mg   ›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     Ferrous Bisglycinate Chelate     │ ← tên dài: lượng xuống dòng dưới, canh phải
│                              18 mg   │
│ Selen                  55 / 55 µg   ›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     L-Selenomethionine         55 µg │
│ Không có mức khuyến nghị (2)        ⌄│ ← không có dòng dạng
```

- Dòng ALA và dòng của "Các chất khác" là dòng chạm mở Chi tiết chất (như cũ); dòng dạng thuộc vùng chạm đó.
- "EPA + DHA" và các dòng của "Không có mức khuyến nghị" không có dòng dạng (không phải dòng chất có thanh).

### Hôm nay: nhiều hơn 3 dạng, chế độ 7 ngày, cỡ chữ 200%

Như [thiết kế dạng chất](dang-chat-hap-thu.md): tối đa 3 dòng lượng lớn nhất rồi "+{n} dạng khác"; 7 ngày lấy trung bình mỗi ngày có ghi; từ 130% chữ lượng xuống dòng dưới tên, thụt còn nửa lề.

```
│ Magie                   450 / 420 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     Magnesium Citrate · Magnesium    │ ← nhãn ghi chung một lượng: một dòng, nối " · ",
│     Oxide                     250 mg │   không chia lượng
│     Magnesium Glycinate       200 mg │
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay, danh sách vi chất | Chưa uống gì, chỉ ăn, nhãn không ghi dạng, lịch chưa đánh dấu: không có dòng dạng, danh sách đúng như hiện nay (golden không đổi) | Không có: dòng dạng tính từ nhật ký đã đọc sẵn | Như hiện nay | Dòng chất vượt giới hạn giữ màu đỏ và nhãn "Vượt"; dòng dạng không đổi màu theo cảnh báo |

Biên:

- Bộ lọc "Có bổ sung", "Dưới mức khuyến nghị", "Vượt giới hạn an toàn": dòng dạng đi theo dòng chất; dòng chất bị lọc ẩn thì dòng dạng ẩn theo.
- Chữ dạng là nguồn nguyên liệu hay tên thương mại ("Lanolin", "Lichen", "Kelp"): hiện như nhãn, chữ phụ thường.
- Canxi từ hợp chất ở viên khác (vd. "Calcium Ascorbate" trong viên vitamin C): một dòng dạng ở Canxi với lượng canxi nguyên tố, cùng số với hàng nguồn.
- Chế độ thận trọng, ẩn số calo: không liên quan, không đổi gì.

## Nội dung chữ

Không có chuỗi mới. Dùng lại chuỗi đã có của dòng dạng:

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng dạng | {tên dạng trên nhãn} {lượng} {đơn vị}; không có lượng thì chỉ {tên} |
| Dòng dạng nhiều tên chung lượng | {tên 1} · {tên 2} {lượng} {đơn vị} |
| Dòng còn lại | +{n} dạng khác |
| Trợ năng, dòng chất có dòng dạng | đọc dòng chất như cũ (kể cả "đang mở", "đang đóng" của nhóm từ hai nguồn), rồi "Dạng trên nhãn:" và từng dòng dạng (vd. "Magnesium Glycinate, 200 miligam") |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ chữ trên nhãn, không câu so sánh hay lời khuyên cạnh dòng dạng; không làm nổi bật dạng nào ngoài danh sách vitamin nhóm B.
- [x] Ẩn số calo được tôn trọng: không có số calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: xem dạng 0–1 chạm; không đổi thao tác ghi.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: như dòng dạng đã duyệt; dòng dạng nằm trong vùng chạm của dòng chất; chữ phụ đạt AA cả trên nền chọn của nhóm đang mở (kiểm trong golden và test trợ năng).
- [x] Không quảng cáo ở màn cảnh báo: Hôm nay không bao giờ có quảng cáo.
- [x] Mỗi trạng thái có thiết kế: bảng trên.
- [x] Chỉ dùng thành phần đã có (`FormNameText`, dòng dạng của `NutrientRow`); không viết tay màu, cỡ chữ, độ đậm.
- [x] Không đổi số: thanh, số, cảnh báo, hàng nguồn giữ nguyên.
