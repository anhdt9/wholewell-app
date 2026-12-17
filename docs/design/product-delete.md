# Thiết kế UX: Xóa hẳn sản phẩm

Trạng thái: Đã duyệt (chủ dự án gộp PR #294, 17/12/2026)  <!-- Nháp | Đã duyệt -->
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
