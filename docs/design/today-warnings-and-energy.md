# Thiết kế UX: Gọn màn Hôm nay: cảnh báo, năng lượng, tỷ lệ đạm béo carb, đường bổ sung

Trạng thái: Đã duyệt (chủ dự án duyệt 30/11/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/today-warnings-and-energy.md](../specs/today-warnings-and-energy.md)

Thiết kế này sửa phần tương ứng của hai tệp:
- [mvp-overview.md](mvp-overview.md): cảnh báo giới hạn an toàn ở Hôm nay ("Mỗi chất một thẻ, liệt kê đủ các loại cờ"), thẻ đường bổ sung, tỷ lệ.
- [visual-refresh.md](visual-refresh.md): `EnergyArcGauge`, `TargetRangeBar`, quy tắc màu cảnh báo.

Khi duyệt, hai tệp đó trỏ sang đây cho các phần này.

Dữ liệu mẫu theo ảnh chụp S24 ngày 30/11/2026 (bản dev, dữ liệu giả lập).

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay] --> UL[Thẻ vượt giới hạn: chất vượt hôm nay, mỗi chất một dòng]
  UL -->|chạm dòng| CC[Chi tiết chất]
  H --> LN[Lưu ý lịch: 1 mục xem trước]
  LN -->|Xem thêm n lưu ý| LA[Đủ các mục]
  LA -->|Thu gọn| LN
  LN -->|Đã hiểu| L1[Một dòng: Lưu ý lịch n]
  L1 -->|chạm| LA
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay (đổi 9 phần) | Đọc nhanh cảnh báo, lưu ý, năng lượng, tỷ lệ, đường bổ sung | Tab Hôm nay | Chi tiết chất |

Không thêm màn mới. Các màn khác chỉ đổi chữ "bột đường" thành "Carb".

## Wireframe

### Thẻ vượt giới hạn an toàn

```
┌──────────────────────────────────┐
│ ⚠ Vượt giới hạn an toàn          │
│ Sắt: 139 / 45 mg, tính mọi nguồn │
│   · Vượt 94 (209%)               │
│ Kẽm: 101 / 40 mg, tính mọi nguồn │
│   · Vượt 61 (152%)               │
│ Selen: 819 / 400 µg, tính mọi    │
│   nguồn · Vượt 419 (105%)        │
│ Canxi: 3643 / 2500 mg, tính mọi  │
│   nguồn · Vượt 1143 (46%)        │
│ Phốt pho: 4796 / 4000 mg, tính   │
│   mọi nguồn · Vượt 796 (20%)     │
│ Mangan: 12,9 / 11 mg, tính mọi   │
│   nguồn · Vượt 1,9 (18%)         │
│ Xem lại liều bổ sung; hỏi bác sĩ │
│ hoặc dược sĩ nếu đang dùng theo  │
│ đơn.                             │
└──────────────────────────────────┘
```

- **Chỉ tổng trong ngày đang xem:** chất nào vượt thì có một dòng, xếp theo % vượt giảm dần.
  - Ảnh chụp có 13 dòng, còn 6. Các dòng "trung bình 7 ngày" và "theo lịch" không hiện ở đây.
  - Magie trong ảnh chỉ vượt theo trung bình 7 ngày và theo lịch, nên không có dòng.
- **Chạm một dòng:** mở Chi tiết chất. Trung bình 7 ngày so với giới hạn xem ở tab 7 ngày của màn đó.
- **Lịch vượt giới hạn:** vẫn báo ở Bảng cảnh báo lịch khi lưu lịch, và bằng nhãn "Lịch vượt giới hạn" ở tab Bổ sung.
- Màu, biểu tượng và dòng cuối giữ như hiện tại.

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

- **Mỗi quy tắc một mục,** không lặp câu. Dòng phụ "Lịch lúc …" liệt kê giờ của các lịch liên quan, tăng dần. Giờ trong wireframe chỉ để minh họa.
- **Nút "Xem thêm {n} lưu ý" / "Thu gọn":** nút chữ cao từ 48 dp, có mũi tên. Trạng thái mở rộng không lưu: mở lại app thì về chế độ xem trước.
- **Chỉ một mục:** không có nút mở rộng.
- **"Đã hiểu" và dòng thu gọn:** giữ hành vi cũ, mở lại khi lịch đổi.

### Vòng năng lượng

```
Tới mục tiêu (70%)            Vượt mục tiêu (150%)
     ╭───────╮                     ╭━━━━━━━╮
   ╱ ███████   ╲                 ╱ ▓▓▓▓▓▓▓▓▓ ╲
  │█    1920    │               │█    4140    █│
  │█ / 2760 kcal│               │█ / 2760 kcal█│
                                 ⚠ Hơn mục tiêu
                                   1380 kcal
```

