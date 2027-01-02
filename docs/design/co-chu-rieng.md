# Thiết kế UX: Cỡ chữ riêng của app

Trạng thái: Đã duyệt (chủ dự án, 02/01/2027, kèm hai sửa: chỉ một thanh, kéo là đổi luôn)
Đặc tả: [docs/specs/co-chu-rieng.md](../specs/co-chu-rieng.md)

## Luồng người dùng

```mermaid
flowchart LR
  A["Tôi → Cỡ chữ"] --> B["Bảng Cỡ chữ: kéo thanh, chữ mẫu đổi theo"]
  B -->|Thả tay| C["Cả app đổi cỡ ngay, nhớ luôn"]
```

Hai thao tác: mở dòng, kéo.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tôi, dòng "Cỡ chữ" | Thấy cỡ đang dùng | Tab Tôi | Bảng Cỡ chữ |
| Bảng "Cỡ chữ" | Chọn mức, xem thử | Dòng trên | Tôi |

## Wireframe

### Tab Tôi

```
│ ▣  Hiển thị                        ›   │
│    Hiện số calo                        │
│ ▣  Giao diện            [◐] [☀] [☾]   │
│ ▣  Cỡ chữ                          ›   │
│    100%                                │  ← mức app đang dùng
```

- Ngay dưới "Giao diện", cùng kiểu dòng với các mục khác.

### Bảng "Cỡ chữ"

```
┌────────────────────────────────────────┐
│ Cỡ chữ                             ✕   │
│ ┌────────────────────────────────────┐ │
│ │ Magie              220/420 mg      │ │  ← chữ mẫu, đổi ngay khi kéo
│ │ Từ bổ sung và món ăn hôm nay       │ │
│ └────────────────────────────────────┘ │
│                 115%                   │
│  A  ●──●──●──◉──●──●──●──●  A          │  ← mỗi nấc là một mức của máy
│                                        │
│ Chỉ đổi trong app. Thông báo và widget │
│ vẫn theo máy.                          │
└────────────────────────────────────────┘
```

- **Thanh trượt:** số nấc và giá trị giống thanh cỡ chữ trong Cài đặt của máy. Kéo hoặc chạm vào nấc.
- **Chữ mẫu:** đổi theo nấc khi đang kéo. Ô mẫu chừa sẵn chỗ cho mức lớn nhất nên thanh trượt không nhảy dưới ngón tay. Phần còn lại của bảng giữ cỡ lúc mở, nên thanh đứng yên khi chỉnh nhiều lần.
- **Chỉ một thanh, không có công tắc "Theo cỡ chữ của máy"** (chủ dự án yêu cầu 02/01/2027). Chưa kéo lần nào thì app dùng cỡ của máy như trước nay và thanh đứng ở mức đó; Kéo rồi thì app giữ mức đã chọn, không đổi theo máy nữa.
- **Không có nút Lưu** (chủ dự án yêu cầu 02/01/2027): thả tay là cả app đổi cỡ và nhớ luôn, không khởi động lại. Muốn về như cũ thì kéo lại.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Dòng "Cỡ chữ" | Chưa chọn: mức của máy | – | – | Không có |
| Bảng | Chưa chọn: thanh đứng ở mức của máy | – | Ghi lỗi: hộp thoại "Chưa lưu được" như các bảng khác, thanh về mức cũ | Không có |

- Mức đã lưu không có trên máy này (vd. chuyển từ máy khác): dòng và bảng ghi đúng mức đang dùng, thanh trượt đứng ở nấc gần nhất.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng ở Tôi | Cỡ chữ |
| Dòng phụ | {n}% |
| Tiêu đề bảng | Cỡ chữ |
| Chữ mẫu | Magie · 220/420 mg · Từ bổ sung và món ăn hôm nay |
| Dòng giải thích | Chỉ đổi trong app. Thông báo và widget vẫn theo máy. |
| Trình đọc màn hình, thanh trượt | Cỡ chữ, {n} phần trăm |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng: chữ mẫu không có calo
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: bảng cuộn được
- [x] Không quảng cáo ở màn cảnh báo
