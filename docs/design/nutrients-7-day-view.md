# Thiết kế UX: Xem vi chất trung bình 7 ngày ở Hôm nay

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrients-7-day-view.md](../specs/nutrients-7-day-view.md)

Sửa 10/12/2026: tiêu đề mục đổi thành "Vi chất"; nút chọn nằm cạnh tiêu đề khi đủ chỗ và bỏ ✓ ([nutrient-picker-inline](nutrient-picker-inline.md)). Các wireframe dưới đây giữ như lúc duyệt.

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay: mục Vitamin và khoáng chất] -- chọn 7 ngày --> S[Danh sách theo trung bình các ngày có ghi]
  S -- chọn Hôm nay --> T
  S -- chọn bộ lọc --> S
  S -- chạm một chất --> D[Chi tiết chất, mở sẵn chế độ 7 ngày]
  S -- đổi ngày ‹ › --> S
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, mục "Vitamin và khoáng chất" | Thêm nút chọn "Hôm nay · 7 ngày" dưới tiêu đề mục; ở chế độ 7 ngày có dòng "Trung bình …" và danh sách theo số trung bình | Tab Hôm nay | Chi tiết chất |
| Chi tiết chất | Mở từ chế độ 7 ngày thì chọn sẵn "7 ngày" | Hôm nay | Như hiện nay |

## Wireframe

### Mục "Vitamin và khoáng chất", chế độ ngày (mặc định)

```
Vitamin và khoáng chất
┌────────────────┬────────────────┐
│ ✓ Hôm nay      │     7 ngày     │   ← SegmentedButton, hết bề ngang
└────────────────┴────────────────┘
[Tất cả] [Có bổ sung] [Dưới mức khuyến nghị] [Vượt giới hạn an toàn]
■ Thực phẩm  ■ Bổ sung
│ Magie                  350 / 420 mg ⌄│
│ ▓▓▓▓▓▓▓▓░░                           │
│ …như hiện nay…                       │
```

- Dưới nút chọn, mọi thứ giữ đúng như hiện nay ([nutrient-groups](nutrient-groups.md)).
- Nhãn phần thứ nhất theo ngày đang xem, giống Chi tiết chất: "Hôm nay", "Hôm qua" hoặc "{d/m}".

### Mục "Vitamin và khoáng chất", chế độ 7 ngày

```
Vitamin và khoáng chất
┌────────────────┬────────────────┐
│    Hôm nay     │  ✓ 7 ngày      │
└────────────────┴────────────────┘
Trung bình 5 ngày có ghi, 3/12–9/12      ← chữ nhỏ, màu nhạt
[Tất cả] [Có bổ sung] [Dưới mức khuyến nghị] [Vượt giới hạn an toàn]
■ Thực phẩm  ■ Bổ sung
│ Magie                  402 / 420 mg ›│   ← số trung bình mỗi ngày
│ ▓▓▓▓▓▓▓▓▓░                           │
│ Canxi                 980 / 1000 mg ›│
│ ▓▓▓▓▓▓▓▓▓░                           │
│ Vitamin tổng hợp                     ⌄│
│ Đủ 8/12 · Thiếu 4                    │
│ ▮▮▮▮▮▮▮▮▯▯▯▯                         │
│ Omega-3                              ⌄│
│ Các chất khác (11)                   ⌄│
```

