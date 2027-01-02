# Thiết kế UX: Cỡ chữ riêng của app

Trạng thái: Đã duyệt (chủ dự án, 02/01/2027, kèm ba sửa: chỉ một thanh, kéo là đổi luôn, thanh nằm ngay ở dòng "Cỡ chữ")
Đặc tả: [docs/specs/co-chu-rieng.md](../specs/co-chu-rieng.md)

## Luồng người dùng

```mermaid
flowchart LR
  A["Tôi, dòng Cỡ chữ: kéo thanh"] -->|Thả tay| B["Cả app đổi cỡ ngay, nhớ luôn"]
```

Một thao tác: kéo.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tôi, dòng "Cỡ chữ" | Thấy cỡ đang dùng, chọn mức | Tab Tôi | – |

## Wireframe

### Tab Tôi

```
│ ▣  Hiển thị                        ›   │
│    Hiện số calo                        │
│ ▣  Giao diện            [◐] [☀] [☾]   │
│ ▣  Cỡ chữ  ●──◉──●──●──●──●──●  100%   │  ← mỗi nấc là một mức của máy; số % đổi theo khi kéo
```

- Ngay dưới "Giao diện", chỉnh tại chỗ như "Giao diện", không mở bảng (chủ dự án yêu cầu 02/01/2027, thay bảng có chữ mẫu).
- **Một hàng, cao bằng dòng "Giao diện"** (chủ dự án yêu cầu 02/01/2027): tên, thanh, số % sát mép phải. Màn hẹp mà chữ rất lớn làm các nấc sát nhau quá thì thanh xuống hàng dưới, như nút chọn của "Giao diện".
- **Thanh trượt:** số nấc và giá trị giống thanh cỡ chữ trong Cài đặt của máy. Kéo hoặc chạm vào nấc.
- **Thanh đứng yên dưới ngón tay** khi cả trang đổi cỡ: trang tự cuộn bù phần các dòng phía trên cao lên hay thấp đi, nên chỉnh tiếp được ngay. Trang đã ở đầu hay cuối, không còn chỗ cuộn, thì thanh xê dịch phần còn thiếu.
- **Đặt tay lên thanh rồi cuộn trang** thì không đổi cỡ chữ.
- **Chỉ một thanh, không có công tắc "Theo cỡ chữ của máy"** (chủ dự án yêu cầu 02/01/2027). Chưa kéo lần nào thì app dùng cỡ của máy như trước nay và thanh đứng ở mức đó; kéo rồi thì app giữ mức đã chọn, không đổi theo máy nữa. Thông báo và widget luôn theo máy.
- **Không có nút Lưu** (chủ dự án yêu cầu 02/01/2027): thả tay là cả app đổi cỡ và nhớ luôn, không khởi động lại. Muốn về như cũ thì kéo lại.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Dòng "Cỡ chữ" | Chưa chọn: thanh đứng ở mức của máy | – | Ghi lỗi: báo "Chưa lưu được" như dòng Giao diện, thanh về mức cũ | Không có |

- Mức đã lưu không có trên máy này (vd. chuyển từ máy khác): dòng ghi đúng mức đang dùng, thanh trượt đứng ở nấc gần nhất.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng ở Tôi | Cỡ chữ |
| Đuôi dòng | {n}% |
| Trình đọc màn hình, thanh trượt | Cỡ chữ, {n} phần trăm |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng: không có số calo
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
