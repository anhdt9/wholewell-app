# Thiết kế UX: Nhiều thời gian biểu uống

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/timetables.md](../specs/timetables.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Bổ sung: thẻ lịch uống] -- Thời gian biểu uống --> B[Thời gian biểu uống]
  B -- ＋ Thêm thời gian biểu --> C[Hộp thoại: tên, sao chép từ]
  C -- Tạo --> B
  B -- chạm một giờ --> D[Sửa giờ, như hiện nay]
  B -- ＋ Thêm giờ trong thẻ --> E[Thêm giờ uống, như hiện nay]
  B -- công tắc --> F[Tắt hoặc Bật]
  B -- ⋮ Xóa --> G[Hỏi xác nhận] --> H[Thông báo nhỏ + Hoàn tác]
  I[Chi tiết sản phẩm: Đặt lịch] -- chọn thời gian biểu --> B
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thời gian biểu uống (đổi) | Xem, bật, tắt, thêm, sửa, xóa nhiều thời gian biểu; mỗi thời gian biểu là một thẻ chứa các giờ của nó | Tab Bổ sung, thẻ lịch uống | Sửa giờ, Thêm giờ uống, hộp thoại thời gian biểu |
| Hộp thoại "Thời gian biểu mới" (mới) | Đặt tên, tùy chọn sao chép | Nút "Thêm thời gian biểu" | Thời gian biểu uống |
| Hộp thoại "Đổi tên" (mới) | Đổi tên | Menu ⋮ của thẻ | Thời gian biểu uống |
| Hộp thoại "Xóa thời gian biểu?" (mới) | Xác nhận xóa | Menu ⋮ của thẻ | Thông báo nhỏ + Hoàn tác |
| Đặt lịch (đổi) | Thêm ô chọn thời gian biểu khi có từ hai cái đang bật | Chi tiết sản phẩm | Chi tiết sản phẩm |

## Wireframe

### Thời gian biểu uống

```
┌────────────────────────────────────┐
│ ←  Thời gian biểu uống             │
├────────────────────────────────────┤
│ ┌ Bộ vi chất mới       [ ─● ]  ⋮ ┐ │ tên, công tắc bật, menu
│ │ 3 giờ · 5 sản phẩm              │ │ dòng phụ
│ │ ───────────────────────────────│ │
│ │ 08:00                         ✎ │ │ chạm một giờ: Sửa giờ
│ │ Canxi D3 · 1 viên               │ │
│ │ 12:00                         ✎ │ │
│ │ Magie B6 · 4 viên               │ │
│ │ Vitamin K2 · 1 viên             │ │
│ │ [ ＋ Thêm giờ ]                  │ │ nút trong thẻ
│ └─────────────────────────────────┘ │
│ ┌ Bộ cũ                [ ○─ ]  ⋮ ┐ │ đang tắt: thu gọn, chữ mờ
│ │ Đang tắt · 4 giờ · 6 sản phẩm   │ │
│ └─────────────────────────────────┘ │
│            ╭ ＋ Thêm thời gian biểu ╮│ nút nổi
├────────────────────────────────────┤
│  Hôm nay  Nhật ký  ◉Bổ sung  Tôi   │
└────────────────────────────────────┘
```

- **Khi làm (06/12/2026):** mỗi thời gian biểu là một mục gồm **dòng đầu** (tên, dòng phụ "{n} giờ · {m} sản phẩm", công tắc bật tắt, menu ⋮ với Đổi tên, Sao chép, Xóa; "Xóa" màu lỗi), rồi **các nhóm giờ như màn hiện nay** (Mỗi ngày, Theo thứ, Trong ngày, Chỉ hôm nay) chỉ gồm lịch của nó, rồi nút **"Thêm giờ"** (tonal, có biểu tượng) của riêng nó. Các mục cách nhau bằng đường kẻ. Chạm một giờ mở "Sửa giờ" của đúng thời gian biểu đó.
- Thời gian biểu đang tắt chỉ còn dòng đầu: dòng phụ "Đang tắt · {n} giờ · {m} sản phẩm" (đếm từ lịch bị tắt), không có các giờ và nút Thêm giờ; bật lại bằng công tắc.
- Nút nổi **"Thêm thời gian biểu"** mở hộp thoại tên (tùy chọn "Sao chép từ"); menu ⋮ → Sao chép mở cùng hộp thoại, chọn sẵn thời gian biểu nguồn. Thời gian biểu trống ghi "Chưa có giờ nào…" cùng nút Thêm giờ. Chưa có thời gian biểu nào: màn trống mời "Thêm thời gian biểu".
- Hai thời gian biểu đang bật có cùng sản phẩm và giờ: dòng nhẹ "Trùng sản phẩm và giờ với "{tên}": lượng cộng dồn." ở đầu mục.
- "Đang tạm dừng", nút "Tạm dừng…" và các lưu ý theo lịch hôm nay vẫn ở cuối màn, chung cho mọi thời gian biểu (tạm dừng theo sản phẩm, lịch uống lại giữ nguyên thời gian biểu của nó).

