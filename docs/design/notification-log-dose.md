# Thiết kế UX: "Đã uống" trên thông báo ghi ngay, không mở app

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/notification-log-dose.md](../specs/notification-log-dose.md)

> **Đổi 11/12/2026 (chủ dự án quyết):** bỏ công tắc "Hiện tên sản phẩm trên thông báo". Thông báo nhắc uống bổ sung luôn kèm tên sản phẩm (không tên chất, không liều lượng), thông báo "Có sản phẩm sắp hết" luôn nêu tên và số còn lại. Giá trị cũ của công tắc (`reminder_show_details`) vẫn lưu trong CSDL và bản sao lưu nhưng app không đọc nữa. Phần dưới giữ để tra lịch sử.

Thay đường "Đã uống" → bảng "Đến giờ uống" trong [thiết kế lịch uống](schedule-reminders.md), và bỏ chữ "WholeWell" bị lặp trên thông báo (chủ dự án góp ý 04/12/2026). Thêm thông báo xác nhận sau khi ghi (chủ dự án duyệt 05/12/2026). Không thêm màn trong app; chữ trong app chỉ đổi dòng ví dụ ở màn Nhắc giờ.

## Luồng người dùng

```mermaid
flowchart LR
  TB[Thông báo nhắc giờ] -->|Đã uống| KHOA{Máy đang khóa?}
  KHOA -->|Có| MK[Mở khóa máy] --> DG
  KHOA -->|Không| DG[Thông báo: Đang ghi lần uống]
  DG --> KQ{Kết quả}
  KQ -->|Đã ghi| XN[Thông báo đóng ngay, Toast: Đã đánh dấu đã uống]
  KQ -->|Đã đánh dấu từ trước| DONG
  KQ -->|Đã ghi, có chất mới vượt giới hạn| UL[Thông báo: Có thông tin mới cần xem]
  KQ -->|Có hộp đã hết hạn| HH[Thông báo: Chưa ghi vì hộp hết hạn]
  KQ -->|Lỗi hoặc quá 8 giây| LOI[Thông báo: Chưa ghi được]
  HH -->|Chạm| BANG[App: bảng Đến giờ uống]
  LOI -->|Chạm| BANG
  TB -->|Chạm thân hoặc Mở app| LU[App: Lần uống hôm nay]
```

## Danh sách màn hình

| Màn / thông báo | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thông báo nhắc giờ (đổi chữ và nút) | Ghi bằng một chạm | Chuông nhắc | Thông báo "Đang ghi"; "Lần uống hôm nay" |
| Thông báo "Đang ghi" (mới) | Báo đã nhận lệnh, không bấm được hai lần | Nút "Đã uống" | "Đã ghi", đóng, hoặc thông báo "Chưa ghi" |
| Toast "Đã đánh dấu đã uống" (đổi 07/12/2026, thay thông báo "Đã ghi" tự mất sau 5 giây) | Cho biết lần uống đã được ghi | Thông báo "Đang ghi" | Tự mất sau vài giây; thông báo nhắc đã đóng |
| Thông báo "Chưa ghi" (mới, hai nội dung) | Không để lần uống mất âm thầm | Thông báo "Đang ghi" | Bảng "Đến giờ uống" |
| Thông báo "Có thông tin mới cần xem" (đổi chữ) | Có chất mới vượt giới hạn an toàn | Sau khi ghi | Cảnh báo hôm nay |
| Bảng "Đến giờ uống" (giữ nguyên) | Chọn loại và giờ rồi ghi | Thông báo "Chưa ghi"; nút "Đã uống" trên Android 9 tới 11 | Hỏi trừ hộp hết hạn, Bảng cảnh báo |

## Wireframe

Dòng trên cùng của mỗi thông báo (tên app, giờ thông báo tới) do Android tự thêm, nên tiêu đề của app không lặp "WholeWell".

### 1. Thông báo nhắc giờ

