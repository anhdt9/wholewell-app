# Thiết kế UX: Cỡ chữ riêng của app

Trạng thái: Nháp
Đặc tả: [docs/specs/co-chu-rieng.md](../specs/co-chu-rieng.md)

## Luồng người dùng

```mermaid
flowchart LR
  A["Tôi → Cỡ chữ"] --> B["Bảng Cỡ chữ: kéo thanh, chữ mẫu đổi theo"]
  B -->|Lưu| C["Cả app đổi cỡ ngay"]
  B -->|Đóng, vuốt xuống| D["Giữ cỡ cũ"]
```

Ba thao tác: mở dòng, kéo, Lưu.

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
│    Theo máy                            │  ← đã chọn riêng: "115%"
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
│ Theo cỡ chữ của máy             [ ○ ]  │
│ Chỉ đổi trong app. Thông báo và widget │
│ vẫn theo máy.                          │
│ ┌────────────────────────────────────┐ │
│ │               Lưu                  │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- **Thanh trượt:** số nấc và giá trị giống thanh cỡ chữ trong Cài đặt của máy. Kéo hoặc chạm vào nấc.
- **Chữ mẫu:** đổi theo nấc khi đang kéo. Ô mẫu chừa sẵn chỗ cho mức lớn nhất nên thanh trượt không nhảy dưới ngón tay. Phần còn lại của bảng giữ cỡ cũ tới khi Lưu.
- **"Theo cỡ chữ của máy":** bật sẵn khi chưa chọn mức riêng. Khi bật, thanh trượt chỉ vào mức của máy. Kéo thanh thì công tắc tự tắt; bật lại thì thanh về mức của máy.
- **Lưu:** đóng bảng, cả app đổi cỡ ngay, không khởi động lại. Đóng mà chưa Lưu thì không đổi gì.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Dòng "Cỡ chữ" | Chưa chọn: "Theo máy" | – | – | Không có |
| Bảng | Như "Theo máy" | Nút Lưu quay vòng, các phần khác không mờ | Lưu lỗi: hộp thoại "Chưa lưu được" như các bảng khác, bảng giữ nguyên | Không có |

- Mức đã lưu không có trên máy này (vd. chuyển từ máy khác): dòng và bảng ghi đúng mức đang dùng, thanh trượt đứng ở nấc gần nhất.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng ở Tôi | Cỡ chữ |
| Dòng phụ | Theo máy / {n}% |
| Tiêu đề bảng | Cỡ chữ |
| Chữ mẫu | Magie · 220/420 mg · Từ bổ sung và món ăn hôm nay |
| Công tắc | Theo cỡ chữ của máy |
| Dòng giải thích | Chỉ đổi trong app. Thông báo và widget vẫn theo máy. |
| Nút | Lưu |
| Trình đọc màn hình, thanh trượt | Cỡ chữ, {n} phần trăm |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng: chữ mẫu không có calo
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: bảng cuộn được, nút Lưu luôn thấy
- [x] Không quảng cáo ở màn cảnh báo
