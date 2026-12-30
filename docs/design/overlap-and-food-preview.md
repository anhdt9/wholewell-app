# Thiết kế UX: Chất trùng giữa các sản phẩm, báo trước khi ghi món

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/overlap-and-food-preview.md](../specs/overlap-and-food-preview.md)

> **Đổi 30/12/2026:** màn "Chất trùng" và dòng mở màn ở Thời gian biểu được thay bằng màn [Tổng các chất theo lịch](tong-chat-theo-lich.md). Mục "Cũng có trong sản phẩm khác" ở Chi tiết sản phẩm và phần báo trước khi ghi món giữ nguyên.

## Luồng người dùng

```mermaid
flowchart LR
  P[Chi tiết sản phẩm] -- có chất trùng --> PO[Mục 'Cũng có trong sản phẩm khác']
  PO -- chạm tên sản phẩm khác --> P2[Chi tiết sản phẩm đó]
  TT[Thời gian biểu] -- chạm 'Chất có trong nhiều sản phẩm' --> O[Màn Chất trùng]
  O -- chạm tên sản phẩm --> P2
  O -- chạm tên chất --> D[Chi tiết chất]
  F[Ghi món: chọn món, khẩu phần] -- tổng ngày sẽ vượt --> FC[Thẻ báo trước trên nút Lưu]
  FC -- bấm Lưu --> S[Lưu như hiện nay, phản hồi sau khi ghi]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Chi tiết sản phẩm (đổi) | Thêm mục "Cũng có trong sản phẩm khác" dưới thành phần | Danh sách sản phẩm | Chi tiết sản phẩm khác |
| Thời gian biểu (đổi) | Thêm dòng "Chất có trong nhiều sản phẩm ({n})" | Tab Bổ sung | Màn Chất trùng |
| Chất trùng (mới) | Mỗi chất trùng một thẻ: các sản phẩm, lượng theo lịch, tổng | Thời gian biểu | Chi tiết sản phẩm, Chi tiết chất |
| Ghi món (đổi) | Thẻ báo trước khi món làm tổng ngày vượt giới hạn | Ghi → Món ăn | Như hiện nay |

## Wireframe

### Chi tiết sản phẩm: mục "Cũng có trong sản phẩm khác"

```
│ Thành phần (mỗi khẩu phần)            │
│ │ Vitamin B6        25 mg             │
│ │ Vitamin B12       500 µg            │
│ │ …                                    │
│                                       │
│ Cũng có trong sản phẩm khác           │  ← SectionHeader
│ Chỉ xét sản phẩm đang có lịch uống.   │  ← SectionNote
│ │ Vitamin B6                          │  ← ListRow
│ │ Viên tổng hợp · 2 mg/khẩu phần    › │  ← ListSubRow, chạm mở sản phẩm đó
│ │ Vitamin B12                         │
│ │ Viên tổng hợp · 25 µg/khẩu phần   › │
```

- Chỉ hiện khi sản phẩm này đang có lịch và có chất trùng với sản phẩm khác đang có lịch.
- Chất có giới hạn an toàn đứng trước, rồi theo tên. Không có dấu ⚠ ở đây (dễ hiểu nhầm là đã vượt); việc vượt hay không xem ở màn Chất trùng.
- Không có tổng ở đây; tổng xem ở màn Chất trùng.

### Thời gian biểu: dòng mở màn Chất trùng

```
│ Thời gian biểu của tôi          [Bật] │
│ 08:00  Viên tổng hợp, Canxi D3        │
│ 22:00  Magie, Kẽm                     │
│ …                                     │
│ │ Chất có trong nhiều sản phẩm (3)  › │  ← ListRow
```

- Chỉ hiện khi có ít nhất một chất trùng giữa các sản phẩm đang có lịch.

### Màn "Chất trùng"

```
┌───────────────────────────────────────┐
│ ‹  Chất có trong nhiều sản phẩm       │
├───────────────────────────────────────┤
│ Theo lịch đang chạy. Chưa tính thức   │
│ ăn.                                   │  ← SectionNote
│                                       │
│ ┌───────────────────────────────────┐ │
│ │ Kẽm                             › │ │  ← AppCard; tiêu đề chạm mở Chi tiết chất
│ │ Viên kẽm        25 mg/ngày      › │ │  ← dòng sản phẩm, chạm mở sản phẩm
│ │ Viên tổng hợp   15 mg/ngày      › │ │
│ │ B-complex        5 mg/ngày      › │ │
│ │ ───────────────────────────────── │ │
│ │ Tổng theo lịch  45 mg/ngày        │ │
│ │ ⚠ Vượt giới hạn an toàn 40 mg     │ │  ← chữ màu cảnh báo khi vượt
│ │   (vượt 13%)                      │ │
│ └───────────────────────────────────┘ │
│ ┌───────────────────────────────────┐ │
│ │ Magie                           › │ │
│ │ Magie glycinate 200 mg/ngày     › │ │
│ │ Viên tổng hợp   100 mg/ngày     › │ │
│ │ ───────────────────────────────── │ │
│ │ Tổng theo lịch  300 mg/ngày       │ │
│ │ Giới hạn an toàn 350 mg · chỉ     │ │
│ │ tính bổ sung                      │ │  ← chưa vượt: chữ thường
│ └───────────────────────────────────┘ │
│ ┌───────────────────────────────────┐ │
│ │ Vitamin B12                     › │ │  ← chất không có giới hạn: không có dòng giới hạn
│ │ B-complex       500 µg/ngày     › │ │
│ │ Viên tổng hợp    25 µg/ngày     › │ │
│ │ ───────────────────────────────── │ │
│ │ Tổng theo lịch  525 µg/ngày       │ │
│ └───────────────────────────────────┘ │
└───────────────────────────────────────┘
```

- Thứ tự thẻ: chất đang vượt giới hạn theo lịch, rồi chất có giới hạn, rồi chất không có giới hạn; trong mỗi nhóm theo tên.
- "/ngày" là lượng theo lịch mỗi ngày. Lịch theo thứ trong tuần: lấy ngày nhiều nhất và ghi "(ngày nhiều nhất)" sau số, như thẻ "Lịch này vượt giới hạn an toàn" hiện nay.
- Phạm vi giới hạn hẹp (magie, vitamin A, folate, niacin, vitamin E): dòng giới hạn ghi thêm phạm vi ngắn ("chỉ tính bổ sung", "chỉ tính retinol", "chỉ tính axit folic", "chỉ tính bổ sung và thực phẩm tăng cường"); tổng ở dòng "Tổng theo lịch" là phần tính vào giới hạn.
- Tổng và giới hạn hiện theo đơn vị của chất mang giới hạn: folate là µg axit folic, vitamin A là µg retinol (sửa 25/12/2026, D06; duyệt cùng PR). Khi phần tính vào giới hạn của một sản phẩm khác lượng của nó (axit folic trong folate, beta-caroten, vitamin E tổng hợp, canxi hay sắt chưa rõ dạng), mọi dòng sản phẩm trong thẻ có thêm dòng phụ ghi phần đó, để cộng lại đúng bằng tổng:

```
│ │ Folate                          › │ │
│ │ B-complex     1020 µg DFE/ngày  › │ │
│ │ 600 µg axit folic                 │ │  ← dòng phụ
│ │ Viên tổng hợp 1020 µg DFE/ngày  › │ │
│ │ 600 µg axit folic                 │ │
│ │ ───────────────────────────────── │ │
│ │ Tổng theo lịch 1200 µg axit       │ │
│ │ folic/ngày                        │ │
│ │ ⚠ Vượt giới hạn an toàn 1000 µg   │ │
│ │   (vượt 20%) · chỉ tính axit folic│ │
```

- Khi vượt: thêm một dòng "Hỏi bác sĩ hoặc dược sĩ nếu cần." (dùng lại chuỗi có sẵn của thẻ lịch vượt giới hạn). Không có câu khuyên bỏ sản phẩm.

### Ghi món: thẻ báo trước

```
│ Gan lợn                               │
│ Khẩu phần  [ 100 ] g                  │
│ Bữa  [Trưa ▾]   Giờ  [12:15]          │
│                                       │
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Sau món này sẽ vượt giới hạn    │ │  ← NoticeCard tone lỗi, như màn ghi lần uống
│ │   an toàn:                        │ │
│ │ Vitamin A (retinol) 6.200 / 3.000 │ │
│ │ µg (vượt 107%)                    │ │
│ └───────────────────────────────────┘ │
│                                       │
│ [            Lưu            ]         │
```

- Cùng vị trí, thành phần và cách viết số với thẻ "Sau lần này sẽ vượt giới hạn an toàn:" của màn ghi lần uống.
- Thẻ cập nhật 300 ms sau khi đổi khẩu phần, bữa hoặc giờ; trong lúc chờ giữ thẻ cũ (không nháy).
- Không chặn nút Lưu; Lưu xong là phản hồi sau khi ghi như hiện nay.
- Ghi nhiều món một bữa: thẻ tính cả các món đã ghi trước trong cùng phiên (vì đã lưu vào nhật ký).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chi tiết sản phẩm, mục trùng | Không có chất trùng hoặc sản phẩm không có lịch: không hiện mục | Không có (tính từ dữ liệu đã đọc của màn) | Như màn hiện nay | Không có cảnh báo ở đây |
| Chất trùng | Không còn chất trùng (ví dụ vừa xóa lịch): `EmptyState` "Không có chất nào có trong nhiều sản phẩm đang có lịch." | `DelayedProgress` khi đọc | `ErrorState` "Chưa đọc được lịch uống." + "Thử lại" | Thẻ chất vượt: dòng ⚠ màu cảnh báo, đứng đầu danh sách |
| Ghi món | Món không có chất tính giới hạn: không có thẻ | Chờ 300 ms: giữ thẻ cũ | Tính lỗi: không hiện thẻ (không chặn ghi), ghi lỗi vào nhật ký lỗi | Thẻ báo trước |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Chi tiết sản phẩm, tiêu đề mục | Cũng có trong sản phẩm khác |
| Chi tiết sản phẩm, ghi chú | Chỉ xét sản phẩm đang có lịch uống. |
| Dòng sản phẩm khác | {tên sản phẩm} · {lượng} {đơn vị}/khẩu phần |
| Thời gian biểu, dòng | Chất có trong nhiều sản phẩm ({n}) |
| Màn Chất trùng, tiêu đề | Chất có trong nhiều sản phẩm |
| Màn Chất trùng, ghi chú | Theo lịch đang chạy. Chưa tính thức ăn. |
| Dòng sản phẩm trong thẻ | {tên sản phẩm}   {lượng} {đơn vị}/ngày |
| Dòng phụ của sản phẩm, folate và vitamin A (duyệt cùng PR sửa D06) | {lượng} µg axit folic · {lượng} µg retinol |
| Dòng phụ của sản phẩm, chất khác (duyệt cùng PR sửa D06) | {lượng} {đơn vị} tính vào giới hạn |
| Dòng tổng | Tổng theo lịch  {lượng} {đơn vị}/ngày{ (ngày nhiều nhất)} |
| Dòng tổng, folate và vitamin A (duyệt cùng PR sửa D06) | Tổng theo lịch  {lượng} µg axit folic/ngày · {lượng} µg retinol/ngày |
| Giới hạn, chưa vượt | Giới hạn an toàn {ul} {đơn vị}{ · phạm vi} |
| Giới hạn, vượt | Vượt giới hạn an toàn {ul} {đơn vị} (vượt {p}%){ · phạm vi} |
| Phạm vi | chỉ tính bổ sung · chỉ tính retinol · chỉ tính axit folic · chỉ tính bổ sung và thực phẩm tăng cường |
| Khi vượt | Hỏi bác sĩ hoặc dược sĩ nếu cần. (chuỗi có sẵn) |
| Trống | Không có chất nào có trong nhiều sản phẩm đang có lịch. |
| Lỗi | Chưa đọc được lịch uống. · Thử lại |
| Ghi món, tiêu đề thẻ | Sau món này sẽ vượt giới hạn an toàn: |
| Ghi món, mỗi dòng | {chất} {lượng} / {ul} {đơn vị} (vượt {p}%) (cùng mẫu với màn ghi lần uống) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ liệt kê và tính tổng; khi vượt chỉ gợi ý hỏi bác sĩ hoặc dược sĩ; không khuyên bỏ hay giảm.
- [x] Ẩn số calo được tôn trọng: không có calo trong các phần mới.
- [x] Tối đa 3 lần chạm cho thao tác chính: ghi món không thêm chạm nào (thẻ tự hiện).
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: dòng sản phẩm trong thẻ xuống dòng số khi chật; mỗi dòng là `ListRow` đủ cao.
- [x] Không chỉ dùng màu: vượt có ⚠ và chữ "Vượt".
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
