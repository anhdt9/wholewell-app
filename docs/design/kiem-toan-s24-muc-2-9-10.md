# Thiết kế UX: Ba mục còn lại của kiểm toán S24 22/12/2026

Trạng thái: Nháp
Đặc tả: [docs/specs/kiem-toan-s24-muc-2-9-10.md](../specs/kiem-toan-s24-muc-2-9-10.md)

Chỉ ghi phần đổi so với [widget lần uống](home-widget.md) và [ghi nhanh buổi tập](workout-quick-log.md); phần còn lại giữ như thiết kế đã duyệt.

## Luồng người dùng

```mermaid
flowchart LR
  subgraph M9[Mục 9, phương án C]
    A[Thêm buổi tập] -->|Ghi trên dòng Gần đây| B{Buổi theo lịch cùng hoạt động, lệch không quá 2 giờ?}
    B -->|Có| C[Ghi, đánh dấu buổi đó. Thông báo nêu buổi + Hoàn tác]
    B -->|Không| D[Ghi thêm. Buổi theo lịch vẫn chờ, vẫn nhắc]
  end
  subgraph M10[Mục 10]
    E[Đặt widget] --> F[Widget: giờ, số sản phẩm, nút ghi, dòng mời mở app]
    F -->|Mở app| G[Widget đủ tên, lượng, chất]
    G -->|Gỡ widget cuối| H[Xóa tên, lượng, chất khỏi bộ nhớ cài đặt]
  end
```

## Danh sách màn hình

| Màn | Thay đổi | Mục |
|---|---|---|
| Widget 4×1 | Hợp chất hiện lượng nguyên tố; trạng thái mới "chưa có chi tiết" | 2, 10 |
| Thêm buổi tập | Ghi nhanh chỉ đánh dấu buổi gần giờ; khối chọn sẵn theo khoảng cách (C) | 9 |
| Thông báo sau khi ghi nhanh buổi tập | Nêu buổi theo lịch đã đánh dấu | 9 |

## Wireframe

### Mục 2. Widget, sản phẩm nhập theo hợp chất

Sản phẩm "Canxi + D3": canxi carbonat 1.500 mg (chọn lượng hợp chất, app quy ra 600 mg canxi), vitamin D 1.000 IU.

```text
Hiện nay:
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ                            ┌────────┐ │
│ Canxi + D3 · 1 viên                           │Đã uống │ │
│ Canxi 1.500 mg · Vitamin D 1.000 IU           └────────┘ │
└──────────────────────────────────────────────────────────┘

Sau khi sửa:
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ                            ┌────────┐ │
│ Canxi + D3 · 1 viên                           │Đã uống │ │
│ Canxi 600 mg · Vitamin D 1.000 IU             └────────┘ │
└──────────────────────────────────────────────────────────┘
```

- Hợp chất: lượng nguyên tố app đã quy đổi, nhân số khẩu phần của lịch (nửa viên: "Canxi 300 mg"). Cùng số với chi tiết sản phẩm.
- Không phải hợp chất: giữ số trên nhãn ("Vitamin D 1.000 IU").
- Hợp chất chưa quy đổi được: chỉ tên chất ("Canxi").

### Mục 10. Widget vừa đặt, chưa mở app

```text
┌──────────────────────────────────────────────────────────┐
│ [ 07:00 ]  Đến giờ · 2 loại               ┌────────────┐ │
│ 2 sản phẩm                                │Đã uống cả 2│ │
│ Mở app để hiện tên và thành phần          └────────────┘ │
└──────────────────────────────────────────────────────────┘
```

- Giờ, trạng thái, nút ghi chạy như widget đủ chi tiết (nút ghi chỉ dùng mã lịch, không cần tên).
- Dòng chính "N sản phẩm" là cách hiển thị đã duyệt cho bản chụp chưa có chi tiết. Dòng phụ mới "Mở app để hiện tên và thành phần" thay dòng chất.
- Chạm vùng chữ mở Lần uống hôm nay như hiện nay. Mở app xong thì widget tự đủ tên, lượng, chất.
- Cùng trạng thái này cho bản chụp cũ khi vừa nâng cấp app, tới lần mở app đầu tiên.

