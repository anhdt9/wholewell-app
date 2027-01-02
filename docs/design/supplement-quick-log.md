# Thiết kế UX: Ghi nhanh lần uống bổ sung

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/supplement-quick-log.md](../specs/supplement-quick-log.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay] -->|Ghi| S[Bảng Ghi]
  S -->|Bổ sung| C[Ghi bổ sung: chọn sản phẩm]
  C -->|nút Ghi trên dòng| Q{Chỉ còn hộp hết hạn?}
  Q -->|không| R{Vượt giới hạn mới?}
  Q -->|có| X[Hộp thoại: Trừ vào hộp đã hết hạn?]
  X -->|Trừ / Không trừ| R
  X -->|đóng| C
  R -->|không| N[Hôm nay + thông báo nhỏ: Sửa · Hoàn tác]
  R -->|có| W[Bảng cảnh báo vượt giới hạn]
  N -->|Sửa| E[Sửa lần uống]
  C -->|chạm phần còn lại của dòng| F[Màn nhập giờ, khẩu phần]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Ghi bổ sung, bước chọn sản phẩm | Ghi nhanh hoặc mở màn nhập | Bảng Ghi → Bổ sung | Màn trước kèm thông báo; màn nhập; Ghi một lần |
| Hộp thoại hộp hết hạn (đã có) | Hỏi trừ kho | Nút Ghi khi chỉ còn hộp hết hạn | Ghi hoặc quay lại |
| Bảng cảnh báo vượt giới hạn (đã có) | Báo chất vừa vượt | Sau khi ghi | Đóng, Hoàn tác |
| Sửa lần uống (đã có) | Đổi giờ, khẩu phần, xóa | "Sửa" trên thông báo nhỏ | Nhật ký |

## Wireframe

### Ghi bổ sung: chọn sản phẩm

```
┌────────────────────────────────┐
│ ←  Ghi bổ sung                 │
├────────────────────────────────┤
│ Chọn sản phẩm                  │
│                                │
│ Kẽm 15                ┌──────┐ │
│ Còn 28 viên           │ + Ghi│ │  ← nút ghi nhanh, cao 48 dp
│                       └──────┘ │
│ Vitamin D3 1000 IU    ┌──────┐ │
│ Kho đã hết            │ + Ghi│ │  ← hết hàng vẫn ghi được
│                       └──────┘ │
│ Viên mới chưa nhập thành phần › │  ← chưa có thành phần: không có nút,
│ Kho đã hết                     │     giữ mũi tên, chạm mở màn nhập
│ ────────────────────────────── │
│ ✎ Ghi một lần (không lưu tủ)  › │
└────────────────────────────────┘
```

- **Nút "Ghi":** kiểu nút tông nhạt, có icon dấu cộng, chiều cao 48 dp. Mỗi sản phẩm ghi được có một nút.
  - Trình đọc màn hình đọc "Ghi 1 viên Kẽm 15" (trước 01/01/2027: "Ghi 1 khẩu phần"; [so-vien-thuc-uong](so-vien-thuc-uong.md)).
  - Đang ghi: mọi nút Ghi tắt. Nút vừa chạm hiện vòng xoay nhỏ thay cho icon.
- **Chạm phần còn lại của dòng** (tên, dòng kho): mở màn nhập giờ và số khẩu phần như hiện nay. Dòng có nút Ghi thì không còn mũi tên, vì nút đã ở vị trí đó. Dòng không có nút thì giữ mũi tên.
- **Chữ 200%:** nút xuống dưới tên và dòng kho, căn trái, nên tên không bị ép.
- **Thứ tự:** sản phẩm thêm gần nhất ở trên, như hiện nay.

### Sau khi ghi: thông báo nhỏ (không vượt giới hạn)

```
┌────────────────────────────────┐
│  Hôm nay                       │
│  …                             │
│ ┌────────────────────────────┐ │
│ │ Đã ghi Kẽm 15 · 1 viên     │ │
│ │              Sửa  Hoàn tác │ │  ← hai nút chữ, mỗi nút cao 48 dp
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

- Màn chọn sản phẩm đóng, quay về màn trước (Hôm nay hoặc Nhật ký). Thông báo nhỏ hiện 7 giây như hiện nay.
- **Nội dung thông báo:** giữ như khi lưu từ màn nhập, gồm câu tóm tắt và tối đa 2 dòng "vẫn vượt" hay "bữa vượt đường".
- **Thông báo có hai nút:**
  - Hoàn tác xóa lần uống và trả lại kho.
  - Sửa mở màn Sửa lần uống của lần vừa ghi. Nếu lần đó đã hoàn tác thì không làm gì.

  Thông báo nhỏ của Material chỉ có một nút, nên nút Sửa đặt trong nội dung, cạnh nút Hoàn tác. Thông báo khi lưu từ màn nhập giữ nguyên.

### Sau khi ghi: vượt giới hạn mới

Mở bảng cảnh báo đã có, không đổi: tên chất, lượng so với giới hạn, nhắc hỏi bác sĩ hoặc dược sĩ, nút "Hoàn tác lần ghi" và "Đã hiểu". Khi kho thiếu, bảng có thêm dòng "Kho đã hết" kèm nút "Thêm hộp". Không có thông báo nhỏ.

### Chỉ còn hộp hết hạn

Hộp thoại đã có: "Trừ vào hộp đã hết hạn?", nút "Không trừ" và "Trừ". Chọn một trong hai thì ghi tiếp như trên. Đóng hộp thoại thì ở lại màn chọn, không ghi.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chọn sản phẩm | Chưa có sản phẩm: giữ câu hiện nay và lối "Ghi một lần" | Mọi nút Ghi tắt, nút vừa chạm có vòng xoay | Thông báo "Chưa lưu được. Thử lại", ở lại màn | Hộp thoại hộp hết hạn; bảng cảnh báo sau khi ghi |
| Thông báo nhỏ | Không có | Không có | Sửa khi lần uống đã hoàn tác: không làm gì | Dòng "vẫn vượt", "bữa vượt đường" như hiện nay |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút ghi nhanh | Ghi |
| Trình đọc màn hình, nút ghi nhanh | Ghi {n} {đơn vị} {tên sản phẩm} |
| Thông báo nhỏ, nút | Sửa · Hoàn tác |
| Lỗi | Chưa lưu được. Thử lại (giữ nguyên) |
| Hộp thoại hộp hết hạn | Giữ nguyên |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ:** không thêm lời nói về liều. Nút chỉ ghi lại việc đã uống, không gợi ý uống.
- [x] **Ẩn số calo:** không liên quan.
- [x] **Số lần chạm:** Ghi → Bổ sung → Ghi là 3 lần chạm.
- [x] **Trợ năng:** chữ 200% không ép tên; vùng chạm 48 dp; nút có nhãn đọc đủ tên sản phẩm.
- [x] **Quảng cáo:** không có; bảng cảnh báo giữ nguyên.