- **Tới 100%:** như hiện tại (màu chính teal).
- **Trên 100%:**
  - vòng chính đầy;
  - phần vượt vẽ chồng từ đầu cung bằng **tông cảnh báo hổ phách** (`WholeWellColors.warning`), dài theo phần vượt, tối đa thêm một vòng (từ 200% trở lên thì đầy);
  - dưới số có dòng "Hơn mục tiêu {x} kcal" kèm biểu tượng ⚠ nhỏ, màu `onWarningContainer`. Không dùng đỏ.
- **Ẩn số calo:** cả thẻ ẩn như cũ.

### Tỷ lệ đạm, béo, carb

```
┌──────────────────────────────────┐
│ Năng lượng đến từ                │
│ ▓▓▓▓▓▓▓░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ │
│ ▓ Đạm 21%  ░ Béo 31%  ▒ Carb 48% │
│                                  │
│ Đạm 21% · khoảng 10–35%          │
│   trong khoảng                   │
│ Béo 31% · khoảng 20–35%          │
│   trong khoảng                   │
│ Carb 48% · khoảng 45–65%         │
│   trong khoảng                   │
└──────────────────────────────────┘
```

- **Thanh:** hết chiều ngang là 100% năng lượng đã nạp. Mỗi đoạn là một nhóm, theo thứ tự đạm, béo, carb.
- **Phân biệt đoạn:** ba đoạn khác màu và khác mật độ (đặc, sọc, chấm), để không chỉ dùng màu. Chú thích nằm ngay dưới thanh.
- **Ngoài khoảng:** dòng đổi thành "thấp hơn khoảng" hoặc "cao hơn khoảng", kèm biểu tượng ⓘ nhỏ, chữ trung tính.
- **Đổi tên:** "bột đường" thành "Carb" ở mọi chỗ trên giao diện.

### Đường bổ sung

```
Không bữa nào vượt                    Có bữa vượt
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Đường bổ sung                │   │ Đường bổ sung                │
│ 8 g hôm nay · ~2%            │   │ 30,5 g hôm nay · ~4%         │
└──────────────────────────────┘   │ ⚠ Vượt 10 g mỗi bữa: bữa trưa│
                                   │   12 g, bữa tối 15 g         │
                                   └──────────────────────────────┘
```

- **Dòng chính:** tổng trong ngày.
- **Dòng cảnh báo:** một dòng gom mọi bữa vượt, xếp theo giờ.
- **Màu thẻ:** giữ quy tắc hiện tại (tông cảnh báo khi có bữa vượt).
- **Còn món chưa tính được đường bổ sung:** dòng "Có {n} món chưa rõ hết đường bổ sung, số thật có thể cao hơn." (chủ dự án duyệt 25/12/2026; trước đó là "Chưa tính đường bổ sung của {n} món (nhãn không ghi riêng).", sai khi phần đã biết của món đã được tính).

### Tiêu đề vi chất

```
Trước                                  Sau
Vitamin và khoáng chất                 Vitamin và khoáng chất
% so với mức khuyến nghị hằng ngày.    [Tất cả] [Có bổ sung] …
"ước tính" là chất chưa có mức
khuyến nghị chính thức.
[Tất cả] [Có bổ sung] …
```

- **Bỏ dòng chú thích:** cả chế độ thường và chế độ thận trọng.
- **Giữ nhãn "(ước tính)"** cạnh tên chất. Câu giải thích nằm ở Chi tiết chất.

### Thẻ Nước uống và thứ tự thẻ

```
Thứ tự thẻ ở Hôm nay (từ trên xuống)
┌──────────────────────────────────┐
│ ⚠ Vượt giới hạn an toàn          │  (nếu có)
│ ⓘ Lưu ý lịch                     │  (nếu có)
│ ┌──────────────────────────────┐ │
│ │ 💧 Nước uống               › │ │  ← chuyển lên đây
│ │    Đã uống 3.600 ml          │ │
│ └──────────────────────────────┘ │
│ Lần uống 19:15 · Sản phẩm thử 7  │  (hôm nay, nếu có lịch)
│ Năng lượng                       │
│ Năng lượng đến từ                │
│ Đường bổ sung                    │
│ Vitamin và khoáng chất           │
└──────────────────────────────────┘
```

- **Bỏ nút "+{ml} ml"** và thông báo "Đã ghi … · Hoàn tác" của nút.
- **Chạm cả thẻ** mở Ghi nước. Mũi tên › cuối thẻ báo chạm được.
- **Vị trí:**
  - dòng thận trọng, thẻ xóa bản Drive đang chờ và thẻ tuổi tự cập nhật vẫn ở trên thẻ Nước;
  - xem ngày cũ thì thẻ Nước vẫn ở vị trí này;
  - thẻ gợi ý lúc chưa ghi gì giữ vị trí cũ, ngay dưới thẻ Lần uống tới (thẻ này đã bỏ 09/12/2026).
- **Trình đọc màn hình:** "Nước uống, đã uống {ml} mililit, nút, mở Ghi nước".

### Tiêu đề "Hôm nay"

