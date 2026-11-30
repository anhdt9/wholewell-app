# Thiết kế UX: Thao tác khi xem ngày khác hôm nay

Trạng thái: Nháp
Đặc tả: [docs/specs/past-day-actions.md](../specs/past-day-actions.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Hôm nay] -- "‹ Ngày trước" --> B[Ngày cũ]
  B -- "nút Sửa" --> C[Bảng Ghi cho ngày cũ]
  B -- "nhấn giữ ›" --> A
  B -- "chạm tiêu đề Hôm nay" --> A
  B -- "› Ngày sau" --> B2[Ngày kế tiếp]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Tab Hôm nay | Xem ngày cũ: thẻ Nước uống bỏ mũi tên và không chạm được; nút nổi thành "Sửa" |
| Tab Nhật ký | Xem ngày cũ: nút nổi thành "Sửa" |
| Thanh chọn ngày (cả hai tab) | Nhấn giữ › để về hôm nay |

## Wireframe

### Tab Hôm nay, đang xem ngày cũ

```
┌────────────────────────────────────────┐
│ Hôm nay            ( ‹   28/11/2026  › )│  ← nhấn giữ › : về hôm nay
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ (💧)  Nước uống                     │ │  ← không mũi tên, không chạm được
│ │       Đã uống 1.350 ml              │ │
│ └────────────────────────────────────┘ │
│  …                                     │
│                          ┌──────────┐  │
│                          │ ✎  Sửa   │  │  ← nút nổi (icon bút)
│                          └──────────┘  │
└────────────────────────────────────────┘
```

### Tab Hôm nay, đang xem hôm nay (như hiện nay)

```
│ │ (💧)  Nước uống                  ›  │ │  ← chạm mở màn Ghi nước
│                          ┌──────────┐  │
│                          │ +  Ghi   │  │
│                          └──────────┘  │
```

- Nút nổi "Sửa" và "Ghi" làm cùng một việc: mở bảng Ghi 4 ô cho ngày đang xem. Bảng giữ tiêu đề "Ghi cho {ngày}". Muốn thêm nước cho ngày cũ thì vào Sửa rồi chọn Nước.
- Nút nổi đổi kiểu chuyển ngay, không có hiệu ứng riêng, giống chữ ngày trên thanh.
- Nhấn giữ › khi đang xem ngày cũ: rung vừa, về hôm nay. Chữ ngày đổi thành "Hôm nay, 1/12" (đậm), nút nổi thành "Ghi".
- Đang xem hôm nay, mũi tên › mờ và tắt, nhấn giữ không làm gì.
- Nút › không còn hiện bong bóng "Ngày sau" khi nhấn giữ, vì nhấn giữ giờ là thao tác về hôm nay. Trình đọc màn hình vẫn đọc "Ngày sau", kèm gợi ý "nhấn giữ: Về ngày hôm nay".

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tab Hôm nay, ngày cũ | Thẻ nước: "Chưa ghi nước" (như hiện nay), không mũi tên | — | — | Không có thẻ vượt giới hạn (như hiện nay) |
| Tab Nhật ký, ngày cũ | Như hiện nay, nút nổi "Sửa" | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút nổi, ngày cũ | Sửa (icon bút `pencil`) |
| Nút nổi, hôm nay | Ghi (icon `plus`, như cũ) |
| Gợi ý trợ năng của › | Về ngày hôm nay |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không đụng tới)
- [x] Tối đa 3 lần chạm cho thao tác chính: về hôm nay chỉ cần 1 lần nhấn giữ hoặc 1 lần chạm tiêu đề
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA: nút › giữ vùng chạm 40×44 như cũ, nút nổi giữ cỡ
- [x] Không quảng cáo ở màn cảnh báo
