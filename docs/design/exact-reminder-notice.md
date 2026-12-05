# Thiết kế UX: Báo khi nhắc giờ có thể trễ

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/exact-reminder-notice.md](../specs/exact-reminder-notice.md)

Thêm một thẻ ở Hôm nay và đổi một dòng phụ ở tab Tôi. Màn Nhắc giờ giữ nguyên như [thiết kế lịch uống](schedule-reminders.md).

## Luồng người dùng

```mermaid
flowchart LR
  MO[Mở hoặc quay lại app] --> DK{Đủ 4 điều kiện<br/>có thể trễ?}
  DK -->|Không| KHONG[Không đổi gì]
  DK -->|Có| THE[Hôm nay: thẻ Nhắc giờ có thể trễ<br/>Tôi: Đang bật · có thể trễ]
  THE -->|Cho phép nhắc đúng giờ| CD[Cài đặt Android:<br/>Báo thức và lời nhắc của WholeWell]
  CD -->|Quay lại| DK
  THE -->|Để sau| AN[Ẩn thẻ, hiện thông báo ngắn<br/>Dòng ở tab Tôi vẫn còn]
```

## Danh sách màn hình

| Màn / thành phần | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thẻ "Nhắc giờ có thể trễ" ở Hôm nay (mới) | Báo cho người đã bật nhắc giờ và xin quyền | Đủ 4 điều kiện, đang xem hôm nay | Cài đặt Android; ẩn thẻ |
| Hàng "Nhắc giờ" ở tab Tôi (đổi dòng phụ) | Chỗ xem lại sau khi đã ẩn thẻ | Tab Tôi | Màn Nhắc giờ (đã có thẻ và nút xin quyền) |

## Wireframe

### 1. Hôm nay

```
┌──────────────────────────────┐
│ ‹        Hôm nay, 5/12    🔔 │
├──────────────────────────────┤
│ (thẻ vượt giới hạn, nếu có)  │
│ ┌──────────────────────────┐ │
│ │ (⏰) Nhắc giờ có thể trễ │ │
│ │      Máy chưa cho        │ │
│ │      WholeWell nhắc đúng │ │
│ │      giờ. Khi app đã     │ │
│ │      đóng, thông báo có  │ │
│ │      thể trễ cả giờ.     │ │
│ │ Để sau  Cho phép nhắc    │ │
│ │               đúng giờ   │ │
│ └──────────────────────────┘ │
│ ┌──────────────────────────┐ │
│ │ (💊) Lần uống 07:00    › │ │
│ │      Sản phẩm A          │ │
│ │ [        Đã uống       ] │ │
│ └──────────────────────────┘ │
│ ...                          │
└──────────────────────────────┘
```

- Thẻ viền, cùng kiểu với thẻ nhắc sao lưu: biểu tượng đồng hồ, không dùng màu cảnh báo để không tranh chỗ với thẻ vượt giới hạn an toàn.
- Vị trí: ngay trên thẻ lần uống kế tiếp, dưới các thẻ cảnh báo và lưu ý.
- "Cho phép nhắc đúng giờ": mở trang "Báo thức và lời nhắc" của app trong cài đặt Android. Quay lại: đã cấp thì thẻ biến mất; chưa cấp thì thẻ còn. Không hiện thông báo xác nhận.
- "Để sau": thẻ ẩn hẳn, hiện thông báo ngắn ở đáy màn.
- Cỡ chữ lớn không đủ chỗ cho hai nút trên một hàng thì xếp dọc, canh phải.

### 2. Tab Tôi

```
 Nhắc nhở
┌──────────────────────────────┐
│ 🔔 Nhắc giờ                › │
│    Đang bật · có thể trễ     │
└──────────────────────────────┘
```

- Chạm hàng: mở màn Nhắc giờ như hiện nay.

## Trạng thái

| Thành phần | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ ở Hôm nay | Thiếu một điều kiện, đang đọc quyền (không nháy thẻ), xem ngày khác, đã bấm "Để sau": không có thẻ | Không có (mở cài đặt do Android làm) | Không đọc được quyền: không hiện thẻ | Chính là thẻ này |
| Hàng ở tab Tôi | "Chưa bật" hoặc "Đang bật" | Đang đọc quyền: "Đang bật" | Không đọc được quyền: "Đang bật" | "Đang bật · có thể trễ" |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ, tiêu đề | `Nhắc giờ có thể trễ` |
| Thẻ, nội dung | `Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ.` |
| Thẻ, nút phụ | `Để sau` |
| Thẻ, nút chính | `Cho phép nhắc đúng giờ` |
| Thông báo ngắn sau "Để sau" | `Đã ẩn. Cần thì vào Tôi, mục Nhắc giờ.` |
| Tab Tôi, dòng phụ | `Đang bật · có thể trễ` |

Không ghi tên công tắc trong cài đặt Android vì mỗi hãng đặt tên một kiểu; nút mở thẳng đúng trang.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ thường ngày, không viết tắt chuẩn
- [x] Không liên quan số calo
- [x] Tối đa 3 lần chạm: xin quyền 1 chạm trong app, 1 chạm trong cài đặt
- [x] Cỡ chữ 200% (nút xếp dọc), vùng chạm 48 dp, tương phản AA theo chủ đề app
- [x] Không quảng cáo ở màn cảnh báo (MVP không có quảng cáo)
- [x] Không nêu tên sản phẩm hay chất
