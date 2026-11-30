# Thiết kế UX: Gọn cảnh báo ở Hôm nay, năng lượng khi vượt mục tiêu, tỷ lệ đạm béo bột đường

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/today-warnings-and-energy.md](../specs/today-warnings-and-energy.md)

Sửa phần tương ứng của [mvp-overview.md](mvp-overview.md) (Cảnh báo giới hạn an toàn: "Mỗi chất một thẻ, liệt kê đủ các loại cờ") và [visual-refresh.md](visual-refresh.md) (`EnergyArcGauge`, `TargetRangeBar`). Khi duyệt, hai tệp đó trỏ sang đây cho các phần này.

Dữ liệu mẫu theo ảnh chụp S24 ngày 30/11/2026 (bản dev, dữ liệu giả lập).

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay] --> UL[Thẻ vượt giới hạn: mỗi chất một dòng]
  UL -->|chạm dòng| CC[Chi tiết chất: đủ mọi loại cờ]
  H --> LN[Lưu ý lịch: 1 mục xem trước]
  LN -->|Xem thêm n lưu ý| LA[Đủ các mục]
  LA -->|Thu gọn| LN
  LN -->|Đã hiểu| L1[Một dòng: Lưu ý lịch n]
  L1 -->|chạm| LA
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay (đổi 4 thẻ) | Đọc nhanh cảnh báo, lưu ý, năng lượng, tỷ lệ | Tab Hôm nay | Chi tiết chất |

Không thêm màn mới.

## Wireframe

### Thẻ vượt giới hạn an toàn

Trước (13 dòng, một chất tới 3 lần) → sau (mỗi chất một dòng, lượng cao nhất):

```
┌──────────────────────────────────┐
│ ⚠ Vượt giới hạn an toàn          │
│ Sắt: 139 / 45 mg hôm nay         │
│   tính mọi nguồn · Vượt 94 (209%)│
│ Kẽm: 111 / 40 mg trung bình 7    │
│   ngày · tính mọi nguồn ·        │
│   Vượt 71 (179%)                 │
│ Selen: 819 / 400 µg hôm nay      │
│   tính mọi nguồn · Vượt 419(105%)│
│ Magie: 600 / 350 mg theo lịch    │
│   mỗi ngày · chỉ tính bổ sung ·  │
│   Vượt 250 (71%)                 │
│ Canxi: 3643 / 2500 mg hôm nay    │
│   tính mọi nguồn · Vượt 1143(46%)│
│ Phốt pho: 4796 / 4000 mg hôm nay │
│   tính mọi nguồn · Vượt 796 (20%)│
│ Mangan: 12,9 / 11 mg hôm nay     │
│   tính mọi nguồn · Vượt 1,9 (18%)│
│ Xem lại liều bổ sung; hỏi bác sĩ │
│ hoặc dược sĩ nếu đang dùng theo  │
│ đơn.                             │
└──────────────────────────────────┘
```

- Mỗi chất một dòng: lượng cao nhất trong các cờ của chất (hôm nay, trung bình 7 ngày, theo lịch mỗi ngày); cách tính ghi ngay sau số.
- Sắp theo % vượt giảm dần. Ví dụ ở ảnh: Sắt có 3 cờ (139 hôm nay, 123 trung bình 7 ngày, 108 theo lịch) → còn dòng 139 hôm nay; Magie có 2 cờ (457 trung bình 7 ngày, 600 theo lịch) → còn dòng 600 theo lịch.
- Chạm một dòng mở Chi tiết chất của chất đó; ở đó vẫn có đủ mọi loại cờ.
- Màu, biểu tượng, dòng cuối giữ như hiện tại.

### Thẻ Lưu ý lịch

```
Mặc định (xem trước)                 Mở rộng
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ⓘ Lưu ý lịch        Đã hiểu  │   │ ⓘ Lưu ý lịch        Đã hiểu  │
│ Canxi có thể làm giảm hấp thu│   │ Canxi có thể làm giảm hấp thu│
│ sắt (chưa chắc chắn); có thể │   │ sắt (chưa chắc chắn); có thể │
│ xếp hai loại vào giờ khác    │   │ xếp hai loại vào giờ khác    │
│ nhau.                        │   │ nhau.                        │
│ Lịch lúc 07:00 · 07:15 ·     │   │ Lịch lúc 07:00 · 07:15 ·     │
│ 12:00 · 19:00                │   │ 12:00 · 19:00                │
│ Xem thêm 1 lưu ý ˅           │   │ Sắt từ 25 mg trở lên uống    │
└──────────────────────────────┘   │ cùng lúc với kẽm làm giảm    │
                                   │ hấp thu kẽm.                 │
Sau "Đã hiểu"                      │ Lịch lúc 07:15 · 19:15       │
┌──────────────────────────────┐   │ Thu gọn ˄                    │
│ ⓘ Lưu ý lịch (2)           › │   └──────────────────────────────┘
└──────────────────────────────┘
```