### Mục 9. Thêm buổi tập (phương án C, đề xuất)

Lịch "Tối" 20:00 gồm Đạp xe 30 phút và Chạy bộ 20 phút, có nhắc. Lần trước đạp xe 25 phút.

```text
06:00, bấm "Ghi" trên dòng Đạp xe:
  → đóng màn, thông báo "Đã ghi Đạp xe · 25 phút"   [Hoàn tác]
    Buổi 20:00 vẫn chờ, 20:00 vẫn nhắc.

19:00, bấm "Ghi" trên dòng Đạp xe:
  → đóng màn, thông báo
    "Đã ghi Đạp xe · 25 phút, tính cho buổi 20:00 theo lịch"   [Hoàn tác]
    Buổi 20:00 thành đã tập (như "Thay cho buổi theo lịch").
```

Biểu mẫu khi chạm dòng Đạp xe lúc 06:00 (khối chọn như hiện nay, chỉ đổi lựa chọn sẵn):

```text
│ Hôm nay có buổi Tối 20:00 theo lịch, │
│ gồm hoạt động này.                   │
│ ( ) Thay cho buổi theo lịch          │
│     Cả buổi 2 hoạt động được đánh    │
│     dấu đã tập                       │
│ (•) Ghi thêm                         │  ← chọn sẵn vì lệch hơn 2 giờ
```

- Lệch không quá 2 giờ (kể cả đúng 2 giờ): chọn sẵn "Thay cho buổi theo lịch", như hiện nay.
- Hoàn tác xóa buổi vừa ghi; buổi theo lịch đã đánh dấu thì trở về chưa đánh dấu (như hiện nay).

### Mục 9. Phương án A (để so)

```text
│ Gần đây                              │
│ ○ Đạp xe                    ┌──────┐ │
│   25 phút · 180 kcal        │ + Ghi│ │
│   Thay cho buổi 20:00 theo  └──────┘ │
│   lịch                               │
```

- Dòng phụ thứ hai chỉ hiện khi có buổi khớp (gần giờ nhất trong ngày, mọi khoảng cách). Thông báo sau khi ghi như C.
- Muốn ghi thêm: chạm dòng, chọn "Ghi thêm" ở biểu mẫu.

Phương án B không đổi màn: ghi nhanh luôn là ghi thêm, thông báo như hiện nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Widget 4×1 | Như hiện nay | Như hiện nay | Như hiện nay | Chưa có chi tiết: dòng "Mở app để hiện tên và thành phần", không có dòng chất |
| Thêm buổi tập | Như hiện nay | Như hiện nay (mọi nút "Ghi" tắt khi đang ghi) | "Chưa lưu được", ở lại màn | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Widget, dòng phụ khi chưa có chi tiết | Mở app để hiện tên và thành phần |
| Widget, TalkBack vùng chữ khi chưa có chi tiết | {giờ}, {trạng thái}, {N} sản phẩm. Mở app để hiện tên và thành phần |
| Thông báo ghi nhanh, có đánh dấu buổi theo lịch (A, C) | Đã ghi {hoạt động} · {phút} phút, tính cho buổi {giờ} theo lịch |
| Thông báo ghi nhanh, không đánh dấu | Đã ghi {hoạt động} · {phút} phút (như cũ) |
| Dòng phụ thứ hai ở Gần đây (chỉ A) | Thay cho buổi {giờ} theo lịch |

Câu thông báo dùng giờ của buổi, không dùng tên lịch: lịch không đặt tên sẽ thành "buổi Buổi tập", và giờ đủ để nhận ra buổi trong ngày.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không thêm số calo; dòng Gần đây vẫn theo công tắc hiện có)
- [x] Tối đa 3 lần chạm cho thao tác chính (ghi nhanh vẫn một chạm)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (widget dùng dòng phụ sẵn có; thông báo dùng thành phần chung)
- [x] Không quảng cáo ở màn cảnh báo
