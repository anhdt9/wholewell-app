# Thiết kế UX: Đánh dấu đã đọc mọi cảnh báo trong bảng chuông

Trạng thái: Đã duyệt (chủ dự án duyệt 02/12/2026)
Đặc tả: [docs/specs/alerts-mark-all-read.md](../specs/alerts-mark-all-read.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay: chuông có huy hiệu] -- chạm chuông --> S[Bảng Cảnh báo hôm nay<br/>có nút Đánh dấu đã đọc]
  S -- bấm Đánh dấu đã đọc --> S2[Bảng vẫn mở, đủ nội dung<br/>nút biến mất]
  S2 -- vuốt xuống / Quay lại --> H2[Hôm nay: chuông không huy hiệu<br/>không thẻ vượt giới hạn, không thẻ Lưu ý lịch]
  S -- chạm một chất --> N[Chi tiết chất<br/>chất đó thành đã đọc, như hiện nay]
```

Thao tác chính: **2 chạm** (chuông → Đánh dấu đã đọc).

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Bảng "Cảnh báo hôm nay" | Hàng tiêu đề có nút "Đánh dấu đã đọc" bên phải; hàng tiêu đề đứng yên khi cuộn | Chuông ở tab Hôm nay, Nhật ký | Hôm nay / Nhật ký (đóng bảng), Chi tiết chất |
| Tab Hôm nay | Không đổi giao diện; thẻ vượt giới hạn và thẻ Lưu ý lịch ẩn theo "đã đọc" như hiện nay | — | — |

## Wireframe

### Bảng "Cảnh báo hôm nay", còn mục chưa đọc

```
┌────────────────────────────────────────┐
│                 ────                   │  ← tay kéo
│ Cảnh báo hôm nay     Đánh dấu đã đọc   │  ← hàng tiêu đề đứng yên khi cuộn;
│                                        │    nút chữ màu chính (teal), vùng chạm ≥ 48 dp
│ ⚠ Vượt giới hạn an toàn (5)            │  ← phần dưới cuộn được, như hiện nay
│ ┌────────────────────────────────────┐ │
│ │ Canxi                     4261 mg  │ │
│ │ Giới hạn 2500 mg · vượt 1761 mg …  │ │
│ │ Từ bổ sung 300 mg · từ món ăn …  › │ │
│ │ ─────────────────────────────────  │ │
│ │ …                                  │ │
│ └────────────────────────────────────┘ │
│ Xem lại liều bổ sung; hỏi bác sĩ hoặc  │
│ dược sĩ nếu đang dùng theo đơn.        │
│                                        │
│ ⓘ Lưu ý lịch hôm nay (2)               │
│ ┌────────────────────────────────────┐ │
│ │ …                                  │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

### Sau khi bấm (bảng vẫn mở)

```
┌────────────────────────────────────────┐
│                 ────                   │
│ Cảnh báo hôm nay                       │  ← nút biến mất; tiêu đề giữ nguyên chỗ
│                                        │
│ ⚠ Vượt giới hạn an toàn (5)            │  ← nội dung không đổi (bảng luôn hiện cả mục đã đọc)
│ …                                      │
└────────────────────────────────────────┘
```

- Bấm nút: rung nhẹ (như chạm chuông), ghi đã đọc mọi chất vượt và lưu ý đang có. Không hộp xác nhận (không mất dữ liệu; chất mới vượt vẫn báo lại), không thông báo nổi.
- Đóng bảng: chuông không còn huy hiệu; tab Hôm nay không còn thẻ vượt giới hạn và thẻ Lưu ý lịch.
- Cỡ chữ lớn: nút xuống dòng dưới tiêu đề nếu một hàng không đủ chỗ (căn phải), không cắt chữ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hàng tiêu đề bảng | Đã đọc hết (huy hiệu 0): không có nút | Đang ghi: nút không bấm được (vài mili giây, không vòng xoay) | Ghi lỗi: không báo, nút còn để bấm lại | Còn mục chưa đọc: có nút |
| Nội dung bảng | Như hiện nay: hai câu trống | — | — | Như hiện nay |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút ở hàng tiêu đề | Đánh dấu đã đọc |
| Nhãn trợ năng của nút | Đánh dấu đã đọc mọi cảnh báo và lưu ý hôm nay |
| Còn lại | Giữ chuỗi đang có của bảng chuông |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn ("đã đọc", không "đã xử lý" hay "an toàn rồi")
- [x] Ẩn số calo được tôn trọng (không có calo)
- [x] Tối đa 3 lần chạm cho thao tác chính: 2 chạm
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (nút chữ màu chính trên nền bảng, như các nút chữ khác)
- [x] Không quảng cáo ở màn cảnh báo
- [x] Cảnh báo vẫn xem lại được: bảng giữ đủ nội dung sau khi đánh dấu; chuông vẫn hiện khi còn chất vượt hoặc lưu ý
