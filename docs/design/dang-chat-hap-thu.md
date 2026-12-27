# Thiết kế UX: Dạng chất trong viên bổ sung (hấp thu, hoạt tính)

Trạng thái: Đã duyệt (chủ dự án 23/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/dang-chat-hap-thu.md](../specs/dang-chat-hap-thu.md) (đã duyệt 23/12/2026)

Hai chỗ đổi, không thêm màn mới:

1. **Hôm nay, nhóm "Vitamin tổng hợp" khi mở:** dưới dòng chất có dòng dạng thụt vào, ghi tên dạng trên nhãn và lượng; tên thuộc danh sách dạng được làm nổi bật (đặc tả, mục Nguồn; chủ dự án chọn theo video) thì chữ nổi bật.
2. **Chi tiết chất:** tên dạng ở thẻ "Đóng góp" nổi bật như trên; thêm hai mục tham khảo "Dạng được làm nổi bật" và "Dạng trong viên bổ sung"; câu nào lấy từ NIH ODS có nút "Nguồn".

Ký hiệu trong wireframe: `«Tên»` là chữ nổi bật (mọi dạng trong danh sách, kể cả dạng không phải dạng hoạt động, cùng một kiểu) (độ đậm cao hơn và màu nhấn của theme, qua thành phần mới `FormNameText` của `design_system`); chữ không có `« »` là chữ phụ thường.

## Luồng người dùng

```mermaid
flowchart LR
  A[Hôm nay: mục Vitamin và khoáng chất] -->|chạm| B[Nhóm Vitamin tổng hợp mở]
  B --> C[Dòng chất + dòng dạng thụt vào]
  C -->|chạm dòng chất hay dòng dạng| D[Chi tiết chất]
  D --> E[Thẻ Đóng góp: tên dạng nổi bật]
  D --> F[Mục Dạng được làm nổi bật]
  D --> G[Mục Dạng trong viên bổ sung]
  F -->|Nguồn| H[Trang NIH ODS trong trình duyệt]
  G -->|Nguồn| H
```

Xem dạng của lọ mình: 1 chạm (mở nhóm). Xem câu NIH ODS: 2 chạm (mở nhóm, chạm dòng chất). Từ nhóm khác (Magie, Kẽm…) vào Chi tiết chất như hiện nay rồi thấy mục "Dạng trong viên bổ sung".

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, nhóm "Vitamin tổng hợp" (đã có) | Thêm dòng dạng dưới từng chất có ghi dạng trên nhãn | Tab Hôm nay | Chi tiết chất |
| Chi tiết chất (đã có) | Tên dạng nổi bật ở "Đóng góp"; hai mục tham khảo mới | Dòng chất ở Hôm nay, bảng chuông, Chi tiết sản phẩm | Trang NIH ODS (trình duyệt), "Nguồn số liệu" |

## Wireframe

### Hôm nay: nhóm "Vitamin tổng hợp" đã mở (ngày)

Ví dụ: đã ghi uống 1 viên B-complex và 2 viên multi.

```
┌──────────────────────────────────────┐
│ Vitamin tổng hợp                    ⌃│
│ Đủ 9/12 · 3 dưới mức                 │
│ ▮▮▮▮▮▮▮▮▮▯▯▯                         │
│ Vitamin B1               76 / 1,2 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     Thiamine HCl               75 mg │ ← dòng dạng: thụt so với tên chất, chữ phụ
│ Vitamin B2               52 / 1,3 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Riboflavin 5'-phosphate» 50 mg  │ ← dạng trong danh sách: chỉ tên nổi bật, lượng thường
│     Riboflavin                  2 mg │ ← lượng lớn trước
│ Vitamin B3 (niacin)       20 / 16 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Niacinamide»              20 mg │ ← trong danh sách (nicotinamid); trợ năng đọc
│                                      │   "dạng được làm nổi bật", không "dạng hoạt động"
│ Vitamin B5 (axit pantothenic) 25 / 5 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «D-Calcium Pantothenate»   25 mg │ ← đồng phân D; "DL-…" thì chữ thường
│ Vitamin B6               77 / 1,3 mg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Pyridoxal 5-Phosphate» ·        │ ← nhãn ghi chung một lượng cho hai dạng:
│     Pyridoxine Hydrochloride   75 mg │   một dòng, nối " · ", chỉ tên đầu nổi bật,
│                                      │   không chia lượng; tên quá dài thì xuống
│                                      │   tối đa 2 dòng rồi cắt "…"
│ Folate               680 / 400 µg DFE›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «L-5-Methyltetrahydrofolate»     │
│                           680 µg DFE │ ← tên + lượng không vừa một dòng: lượng xuống
│                                      │   dòng dưới, canh phải
│ Vitamin B12            324 / 2,4 µg ›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Methylcobalamin»         300 µg │
│     Cyanocobalamin             24 µg │
│ Biotin                 300 / 30 µg  ›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «D-Biotin»                300 µg │
│ Choline                 40 / 550 mg ›│ ← chất có lượng từ bổ sung nhưng nhãn không
│ ▓░░░░░░░░░                           │   ghi dạng: không có dòng dạng, giữ như cũ
│ Vitamin A            450 / 900 µg RAE›│
│ ▓▓▓▓▓░░░░░                           │
│     Retinyl palmitate      450 µg RAE│
│ Vitamin E                 …          ›│ ← chỉ từ thực phẩm: giữ như cũ
│ …                                    │
└──────────────────────────────────────┘
```

