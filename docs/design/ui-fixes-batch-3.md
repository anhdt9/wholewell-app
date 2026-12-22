# Thiết kế UX: Đợt sửa lỗi 3 (quyền của máy, trình đọc màn hình)

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/ui-fixes-batch-3.md](../specs/ui-fixes-batch-3.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Tôi: Nhắc giờ · Đang bật · chưa có quyền thông báo] --> N[Nhắc giờ: thẻ Chưa có quyền gửi thông báo + Mở cài đặt]
  N -- Mở cài đặt --> S[Cài đặt Android]
  S -- quay lại app --> T2[Tôi: Nhắc giờ · Đang bật]
  M[Ghi món: bấm micro] -- từ chối --> K[Thông báo ngắn + nút Mở cài đặt]
  K -- Mở cài đặt --> S2[Thông tin app trong Cài đặt]
```

## Danh sách màn hình

| Màn | Mục | Thay đổi |
|---|---|---|
| Tôi | A | Dòng phụ của "Nhắc giờ" có thêm trạng thái thiếu quyền |
| Ghi món | B | Thông báo ngắn khi từ chối micro có nút "Mở cài đặt" |
| Lần uống hôm nay, Lần uống chưa đánh dấu, Giờ uống nước | C | Chỉ đổi nhãn đọc của nút |
| Hôm nay, mục Vi chất | D | Trình đọc màn hình bỏ qua chú giải màu |

## Wireframe

### A. Tôi, nhóm Nhắc giờ

```
│ NHẮC GIỜ                                   │
│ ┌────────────────────────────────────────┐ │
│ │ 🔔 Nhắc giờ                          › │ │
│ │    Đang bật · chưa có quyền thông báo  │ │  ← mới
│ ├────────────────────────────────────────┤ │
│ │ 👁 Hiển thị                          › │ │
```

- Bốn trạng thái của dòng phụ: "Chưa bật" · "Đang bật · chưa có quyền thông báo" · "Đang bật · có thể trễ" · "Đang bật".
- Chữ cùng kiểu với các dòng phụ khác, không tô màu cảnh báo. Thẻ cảnh báo và nút "Mở cài đặt" ở màn Nhắc giờ (đã có).
- Quay lại app sau khi cấp quyền thì dòng tự đổi, không cần mở lại tab.

### B. Ghi món, từ chối micro

```
│ [🔍 Tìm món             🎤 ]               │
│ ...                                        │
│┌──────────────────────────────────────────┐│
││ Chưa có quyền micro. Bạn vẫn  MỞ CÀI ĐẶT ││  ← nút mới
││ gõ tên món được.                         ││
│└──────────────────────────────────────────┘│
```

- Thông báo ngắn ở đáy như hiện nay, thêm nút "Mở cài đặt" bên phải. Bấm thì mở trang thông tin của app trong Cài đặt Android (người dùng vào Quyền → Micro).
- Hiện ở mọi lần từ chối. Thời gian hiện như thông báo có nút khác của app.

### C. Lần uống hôm nay (nhìn không đổi)

```
│ 08:00                                      │
│ Major Calcitrate                           │
│ [ Đã uống ]  [ Bỏ qua ]                    │
```

Trình đọc màn hình đọc:

| Nút | Trước | Sau |
|---|---|---|
| Đã uống | "Đã uống, nút" | "Đã uống, Major Calcitrate, 08:00, nút" |
| Bỏ qua | "Bỏ qua, nút" | "Bỏ qua, Major Calcitrate, 08:00, nút" |
| Lần uống không giờ cố định | "Bỏ qua, nút" | "Bỏ qua, Major Calcitrate, nút" |
| Giờ uống nước | "Bỏ qua, nút" | "Bỏ qua, 200 ml, 10:00, nút" |

### D. Hôm nay, mục Vi chất (nhìn không đổi)

Thứ tự đọc:

| Trước | Sau |
|---|---|
| Thực phẩm, Bổ sung → Vi chất → Hôm nay → 7 ngày → Tất cả… | Vi chất → Hôm nay → 7 ngày → Tất cả… → Magie, 120/420 mg · 29%… |

- Chú giải "● Thực phẩm ● Bổ sung" vẫn hiện như cũ, trình đọc màn hình không đọc (chỉ nói màu).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tôi (A) | Chưa bật nhắc giờ: "Chưa bật" | Đang đọc quyền: giữ dòng cũ | Đọc quyền lỗi: giữ dòng cũ | Thiếu quyền: "Đang bật · chưa có quyền thông báo" |
| Ghi món (B) | — | — | Không mở được Cài đặt: không làm gì thêm | — |
| Danh sách lần uống (C) | Như hiện nay | Nút đang ghi: vòng quay đọc cùng nhãn | Như hiện nay | — |
| Vi chất (D) | Như hiện nay | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tôi, dòng phụ Nhắc giờ khi thiếu quyền | Đang bật · chưa có quyền thông báo |
| Ghi món, nút trong thông báo ngắn | Mở cài đặt (chuỗi đã có) |
| Nhãn đọc nút trên dòng (có giờ) | {chữ nút}, {tên dòng}, {giờ} |
| Nhãn đọc nút trên dòng (không giờ) | {chữ nút}, {tên dòng} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có số calo mới)
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (không đổi bố cục; dòng phụ dài hơn xuống dòng như các dòng khác)
- [x] Không quảng cáo ở màn cảnh báo
