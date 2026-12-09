# Thiết kế UX: Gợi ý tên hãng khi nhập tên sản phẩm

Trạng thái: Đã duyệt (chủ dự án 09/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/brand-suggest.md](../specs/brand-suggest.md) (đã duyệt 09/12/2026)

## Luồng người dùng

```mermaid
flowchart LR
  A[Sản phẩm mới: ô Tên sản phẩm] -->|gõ ≥ 2 ký tự| B{Có hãng khớp?}
  B -->|không| A
  B -->|có| C[Danh sách hãng dưới ô]
  C -->|chạm một hãng| D["Ô = '{hãng} ', con trỏ cuối"]
  D -->|gõ tiếp tên| E[Lưu như hiện nay]
  C -->|gõ tiếp / chạm ra ngoài / Back| A
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Sản phẩm mới / Sửa thông tin sản phẩm (`ProductInfoScreen`) | Thêm danh sách gợi ý dưới ô "Tên sản phẩm" | Thêm sản phẩm → chụp nhãn hoặc nhập tay; Chi tiết sản phẩm → Sửa | Như hiện nay |

Không thêm màn mới.

## Wireframe

### Đang gõ, có hãng khớp (360 dp)

```
┌──────────────────────────────────┐
│ ✕  Sản phẩm mới            Lưu   │
├──────────────────────────────────┤
│ ┌ Tên sản phẩm ────────────────┐ │
│ │ SPORTS▏                      │ │
│ └──────────────────────────────┘ │
│ ╭──────────────────────────────╮ │
│ │ **Sports** Research          │ │  ← phần đã gõ đậm
│ │ **Sports**Research           │ │
│ │ **Sports** Pro Resolve       │ │
│ │ Tên hãng từ thư viện DSLD    │ │  ← chữ nhỏ, màu phụ, không chạm được
│ ╰──────────────────────────────╯ │
│ ┌ Mã vạch (tùy chọn) ──────────┐ │  ← các ô dưới bị danh sách che tạm
```

- **Danh sách:** thả ngay dưới ô, cùng bề ngang với ô, nền `surfaceContainer`, bo 12 dp, bóng mức 2.
  - Tối đa 6 dòng; mỗi dòng cao 48 dp, chạm được.
  - Phần khớp với chữ đã gõ in đậm (500); phần còn lại chữ thường (400).
  - Dòng cuối "Tên hãng từ thư viện DSLD": `bodySmall`, màu `onSurfaceVariant`, không chạm được. Dòng này cho biết nguồn, không phải quảng cáo.
- **Chạm một hãng:** ô thành "Sports Research " (có dấu cách cuối), con trỏ ở cuối; danh sách đóng; bàn phím vẫn mở để gõ tiếp.
- **Đóng danh sách không chọn:** chạm ra ngoài, nhấn Back (Back đầu tiên chỉ đóng danh sách, không đóng màn), hoặc gõ tới khi không còn hãng khớp.
- **Danh sách che tạm các ô bên dưới** (Mã vạch, Đơn vị đếm). Đóng danh sách thì các ô hiện lại. Không đẩy các ô xuống, để bố cục không nhảy khi gõ.

### Đã chọn hãng, đang gõ tên

```
│ ┌ Tên sản phẩm ────────────────┐ │
│ │ Sports Research Creatine▏    │ │
│ └──────────────────────────────┘ │
│ ┌ Mã vạch (tùy chọn) ──────────┐ │  ← không có danh sách
```

Đầu tên đã trùng một hãng thì không xổ lại, kể cả khi người dùng tự gõ đủ tên hãng.

### Chữ lớn (130%, 200%)

- Mỗi dòng gợi ý cao ít nhất 48 dp; tên hãng dài thì xuống dòng, không cắt. **Điều chỉnh khi làm (10/12/2026):** không giới hạn 2 dòng chữ, vì ở chữ 200% trên 360 dp tên dài nhất (54 ký tự) cần 3–4 dòng; giới hạn 2 dòng sẽ phải cắt tên.
- Vẫn tối đa 6 hãng; danh sách cao quá phần màn còn lại phía trên bàn phím thì cuộn được bên trong.

## Trạng thái

| Trường hợp | Hiển thị |
|---|---|
| Ô trống hoặc 1 ký tự | Không có danh sách |
| Đang tìm (chờ 250 ms sau lần gõ cuối, rồi truy vấn) | Giữ danh sách cũ nếu đang mở; không có vòng quay |
| Không có hãng khớp | Không có danh sách, không báo gì |
| Thư viện DSLD chưa mở được hoặc lỗi | Không có danh sách, không báo lỗi; ô dùng như hiện nay |
| Tên điền sẵn từ ảnh nhãn | Danh sách chỉ xổ khi người dùng chạm vào ô và đầu tên khớp một hãng mà chưa trùng hẳn |
| Sửa thông tin sản phẩm đã có | Như Sản phẩm mới |
| Cảnh báo | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng cuối danh sách (`brandSuggestSource`) | Tên hãng từ thư viện DSLD |
| Nhãn trình đọc màn hình của mỗi dòng (`brandSuggestItemSemantics`) | Chọn hãng {hãng} |

Không đổi chữ nào khác của màn.