- **Dòng dạng** thuộc vùng chạm của dòng chất phía trên: chạm dòng chất hay dòng dạng đều mở Chi tiết chất của chất đó. Dòng dạng không có mũi tên, không có thanh, không chạm riêng.
- **Thụt vào:** bằng lề của hàng nguồn ở nhóm một chất (`nutrient-groups.md`, "Hàng nguồn" thụt vào), để mắt thấy dòng thuộc chất phía trên. Khoảng cách giữa các dòng dạng là khoảng cách dòng phụ, không đường kẻ.
- **Chữ:** cỡ và màu chữ phụ (như dòng phụ dạng ở hàng nguồn). Tên trong danh sách dùng `FormNameText(highlight: true)`: độ đậm cao hơn một bậc và màu nhấn của theme; không gạch chân, không nền, không chip, để dòng vẫn gọn. Lượng luôn chữ phụ thường, số canh bảng (`tabularNumberStyle`).
- **Tên:** đúng chữ dạng trên nhãn (`labelForm`), viết hoa chữ đầu (nhãn hay ghi "thiamine HCl"); không dịch, không đổi sang tên tiếng Việt, để người dùng so được với chữ in trên lọ.
- **Lượng:** cùng đơn vị với dòng chất (µg DFE, µg RAE, mg…), cùng số với phần đóng góp ở Chi tiết chất. Dòng thành phần không có lượng thì chỉ có tên.
- **Thứ tự:** lượng lớn trước; dòng không có lượng xếp cuối, theo thứ tự trên nhãn.
- **Thanh, số, màu cảnh báo, tóm tắt nhóm** không đổi. Nhóm khi gập không đổi.

### Hôm nay: nhiều hơn 3 dạng

```
│ Vitamin B12            1.524 / 2,4 µg›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Methylcobalamin»       1.000 µg │
│     «Adenosylcobalamin»       500 µg │
│     Cyanocobalamin             20 µg │
│     +1 dạng khác                     │ ← chữ phụ thường; đủ danh sách ở Chi tiết chất
```

- "+{n} dạng khác" cùng vùng chạm của dòng chất (mở Chi tiết chất), không mở tại chỗ.
- Ba dòng hiện là ba dòng lượng lớn nhất, kể cả khi dạng được làm nổi bật nằm ở dòng thứ tư (không đẩy nó lên trước, để không ngầm xếp hạng).

### Hôm nay: chế độ "7 ngày"

```
│ Trung bình 5 ngày có ghi (17/12–23/12)│
│ Vitamin B12          257 / 2,4 µg   ›│
│ ▓▓▓▓▓▓▓▓▓▓                           │
│     «Methylcobalamin»         240 µg │ ← trung bình mỗi ngày có ghi, như dòng chất
│     Cyanocobalamin             17 µg │
```

- Dòng dạng gộp mọi lần uống đã đánh dấu trong 7 ngày; lượng là trung bình mỗi ngày có ghi, cùng cách tính với số của dòng chất (`nutrients-7-day-view.md`). Dạng chỉ uống một ngày vẫn hiện, lượng chia theo số ngày có ghi.