- **Dòng "Trung bình {n} ngày có ghi, {d/m}–{d/m}"** nằm dưới nút chọn, chỉ có ở chế độ 7 ngày. Khoảng ngày là 7 ngày kết thúc ở ngày đang xem.
- **Mỗi dòng chất** giữ đúng kiểu dòng hiện nay: tên, lượng / mục tiêu, thanh hai phần thực phẩm và bổ sung, chữ "(ước tính)" khi mục tiêu là ước tính. Mọi số là trung bình mỗi ngày của các ngày có ghi.
- **Nhóm một chất** (Magie, Canxi, Vitamin D3, Vitamin C, Kẽm) không mở ra danh sách nguồn, vì nguồn theo món và sản phẩm là của một ngày. Đuôi dòng là ›; chạm mở Chi tiết chất ở chế độ 7 ngày.
- **Nhóm nhiều chất** (Vitamin tổng hợp, Omega-3) vẫn mở ra từng chất như hiện nay, số theo trung bình. Omega-3 không có dòng "EPA + DHA" ở chế độ này (dòng đó cộng từ nhãn bổ sung của một ngày).
- **"Các chất khác ({n})"** gập mở như hiện nay.
- **Bộ lọc** giữ nguyên tên, xét theo số trung bình:
  - "Có bổ sung": có phần từ bổ sung trong các ngày đó.
  - "Dưới mức khuyến nghị" (chế độ thận trọng: "Dưới mức tham chiếu"): trung bình dưới mục tiêu; natri không bao giờ tính là dưới mức.
  - "Vượt giới hạn an toàn": trung bình vượt giới hạn.
- **Dấu vượt giới hạn** (màu và chữ đậm như hiện nay) ở chế độ này chỉ theo trung bình. Một ngày vượt mà trung bình không vượt thì dòng không có dấu; cảnh báo của ngày đó vẫn ở khung "Cảnh báo hôm nay" khi xem ngày đó.
- **Phần khác của Hôm nay không đổi:** khung "Cảnh báo hôm nay", chuông, dòng nhắc thận trọng, thẻ Năng lượng (vẫn theo ngày), "Đã ghi hôm nay".
- **Nhớ chế độ:** đổi ngày (‹ ›), sang tab khác rồi về, vẫn giữ chế độ đang chọn. Đóng hẳn app rồi mở lại thì về chế độ ngày.

### Chế độ 7 ngày, không có ngày nào có ghi

```
Vitamin và khoáng chất
┌────────────────┬────────────────┐
│    Hôm nay     │  ✓ 7 ngày      │
└────────────────┴────────────────┘
Chưa có ngày nào có ghi, 3/12–9/12
…danh sách như ngày chưa ghi gì: chỉ có mục tiêu…
```

### Chi tiết chất mở từ chế độ 7 ngày

- Nút chọn ở Chi tiết chất mở sẵn ở "7 ngày"; người dùng vẫn đổi được sang ngày. Số trung bình trên hai màn khớp nhau.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Mục vi chất, chế độ 7 ngày | Không có ngày nào có ghi: dòng "Chưa có ngày nào có ghi, …", danh sách chỉ có mục tiêu. Bộ lọc không còn chất nào: "Không có vi chất nào thuộc mục lọc này." như hiện nay | Không có: số tính từ nhật ký 7 ngày đã đọc sẵn cho Hôm nay, không có vòng xoay | Như Hôm nay hiện nay (đọc nhật ký lỗi thì cả màn báo lỗi) | Dấu vượt theo trung bình; khung "Cảnh báo hôm nay" không đổi |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút chọn, phần ngày | Hôm nay · Hôm qua · {d/m} (dùng lại chuỗi của Chi tiết chất) |
| Nút chọn, phần 7 ngày | 7 ngày (dùng lại chuỗi của Chi tiết chất) |
| Dòng dưới nút chọn | Trung bình {n} ngày có ghi, {d/m}–{d/m} |
| Dòng dưới nút chọn, không có ngày có ghi | Chưa có ngày nào có ghi, {d/m}–{d/m} |
| Bộ lọc, chất, nhóm | Như hiện nay |

Không có câu giải thích về mức khuyến nghị (đặc tả, câu 4).

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: dùng lại chữ của mục vi chất và Chi tiết chất; không chữ mới về chuẩn.
- [x] Ẩn số calo được tôn trọng: mục vi chất không có calo; thẻ Năng lượng không đổi.
- [x] Tối đa 3 lần chạm cho thao tác chính: xem trung bình 7 ngày là một chạm.
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA: nút chọn hai phần ngắn, một dòng ở chữ 200% trên 360 dp (ui-dong-bo cho phép "Hôm nay · 7 ngày"); dòng "Trung bình …" xuống dòng tự do.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
