# Thiết kế UX: Xóa hẳn sản phẩm

Trạng thái: Đã duyệt (chủ dự án gộp PR #294, 17/12/2026)  <!-- Nháp | Đã duyệt -->
Bổ sung "Xóa thẳng sản phẩm đang dùng" (cuối tệp): Đã duyệt (chủ dự án, 29/12/2026)
Đặc tả: [docs/specs/product-delete.md](../specs/product-delete.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Bổ sung] --> B[Đã lưu trữ n]
  B --> C[Sản phẩm đã lưu trữ]
  C --> D[Chi tiết sản phẩm<br/>nhóm Quản lý]
  D -- Xóa hẳn sản phẩm --> E{Xóa hẳn sản phẩm?}
  E -- Hủy --> D
  E -- Xóa hẳn --> C2[Sản phẩm đã lưu trữ<br/>thông báo nhỏ]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Chi tiết sản phẩm đã lưu trữ (có sẵn) | Thêm dòng "Xóa hẳn sản phẩm" cuối nhóm Quản lý | Sản phẩm đã lưu trữ, quét mã | Hộp thoại xóa hẳn |
| Hộp thoại "Xóa hẳn sản phẩm?" (mới) | Hỏi một lần, nói rõ không hoàn tác được | Dòng "Xóa hẳn sản phẩm" | Chi tiết (Hủy), danh sách Đã lưu trữ (Xóa hẳn) |

## Wireframe

### Chi tiết sản phẩm đã lưu trữ, nhóm Quản lý

```
│ Quản lý                          │
│ ┌──────────────────────────────┐ │
│ │ ✎  Sửa thông tin sản phẩm  › │ │
│ │ ✎  Sửa thành phần          › │ │
│ │ 🗑  Xóa hẳn sản phẩm          │ │  ← màu lỗi, không mũi tên
│ └──────────────────────────────┘ │
├──────────────────────────────────┤
│          [   Dùng lại   ]        │
└──────────────────────────────────┘
```

- Dòng dùng `DestructiveTile` có sẵn (như "Kết thúc lịch", "Xóa toàn bộ dữ liệu"): biểu tượng thùng rác, chữ màu lỗi, mở hộp thoại nên không có mũi tên.
- Chỉ sản phẩm đã lưu trữ có dòng này, ở đúng chỗ dòng "Lưu trữ sản phẩm" của sản phẩm đang dùng.

### Hộp thoại "Xóa hẳn sản phẩm?"

```
┌──────────────────────────────────┐
│ Xóa hẳn sản phẩm?                │
│                                  │
│ Xóa Vitamin D3 cùng thành phần,  │
│ các hộp trong kho và lịch uống.  │
│ Không hoàn tác được.             │
│                                  │
│ 2 lần uống đã ghi vẫn ở lại nhật │
│ ký với tên Vitamin D3, lượng chất│
│ không đổi.                       │
│                                  │
│                 Hủy    Xóa hẳn   │  ← "Xóa hẳn" màu lỗi
└──────────────────────────────────┘
```

- Chưa uống lần nào thì không có đoạn thứ hai.
- Xóa hẳn xong: màn chi tiết đóng, về danh sách Đã lưu trữ (hết sản phẩm thì hiện màn trống có sẵn "Không còn sản phẩm nào đã lưu trữ."), thông báo nhỏ "Đã xóa hẳn Vitamin D3", không có nút Hoàn tác.

- Sửa lần uống còn lại (màn Sửa lần uống, bổ sung 17/12/2026): ô lượng của mỗi chất ghi đúng số và đơn vị trên nhãn ("2 mg"). Khi lượng app tính khác số đó (khác đơn vị, hoặc đổi từ hợp chất) thì dưới ô có dòng nhỏ "Tính vào ngày: 400 mg", đổi theo số đang gõ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chi tiết | — | Chạm thêm khi đang xóa: bỏ qua; màn giữ nguyên nội dung tới khi đóng | Hộp thoại "Chưa lưu được" (dùng chung), màn giữ nguyên | Hộp thoại hỏi trước |
| Đã lưu trữ | Màn trống có sẵn khi xóa sản phẩm cuối | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng trong nhóm Quản lý | Xóa hẳn sản phẩm |
| Tiêu đề hộp thoại | Xóa hẳn sản phẩm? |
| Thân hộp thoại | Xóa {tên} cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được. |
| Đoạn thêm khi đã uống | {n} lần uống đã ghi vẫn ở lại nhật ký với tên {tên}, lượng chất không đổi. |
| Nút xác nhận | Xóa hẳn |
| Thông báo nhỏ | Đã xóa hẳn {tên} |
| Sửa lần uống, dưới ô lượng | Tính vào ngày: {lượng} {đơn vị} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (thao tác hiếm, có chủ ý: mở chi tiết, chạm dòng, xác nhận)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (thành phần có sẵn đã kiểm)
- [x] Không quảng cáo ở màn cảnh báo

## Bổ sung 29/12/2026: xóa thẳng sản phẩm đang dùng

Trạng thái: Đã duyệt (chủ dự án, 29/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [mục "Bổ sung 29/12/2026"](../specs/product-delete.md)

### Luồng

```mermaid
flowchart LR
  A[Bổ sung, Hôm nay, quét mã] --> D[Chi tiết sản phẩm đang dùng<br/>nhóm Quản lý]
  D -- Lưu trữ sản phẩm --> H[Hỏi lưu trữ như hiện nay]
  D -- Xóa hẳn sản phẩm --> E{Xóa hẳn sản phẩm?}
  E -- Hủy --> D
  E -- Xóa hẳn --> A2[Về màn trước<br/>thông báo nhỏ]
```

Không có màn mới. Thêm một dòng ở Chi tiết sản phẩm và thêm chữ trong hộp thoại đã có.

### Chi tiết sản phẩm đang dùng, nhóm Quản lý

```
│ Quản lý                          │
│ ┌──────────────────────────────┐ │
│ │ ✎  Sửa thông tin sản phẩm  › │ │
│ │ ✎  Sửa thành phần          › │ │
│ │ 🗄  Lưu trữ sản phẩm          │ │
│ │ 🗑  Xóa hẳn sản phẩm          │ │  ← mới; màu lỗi, không mũi tên
│ └──────────────────────────────┘ │
├──────────────────────────────────┤
│        [   Ghi lần uống   ]      │
└──────────────────────────────────┘
```

- "Xóa hẳn sản phẩm" luôn ở cuối nhóm, dưới "Lưu trữ sản phẩm": cách nhẹ hơn đứng trước.
- Sản phẩm đã lưu trữ giữ như cũ: chỉ có "Xóa hẳn sản phẩm".

### Hộp thoại, sản phẩm đang dùng có đủ mọi phần

```
┌──────────────────────────────────┐
│ Xóa hẳn sản phẩm?                │
│                                  │
│ Xóa Vitamin D3 cùng thành phần,  │
│ các hộp trong kho và lịch uống.  │
│ Không hoàn tác được.             │
│                                  │
│ 2 lịch uống đang chạy sẽ dừng,   │  ← chỉ khi có lịch đang chạy
│ kể cả của người nhà.             │  ← vế sau chỉ khi có lịch của người nhà
│                                  │
│ 14 lần uống đã ghi vẫn được giữ  │  ← chỉ khi đã uống
│ với tên Vitamin D3, lượng chất   │
│ không đổi.                       │
│                                  │
│ Nếu còn muốn dùng lại, hãy chọn  │  ← chỉ khi sản phẩm đang dùng
│ Lưu trữ sản phẩm.                │
│                                  │
│                 Hủy    Xóa hẳn   │  ← "Xóa hẳn" màu lỗi
└──────────────────────────────────┘
```

- Sản phẩm mới nhập, chưa có lịch, chưa uống: chỉ còn đoạn đầu và đoạn cuối.
- Sản phẩm đã lưu trữ: đoạn đầu, và đoạn lần uống nếu có.
- Chữ 200%: thân hộp thoại cuộn, hai nút luôn thấy (hộp thoại dùng chung đã làm vậy).
- Xóa xong: màn chi tiết đóng, về màn đã mở nó; thông báo nhỏ "Đã xóa hẳn Vitamin D3", không có Hoàn tác.

### Lịch sử uống của người nhà (thêm khi code)

```
│ 09:00  Vitamin D3             ☑  │  ← chỉ để xem, không chạm được
│        Sản phẩm đã xóa           │
```

Lịch mất cùng sản phẩm, nên lần đã uống hiện riêng một dòng sau các lần theo lịch của ngày đó. Không có dòng này thì câu "vẫn được giữ" trong hộp thoại không đúng với người nhà.

### Trạng thái

| Lúc | Hiện gì |
|---|---|
| Đang đọc số lịch, số lần uống (rất ngắn) | Màn giữ nguyên; chạm thêm bỏ qua |
| Đọc lỗi | Thông báo nhỏ "Chưa đọc được dữ liệu." Không mở hộp thoại |
| Đang xóa | Màn giữ nguyên tới khi đóng; chạm thêm bỏ qua |
| Ghi lỗi | Hộp thoại "Chưa lưu được" dùng chung, màn giữ nguyên |
| Xóa sản phẩm cuối cùng | Tab Bổ sung hiện màn trống có sẵn |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Đoạn đầu (như cũ) | Xóa {tên} cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được. |
| Lịch đang chạy | {n} lịch uống đang chạy sẽ dừng. |
| Lịch đang chạy, có của người nhà | {n} lịch uống đang chạy sẽ dừng, kể cả của người nhà. |
| Lần uống đã ghi (đổi chữ) | {n} lần uống đã ghi vẫn được giữ với tên {tên}, lượng chất không đổi. |
| Gợi ý lưu trữ | Nếu còn muốn dùng lại, hãy chọn Lưu trữ sản phẩm. |
| Đọc lỗi | Chưa đọc được dữ liệu. |

Câu về lần uống trước đây ghi "vẫn ở lại nhật ký". Nay số này gồm cả lần của người nhà, vốn không nằm trong nhật ký của bạn, nên đổi thành "vẫn được giữ".

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không có số calo
- [x] Tối đa 3 lần chạm: mở chi tiết, chạm dòng, xác nhận
- [x] Cỡ chữ 200%, vùng chạm, tương phản: thành phần có sẵn đã kiểm
- [x] Không quảng cáo