### Hộp thoại "Thời gian biểu mới"

```
┌──────────────────────────────┐
│ ✕  Thời gian biểu mới   Tạo  │
├──────────────────────────────┤
│ ┌ Tên ──────────────────────┐│
│ │ Bộ vi chất mới            ││
│ └───────────────────────────┘│
│ ┌ Sao chép từ (tùy chọn) ▾ ─┐│
│ │ Không sao chép            ││
│ └───────────────────────────┘│
│ Giờ và lượng được chép từ hôm│
│ nay; sửa thoải mái sau đó.   │
└──────────────────────────────┘
```

- "Tạo" luôn bấm được; thiếu tên hoặc trùng tên thì lỗi dưới ô. Tạo xong ở lại màn Thời gian biểu, thẻ mới ở đầu danh sách.

### Xóa thời gian biểu

```
┌──────────────────────────────┐
│ Xóa thời gian biểu "Bộ cũ"?  │
│ Các giờ của nó kết thúc từ   │
│ hôm nay. Lần uống đã ghi vẫn │
│ giữ.                         │
│            [Hủy]  [Xóa]      │
└──────────────────────────────┘
```

- Sau khi xóa: thông báo nhỏ "Đã xóa thời gian biểu "Bộ cũ"" kèm "Hoàn tác".

### Đặt lịch (Chi tiết sản phẩm)

- Khi có từ hai thời gian biểu đang bật: thêm ô thả "Thời gian biểu" (mặc định cái dùng gần nhất) trên cùng biểu mẫu. Chỉ một thì không hiện ô.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thời gian biểu uống | Chưa có thời gian biểu nào: "Chưa có thời gian biểu. Lập giờ uống cho cả ngày." + nút "Thêm thời gian biểu" | Công tắc và nút có vòng quay nhỏ khi đang ghi | "Chưa lưu được. Thử lại" thông báo nhỏ, công tắc giữ trạng thái cũ | Hai thời gian biểu bật cùng sản phẩm và giờ: một dòng nhẹ trong thẻ "Trùng với {tên}" |
| Thời gian biểu mới | Tên trống | Nút Tạo có vòng quay | Lỗi dưới ô: "Nhập tên", "Tên này đã có" | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút nổi | Thêm thời gian biểu |
| Tiêu đề hộp thoại | Thời gian biểu mới |
| Nhãn ô | Tên · Sao chép từ (tùy chọn) |
| Lựa chọn mặc định | Không sao chép |
| Dòng phụ thẻ bật | {n} giờ · {m} sản phẩm |
| Dòng phụ thẻ tắt | Đang tắt · {n} giờ · {m} sản phẩm |
| Menu ⋮ | Đổi tên · Sao chép · Xóa |
| Xác nhận xóa | Xóa thời gian biểu "{tên}"? Các giờ của nó kết thúc từ hôm nay. Lần uống đã ghi vẫn giữ. |
| Thông báo nhỏ | Đã xóa thời gian biểu "{tên}" · Hoàn tác |
| Lỗi tên | Nhập tên. · Tên này đã có. |
| Cảnh báo trùng | Trùng sản phẩm và giờ với "{tên}": lượng cộng dồn. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (Bật hoặc tắt: 1 chạm; Xóa: menu, Xóa, xác nhận = 3 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
