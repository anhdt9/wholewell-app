# Thiết kế UX: Đọc nhãn bổ sung chính xác và giữ dạng của chất

Trạng thái: Đã duyệt (chủ dự án 13/12/2026)
Đặc tả: [docs/specs/label-reading-accuracy.md](../specs/label-reading-accuracy.md)

Phạm vi: phần có giao diện của đặc tả. Gồm dạng trên nhãn (mục 3, PR 2), "Chưa nhận ra" và kiểm số theo % trên nhãn (mục 4, 5, PR 3). Thêm ảnh hàng trên nhãn dưới mỗi dòng: bổ sung khi thiết kế, xem mục cuối. Mục 1, 2, 6 (dựng bảng, bộ đọc, bộ thử) không đổi giao diện.

## Luồng người dùng

```mermaid
flowchart LR
  A[Chụp nhãn / chọn ảnh] --> B[Đọc nhãn]
  Q[Quét mã vạch có trong thư viện nhãn] --> C
  B --> C[Xác nhận thành phần]
  C -->|Sửa| D[Bảng Sửa dòng]
  C -->|Thêm ở mục Chưa nhận ra| D
  D --> C
  C -->|Lưu| E[Chi tiết sản phẩm]
  E -->|Uống| F[Chi tiết chất: đóng góp theo nguồn]
```

Số lần chạm của luồng chính không đổi. Dạng trên nhãn được điền sẵn, người dùng chỉ xem. Mục "Chưa nhận ra" không chặn nút Lưu.

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Xác nhận thành phần | Dòng phụ có dạng trên nhãn; ảnh hàng dưới dòng; câu cần kiểm mới; mục "Chưa nhận ra" | Chụp nhãn, quét mã vạch, sửa sản phẩm | Bảng Sửa dòng, Chi tiết sản phẩm |
| Bảng Sửa dòng | Ô chữ "Dạng trên nhãn"; đổi tên ô chọn cách tính | Xác nhận thành phần | Xác nhận thành phần |
| Chi tiết sản phẩm | Dòng phụ của thành phần có dạng trên nhãn | Kho, lịch | (giữ như cũ) |
| Chi tiết chất | Dòng đóng góp từ bổ sung có dạng trên nhãn | Hôm nay, Chất | (giữ như cũ) |

## Wireframe

### Xác nhận thành phần (nhãn B-complex)

```
┌────────────────────────────────────────┐
│ ←  Xác nhận thành phần                 │
├────────────────────────────────────────┤
│ Kiểm tra và đánh dấu xác nhận từng     │
│ dòng trước khi lưu.                    │
│ ┌────────────────────────────────────┐ │
│ │ ⚠ Còn 2 dòng cần kiểm. Bấm Sửa ở   │ │
│ │   từng dòng.                       │ │
│ └────────────────────────────────────┘ │
│                     ☑ Chọn tất cả (10) │
│ ┌────────────────────────────────────┐ │
│ │ ☐ Thiamin                 ✎  🗑    │ │
│ │   6 mg · thiamine HCl              │ │
│ │   ▒▒ Thiamin (as thiamine HCl) 6mg▒│ │  ← ảnh hàng trên nhãn
│ ├────────────────────────────────────┤ │
│ │ ☐ Riboflavin              ✎  🗑    │ │
│ │   65 mg · riboflavin 5'-phosphate  │ │
│ │   ⚠ Số này chưa khớp với % in trên │ │
│ │   nhãn (500%): theo đó khoảng      │ │
│ │   6,5 mg. Bấm Sửa để so với nhãn.  │ │
│ │   ▒▒ Riboflavin (as ...) 6.5mg 500%│ │
│ ├────────────────────────────────────┤ │
│ │ ☐ Folate                  ✎  🗑    │ │
│ │   680 µg DFE · L-5-MTHF            │ │
│ │   ▒▒ Folate (as L-5-MTHF) 680mcg D▒│ │
│ ├────────────────────────────────────┤ │
│ │ ☐ Canxi                   ✎  🗑    │ │
│ │   calcium carbonate · nhãn 500 mg  │ │
│ │   → nguyên tố 200 mg               │ │
│ ├────────────────────────────────────┤ │
│ │ ⊕ Thêm dòng thành phần             │ │
│ └────────────────────────────────────┘ │
│                                        │
│ Chưa nhận ra (2)                       │
│ Hàng có số trên nhãn nhưng app chưa    │
│ biết là chất gì. Thêm nếu cần.         │
│ ┌────────────────────────────────────┐ │
│ │ Inositol 25 mg             [Thêm]  │ │
│ │ ▒▒ Inositol 25mg ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ │ │
│ ├────────────────────────────────────┤ │
│ │ PABA 10 mg                 [Thêm]  │ │
│ └────────────────────────────────────┘ │
│ ┌────────────────────────────────────┐ │
│ │ Chữ đã đọc từ ảnh (42 dòng)      ▾ │ │
│ └────────────────────────────────────┘ │
├────────────────────────────────────────┤
│        Đã xác nhận 0/10                │
│ [            Lưu sản phẩm            ] │
└────────────────────────────────────────┘
```