### Hôm nay: cỡ chữ 200%

```
┌──────────────────────────────┐
│ Vitamin B12                 ›│
│ 324 / 2,4 µg                 │
│ ▓▓▓▓▓▓▓▓▓▓                   │
│   «Methylcobalamin»          │ ← tên một dòng riêng, lượng xuống dòng dưới;
│   300 µg                     │   thụt giảm còn nửa lề để tên có chỗ
│   Cyanocobalamin             │
│   24 µg                      │
└──────────────────────────────┘
```

- Từ 130% chữ, lượng xuống dòng dưới tên (như dòng đóng góp ở Chi tiết chất hiện nay); tên dài xuống tối đa 2 dòng rồi cắt "…". Không cắt lượng.

### Chi tiết chất: Vitamin B12

```
┌──────────────────────────────────────┐
│ ←  Chi tiết chất                     │
├──────────────────────────────────────┤
│ Vitamin B12                          │
│ [Hôm nay][7 ngày][30 ngày]           │
│ ┌──────────────────────────────────┐ │
│ │ Tổng 324 µg …  (thẻ tổng như cũ) │ │
│ └──────────────────────────────────┘ │
│ Đóng góp hôm nay                     │
│ ┌──────────────────────────────────┐ │
│ │ B-Complex · 1 viên        300 µg │ │
│ │ bổ sung · dạng «Methylcobalamin» │ │ ← chỉ tên dạng nổi bật trong dòng phụ
│ │ · nhãn 300 µg                    │ │
│ │                                  │ │
│ │ Multi · 2 viên             24 µg │ │
│ │ bổ sung · dạng Cyanocobalamin ·  │ │
│ │ nhãn 12 µg                       │ │
│ │ Cơ thể chuyển sang dạng hoạt động│ │ ← dòng phụ nhạt (chữ ghi chú), chỉ với dạng
│ │                                  │ │   trong danh sách chuyển đổi
│ │ Cá hồi · 100 g            3,2 µg │ │
│ │ thực phẩm                        │ │
│ └──────────────────────────────────┘ │
│ 7 ngày qua                           │
│ ┌──────────────────────────────────┐ │
│ │ (biểu đồ như cũ)                 │ │
│ └──────────────────────────────────┘ │
│ Dạng được làm nổi bật                │ ← mục mới, tiêu đề như "Đóng góp hôm nay"
│ ┌──────────────────────────────────┐ │
│ │ «Methylcobalamin»                │ │
│ │ Dạng hoạt động                   │ │ ← chữ ghi chú: "Dạng hoạt động" (mục active)
│ │ «Adenosylcobalamin»              │ │   hoặc câu NIH ODS của mục
│ │ Dạng hoạt động                   │ │
│ │ Cyanocobalamin, hydroxocobalamin:│ │ ← câu chuyển đổi (chữ ghi chú, không nổi bật)
│ │ cơ thể chuyển sang dạng hoạt động│ │
│ │ Nguồn: NIH ODS, Vitamin B12     ↗│ │ ← dòng chạm ≥ 48 dp, mở trình duyệt
│ └──────────────────────────────────┘ │
│ ┌──────────────────────────────────┐ │
│ │ Nguồn số liệu                   ›│ │ (như cũ)
│ └──────────────────────────────────┘ │
└──────────────────────────────────────┘
```