```
 Một loại, đang ẩn tên            Hai loại cùng giờ, đang ẩn tên
┌──────────────────────────┐    ┌──────────────────────────┐
│ WholeWell  21:15         │    │ WholeWell  07:00         │
│ Đến giờ uống · 21:15     │    │ Đến giờ uống · 07:00     │
│                          │    │ 2 loại                   │
│ Đã uống         Mở app   │    │ Đã uống cả 2     Mở app  │
└──────────────────────────┘    └──────────────────────────┘

 Đang hiện tên sản phẩm
┌──────────────────────────┐
│ WholeWell  07:00         │
│ Đến giờ uống · 07:00     │
│ Sản phẩm A, Sản phẩm B   │
│ Đã uống cả 2     Mở app  │
└──────────────────────────┘
```

- Dưới tiêu đề: đang ẩn tên thì một loại không có dòng nào, từ hai loại ghi "{n} loại"; đang hiện tên thì là tên sản phẩm, cách nhau dấu phẩy.
- **"Đã uống" / "Đã uống cả {n}"** (Android 12 trở lên): ghi các lần chưa đánh dấu của thông báo đó, giờ uống là lúc bấm; app không mở. Máy đang khóa thì Android đòi mở khóa trước. {n} là số loại lúc thông báo hiện; đã đánh dấu bớt trong app thì chỉ ghi phần còn lại.
- **Chạm thân thông báo hoặc "Mở app":** mở "Lần uống hôm nay" như hiện nay. Chỉ uống một trong hai loại thì bấm "Đã uống" ở dòng của loại đó.
- **Android 9 tới 11:** nút luôn là "Đã uống", mở app và bảng "Đến giờ uống" như hiện nay.

### 2. Ngay sau khi bấm

```
┌──────────────────────────┐
│ WholeWell  21:15         │    ghi xong
│ Đến giờ uống · 21:15     │ ─────────────▶  thông báo "Đã ghi"
│ Đang ghi lần uống…       │
└──────────────────────────┘

 Đã ghi, một loại                 Đã ghi hai loại
┌──────────────────────────┐    ┌──────────────────────────┐
│ WholeWell  21:16         │    │ WholeWell  07:02         │
│ Đã ghi lần uống lúc 21:16│    │ Đã ghi 2 loại lúc 07:02  │
└──────────────────────────┘    └──────────────────────────┘
```

- Đổi ngay lúc bấm, bỏ hai nút, không kêu lại. Ghi xong thì đổi thành "Đã ghi": giờ là giờ uống đã ghi (lúc bấm), không nêu tên sản phẩm, không kêu, không nút, tự mất sau 5 giây; chạm thì mở "Lần uống hôm nay". Số loại là số lần vừa ghi (đã đánh dấu bớt trong app thì ít hơn trên nút). Đã đánh dấu hết từ trước thì chỉ đóng. Bấm nhầm: vuốt xóa lần đó trong Nhật ký (kho được trả lại).
- Bước này giữ cho thông báo còn đó khi app đã tắt và phần ghi cần ít lâu để khởi động. Nếu máy dừng app giữa chừng, thông báo ở lại; chạm vào thì mở app như chạm thân thông báo nhắc.
- App đang mở sẵn: màn đang xem tự cập nhật, không bật thêm bảng.

### 3. Chưa ghi

```
 Lỗi, hoặc quá 8 giây             Cần chọn cách trừ kho
┌──────────────────────────┐    ┌──────────────────────────┐
│ WholeWell  21:15         │    │ WholeWell  21:15         │
│ Đến giờ uống · 21:15     │    │ Đến giờ uống · 21:15     │
│ Chưa ghi được lần uống.  │    │ Chưa ghi vì có hộp đã    │
│ Chạm để ghi trong app.   │    │ hết hạn. Chạm để chọn    │
│                          │    │ cách ghi.                │
└──────────────────────────┘    └──────────────────────────┘
```

