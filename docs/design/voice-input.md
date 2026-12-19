# Thiết kế UX: Nhập bằng giọng nói (trên máy)

Trạng thái: Đã duyệt (chủ dự án gộp PR #307 ngày 18/12/2026; đổi vị trí nút micro duyệt 19/12/2026)
Đặc tả: [docs/specs/voice-input.md](../specs/voice-input.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi món] -->|nút micro| P{Có quyền micro?}
  P -->|hỏi, từ chối| D[Thông báo: Chưa có quyền micro]
  P -->|có| L[Bảng Đang nghe]
  L -->|chữ cuối| S[Màn tìm mở, ô tìm có chữ đã nghe, kết quả như khi gõ]
  L -->|Xong| S
  L -->|không nghe ra chữ| N[Thông báo: Không nghe rõ]
  L -->|Hủy / kéo xuống| A
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Ghi món | Nút micro nằm trong ô tìm, ở mép phải (chỉ khi máy nhận được tiếng Việt trên máy) |
| Bảng Đang nghe (mới) | Chữ tạm khi đang nghe, nút Xong, Hủy |

## Wireframe

### Ghi món

```
┌────────────────────────────────┐
│ ←  Ghi món                     │
├────────────────────────────────┤
│ (Sáng) (Trưa) (Tối) (Phụ)      │
│ ┌────────────────────────────┐ │
│ │ 🔍 Tìm món              🎙 │ │  ← nút micro trong ô, vùng chạm 48 dp, "Nói tên món"
│ └────────────────────────────┘ │
│ Gần đây                        │
│ …                              │
└────────────────────────────────┘
```

- Máy dưới Android 13, không có bộ nhận dạng trên máy, hay chưa cài gói tiếng Việt: **không có nút**, ô tìm như cũ. App không nhắc tải gói.
- Đổi 19/12/2026 (chủ dự án đề xuất): nút micro vào trong ô tìm, ở mép phải, cùng màu chữ phụ với kính lúp, để ô tìm rộng hết hàng và cân hai bên. Chữ gợi ý và chữ đã tìm không chạy dưới nút. Màn tìm toàn màn hình (←, ô gõ, ✕) không đổi.
- Trình đọc màn hình vẫn đọc hai mục riêng: ô "Tìm món" rồi nút "Nói tên món". Chạm vào micro chỉ mở bảng Đang nghe, không mở màn tìm.

### Bảng Đang nghe

```
┌────────────────────────────────┐
│ Đang nghe                      │
│                                │
│ 🎙  Nói tên món, ví dụ         │  ← chưa nghe ra chữ
│     “phở bò”.                  │
│                                │
│ 🎙  phở bò                     │  ← chữ tạm, cỡ tiêu đề
│                                │
│ [            Xong            ] │
│              Hủy               │
└────────────────────────────────┘
```

- Mở ngay khi bắt đầu nghe (sau bước hỏi quyền nếu có). Chữ tạm đọc cho trình đọc màn hình (vùng tự đọc).
- **Xong:** thôi nghe, dùng chữ đã nghe được. **Hủy** hay kéo bảng xuống: thôi nghe, không điền gì, không báo gì.
- Có chữ cuối: bảng tự đóng, màn tìm mở với chữ đó trong ô, kết quả hiện như khi gõ; người dùng sửa chữ được.

## Nội dung chữ

| Chỗ | Chữ |
|---|---|
| Nút | Nói tên món (chú thích, trình đọc màn hình) |
| Tiêu đề bảng | Đang nghe |
| Chưa nghe ra chữ | Nói tên món, ví dụ “phở bò”. |
| Nút bảng | Xong · Hủy |
| Không nghe ra chữ | Không nghe rõ. Thử lại hoặc gõ tên món. |
| Bộ nhận dạng báo lỗi | Chưa nghe được. Thử lại hoặc gõ tên món. |
| Từ chối quyền micro | Chưa có quyền micro. Bạn vẫn gõ tên món được. |

## Trạng thái

- **Đang tải:** chưa biết máy có tiếng Việt hay không thì chưa có nút (không chừa chỗ, nút hiện sau khi biết).
- **Lỗi:** như bảng chữ trên; ô tìm giữ nguyên chữ cũ.
- **Chữ 200%, màn 320 dp:** chữ gợi ý trong ô rút gọn, nút micro trong ô giữ vùng chạm 48 dp.
