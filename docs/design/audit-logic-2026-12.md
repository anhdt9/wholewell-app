# Thiết kế UX: Dòng chất trùng trong nhãn DSLD, giới hạn kích thước bản sao lưu

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/audit-logic-2026-12.md](../specs/audit-logic-2026-12.md)

## Luồng người dùng

```mermaid
flowchart TB
  subgraph M3[Mục 3. Dòng chất trùng]
    C[Xác nhận thành phần] -->|Xác nhận tất cả| C2[Dòng trùng chưa chọn, hiện lý do]
    C2 -->|Xóa dòng sai| C3[Dòng còn lại chọn được]
    C2 -->|Sửa · Xác nhận dòng này| C4[Dòng đó được chọn]
  end
  subgraph M4[Mục 4. Bản sao lưu quá lớn]
    B[Sao lưu: Tạo tệp / Sao lưu lên Drive] -->|vượt giới hạn| E[Thông báo, không mở chỗ lưu, không tải lên]
    B -->|trong giới hạn| OK[Như hiện nay]
  end
```

## Danh sách màn hình

| Màn | Thay đổi | Vào từ | Ra tới |
|---|---|---|---|
| Xác nhận thành phần | Thêm một lý do "cần kiểm" cho dòng trùng | Thêm sản phẩm (mã vạch, ảnh nhãn, nhập tay), Sửa thành phần | Như cũ |
| Bảng Sửa dòng thành phần | Thêm một dòng giải thích khi dòng đang trùng | Xác nhận thành phần | Như cũ |
| Sao lưu và khôi phục | Thêm thông báo khi bản sao lưu vượt giới hạn | Tab Tôi, thẻ nhắc sao lưu | Như cũ |

## Wireframe

### Mục 3. Xác nhận thành phần

Dòng trùng dùng đúng kiểu hiển thị của các lý do "cần kiểm" hiện có: ô chọn bị khóa, câu lý do dưới dòng, nút Sửa.

```
┌────────────────────────────────┐
│ ☑ Xác nhận tất cả (6/10)       │
│ ┌────────────────────────────┐ │
│ │ ☐ Canxi        400 mg [Sửa]│ │
│ │ ⚠ Nhãn có hai dòng cùng    │ │
│ │   chất này. So với nhãn:   │ │
│ │   xóa dòng thừa, hoặc bấm  │ │
│ │   Sửa để xác nhận từng     │ │
│ │   dòng.                    │ │
│ ├────────────────────────────┤ │
│ │ ☐ Canxi      1.200 mg [Sửa]│ │
│ │ ⚠ (cùng câu)               │ │
│ ├────────────────────────────┤ │
│ │ ☑ Magie        100 mg [Sửa]│ │
│ └────────────────────────────┘ │
│            [Lưu]               │
└────────────────────────────────┘
```

- Hai dòng cùng chất, cùng dạng đều bị đánh dấu, dù lượng khác hay giống nhau (cùng lượng là nhãn in lặp, vẫn bị cộng gấp đôi).
- Một dòng rõ dạng, một dòng chưa rõ dạng cũng bị đánh dấu cả hai, cùng câu lý do (thêm 24/12/2026, kiểm toán dinh dưỡng D02).
- Xóa một trong hai dòng thì dòng còn lại hết lý do và chọn được ngay.
- Bảng Sửa của dòng trùng có thêm câu giải thích phía trên nút "Xác nhận dòng này". Bấm nút này thì dòng đó được chọn, không còn lý do.
- Hai dòng đã rõ hai dạng khác nhau (vd. vitamin A dạng có sẵn và beta-caroten) không bị đánh dấu. Hai dòng beta-caroten, một ghi IU hay µg RAE, một ghi mg hay µg, thì vẫn bị đánh dấu (thêm 25/12/2026, kiểm toán dinh dưỡng D04).

### Mục 4. Sao lưu và khôi phục

```
┌────────────────────────────────┐
│ ← Tạo tệp sao lưu mã hóa       │
│   …mã khôi phục / mật khẩu…    │
│   [Chọn nơi lưu tệp]           │
├────────────────────────────────┤
│ Nhật ký quá lớn để sao lưu vào │  ← thông báo nổi, có nút Đóng,
│ một tệp. Dữ liệu trên máy vẫn  │     không tự đóng (cần đọc kỹ)
│ nguyên. [Đóng]                 │
└────────────────────────────────┘
```

- Bộ chọn nơi lưu không mở, Drive không nhận tệp, mốc "Lần gần nhất" giữ nguyên.
- Sao lưu lên Drive (nút "Sao lưu ngay") dùng cùng thông báo.

## Mọi trạng thái

| Màn | Trống | Đang tải | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Xác nhận thành phần | Như cũ | Như cũ | Như cũ | Lý do mới cho dòng trùng |
| Sao lưu và khôi phục | Như cũ | Vòng xoay trên nút như hiện nay, trong lúc mã hóa và kiểm kích thước | Thông báo "quá lớn" (mới); các lỗi khác như cũ | Không có |

## Nội dung chữ

| Chỗ | Chữ |
|---|---|
| Lý do dòng trùng (Xác nhận thành phần) | Nhãn có hai dòng cùng chất này. So với nhãn: xóa dòng thừa, hoặc bấm Sửa để xác nhận từng dòng. |
| Bảng Sửa dòng trùng | Danh sách có dòng khác cùng chất này. Chỉ xác nhận khi nhãn thật sự ghi cả hai lượng cho một khẩu phần. |
| Bản sao lưu quá lớn | Nhật ký quá lớn để sao lưu vào một tệp. Dữ liệu trên máy vẫn nguyên. |

## Trợ năng

- Dòng trùng đọc như các dòng "cần kiểm" hiện có: "Cần kiểm, bấm Sửa", kèm câu lý do.
- Thông báo "quá lớn" không tự đóng, có nút Đóng; trình đọc màn hình đọc ngay khi hiện.

## Tự kiểm

- [x] Theo `docs/design/README.md`: dùng lại thành phần có sẵn (lý do cần kiểm, thông báo nổi), không thêm màn.
- [x] Lời thường, không viết tắt chuẩn.
- [x] Không gợi ý liều, không tự chọn lượng thay người dùng.