**Dòng phụ của mỗi dòng thành phần** (thứ tự, nối bằng " · "):

| Trường hợp | Dòng phụ |
|---|---|
| Có dạng trên nhãn, chất không cần đổi dạng (nhóm B, B12, C, D, K…) | `6 mg · thiamine HCl` |
| Có dạng trên nhãn, hợp chất có tỷ lệ nguyên tố (canxi, sắt, magie…) | `calcium carbonate · nhãn 500 mg → nguyên tố 200 mg`. Dạng trên nhãn thế chỗ tên hợp chất tiếng Việt, không ghi hai lần. |
| Có dạng trên nhãn, app không xác định được cách tính (vitamin E, folate, hợp chất lạ) | `400 µg DFE · folate · tính thận trọng` |
| Folate có axit folic | giữ câu "trong đó axit folic …" hiện có, dạng trên nhãn đứng trước |
| Beta-caroten ghi theo khối lượng (thêm 25/12/2026, [đặc tả](../specs/label-scan-inventory.md) mục B1.8) | `6 mg · Beta-Carotene · tính là 3000 µg RAE`. Nhãn không ghi chữ dạng thì dùng tên của app: `6 mg · Beta-caroten · tính là 3000 µg RAE` |
| Không có dạng trên nhãn | như hiện nay |

- Dạng trên nhãn ghi **đúng chữ trên nhãn**, không dịch, vì người dùng so với chữ trên lọ. Nhiều dạng thì nối bằng dấu phẩy như trên nhãn: `calcium carbonate, calcium citrate`.
- Dòng phụ được xuống tối đa 3 dòng, dài hơn thì cắt "…". Bảng Sửa dòng hiện đủ chữ.
- Không thêm chữ "dạng" ở màn này: dòng đã đứng ngay dưới tên chất, ngắn hơn và dễ so với nhãn.

**Câu cần kiểm mới** (dùng chung kiểu `_LineNote` hiện có: biểu tượng cảnh báo cùng chữ, không chỉ dựa vào màu):

- Số lệch với % in trên nhãn (đặc tả mục 4): như dòng Riboflavin ở trên. Không có nút "Dùng số này": % trên nhãn đã làm tròn nên số ngụ ý chỉ là khoảng, người dùng tự nhập theo nhãn.
- Hàng có nhiều chất mà số lượng không khớp số tên (đặc tả mục 2): mỗi dòng không có lượng, câu "Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. Bấm Sửa và nhập theo nhãn."
- Nhãn chỉ ghi tên hợp chất khoáng, vd. "Magnesium oxide 400 mg" (thêm 25/12/2026, [đặc tả](../specs/label-scan-inventory.md) mục B1.8): dòng phụ `400 mg · Magnesium oxide`, dưới là câu nhắc. Số % in cạnh lượng khớp thì không nhắc.

**Ảnh hàng trên nhãn** (dưới mỗi dòng đọc từ ảnh):

- Một dải ảnh cắt từ ảnh đã chụp, đúng vùng của hàng đó sau khi xoay thẳng, cao khoảng 32 dp, rộng hết dòng, giữ tỷ lệ; ảnh dài hơn bề ngang thì thu nhỏ cho vừa.
- Mục đích: so số và dạng mà không phải cầm lọ lên đọc lại, nhất là khi cần kiểm.
- Chạm vào dải ảnh: mở ảnh đầy đủ ở hộp thoại, phóng to sẵn vào hàng đó, có nút Đóng. Không có thao tác khác.
- Không có dải ảnh khi: dòng đến từ thư viện nhãn (quét mã vạch), dòng thêm tay, hoặc không xác định được vùng của hàng. Dòng vẫn hiện bình thường.
- Ảnh chỉ nằm trong bộ nhớ đến khi rời màn, như ảnh nhãn hiện nay, không lưu vào nhật ký.