```
Đang xem 27/11                             Sau khi chạm "Hôm nay"
┌──────────────────────────────────┐   ┌──────────────────────────────────┐
│ [Hôm nay]      ‹  Thứ Năm, 27/11 ›│   │ Hôm nay       ‹  Hôm nay, 30/11  │
└──────────────────────────────────┘   └──────────────────────────────────┘
```

- **Đang xem ngày khác:** tiêu đề "Hôm nay" là nút. Giữ nguyên chữ và kiểu chữ, có hiệu ứng chạm, vùng chạm từ 48 dp. Chạm thì về hôm nay.
- **Đang xem hôm nay:** tiêu đề chỉ là chữ.
- **Trình đọc màn hình:** "Hôm nay, nút, về ngày hôm nay".

### Danh sách vi chất

```
Trước                                  Sau
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Vitamin A   180/900 µg · 20% │   │ Vitamin A   180/900 µg · 20% │
│ ████░░░░░░░░░░░░░░░░░░░░░░░░ │   │ ████░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ──────────────────────────── │   │                              │
│ Vitamin C 2015/90 mg · 2239% │   │ Vitamin C 2015/90 mg · 2239% │
│ ████████████████████████████ │   │ ████████████████████████████ │
└──────────────────────────────┘   └──────────────────────────────┘
```

- **Bỏ đường kẻ ngang giữa các chất.** Các dòng tách nhau bằng khoảng trống; từ 02/01/2027 bằng nền xen kẽ (xem [dai-tu-giao-dien](dai-tu-giao-dien.md), "Danh sách vi chất").
- Mỗi dòng vẫn chạm được để mở Chi tiết chất.

## Trạng thái

| Thẻ | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Vượt giới hạn | Không chất nào vượt trong ngày: không hiện thẻ | Như Hôm nay hiện tại | Như hiện tại: "Chưa đọc được dữ liệu." + Thử lại | Là thẻ cảnh báo |
| Lưu ý lịch | Không có lưu ý: không hiện thẻ | – | – | Không phải cờ vượt, màu trung tính |
| Vòng năng lượng | Chưa có món: 0 / mục tiêu, không có dòng "Hơn mục tiêu" | Như hiện tại | Như hiện tại | Vượt mục tiêu: tông cảnh báo kèm chữ |
| Tỷ lệ | Chưa có món: không vẽ thanh, giữ chữ trống hiện tại | Như hiện tại | Như hiện tại | Không dùng màu cảnh báo |
| Nước uống | "Chưa ghi nước hôm nay" | Như hiện tại | Như hiện tại | Không có |
| Đường bổ sung | Chưa có món: như hiện tại | Như hiện tại | Như hiện tại | Có bữa vượt: dòng gom |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng vượt giới hạn | {Chất}: {lượng} / {giới hạn} {đơn vị}, {phạm vi} · Vượt {x} ({p}%). |
| Lưu ý lịch, dòng phụ | Lịch lúc {giờ · giờ · …} |
| Lưu ý lịch, mở rộng | Xem thêm {n} lưu ý · Thu gọn |
| Vòng năng lượng | Hơn mục tiêu {x} kcal |
| Vòng năng lượng, trình đọc | Năng lượng {a} trên {b} kilocalo, hơn mục tiêu {x} kilocalo |
| Tỷ lệ, tiêu đề | Năng lượng đến từ |
| Tỷ lệ, dòng | {Nhóm} {x}% · khoảng {a}–{b}% · trong khoảng / thấp hơn khoảng / cao hơn khoảng |
| Tỷ lệ, trình đọc | Năng lượng đến từ: đạm {a}%, béo {b}%, carb {c}% |
| Tên nhóm | Đạm · Béo · Carb |
| Tiêu đề, trình đọc | Về ngày hôm nay (đã bỏ 01/12/2026; nay là nút » "Về hôm nay", [today-alerts-bell](today-alerts-bell.md)) |
| Đường bổ sung | {x} g hôm nay · ~{p}% · Vượt 10 g mỗi bữa: {bữa} {g} g, {bữa} {g} g |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ:** đúng vai tham chiếu, không viết tắt chuẩn ("khoảng", "giới hạn an toàn", "mục tiêu"), không có "ăn quá nhiều". "Carb" theo quyết định của chủ dự án.
- [x] **Ẩn số calo:** được tôn trọng.
- [x] **Số lần chạm:** thao tác chính tối đa 3 lần chạm, không đổi.
- [x] **Trợ năng:** cỡ chữ 200%, vùng chạm 48 dp, tương phản AA. Phần vượt năng lượng và đoạn thanh tỷ lệ có chữ hoặc mật độ đi kèm, không chỉ dùng màu.
- [x] **Không quảng cáo** ở màn cảnh báo.
- [x] **Màu:** không dùng đỏ cho calo. Tông hổ phách dùng cho phần vượt mục tiêu năng lượng theo quyết định của chủ dự án; sửa `visual-refresh.md` cho khớp.