- **Thẻ "Đóng góp":** dòng phụ của dòng bổ sung đang là một chuỗi ("bổ sung · dạng … · nhãn … · tính giới hạn"); chỉ phần tên dạng đổi sang `FormNameText(highlight: true)` khi khớp danh sách. Nhãn ghi nhiều tên ("Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride") thì chỉ tên khớp nổi bật. Nhóm nhiều lần uống có dòng phụ "nhiều dạng" thì không nổi bật gì ở dòng nhóm; mở ra từng lần cũng không (dòng từng lần không ghi dạng).
- **Dòng "Cơ thể chuyển sang dạng hoạt động"** là dòng cuối của dòng phụ, kiểu chữ ghi chú (`context.noteText`), không nổi bật, không biểu tượng.
- Tên dạng khác: giữ như hiện nay, không chữ "không hoạt động", không chữ chê, không màu cảnh báo.
- **Mục "Dạng được làm nổi bật":** có ở B1, B2, B3, B5, B6, biotin, folate, B12 (B8 inositol chưa có Chi tiết chất). Mỗi dạng: tên (`nameVi`, nổi bật như ở Hôm nay để người dùng nhận ra cùng kiểu chữ), dưới là chữ ghi chú "Dạng hoạt động" (mục `active`) hoặc câu NIH ODS của mục (benfotiamin, nicotinamid). Dạng không có câu NIH ODS (D-pantothenat, D-biotin; từ 27/12/2026 cả FMN, FAD) chỉ có tên. Không nêu vì sao dạng nằm trong danh sách, không nêu tên người hay video. Hiện cả khi người dùng chưa uống gì: đây là phần tham khảo, như mức khuyến nghị.
- **Dòng "Nguồn":** `ListRow` có biểu tượng mở ngoài (thêm vào `AppIcons` nếu chưa có), chạm mở trang NIH ODS bằng `WebLinkService`. Trình đọc màn hình đọc "Nguồn: NIH ODS, Vitamin B12, mở trình duyệt".
- Thứ tự các mục: thẻ tổng, Đóng góp, 7 ngày qua, **Dạng được làm nổi bật**, **Dạng trong viên bổ sung**, Nguồn số liệu. Hai mục mới ở cuối vì là tham khảo, không đẩy số liệu của người dùng xuống.

### Chi tiết chất: Vitamin B3, Vitamin B5, Biotin (dạng không phải dạng hoạt động)

```
│ Dạng được làm nổi bật                │  (Vitamin B3 (niacin))
│ ┌──────────────────────────────────┐ │
│ │ «Nicotinamid»                    │ │
│ │ Không gây đỏ bừng da.            │ │ ← câu NIH ODS, chữ ghi chú
│ │ Nguồn: NIH ODS, Niacin          ↗│ │
│ └──────────────────────────────────┘ │

│ Dạng được làm nổi bật                │  (Vitamin B5 (axit pantothenic))
│ ┌──────────────────────────────────┐ │
│ │ «Đồng phân D (D-pantothenat,     │ │
│ │ D-panthenol)»                    │ │ ← không câu, không nút "Nguồn"
│ └──────────────────────────────────┘ │
│ Dạng trong viên bổ sung              │
│ ┌──────────────────────────────────┐ │
│ │ Chưa có nghiên cứu so sánh các   │ │
│ │ dạng.                            │ │
│ │ Nguồn: NIH ODS, Pantothenic Acid↗│ │
│ └──────────────────────────────────┘ │

│ Dạng được làm nổi bật                │  (Biotin)
│ ┌──────────────────────────────────┐ │
│ │ «D-biotin»                       │ │
│ └──────────────────────────────────┘ │
```

- Thẻ chỉ có tên khi mục không có câu NIH ODS; vẫn đủ vùng chạm vì thẻ không chạm được.

### Chi tiết chất: Magie (chỉ có "Dạng trong viên bổ sung")

```
│ 7 ngày qua                           │
│ ┌──────────────────────────────────┐ │
│ │ (biểu đồ như cũ)                 │ │
│ └──────────────────────────────────┘ │
│ Dạng trong viên bổ sung              │
│ ┌──────────────────────────────────┐ │
│ │ Magie aspartat, citrat, lactat,  │ │
│ │ clorid hấp thu tốt hơn magie oxid│ │
│ │ và magie sulfat.                 │ │
│ │ Lượng app tính không đổi theo    │ │ ← chữ ghi chú, ở mọi mục loại hấp thu/hoạt tính
│ │ dạng.                            │ │
│ │ Nguồn: NIH ODS, Magnesium       ↗│ │
│ └──────────────────────────────────┘ │
│ ┌──────────────────────────────────┐ │
│ │ Nguồn số liệu                   ›│ │
```

- Câu là `textVi` trong gói, chữ thân thường; không nổi bật tên dạng nào trong câu (tránh ngầm khuyên chọn).
- Dòng "Lượng app tính không đổi theo dạng." chỉ ở loại hấp thu và hoạt tính, trừ vitamin E (app đã đổi lượng theo dạng tự nhiên/tổng hợp): vitamin E thay bằng "App đã tính theo dạng trên nhãn khi nhãn ghi rõ."
- Không bao giờ có dạng nào của người dùng được đánh dấu "kém" ở đây; mục không nhắc tới sản phẩm đã ghi.