- Không ghi loại nào của thông báo đó. Có chuông và hiện nổi như thông báo nhắc.
- Chạm: mở app và bảng "Đến giờ uống" của đúng giờ, đúng ngày đó. Với hộp hết hạn, "Ghi đã chọn" hỏi "Trừ vào hộp đã hết hạn?" như hiện nay.
- Không tự mất sau 2 giờ như thông báo nhắc, vì lần uống chưa được ghi. Mất khi chạm hoặc vuốt bỏ, khi các lần đó đã được đánh dấu trong app, hoặc khi lần nhắc kế tiếp cùng giờ thay vào.

### 4. Có chất mới vượt giới hạn

```
┌──────────────────────────┐
│ WholeWell  21:15         │
│ Có thông tin mới cần xem │
│ Đã ghi lần uống.         │
└──────────────────────────┘
```

- Hiện nay thông báo này lặp "WholeWell" ba lần. Chạm vào vẫn mở cảnh báo hôm nay như cũ.
- Ghi từ nút trên thông báo thì có dòng "Đã ghi lần uống." và không có thông báo "Đã ghi" riêng. Ghi trong app (bảng "Đến giờ uống") thì chỉ có tiêu đề như cũ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thông báo sau khi bấm "Đã uống" | Đã đánh dấu từ trước: đóng, không ghi thêm | "Đang ghi lần uống…" | "Chưa ghi được…" hoặc "Chưa ghi vì có hộp đã hết hạn…" | Đã ghi và có chất mới vượt giới hạn: "Có thông tin mới cần xem" |

Ghi xong: thông báo nhắc đóng ngay và hiện Toast "Đã đánh dấu đã uống" (chủ dự án 07/12/2026, thay thông báo "Đã ghi…" tự mất sau 5 giây). Hết kho vẫn ghi và báo đã ghi, như ghi trong app.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề mọi thông báo của giờ nhắc | `Đến giờ uống · {giờ}` |
| Dòng dưới tiêu đề, đang ẩn tên | Một loại: không có · Từ hai loại: `{n} loại` |
| Dòng dưới tiêu đề, đang hiện tên | `{tên}, {tên}` |
| Nút trên thông báo, một loại | `Đã uống` · `Mở app` |
| Nút trên thông báo, từ hai loại cùng giờ (Android 12 trở lên) | `Đã uống cả {n}` · `Mở app` |
| Đang ghi | `Đang ghi lần uống…` |
| Toast khi đã ghi, một loại | `Đã đánh dấu đã uống` |
| Toast khi đã ghi, từ hai loại | `Đã đánh dấu đã uống {n} loại` |
| Ghi lỗi | `Chưa ghi được lần uống. Chạm để ghi trong app.` |
| Hộp hết hạn | `Chưa ghi vì có hộp đã hết hạn. Chạm để chọn cách ghi.` |
| Vượt giới hạn (tiêu đề) | `Có thông tin mới cần xem` |
| Vượt giới hạn, dòng dưới khi ghi từ nút trên thông báo | `Đã ghi lần uống.` |
| Màn Nhắc giờ, ví dụ dưới công tắc hiện tên (đổi) | `Ví dụ: "Vitamin C 500 mg" dưới tiêu đề "Đến giờ uống".` |
| Màn Nhắc giờ, mô tả (giữ nguyên) | `Bấm "Đã uống" cần mở khóa máy trước khi ghi.` |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (1 chạm; máy khóa thì thêm bước mở khóa)
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (thông báo hệ thống; câu dài dùng kiểu mở rộng để không bị cắt)
- [x] Không quảng cáo ở màn cảnh báo (MVP không có quảng cáo)
- [x] Màn hình khóa chỉ có nội dung chung khi đang ẩn tên; thông báo "Đang ghi", "Đã ghi", "Chưa ghi", "Có thông tin mới" không bao giờ nêu tên sản phẩm hay chất
