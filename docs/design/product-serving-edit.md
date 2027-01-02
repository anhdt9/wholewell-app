# Thiết kế UX: Sửa đơn vị đếm và khẩu phần của sản phẩm đang dùng

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/product-serving-edit.md](../specs/product-serving-edit.md)
Cập nhật 01/01/2027: ô "Số đơn vị mỗi khẩu phần" thành dòng "Nhãn ghi lượng cho …" và ô "Mỗi lần uống" ([so-vien-thuc-uong](so-vien-thuc-uong.md)); việc quy đổi khi sửa số trên nhãn giữ nguyên như dưới đây.

Không thêm màn, không thêm hộp thoại. Chỉ thêm dòng giải thích dưới hai ô có sẵn ở màn **Sửa sản phẩm**, và việc quy đổi khi lưu (đặc tả, mục 1).

## Luồng người dùng

```mermaid
flowchart LR
  A[Chi tiết sản phẩm] -->|Sửa thông tin sản phẩm| B[Sửa sản phẩm]
  B -->|đổi khẩu phần hay đơn vị đếm| C[Dòng giải thích hiện dưới ô]
  C -->|Lưu| D[Quy đổi lịch, lần đã uống; đóng màn]
  D --> A
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Sửa sản phẩm (có sẵn) | Sửa tên, mã vạch, đơn vị đếm, số đơn vị mỗi khẩu phần | Chi tiết sản phẩm → "Sửa thông tin sản phẩm" | Chi tiết sản phẩm |

## Wireframe

### Sửa sản phẩm: đổi khẩu phần của sản phẩm đang dùng

Sản phẩm có lịch "2 viên lúc 08:00", trước là 1 viên mỗi khẩu phần, người dùng sửa thành 2.

```
┌──────────────────────────────────┐
│ ✕  Sửa sản phẩm            Lưu   │
├──────────────────────────────────┤
│ ┌ Tên sản phẩm ────────────────┐ │
│ │ Vitamin C 500                │ │
│ └──────────────────────────────┘ │
│ ┌ Mã vạch ─────────────────────┐ │
│ │ 0123456789012                │ │
│ └──────────────────────────────┘ │
│ ┌ Đơn vị đếm ──────────────── ▾┐ │
│ │ viên                         │ │
│ └──────────────────────────────┘ │
│ ┌ Số đơn vị mỗi khẩu phần ─────┐ │
│ │ 2                            │ │
│ └──────────────────────────────┘ │
│  Lịch và các lần đã uống giữ     │
│  nguyên số viên. Lần uống tới    │
│  tính lượng chất theo 2 viên một │
│  khẩu phần. Lượng thành phần vẫn │
│  là lượng mỗi khẩu phần: kiểm    │
│  lại nếu đã nhập cho một viên.   │
└──────────────────────────────────┘
```

- Dòng giải thích là chữ phụ của ô (`helperText`, xuống dòng theo theme chung, chữ 200% không bị cắt), hiện khi:
  - đang sửa (không phải thêm mới), và
  - sản phẩm có ít nhất một lịch, một hộp hoặc một lần uống, và
  - ô là số hợp lệ (> 0) khác số lúc mở màn.
- Ô có lỗi ("Số đơn vị mỗi khẩu phần" không hợp lệ) thì lỗi thay chỗ dòng giải thích, như hiện nay.
- Sửa về đúng số cũ thì dòng giải thích ẩn.
- `{đơn vị}` trong chữ theo đơn vị đếm đang chọn ở ô trên (đổi cả hai ô thì theo đơn vị mới).
- Bấm Lưu: lưu và quy đổi trong một lần (đặc tả, mục 1), đóng màn như hiện nay. Không hộp thoại hỏi thêm, không thông báo thêm.

### Sửa sản phẩm: đổi đơn vị đếm của sản phẩm đang dùng

```
│ ┌ Đơn vị đếm ──────────────── ▾┐ │
│ │ viên nang mềm                │ │
│ └──────────────────────────────┘ │
│  Số còn lại trong hộp và số mỗi  │
│  lần giữ nguyên, chỉ đổi tên đơn │
│  vị.                             │
```

Đổi giữa nhóm đếm (viên, viên nang, viên nang mềm, gói, giọt) và nhóm đo (ml, g):

```
│ ┌ Đơn vị đếm ──────────────── ▾┐ │
│ │ g                            │ │
│ └──────────────────────────────┘ │
│  Số còn lại trong hộp và số mỗi  │
│  lần giữ nguyên, chỉ đổi tên đơn │
│  vị. Kiểm lại số còn lại trong   │
│  hộp.                            │
```

- Cùng điều kiện hiện như ô khẩu phần (đang sửa, sản phẩm đang dùng, khác đơn vị lúc mở màn).
- Ô chọn đơn vị dùng `DsDropdown` có sẵn; dòng giải thích là chữ phụ (`helperText`, đã có) của thành phần đó.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Sửa sản phẩm | Sản phẩm chưa có lịch, hộp, lần uống: không có dòng giải thích (như hiện nay) | Nút Lưu bận như hiện nay; các ô vẫn bật | Số không hợp lệ: lỗi dưới ô, không lưu. Lưu thất bại: hộp thoại "không lưu được" có sẵn, không trường nào đổi | Dòng giải thích ở trên (chữ phụ thường, không màu cảnh báo: đây là thông tin, không phải nguy cơ) |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dưới "Số đơn vị mỗi khẩu phần" | Lịch và các lần đã uống giữ nguyên số {đơn vị}. Lần uống tới tính lượng chất theo {số} {đơn vị} một khẩu phần. Lượng thành phần vẫn là lượng mỗi khẩu phần: kiểm lại nếu đã nhập cho một {đơn vị}. |
| Dưới "Đơn vị đếm" (cùng nhóm) | Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị. |
| Dưới "Đơn vị đếm" (khác nhóm đếm, đo) | Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị. Kiểm lại số còn lại trong hộp. |

Chữ có sẵn không đổi: tiêu đề "Sửa sản phẩm", nhãn ô, lỗi ô, hộp thoại lưu thất bại.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ nói app tính thế nào, không khuyên uống bao nhiêu.
- [x] Ẩn số calo được tôn trọng: không có số calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: không thêm bước.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: chữ phụ xuống dòng, không thêm vùng chạm, màu chữ phụ có sẵn.
- [x] Không quảng cáo ở màn cảnh báo.