### Chi tiết chất: Folate (hai mục, hai câu)

```
│ Dạng được làm nổi bật                │
│ ┌──────────────────────────────────┐ │
│ │ «5-MTHF (L-methylfolat)»         │ │
│ │ Dạng hoạt động                   │ │
│ │ Nguồn: NIH ODS, Folate          ↗│ │
│ └──────────────────────────────────┘ │
│ Dạng trong viên bổ sung              │
│ ┌──────────────────────────────────┐ │
│ │ 5-MTHF hấp thu bằng hoặc hơn axit│ │
│ │ folic.                           │ │
│ │ CDC vẫn khuyên người có thể mang │ │ ← câu thứ hai luôn đi cùng câu đầu, cùng thẻ,
│ │ thai dùng 400 µg axit folic mỗi  │ │   cùng cỡ chữ (không thu nhỏ thành ghi chú)
│ │ ngày, kể cả khi có đột biến MTHFR│ │
│ │ Nguồn: NIH ODS, Folate          ↗│ │
│ └──────────────────────────────────┘ │
```

### Chi tiết chất: chất "như nhau" và "chưa có dữ liệu"

```
│ Dạng trong viên bổ sung              │
│ ┌──────────────────────────────────┐ │
│ │ Chưa có nghiên cứu so sánh các   │ │  (axit pantothenic)
│ │ dạng.                            │ │
│ │ Nguồn: NIH ODS, Pantothenic Acid↗│ │
│ └──────────────────────────────────┘ │
```

- Chất không có mục nào (kẽm, vitamin A, CoQ10…): không có tiêu đề, không thẻ trống, không khoảng trống; màn như hiện nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay, nhóm "Vitamin tổng hợp" | Chưa ghi uống gì, chỉ thực phẩm, nhãn không ghi dạng, lịch chưa đánh dấu: không có dòng dạng, nhóm đúng như hiện nay (golden không đổi) | Không có: dòng dạng tính từ nhật ký đã đọc sẵn cho Hôm nay, không có vòng xoay riêng | Như hiện nay (đọc nhật ký lỗi thì cả màn báo lỗi) | Dòng chất vượt giới hạn giữ màu và cờ như cũ; dòng dạng không đổi màu theo cảnh báo |
| Chi tiết chất, thẻ "Đóng góp" | Không có đóng góp: "Chưa có đóng góp…" như hiện nay | Như hiện nay | Như hiện nay | Như hiện nay |
| Chi tiết chất, hai mục tham khảo | Chất không có dữ liệu, hoặc gói cũ không có `activeForms`/`formNotes`: không hiện mục | Không có: dữ liệu đọc từ gói đã nạp | Mở "Nguồn" lỗi (không có trình duyệt): thông báo ngắn "Không mở được trang này." như màn "Nguồn số liệu" | Không có |

Biên:

- Nhãn ghi dạng lạ hay không khớp mẫu nào: hiện tên như nhãn, chữ thường, không nổi bật.
- Cùng dạng từ hai sản phẩm (so không phân biệt hoa thường, bỏ dấu): một dòng, cộng lượng, tên lấy theo sản phẩm có lượng lớn hơn.
- Một dòng nhãn có nhiều tên nhưng mỗi tên có lượng riêng (hai dòng thành phần): hai dòng dạng.
- Chế độ thận trọng: không đổi gì thêm; hai mục tham khảo vẫn hiện (là câu nguồn, không phải lời khuyên), dòng nhắc chung của chế độ thận trọng giữ ở đầu màn như cũ.
- Ẩn số calo: không liên quan (không có số calo ở phần này).

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng dạng (Hôm nay) | {tên dạng trên nhãn} {lượng} {đơn vị}; không có lượng thì chỉ {tên} |
| Dòng dạng nhiều tên chung lượng | {tên 1} · {tên 2} {lượng} {đơn vị} |
| Dòng còn lại | +{n} dạng khác |
| Trợ năng, dòng dạng hoạt động (mục `active`) | {tên}, dạng hoạt động, {lượng đọc đủ chữ} (vd. "Methylcobalamin, dạng hoạt động, 300 microgam") |
| Trợ năng, dòng dạng nổi bật khác | {tên}, dạng được làm nổi bật, {lượng đọc đủ chữ} (vd. "Niacinamide, dạng được làm nổi bật, 20 miligam") |
| Trợ năng, dòng dạng thường | {tên}, {lượng đọc đủ chữ} |
| Trợ năng, dòng chất có dòng dạng | đọc dòng chất như cũ, rồi "Dạng trên nhãn:" và từng dòng dạng, rồi "chạm để xem chi tiết" |
| Đóng góp, dòng phụ (đã có) | bổ sung · dạng {tên} · nhãn {lượng} {đơn vị} · tính giới hạn |
| Đóng góp, dòng chuyển đổi | Cơ thể chuyển sang dạng hoạt động |
| Tiêu đề mục | Dạng được làm nổi bật |
| Ghi chú dưới tên (mục `active`) | Dạng hoạt động |
| Câu kèm B3 | Không gây đỏ bừng da. |
| Tiêu đề mục | Dạng trong viên bổ sung |
| Câu kèm benfotiamin | Dạng tổng hợp, cơ thể chuyển thành thiamin. |
| Câu chuyển đổi B12 | Cyanocobalamin, hydroxocobalamin: cơ thể chuyển sang dạng hoạt động. |
| Ghi chú mục hấp thu/hoạt tính | Lượng app tính không đổi theo dạng. |
| Ghi chú mục vitamin E | App đã tính theo dạng trên nhãn khi nhãn ghi rõ. |
| Dòng nguồn | Nguồn: NIH ODS, {tên trang} |
| Trợ năng dòng nguồn | Nguồn: NIH ODS, {tên trang}, mở trình duyệt |
| Lỗi mở nguồn (đã có, `sourcesLinkFailed`) | Không mở được trang này. |
| Câu so sánh | `textVi` trong gói, theo bảng "So sánh dạng" của đặc tả (vd. "Magie aspartat, citrat, lactat, clorid hấp thu tốt hơn magie oxid và magie sulfat.") |

Tên dạng trong mục "Dạng được làm nổi bật" là `nameVi` trong gói: Thiamin pyrophosphat; Benfotiamin; Riboflavin 5'-phosphat (FMN); Flavin adenin dinucleotit (FAD); Nicotinamid; Đồng phân D (D-pantothenat, D-panthenol); Pyridoxal 5'-phosphat (P5P, PLP); D-biotin; Myo-inositol, chiro-inositol (chưa có chỗ hiện); 5-MTHF (L-methylfolat); Methylcobalamin; Adenosylcobalamin. "NIH ODS" là tên cơ quan nguồn, đã dùng ở "Nguồn số liệu", không phải tên viết tắt của chuẩn.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: danh sách làm nổi bật theo chủ dự án, không kèm lý do, không nêu tên người hay video; câu kèm theo chỉ từ NIH ODS; chỉ gọi "dạng hoạt động" khi NIH ODS gọi vậy; không "nên chọn", "ưu tiên", "bắt buộc", "nên tránh", "tốt nhất", "chuẩn"; dạng khác không bị chê; không xếp dạng hoạt động lên trước trong danh sách.
- [x] Ẩn số calo được tôn trọng: phần này không có số calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: xem dạng 1 chạm, xem câu nguồn 2 chạm; không đổi thao tác ghi.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: lượng xuống dòng từ 130%; dòng dạng nằm trong vùng chạm của dòng chất; dòng "Nguồn" ≥ 48 dp; màu nhấn của theme đạt AA trên nền thẻ (kiểm trong test của `FormNameText`); không chỉ dựa vào màu (độ đậm khác và trợ năng đọc "dạng hoạt động").
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo; Hôm nay và Chi tiết chất không bao giờ có.
- [x] Mỗi trạng thái có thiết kế: trống, đang xử lý, lỗi, cảnh báo ở bảng trên.
- [x] Chỉ dùng thành phần của `design_system`: thêm `FormNameText` (tên dạng, có hoặc không nổi bật) kèm test; dòng dạng là biến thể dòng phụ đã có, không viết tay màu, cỡ chữ, độ đậm.
- [x] Không đổi số: thanh, số, cảnh báo, tóm tắt nhóm giữ nguyên.