**Mục "Chưa nhận ra"**:

- Chỉ hiện khi có ít nhất một hàng. Nằm sau danh sách dòng, trước "Chữ đã đọc từ ảnh".
- Mỗi hàng: chữ đọc được của hàng (tên và lượng), dải ảnh hàng (nếu có), nút chữ "Thêm".
- Chạm "Thêm": mở bảng Sửa dòng tiêu đề "Thêm dòng", điền sẵn:
  - chất: nếu chữ của hàng khớp một chất app theo dõi thì chọn sẵn chất đó, không thì chọn "Chất khác" với tên lấy từ chữ của hàng;
  - lượng, đơn vị, dạng trên nhãn: từ hàng.
- Xác nhận bảng: dòng mới vào danh sách và đã đánh dấu xác nhận (sửa 17/12/2026, [flow-ux](flow-ux-2026-12-17.md): vừa bấm "Xác nhận" thì không bắt tích lại), hàng biến khỏi mục "Chưa nhận ra". Hủy thì hàng giữ nguyên.
- Không có nút "Bỏ qua" từng hàng: để nguyên tức là không thêm. Mục không tính vào số "Đã xác nhận", không chặn nút Lưu.

### Bảng Sửa dòng

```
┌────────────────────────────────────────┐
│ ✕  Sửa dòng                  Xác nhận  │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ ⚠ Số này chưa khớp với % in trên   │ │
│ │   nhãn (500%): theo đó khoảng      │ │
│ │   6,5 mg. So với nhãn.             │ │
│ └────────────────────────────────────┘ │
│ ▒▒ Riboflavin (as ...) 6.5mg 500% ▒▒▒ │  ← ảnh hàng (nếu có)
│ Chất                                   │
│ [ Riboflavin                       ▾ ] │
│ Lượng               Đơn vị             │
│ [ 65            ]   [ mg           ▾ ] │
│ Dạng trên nhãn (không bắt buộc)        │
│ [ riboflavin 5'-phosphate          ]   │
│ Chữ trên nhãn sau "as" hoặc trong      │
│ ngoặc. Chỉ để xem, không đổi cách tính.│
│                                        │
│ (chỉ với canxi, sắt, magie…)           │
│ Số trên nhãn tính theo                 │
│ [ Canxi cacbonat                   ▾ ] │
│ (chỉ với vitamin E / vitamin A)        │
│ Vitamin E tính theo                    │
│ [ Tự nhiên                         ▾ ] │
└────────────────────────────────────────┘
```

- Ô **"Dạng trên nhãn"** là ô chữ một dòng, tự xuống dòng khi dài, tối đa 120 ký tự, có nút xóa chữ. Có với mọi dòng, kể cả "Chất khác".
- Ô chọn cách tính hiện có đang tên "Dạng trên nhãn", đổi thành **"Số trên nhãn tính theo"** để khỏi trùng. Lựa chọn giữ nguyên: "Nguyên tố (elemental)", tên hợp chất, "Chưa rõ dạng (tính thận trọng)".
- "Dạng vitamin E", "Dạng vitamin A" đổi thành **"Vitamin E tính theo"**, **"Vitamin A tính theo"**, cùng lý do.
- Ô "Vitamin A tính theo" có thêm lựa chọn **"Khối lượng beta-caroten (2 µg = 1 µg vitamin A)"** (thêm 25/12/2026, kiểm toán dinh dưỡng D04). Chọn cách này thì ô Đơn vị có mg, µg, g thay cho µg RAE, µg, IU. Đơn vị đang chọn không còn hợp thì về đơn vị trên nhãn nếu hợp, không thì để trống cho người dùng chọn. App không tự đổi số.
- Gõ dạng trên nhãn **không** tự đổi ô cách tính. Khi chụp nhãn, bộ đọc điền cả hai từ cùng chữ trên nhãn. Sau đó người dùng sửa ô nào thì chỉ ô đó đổi, để không có thay đổi ngầm ảnh hưởng tới cảnh báo.
- Câu cần kiểm hiện thành thẻ cảnh báo ở đầu bảng, như các câu cần kiểm hiện có.

### Chi tiết sản phẩm: thành phần mỗi khẩu phần

