# Thiết kế UX: Cải thiện cảnh báo vượt giới hạn và lưu ý lịch, đợt 1

Trạng thái: Đã duyệt (mục D sửa và duyệt lại 01/12/2026)
Đặc tả: [docs/specs/alerts-improve-1.md](../specs/alerts-improve-1.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi bổ sung] -- chọn sản phẩm, số viên --> B{Sau lần này vượt?}
  B -- có --> C[Khung hổ phách trên nút Lưu]
  B -- không --> D[Lưu như cũ]
  C -- Lưu vẫn được --> D
  H[Tab Hôm nay] -- Đã hiểu trên thẻ lưu ý --> H2[Thẻ lưu ý ẩn; chuông còn, bớt huy hiệu]
  H -- Xem chi tiết trên thẻ vượt --> N[Chi tiết chất] -- quay lại --> H3[Thẻ vượt ẩn; chuông còn, bớt huy hiệu]
  H -- chuông --> S[Bảng chuông: đủ hai phần] -- chạm một chất --> N
```

## Danh sách màn hình

| Màn | Mục | Thay đổi |
|---|---|---|
| Tab Hôm nay, thẻ vượt giới hạn | A | Dòng nguồn; câu khuyên theo nguồn |
| Bảng chuông | A, C, D | Dòng nguồn mỗi chất; lưu ý ghi tên sản phẩm; không có nút "Đã hiểu"; chạm chất thì tính đã đọc |
| Ghi bổ sung, Sửa lần uống | B | Khung báo trước trên nút Lưu |
| Tab Hôm nay, thẻ Lưu ý lịch | C, D | Như trước (xem trước 1 mục, Xem thêm / Thu gọn); ghi tên sản phẩm; "Đã hiểu" thì ẩn hẳn |
| Tab Hôm nay, thẻ vượt giới hạn | D | Chỉ chất chưa đọc; "Xem chi tiết" rồi quay lại thì ẩn |
| Thanh trên cùng, chuông | D | Hiện khi có cảnh báo hoặc lưu ý, kể cả đã đọc; huy hiệu chỉ đếm mục chưa đọc |

## Wireframe

### A. Thẻ vượt giới hạn (tab Hôm nay)

Có phần bổ sung:

```
┌────────────────────────────────────────┐  ← nền, viền hổ phách (như hiện nay)
│ ⚠ Vượt giới hạn an toàn                │
│ Phốt pho                     4796 mg   │
│ Giới hạn 4000 mg · vượt 796 mg (20%)   │
│ Từ bổ sung 600 mg · từ món ăn 4196 mg  │  ← mới, xám
│ ─────────────────────────────────────  │
│ Xem lại liều bổ sung; hỏi bác sĩ hoặc  │
│ dược sĩ nếu đang dùng theo đơn.        │
│                         Xem chi tiết › │
└────────────────────────────────────────┘
```

Chỉ từ món ăn:

```
│ Tất cả từ món ăn                       │  ← mới, xám
│ ─────────────────────────────────────  │
│ Lượng này đến từ món ăn trong ngày.    │  ← câu khuyên khác
│ Giới hạn an toàn là mức nạp trung bình │
│ mỗi ngày, không phải mức cho một bữa.  │
```

### B. Ghi bổ sung: khung báo trước

```
│ Số khẩu phần   [ 1 ]                   │
│ Giờ            08:30                   │
│                                        │
│ ┌────────────────────────────────────┐ │  ← nền, viền hổ phách
│ │ ⚠ Sau lần này sẽ vượt giới hạn an   │ │
│ │   toàn:                             │ │
│ │   Kẽm 80 / 40 mg (vượt 100%)        │ │  ← số và "(vượt …)" màu đỏ
│ └────────────────────────────────────┘ │
│ [               Lưu                  ] │  ← vẫn bấm được
```

- Khung hiện hoặc ẩn khi đổi sản phẩm hoặc số khẩu phần, sau 300 ms, không giật bố cục (AnimatedSize).

### C. Bảng chuông, phần lưu ý (không có nút "Đã hiểu")

```
│ ⓘ Lưu ý lịch hôm nay (2)               │
│ ┌────────────────────────────────────┐ │
│ │ Canxi có thể làm giảm hấp thu sắt   │ │
│ │ (chưa chắc chắn); có thể xếp hai    │ │
│ │ loại vào giờ khác nhau.             │ │
│ │ Canxi Carbonat 600 + Sắt 18 lúc     │ │  ← xám, thay "Lịch lúc 07:15 · 19:00"
│ │ 07:15; Canxi Carbonat 600 + Sắt 18  │ │
│ │ lúc 19:00                           │ │
│ └────────────────────────────────────┘ │
```

### C và D. Tab Hôm nay: thẻ Lưu ý lịch (như trước, thêm tên sản phẩm)

```
┌────────────────────────────────────────┐
│ ⓘ Lưu ý lịch                  Đã hiểu  │
│ Canxi hấp thu tốt nhất khi mỗi lần      │
│ không quá 500 mg.                       │
│ Canxi Carbonat 600 lúc 07:00            │  ← xám
│ ˅ Xem thêm 1 lưu ý                      │  ← mở ra: "˄ Thu gọn"
└────────────────────────────────────────┘
```

- Bấm "Đã hiểu": thẻ ẩn hẳn (không còn dòng "Lưu ý lịch (n)"). Loại lưu ý đã hiểu không lên Hôm nay nữa, kể cả khi đổi lịch hay sản phẩm; loại mới thì thẻ hiện riêng loại đó (đổi 02/01/2027, chủ dự án yêu cầu).

### D. Chuông và huy hiệu

```
Còn mục chưa đọc:            Đã đọc hết:
┌──────────────────────┐     ┌──────────────────────┐
│ ‹  Thứ 3, 1/12  ›  🔔③│     │ ‹  Thứ 3, 1/12  ›  🔔 │  ← chuông vẫn còn, không huy hiệu
└──────────────────────┘     └──────────────────────┘
```

- Huy hiệu = chất vượt chưa đọc + lưu ý chưa "Đã hiểu". Đỏ khi còn chất vượt chưa đọc, hổ phách khi chỉ còn lưu ý.
- Thẻ vượt giới hạn chỉ hiện chất chưa đọc (chất vượt gần nhất trong số đó). "Xem chi tiết" ghi đã đọc rồi mở Chi tiết chất; quay lại Hôm nay thì thẻ không còn (hoặc hiện chất chưa đọc khác).
- Mở bảng chuông không làm mất huy hiệu; chạm một chất trong bảng thì chất đó thành đã đọc.
- Cũng tính đã đọc: mở Chi tiết chất của chất đang vượt từ bất kỳ đâu (danh sách vi chất, bộ lọc) khi xem hôm nay; bảng phản hồi sau khi ghi báo chất đó mới vượt.
- Chất đã đọc, sau đó hết vượt (xóa, hoàn tác lần ghi) rồi vượt lại: ghi trong app thì bảng phản hồi báo lại (tính đã đọc); ghi từ nút trên thông báo thì chất đó thành chưa đọc, thẻ và huy hiệu đếm lại (sửa 05/12/2026).
- Lưu ý lịch nhớ theo loại: thẻ và huy hiệu chỉ tính loại chưa từng "Đã hiểu" (đổi 02/01/2027).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ vượt (A) | Không tách được: không có dòng nguồn | — | — | Như hiện nay |
| Ghi bổ sung (B) | Không vượt: không có khung | Đang tính: giữ khung cũ tới khi có kết quả | Lỗi tính: không có khung, vẫn lưu được | Khung hổ phách |
| Thẻ Lưu ý lịch (D) | Không lưu ý hoặc đã hiểu: không có thẻ | — | — | — |
| Chuông (D) | Không chất vượt và không lưu ý: không chuông; đã đọc hết: chuông không huy hiệu | Đang đọc dữ liệu: không chuông | Ghi "đã đọc" lỗi: thẻ vẫn hiện | Huy hiệu đỏ hoặc hổ phách |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng nguồn | Từ bổ sung {a} · từ món ăn {b} / Từ bổ sung {a} · từ thực phẩm tăng cường {b} / Tất cả từ món ăn / Tất cả từ bổ sung |
| Câu khuyên, chỉ từ món ăn | Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa. |
| Khung báo trước | Sau lần này sẽ vượt giới hạn an toàn: |
| Dòng chất trong khung | {chất} {sau} / {giới hạn} {đơn vị} (vượt {%}%) |
| Chi tiết lưu ý | {sp1} + {sp2} lúc {giờ}; … |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không gợi ý liều (chỉ đối chiếu với giới hạn)
- [x] Ẩn số calo được tôn trọng
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (đỏ trên nền hổ phách như thẻ hiện nay)
- [x] Không quảng cáo ở màn cảnh báo
