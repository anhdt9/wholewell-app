# Thiết kế UX: Bố cục thẻ lần uống kế tiếp

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/next-dose-card.md](../specs/next-dose-card.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Hôm nay] -- chạm hàng đầu thẻ --> B[Lần uống hôm nay]
  A -- Đã uống --> C[Ghi lần uống, bảng phản hồi như cũ]
  A -- ✕ khi chưa tới giờ --> D[Ẩn thẻ tới giờ uống, snack Hoàn tác]
  E[Tôi → Hiển thị] -- tắt Lần uống sắp tới --> F[Thẻ chỉ hiện từ đúng giờ uống]
```

## Màn Lần uống hôm nay: nút ghi cả giờ (06/12/2026)

Chủ dự án yêu cầu: mỗi giờ uống có nút đánh dấu đã uống tất cả, như nút "Đã uống cả N" ở thẻ trên Hôm nay.

```
12:00  Kirkland D3 · 1 viên            [Đánh dấu] Bỏ qua
       Sports Research B-Complex ...   [Đánh dấu] Bỏ qua
       ...
       [ Đánh dấu cả 5 ]   ← dưới dòng cuối của giờ, FilledButton.tonal, không biểu tượng
```

- Hiện khi giờ đó còn **từ hai lần chưa đánh dấu** cùng pha: trong khung "Đã uống" (từ đúng giờ tới +2 giờ) thì nhãn **"Đã uống cả N"**, ghi giờ lúc chạm như thẻ ở Hôm nay; quá +2 giờ thì **"Đánh dấu cả N"**, hỏi giờ đã uống một lần (mặc định giờ hiện tại, không nhận giờ chưa tới) rồi ghi cả nhóm.
- N là số lần chưa đánh dấu của giờ đó; lần đã uống hay đã bỏ qua không tính và không bị ghi lại.
- Chưa tới giờ (sớm hơn): không có nút, vì "Uống sớm?" phải hỏi từng lần theo lịch hay lần uống thêm. Cập nhật 08/12/2026 (chủ dự án chọn, [đặc tả](../specs/next-dose-card.md)): trong 1 giờ trước giờ uống, "Uống sớm?" ở thẻ **ghi ngay** lần theo lịch, có Hoàn tác; màn Lần uống hôm nay vẫn hỏi. Quá giờ: "Đánh dấu" / "Đánh dấu cả {n}" hỏi giờ ngay trên thẻ (18/12/2026, [ux-thao-tac](ux-thao-tac-2026-12-18.md)).
- Cả nhóm ghi trong một giao dịch, một phản hồi chung, "Hoàn tác" gỡ cả nhóm (cùng luồng `logScheduledDoses` của thẻ ở Hôm nay). Pha kiểm lại lúc chạm; đã đổi pha hay có lần vừa được ghi thì chỉ làm mới.
- Chữ 200% ở 360 dp: nhãn một dòng (test).

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Hôm nay, thẻ lần uống kế tiếp | Xem lần uống sắp tới, đánh dấu | Tab Hôm nay | Lần uống hôm nay |
| Tôi → Hiển thị | Bật tắt các thẻ gợi ý ở Hôm nay | Tab Tôi | — |

## Wireframe

### Hiện nay

```
┌────────────────────────────────────────┐
│ (💊) Lần uống 21:00   Xem tất cả ›     │  ← icon 32, nút chữ lơ lửng
│ Sản phẩm thử 4                         │  ← không thẳng lề với tiêu đề
│ [ ✓✓ Đã uống ]                          │
└────────────────────────────────────────┘
```

### Mới (cùng bố cục thẻ Nước uống)

```
┌────────────────────────────────────────┐
│ ( 💊 )  Lần uống 21:00               › │  ← icon 40; chạm cả hàng mở "Lần uống hôm nay"
│         Sản phẩm thử 4                 │  ← dòng 2, thẳng lề với tiêu đề
│                                        │
│         [ ✓✓ Đã uống                 ] │  ← thẳng lề chữ, rộng tới lề phải, cao 44
└────────────────────────────────────────┘