```
│ Thành phần mỗi khẩu phần (10)          │
│ ┌────────────────────────────────────┐ │
│ │ Thiamin                     6 mg   │ │
│ │ thiamine HCl                       │ │
│ ├────────────────────────────────────┤ │
│ │ Vitamin B12                12 µg   │ │
│ │ methylcobalamin                    │ │
│ ├────────────────────────────────────┤ │
│ │ Canxi                     200 mg   │ │
│ │ calcium carbonate · nhãn 500 mg    │ │
│ ├────────────────────────────────────┤ │
│ │ Vitamin E                  15 mg   │ │
│ │ d-alpha tocopherol                 │ │
│ └────────────────────────────────────┘ │
│ Không có mức tham chiếu                │
│ ┌────────────────────────────────────┐ │
│ │ Inositol                    25 mg  │ │
│ │ myo-inositol                       │ │
│ └────────────────────────────────────┘ │
```

- Có dạng trên nhãn: thế chỗ tên dạng tiếng Việt ở đầu dòng phụ. Phần còn lại giữ như cũ: số trên nhãn khi khác số app dùng, câu "chưa rõ dạng" của vitamin E.
- Chất không có mức tham chiếu: hiện nay không có dòng phụ. Có dạng trên nhãn thì dòng phụ chỉ ghi dạng.
- Sản phẩm lưu trước bản này không có dạng trên nhãn: hiện như cũ.
- Không có dạng trên nhãn mà app đã xếp dạng cho vitamin A, vitamin E, folate: ghi tên dạng bằng tiếng Việt, không ghi mã nội bộ như `beta_carotene` (sửa 25/12/2026). Chi tiết chất cũng vậy. Các tên ở bảng "Nội dung chữ".

### Chi tiết chất: đóng góp theo nguồn

```
│ ┌────────────────────────────────────┐ │
│ │ B-Complex · 1 viên          12 µg  │ │
│ │ bổ sung · dạng methylcobalamin     │ │
│ └────────────────────────────────────┘ │
```

- Dạng trên nhãn thế chỗ tên dạng tiếng Việt trong "dạng …". Phần còn lại giữ như cũ, gồm "nhãn …" và câu tính hay không tính vào giới hạn.
- Dạng lấy theo **lần uống**: khi ghi lần uống, app lưu dạng trên nhãn kèm các số của lần đó, như các số khác của lần uống. Sửa sản phẩm sau đó không đổi lần đã ghi. Lần uống ghi trước bản này hiện như cũ.
- Nhóm nhiều lần uống: các lần cùng dạng thì ghi dạng, khác nhau thì "nhiều dạng" như hiện nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Xác nhận thành phần | Không đọc được dòng nào: câu hiện có "Chưa có dòng thành phần nào."; mục "Chưa nhận ra" vẫn hiện nếu có hàng | Đọc ảnh: như hiện nay (màn chụp nhãn) | Không cắt được ảnh hàng: bỏ dải ảnh, dòng vẫn hiện | Câu cần kiểm ở từng dòng và thẻ "Còn n dòng cần kiểm" |
| Bảng Sửa dòng | Dạng trên nhãn để trống: ô trống, không báo lỗi | Không có | Không có lỗi mới (ô không bắt buộc) | Thẻ cần kiểm ở đầu bảng |
| Chi tiết sản phẩm | Không có dạng: như cũ | Như cũ | Như cũ | Như cũ |
| Chi tiết chất | Không có dạng: như cũ | Như cũ | Như cũ | Cảnh báo vượt giới hạn giữ như cũ; dạng trên nhãn không đổi cảnh báo |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng phụ có dạng | `{lượng} {đơn vị} · {dạng trên nhãn}` |
| Dòng phụ hợp chất | `{dạng trên nhãn} · nhãn {lượng} → nguyên tố {lượng} {đơn vị}` |
| Dòng phụ không rõ cách tính | `{lượng} {đơn vị} · {dạng trên nhãn} · tính thận trọng` |
| Dòng phụ beta-caroten ghi theo khối lượng (duyệt cùng PR beta-caroten) | `{lượng} {đơn vị} · {dạng trên nhãn} · tính là {số} µg RAE` |
| Câu cần kiểm: số lệch % | Số này chưa khớp với % in trên nhãn ({phần trăm}%): theo đó khoảng {số} {đơn vị}. Bấm Sửa để so với nhãn. |
| Câu cần kiểm: đã đọc theo % (duyệt 13/12/2026) | Số này đọc theo % in trên nhãn ({phần trăm}%): {số} {đơn vị}. Bấm Sửa nếu khác nhãn. |
| Thẻ ở bảng Sửa dòng: đã đọc theo % | Số này đọc theo % in trên nhãn ({phần trăm}%): {số} {đơn vị}. So với nhãn rồi bấm Xác nhận. |
| Câu cần kiểm: hàng nhiều chất | Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. Bấm Sửa và nhập theo nhãn. |
| Câu cần kiểm: nhãn ghi tên hợp chất (duyệt cùng PR sửa D04) | Nhãn ghi tên hợp chất, số này có thể nhiều hơn lượng {chất} thật. Bấm Sửa để so với nhãn. |
| Thẻ ở bảng Sửa dòng: nhãn ghi tên hợp chất (duyệt cùng PR sửa D04) | Số này có thể là của cả hợp chất, nhiều hơn lượng {chất} thật. Nhãn có ghi riêng lượng {chất} thì nhập số đó. Nếu không, bấm Xác nhận: app tính cả số này là {chất}. |
| Tiêu đề mục | Chưa nhận ra ({số}) |
| Mô tả mục | Hàng có số trên nhãn nhưng app chưa biết là chất gì. Thêm nếu cần. |
| Nút ở mỗi hàng | Thêm |
| Nhãn đọc màn hình của nút | Thêm {chữ của hàng} |
| Nhãn đọc màn hình của dải ảnh | Ảnh hàng trên nhãn: {chữ của hàng}. Chạm để phóng to. |
| Hộp thoại ảnh | Ảnh nhãn · nút Đóng |
| Ô chữ | Dạng trên nhãn (không bắt buộc) |
| Gợi ý dưới ô | Chữ trên nhãn sau "as" hoặc trong ngoặc. Chỉ để xem, không đổi cách tính. |
| Ô chọn hợp chất (đổi tên) | Số trên nhãn tính theo |
| Ô chọn vitamin E (đổi tên) | Vitamin E tính theo |
| Ô chọn vitamin A (đổi tên) | Vitamin A tính theo |
| Lựa chọn thêm ở ô vitamin A (duyệt cùng PR beta-caroten) | Khối lượng beta-caroten (2 µg = 1 µg vitamin A) |
| Tên dạng khi nhãn không ghi dạng, ở Chi tiết sản phẩm và Chi tiết chất (duyệt cùng PR beta-caroten) | Retinol / Beta-caroten / Axit folic / Folate tự nhiên, methylfolate / Tự nhiên (d-alpha) / Tổng hợp (dl-alpha) |
| Ô chọn folate (thêm 17/12/2026) | Folate tính theo: Axit folic (tính giới hạn) / Folate tự nhiên, methylfolate (không tính giới hạn) / Chưa rõ dạng (tính thận trọng) |
| Chi tiết chất | dạng {dạng trên nhãn} (dùng chuỗi `nutrientForm` hiện có) |

