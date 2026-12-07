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
  B -- công tắc --> F[Tắt, hoặc Bật và cái đang chạy tắt]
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
| Đặt lịch (đổi) | Thêm ô "Thời gian biểu" (mặc định cái đang chạy) khi đặt lịch mới | Chi tiết sản phẩm | Chi tiết sản phẩm |

## Wireframe

### Thời gian biểu uống

```
┌────────────────────────────────────┐
│ ←  Thời gian biểu uống             │
├────────────────────────────────────┤
│ ┌ Bộ vi chất mới       [ ─● ]  ⋮ ┐ │ đang chạy (đứng đầu): tên, công tắc, menu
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
- **Chỉ một thời gian biểu chạy** (đổi 06/12/2026): thời gian biểu đang chạy đứng đầu; các cái còn lại đang tắt. Bật một cái thì cái đang chạy tắt, thông báo nhỏ "Đã bật "{tên}", tắt "{tên cũ}"".
- Thời gian biểu đang tắt chỉ còn dòng đầu: dòng phụ "Đang tắt · {n} giờ · {m} sản phẩm" (đếm từ lịch bị tắt), không có các giờ và nút Thêm giờ; bật lại bằng công tắc.
- Nút nổi **"Thêm thời gian biểu"** mở hộp thoại tên (tùy chọn "Sao chép từ"); menu ⋮ → Sao chép mở cùng hộp thoại, chọn sẵn thời gian biểu nguồn. Thời gian biểu trống ghi "Chưa có giờ nào…" cùng nút Thêm giờ. Chưa có thời gian biểu nào: màn trống mời "Thêm thời gian biểu".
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
│ Thời gian biểu "Bộ cũ" đang  │
│ chạy sẽ tắt.                 │
└──────────────────────────────┘
```

- Dòng cuối chỉ hiện khi đang có thời gian biểu chạy (tạo cái mới thì cái đang chạy tắt).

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

```
┌──────────────────────────────────┐
│ ✕ Đặt lịch                   Lưu │
├──────────────────────────────────┤
│ Sản phẩm A                       │
│ Thời gian biểu                   │
│ ┌──────────────────────────────┐ │
│ │ Bộ vi chất mới            ▾  │ │  ← mặc định: cái đang chạy
│ └──────────────────────────────┘ │
│ Lặp lại …                        │
└──────────────────────────────────┘
```

- **Ô "Thời gian biểu" luôn hiện** khi đặt lịch mới (chủ dự án 07/12/2026: lịch phải đính vào một thời gian biểu và người dùng thấy nó đính vào đâu). Sửa lịch có sẵn thì không có ô (lịch đã nằm trong thời gian biểu của nó).
- Lựa chọn: các thời gian biểu có sẵn và "Thời gian biểu mới". Mặc định là cái **đang chạy**; không cái nào chạy thì mặc định "Thời gian biểu mới".
- Chọn một cái có sẵn mà không phải cái đang chạy: cái đó chạy, cái đang chạy tắt. "Thời gian biểu mới": tạo cái mới (tên "Thời gian biểu của tôi", trùng thì thêm số), chạy ngay, cái đang chạy tắt. Khi có cái đang chạy bị tắt, dưới ô ghi "Thời gian biểu "{tên}" đang chạy sẽ tắt."
- Không cái nào chạy mà có thời gian biểu: dòng "Chưa có thời gian biểu nào đang chạy. Chọn một cái có sẵn để chạy lại, hoặc tạo mới."
- Chưa có thời gian biểu nào: ô chỉ có "Thời gian biểu mới", dòng "Chưa có thời gian biểu nào. Lịch này vào thời gian biểu mới."

### Thẻ lịch uống (tab Bổ sung)