So với thẻ Nước uống ngay trên:
┌────────────────────────────────────────┐
│ ( 💧 )  Nước uống                    › │
│         1,2 L                          │
│         Tham chiếu tổng nước: 2,7 L/…  │
└────────────────────────────────────────┘
```

Đã đánh dấu hết:

```
┌────────────────────────────────────────┐
│ ( ✓ )   Lần uống hôm nay             › │
│         Đã hoàn tất các lần uống theo  │
│         lịch hôm nay.                  │
└────────────────────────────────────────┘
```

- Nền, viền nhấn của thẻ còn lần uống giữ như hiện nay; thẻ đã xong dùng nền thường.

### Ngoài khung giờ (chủ dự án yêu cầu 04/12/2026)

Hàng riêng cho nút chữ bỏ phí nửa thẻ, nên chưa tới giờ và quá giờ chỉ còn một dòng, nút thay mũi tên ở đuôi:

```
┌────────────────────────────────────────┐
│ ( 💊 )  Lần uống 21:00      ‹Uống sớm?›│  ← quá giờ: ‹Đánh dấu›
│         Sản phẩm thử 4                 │
└────────────────────────────────────────┘
```

Giờ uống không nằm trọn một dòng, hoặc tên sản phẩm quá hai dòng cạnh nút (chữ lớn, màn hẹp, tên dài): giữ mũi tên ›, nút xuống dưới, thẳng lề chữ. Chạm cả hàng hay nút đều mở "Lần uống hôm nay". Trong khung giờ giữ như trên.

### "Đã uống" chỉ từ đúng giờ uống (chủ dự án duyệt 05/12/2026)

Nút "Đã uống" ở Hôm nay mang nghĩa "đã uống rồi mà quên đánh dấu", nên không mời bấm trước giờ. Với lần uống lúc T:

| Lúc | Thẻ | Nút |
|---|---|---|
| Sớm hơn T − 1 giờ | **Không có thẻ** (chủ dự án yêu cầu 07/12/2026; trước đó một dòng, ✕, không nút) | — |
| T − 1 giờ đến T | Một dòng nếu đủ chỗ, không thì nút xuống dưới; ✕ | Uống sớm? |
| T đến T + 2 giờ | Thẻ nhấn, nút lớn | Đã uống / Đã uống cả {n} |
| Sau T + 2 giờ | Một dòng | Đánh dấu / Đánh dấu cả {n} |

Thẻ tự hiện lúc T − 1 giờ và tự đổi khi tới giờ. Màn "Lần uống hôm nay" dùng cùng quy tắc (sửa 06/12/2026, trước đây mở "Đã uống" sớm 2 giờ). "Đã uống" vẫn ghi theo giờ bấm.

"Uống sớm?" chỉ trong 1 giờ trước giờ uống: chủ dự án yêu cầu 05/12/2026.

### Ẩn thẻ khi chưa tới giờ (chủ dự án duyệt 05/12/2026)

Trước giờ uống thẻ chỉ là gợi ý và chiếm chỗ ở Hôm nay, nên ẩn được. Từ đúng giờ uống thẻ là việc cần làm, luôn hiện và không có ✕.

```
Đủ chỗ                                       Màn 360 dp, trong 1 giờ trước
┌────────────────────────────────────────┐   ┌──────────────────────────────┐
│ ( 💊 )  Lần uống 21:00  ‹Uống sớm?›  ✕ │   │ ( 💊 )  Lần uống 21:00     ✕ │
│         Sản phẩm thử 4                 │   │         Sản phẩm thử 4       │
└────────────────────────────────────────┘   │         ‹Uống sớm?›          │
                                             └──────────────────────────────┘
```

- ✕ thay mũi tên ›; chạm cả hàng vẫn mở "Lần uống hôm nay".
- Chạm ✕: ẩn thẻ của lần uống đó (cùng ngày, cùng giờ), không chừa chỗ; snack "Đã ẩn thẻ tới {giờ}" kèm "Hoàn tác". Đúng giờ thẻ tự hiện lại với "Đã uống". Lần uống giờ khác không bị ẩn theo.
- Không hiện thẻ của lần uống sau thay vào chỗ lần đã ẩn.

**Tôi → Hiển thị** gom các thẻ gợi ý vào một mục:

```
│ Thẻ ở màn Hôm nay                          │
│ Bạn có biết                         [ ●  ] │
│   Mỗi ngày một câu từ quy tắc lịch…        │
│ Lần uống sắp tới                    [ ●  ] │
│   Hiện thẻ từ 1 giờ trước giờ uống. Tắt…   │
```

- "Lần uống sắp tới" mặc định bật. Tắt: thẻ chỉ hiện từ đúng giờ uống. Vẫn xem trước được ở tab Bổ sung → "Lần uống hôm nay".
- Không tắt được: thẻ vượt giới hạn và dòng thận trọng (là cảnh báo). Thẻ "đã hoàn tất" và các thẻ nhắc khác giữ như cũ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ lần uống | Không có lịch: không có thẻ (như cũ) | Đang ghi: nút mờ (như cũ) | Ghi lỗi khi ẩn: snack "Chưa lưu được. Thử lại", thẻ còn | — |
| Tôi → Hiển thị | Cả hai công tắc bật | — | Ghi lỗi: snack "Chưa lưu được. Thử lại", công tắc giữ nguyên | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề | Lần uống {giờ} (như cũ) |
| Nút | Đã uống / Đã uống cả {n} / Uống sớm? / Đánh dấu / Đánh dấu cả {n} |
| ✕ (nhãn trợ năng) | Ẩn tới giờ uống |
| Snack sau khi ẩn | Đã ẩn thẻ tới {giờ} · Hoàn tác |
| Tôi → Hiển thị, tên mục | Thẻ ở màn Hôm nay |
| Công tắc | Bạn có biết · Lần uống sắp tới |
| Giải thích "Lần uống sắp tới" | Hiện thẻ từ 1 giờ trước giờ uống. Tắt thì thẻ chỉ hiện từ đúng giờ. |
| Bỏ | Xem tất cả › (thay bằng mũi tên › và chạm cả hàng) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp (hàng đầu), nút cao 44 dp như nút hiện nay
- [x] Không quảng cáo