"% in trên nhãn" là cột %DV của nhãn. Không ghi "%DV" hay "Daily Value" trên giao diện.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không có "%DV", "DV", không gợi ý dạng nào tốt hơn.
- [x] Ẩn số calo được tôn trọng: không đụng tới calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: không thêm bước. Dạng điền sẵn; "Chưa nhận ra" không bắt buộc.
- [x] Cỡ chữ 200%: dòng phụ xuống dòng; ở bảng Sửa dòng, lượng và đơn vị xếp dọc như hiện nay. Dải ảnh giữ cao 32 dp vì là ảnh, không phải chữ. Nút "Thêm" và dải ảnh có vùng chạm ≥ 32 dp. Cảnh báo có biểu tượng và chữ, không chỉ màu.
- [x] Không quảng cáo ở màn cảnh báo: MVP không có quảng cáo.

## Bổ sung khi thiết kế (duyệt cùng thiết kế 13/12/2026, đã ghi vào đặc tả)

Ba điểm chưa có trong đặc tả đã duyệt. Đặc tả đã cập nhật theo:

1. **Ảnh hàng trên nhãn** dưới mỗi dòng và ở bảng Sửa dòng. Dùng vùng tọa độ của hàng mà bước dựng bảng (đặc tả mục 1) đã có. Làm ở PR 3, cùng "Chưa nhận ra".
2. **Lần uống lưu dạng trên nhãn.** Bảng `intake_lines` thêm cột `label_form`, cùng lần nâng lược đồ v12 với bảng `ingredients`. Đặc tả mục 3 ghi tên bảng là `product_ingredients`; tên đúng trong lược đồ là `ingredients`.
3. **Đổi tên ba ô chọn cách tính** trong bảng Sửa dòng ("Số trên nhãn tính theo", "Vitamin E tính theo", "Vitamin A tính theo") để không trùng với ô chữ "Dạng trên nhãn".