```
Đang chạy                              Tắt hết hay chưa có thời gian biểu nào
┌───────────────────────────────┐      ┌───────────────────────────────┐
│ ▤ Bộ vi chất mới            > │      │ ▤ Chưa có thời gian biểu nào  │
│ ───────────────────────────── │      │   đang chạy                 > │
│ ⏲ Hôm nay (đã uống 11/13)   > │      │ ───────────────────────────── │
│   ⚠ Lịch vượt giới hạn: …     │      │ ⏲ Lần uống hôm nay          > │
│   ☑ 07:00 Thorne Calcium      │      │   Không có lịch uống hôm nay. │
│   ☐ 09:00 Bluebonnet Chela…   │      │                               │
└───────────────────────────────┘      └───────────────────────────────┘
```

- **Hàng trên** (chạm mở màn Thời gian biểu uống): **chỉ một dòng, không dòng phụ** (chủ dự án 07/12/2026): tên thời gian biểu đang chạy; không cái nào chạy (tắt hết hay chưa có thời gian biểu nào): "Chưa có thời gian biểu nào đang chạy". Số sản phẩm đang tạm dừng và lịch chưa có xem ở màn Thời gian biểu uống.
- **Hàng dưới** (chạm mở Lần uống hôm nay): tiêu đề **một dòng** "Hôm nay (đã uống 11/13)", chật chỗ (chữ lớn) thì tự xuống dòng (chủ dự án 07/12/2026; không còn dòng phụ "Đã uống … lần"); dưới tiêu đề là dòng cảnh báo vượt giới hạn (nếu có) và **hai dòng xem trước** (chủ dự án 07/12/2026, thay các thẻ giờ nhỏ): dòng 1 là giờ đã uống gần nhất, ô đã tích, kèm tên các sản phẩm đã uống ở giờ đó ("07:00 Thorne Calcium"); dòng 2 là giờ chưa uống đầu tiên, ô trống, kèm tên các sản phẩm còn chưa uống (kể cả giờ đã qua mà chưa đánh dấu). Mỗi dòng một dòng chữ, dài thì cắt "…"; lần bỏ qua không tính; "Trong ngày" xếp cuối; chưa uống lần nào thì không có dòng 1, uống hết thì không có dòng 2. Chưa có lần nào theo lịch hôm nay thì giữ tiêu đề "Lần uống hôm nay" kèm dòng phụ giải thích. Khi tắt hết thì toàn bộ lịch hôm nay biến (kể cả giờ đã đánh dấu; lần đã ghi vẫn ở Nhật ký): "Không có lịch uống hôm nay.".
- Dòng "Lịch vượt giới hạn" cộng các lần bổ sung đã ghi hôm nay (mọi thời gian biểu) với phần chưa uống của lịch đang chạy.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thời gian biểu uống | Chưa có thời gian biểu nào: "Chưa có thời gian biểu. Lập giờ uống cho cả ngày." + nút "Thêm thời gian biểu" | Công tắc và nút có vòng quay nhỏ khi đang ghi | "Chưa lưu được. Thử lại" thông báo nhỏ, công tắc giữ trạng thái cũ | Tạo mới khi có cái đang chạy: dòng "Thời gian biểu "{tên}" đang chạy sẽ tắt." |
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
| Tạo khi có cái đang chạy | Thời gian biểu "{tên}" đang chạy sẽ tắt. |
| Bật làm cái khác tắt | Đã bật "{tên}", tắt "{tên cũ}" |
| Thẻ lịch uống | {tên thời gian biểu đang chạy} · Chưa có thời gian biểu nào đang chạy · Hôm nay (đã uống {n}/{m}) · {giờ} {tên sản phẩm} (hai dòng xem trước) · Không có lịch uống hôm nay. |
| Đặt lịch, ô Thời gian biểu | Thời gian biểu · Thời gian biểu mới · Thời gian biểu "{tên}" đang chạy sẽ tắt. · Chưa có thời gian biểu nào đang chạy. Chọn một cái có sẵn để chạy lại, hoặc tạo mới. · Chưa có thời gian biểu nào. Lịch này vào thời gian biểu mới. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (Bật hoặc tắt: 1 chạm; Xóa: menu, Xóa, xác nhận = 3 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
