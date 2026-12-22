# Thiết kế UX: Widget lần uống

Trạng thái: Đã duyệt
Đặc tả: [Widget màn hình chính](../specs/home-widget.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Màn chính Android: Widget 4×1] -->|Chạm vùng nội dung| B[Lần uống hôm nay]
  A -->|Chạm vùng nội dung khi Chưa có lịch| C[Tab Bổ sung]
  A -->|Bấm Đã uống: Android 12+ & đã mở khóa| D[Ghi nền ADR 0016 + Toast + Cập nhật khung kế tiếp]
  A -->|Bấm Đã uống: Máy khóa / Android 9–11| E[Mở app -> Bảng Đến giờ uống]
  D -->|Hộp hết hạn / Ghi lỗi| F[Cập nhật thông báo đang mở hoặc Toast mở app]
```

## Danh sách màn hình

| Màn / Bề mặt | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Widget 4×1 (`widget_dose`) | Xem nhanh giờ, tên sản phẩm, lượng dùng, các chất chính và ghi nhanh khung tiếp theo | Bộ chọn tiện ích Android | Bảng `Đến giờ uống`, màn `Lần uống hôm nay`, hoặc tab `Bổ sung` |
| Màn `Lần uống hôm nay` | Xem đầy đủ mọi sản phẩm, chất, cảnh báo trong ngày hoặc từng khung | Chạm vùng chữ của widget | Chi tiết bổ sung / đóng về màn chính |
| Bảng `Đến giờ uống` | Xác nhận khi máy khóa, Android 9–11, hoặc chọn hộp khi có hộp hết hạn | Nút `Đã uống` trên widget khi cần mở app | Ghi lần uống, cập nhật lại widget |

## Wireframe

### 1. Sắp tới (trong 1 giờ trước giờ uống, 1 sản phẩm có thành phần)

```text
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Sắp tới                            ┌──────────┐
│ Vitamin D3 + K2 · 1 viên                      │Uống sớm? │
│ Vitamin D 2.000 IU · Vitamin K2 100 µg        └──────────┘
└──────────────────────────────────────────────────────────┘
```

_(Sớm hơn 1 giờ trước giờ uống: giữ `[ 07:00 ] Sắp tới`, ẩn nút ghi để tránh bấm nhầm uống sớm cả buổi; tới giờ tự hiện `Uống sớm?`.)_

### 1b. Đến giờ (trong khung +2 giờ)

```text
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ                            ┌────────┐ │
│ Vitamin D3 + K2 · 1 viên                      │Đã uống │ │
│ Vitamin D 2.000 IU · Vitamin K2 100 µg        └────────┘ │
└──────────────────────────────────────────────────────────┘
```

### 2. Quá giờ (> +2 giờ, `Chưa đánh dấu`)

```text
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Chưa đánh dấu                      ┌──────────┐
│ Vitamin D3 + K2 · 1 viên                      │Đánh dấu  │
│ Vitamin D 2.000 IU · Vitamin K2 100 µg        └──────────┘
└──────────────────────────────────────────────────────────┘
```

### 3. Nhiều sản phẩm cùng khung & nhiều chất (trong khung)

```text
┌────────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ · 2 loại                 ┌────────────┐ │
│ Sắt, Vitamin C · 2 loại                     │Đã uống cả 2│ │
│ Sắt 30 mg · Vitamin C 500 mg · +2 chất      └────────────┘ │
└────────────────────────────────────────────────────────────┘
```

### 4. Sản phẩm chưa nhập thành phần

```text
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ                            ┌────────┐ │
│ Omega 3 · 1 viên                              │Đã uống │ │
└──────────────────────────────────────────────────────────┘
```
_(Ẩn hẳn dòng chất để khối chữ tự căn giữa dọc, không chừa dòng trống.)_

### 5. Các trạng thái không có nút ghi (vùng chữ dùng hết bề ngang thẻ)

```text
Đã xong hôm nay:
┌──────────────────────────────────────────────────────────┐
│ [ Hôm nay ]  ✓ Đã xong                                   │
│ Đã hoàn thành các lần uống hôm nay                       │
│ Chạm để xem lịch hoặc ghi thêm ngoài lịch                │
└──────────────────────────────────────────────────────────┘

Hôm nay không có / Chưa có lịch / Sang ngày mới:
┌──────────────────────────────────────────────────────────┐
│ [ Hôm nay ]  Nghỉ / Chưa có lịch / Cần làm mới           │
│ <Dòng chính trạng thái>                                  │
│ <Dòng gợi ý thao tác>                                    │
└──────────────────────────────────────────────────────────┘
```

### Thông số bố cục, màu & thao tác (`RemoteViews`)

- **Thẻ nền:** bo góc `20 dp` (`AppRadius.card`), viền mảnh `1 dp` màu `borderSubtle` (`#0F000000` sáng, `#12FFFFFF` tối), nền `ww_widget_card` (`#FFFFFF` sáng, `#151B19` tối), đệm ngang `14 dp`, dọc `10 dp`.
- **Chip giờ / trạng thái hàng 1:** bo góc `8 dp`, đệm ngang `8 dp`, dọc `2 dp`, chữ `12 sp` đậm (`tnum` thẳng cột):
  - `Tiếp theo`: nền `series2.container` (`#EEF3FD` sáng, `#202E38` tối), chữ `series2.text` (`#2563EB` sáng, `#60A5FA` tối).
  - `Chưa đánh dấu` (quá giờ): chip và nhãn `"Chưa đánh dấu"` dùng tông `warning` (`#FCF4EB` / `#B45309` sáng; `#35321B` / `#FBBF24` tối).
  - `Đã xong hôm nay`: chip dùng tông `brand` (`#EBF7F3` / `#047857` sáng; `#19352B` / `#34D399` tối).
  - Trạng thái trung tính khác (`Không có hôm nay`, `Chưa có lịch`, `Cần làm mới`): chip nền mờ nhẹ / nhãn màu `textSecondary` (`#52605B` sáng, `#96A39D` tối).