- Mỗi quy tắc một mục (không lặp câu); dòng phụ "Lịch lúc …" liệt kê giờ của các lịch liên quan, tăng dần. Giờ trong wireframe là minh họa.
- "Xem thêm {n} lưu ý" / "Thu gọn": nút chữ cao ≥ 48 dp, có mũi tên; trạng thái không lưu, mở lại app thì về xem trước.
- Một mục: không có nút mở rộng.
- "Đã hiểu" và dòng thu gọn giữ hành vi cũ (mở lại khi lịch đổi).

### Vòng năng lượng

```
Tới mục tiêu (70%)            Vượt mục tiêu (150%)
     ╭───────╮                     ╭━━━━━━━╮
   ╱ ███████   ╲                 ╱ ▓▓▓▓▓▓▓▓▓ ╲
  │█    1920    │               │█    4140    █│
  │█ / 2760 kcal│               │█ / 2760 kcal█│
                                  Hơn mục tiêu
                                  1380 kcal
```

- Tới 100%: như hiện tại (màu chính teal).
- Trên 100%: vòng chính đầy; phần vượt vẽ chồng từ đầu cung bằng màu trung tính khác (tertiary), dài theo phần vượt, tối đa đầy thêm một vòng (≥ 200%).
- Dòng chữ "Hơn mục tiêu {x} kcal" dưới số, chữ thường, không đậm, màu `onSurfaceVariant`. Không đỏ, không hổ phách, không biểu tượng cảnh báo.
- Ẩn số calo: cả thẻ ẩn như cũ.

### Tỷ lệ đạm, béo, bột đường

Trước (ba thanh khoảng) → sau (một thanh chồng):

```
┌──────────────────────────────────┐
│ Năng lượng đến từ                │
│ ▓▓▓▓▓▓▓░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ │
│ ▓ Đạm 21%   ░ Béo 31%            │
│ ▒ Bột đường 48%                  │
│                                  │
│ Đạm 21% · khoảng 10–35%          │
│   trong khoảng                   │
│ Béo 31% · khoảng 20–35%          │
│   trong khoảng                   │
│ Bột đường 48% · khoảng 45–65%    │
│   trong khoảng                   │
└──────────────────────────────────┘
```

- Thanh dài hết chiều ngang = 100% năng lượng đã nạp; mỗi đoạn một nhóm, theo thứ tự đạm, béo, bột đường.
- Ba đoạn khác màu và khác mật độ (đặc, sọc, chấm) để không chỉ dùng màu; chú thích ngay dưới thanh.
- Ngoài khoảng: dòng đổi thành "thấp hơn khoảng" hoặc "cao hơn khoảng" kèm biểu tượng ⓘ nhỏ; chữ trung tính.

### Tiêu đề vi chất

```
Trước                                  Sau
Vitamin và khoáng chất                 Vitamin và khoáng chất
% so với mức khuyến nghị hằng ngày.    [Tất cả] [Có bổ sung] …
"ước tính" là chất chưa có mức
khuyến nghị chính thức.
[Tất cả] [Có bổ sung] …
```

- Bỏ dòng chú thích (cả chế độ thận trọng). Nhãn "(ước tính)" cạnh tên chất giữ nguyên; giải thích ở Chi tiết chất.

## Trạng thái

| Thẻ | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Vượt giới hạn | Không có cờ: không hiện thẻ | Như Hôm nay hiện tại (khung xám) | Như hiện tại: "Chưa đọc được dữ liệu." + Thử lại | Là thẻ cảnh báo |
| Lưu ý lịch | Không có lưu ý: không hiện thẻ | – | – | Không phải cờ vượt; màu trung tính |
| Vòng năng lượng | Chưa có món: số 0 / mục tiêu, không có dòng "Hơn mục tiêu" | Như hiện tại | Như hiện tại | Không dùng màu cảnh báo |
| Tỷ lệ | Chưa có món: không vẽ thanh, giữ chữ trống hiện tại | Như hiện tại | Như hiện tại | Không dùng màu cảnh báo |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng vượt giới hạn | {Chất}: {lượng} / {giới hạn} {đơn vị} {cách tính} · {phạm vi} · Vượt {x} ({p}%) |
| Cách tính | hôm nay · trung bình {n} ngày · theo lịch mỗi ngày |
| Lưu ý lịch, dòng phụ | Lịch lúc {giờ · giờ · …} |
| Lưu ý lịch, mở rộng | Xem thêm {n} lưu ý · Thu gọn |
| Vòng năng lượng | Hơn mục tiêu {x} kcal |
| Vòng năng lượng, trình đọc | Năng lượng {a} trên {b} kilocalo, hơn mục tiêu {x} kilocalo |
| Tỷ lệ, tiêu đề | Năng lượng đến từ |
| Tỷ lệ, dòng | {Nhóm} {x}% · khoảng {a}–{b}% · trong khoảng / thấp hơn khoảng / cao hơn khoảng |
| Tỷ lệ, trình đọc | Năng lượng đến từ: đạm {a}%, béo {b}%, bột đường {c}% |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn ("khoảng", "giới hạn an toàn", "mục tiêu"; không "ăn quá nhiều")
- [x] Ẩn số calo được tôn trọng (thẻ năng lượng ẩn như cũ)
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (nút mở rộng ≥ 48 dp; đoạn thanh có mật độ và chú thích, không chỉ màu)
- [x] Không quảng cáo ở màn cảnh báo