- **Dòng tên sản phẩm & lượng uống (hàng 2):** `15 sp`, đậm vừa (`sans-serif-medium`), màu `textPrimary`, tối đa 2 dòng khi tên dài hoặc cỡ chữ 200%, `ellipsize="end"`.
- **Dòng chất & hàm lượng (hàng 3):** `12.5 sp`–`13 sp`, màu `textSecondary`, tối đa 2 dòng trên máy chữ lớn/kéo cao, `ellipsize="end"`; lấy tối đa 3 chất đầu kèm `+N chất` nếu còn.
- **Nút ghi bên phải:** pill bo `18 dp`, cao tối thiểu `36 dp`, rộng tối thiểu `48 dp`, đệm ngang `12 dp`, đệm dọc `6 dp`, chữ `13 sp` đậm vừa, cách khối chữ `10 dp`. Màu sáng `#047857` chữ `#FFFFFF` (tương phản AA); tối `#34D399` chữ `#0B0E0D`.
- **TalkBack & Cỡ chữ 200%:** Hai điểm chạm tách riêng (`widget_content` là 1 vùng gộp đọc đủ trạng thái, giờ, tên sản phẩm, chất; `widget_button` đọc `"Đã uống, lần HH:mm"` hoặc `"Đã uống cả N, lần HH:mm"`). Cho phép widget kéo cao (`resizeMode="horizontal|vertical"`) và các dòng text xuống dòng tự nhiên ở 200%.

## Trạng thái

| Bề mặt | Trống | Đang xử lý | Lỗi / Chưa ghi được | Cảnh báo |
|---|---|---|---|---|
| Widget 4×1 | Hiện `"Chưa có lịch"` + `"Chạm để đặt lịch uống"`, ẩn nút ghi; chạm mở tab `Bổ sung` | Khi vừa bấm nút `Đã uống`: giữ khung đang xem; bấm lại chỉ ghi một lần. Không tự bật thông báo mới nếu trước đó không có thông báo đang mở | Hộp hết hạn hoặc lỗi nền: cập nhật thông báo đang mở (nếu có và kênh chưa tắt) hoặc hiện `Toast` mời mở app; giữ nguyên khung chưa đánh dấu trên widget | Quá giờ lịch: chip giờ và nhãn chuyển sang tông `warning` + chữ `"Chưa đánh dấu"`. Cảnh báo vượt mức tối đa an toàn xem khi chạm mở `Lần uống hôm nay` |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Chip giờ (`Next`) | `07:00` (giờ khung kế tiếp) |
| Nhãn hàng 1 (`Next`, 1 / 2+ sản phẩm, trước giờ) | `Sắp tới` / `Sắp tới · {N} loại` |
| Nhãn hàng 1 (`Next`, 1 / 2+ sản phẩm, trong khung) | `Đến giờ` / `Đến giờ · {N} loại` |
| Nhãn hàng 1 (`Next`, quá giờ >2h) | `Chưa đánh dấu` (1 loại) / `Chưa đánh dấu · {N} loại` |
| Dòng sản phẩm (1 sản phẩm) | `{Tên sản phẩm} · {Số đơn vị}` (vd. `Vitamin D3 + K2 · 1 viên`) |
| Dòng sản phẩm (2+ sản phẩm) | `{Tên 1}, {Tên 2} · {N} loại` |
| Dòng chất (tối đa 3 chất) | `{Chất 1} {Hàm lượng}, {Chất 2} {Hàm lượng}` (thêm `+{k} chất` nếu >3) |
| Nút ghi theo pha | Trong 1h trước giờ: `Uống sớm?` · Trong khung: `Đã uống` / `Đã uống cả {N}` · Quá 2h: `Đánh dấu` / `Đánh dấu cả {N}` · Sớm hơn 1h: ẩn nút |
| TalkBack nút ghi | `Uống sớm?, lần {HH:mm}` / `Đã uống, lần {HH:mm}` / `Đánh dấu, lần {HH:mm}` |
| Chip & chữ `DoneToday` | Chip: `Hôm nay` · Nhãn: `Đã xong` · Chính: `Đã hoàn thành hôm nay` · Phụ: `Chạm để xem lịch uống` |
| Chip & chữ `NothingToday` | Chip: `Hôm nay` · Nhãn: `Nghỉ` · Chính: `Hôm nay không có lần uống` · Phụ: `Chạm để xem lịch uống` |
| Chip & chữ `NoSchedule` | Chip: `Lịch uống` · Nhãn: `Trống` · Chính: `Chưa có lịch uống` · Phụ: `Chạm để đặt lịch bổ sung` |
| Dòng phụ khi bản chụp chưa có chi tiết (widget vừa đặt, chưa mở app) | `Mở app để hiện tên và thành phần` (dòng chính `{N} sản phẩm`; [kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 10) |
| Chip & chữ `Stale` | Chip: `Hôm nay` · Nhãn: `Cần làm mới` · Chính: `Mở app để tải lịch hôm nay` · Phụ: `Chạm để mở Lần uống hôm nay` |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (`RDA`, `UL`, `EER`, `AMDR`)
- [x] Ẩn số calo được tôn trọng (widget không hiển thị calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (1 chạm ngay trên widget)
- [x] Cỡ chữ 200%, vùng chạm ≥ 32 dp (`36 dp`), tương phản AA cả sáng và tối, không dùng chỉ màu cho trạng thái `Chưa đánh dấu`
- [x] Không quảng cáo hay chỗ chừa quảng cáo trên widget
