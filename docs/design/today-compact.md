# Thiết kế UX: Màn Hôm nay gọn hơn

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/today-compact.md](../specs/today-compact.md) (đã duyệt 09/12/2026)

Sửa 10/12/2026 (chủ dự án yêu cầu), các wireframe dưới đây giữ như lúc duyệt:
- **Dòng tóm tắt** của thẻ Năng lượng: "Trong khoảng khuyến nghị" thay cho "Cả ba trong khoảng khuyến nghị". Trình đọc màn hình vẫn đọc "… cả ba trong khoảng khuyến nghị" sau ba tỷ lệ.
- **Cột trạng thái** của bảng đạm, béo, carb và dòng chất xơ: chỉ còn biểu tượng (✓ xanh, ↑ ↓ hổ phách), bỏ chữ "Trong khoảng", "Cao hơn", "Thấp hơn", "Đủ". Biểu tượng khác hình nên không chỉ dựa vào màu; trình đọc màn hình đọc trạng thái trong nhãn của dòng như trước.
- **Tôi → Hiển thị:** công tắc theo độ quan trọng giảm dần, không theo thứ tự trên màn: Lần uống sắp tới, Năng lượng, Hiện số calo (vẫn cạnh Năng lượng), Nước uống, Bạn có biết; đơn vị vitamin D vẫn ở cuối.

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay] -- chạm một chất trong khung cảnh báo --> D[Chi tiết chất]
  T -- chạm dòng ✓ Cả ba trong khoảng --> E[Bảng đạm, béo, carb mở ra]
  E -- chạm lần nữa --> T
  T -- Xem tất cả n --> N[Nhật ký ngày]
  M[Tôi → Hiển thị] -- tắt Nước uống hoặc Năng lượng --> T2[Hôm nay không có thẻ đó]
  T2 -- bật lại --> T
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, khung "Cảnh báo hôm nay" | Mỗi chất hai dòng, chạm cả mục; bỏ nút "Xem chi tiết" và dòng nguồn | Tab Hôm nay | Chi tiết chất |
| Hôm nay, "Đã ghi hôm nay" | Tối đa 3 dòng | Tab Hôm nay | Nhật ký ngày, màn sửa của lần ghi |
| Hôm nay, thẻ Năng lượng | Cả ba nhóm trong khoảng: bảng thu thành dòng tóm tắt, chạm để mở | Tab Hôm nay | Chi tiết chất (chất xơ) |
| Tôi → Hiển thị | Thêm công tắc "Nước uống" và "Năng lượng"; xếp công tắc theo thứ tự thẻ trên Hôm nay | Tab Tôi | Quay lại |
| Bảng chuông, Chi tiết chất, Nhật ký ngày | Không đổi | | |

## Wireframe

Khung 360 dp, chữ 100%. Lề và kiểu chữ giữ như hiện nay.

### Phần 1. Khung "Cảnh báo hôm nay"

**Trước:**

```
┌──────────────────────────────────┐
│ Cảnh báo hôm nay (3)          ✕  │
│ Natri                   3324 mg  │
│ Giới hạn 2300 mg · vượt 1024 mg (45%)
│ Tất cả từ món ăn                  │
│                    Xem chi tiết › │
│ ──────────────────────────────── │
│ Kẽm                     48,2 mg  │
│ Giới hạn 40 mg · vượt 8,22 mg (21%)
│ Từ bổ sung 41 mg · từ món ăn 7,22 mg
│                    Xem chi tiết › │
│ ──────────────────────────────── │
│ Đường bổ sung                     │
│ 49,3 g hôm nay                    │
│ Vượt 10 g mỗi bữa: bữa sáng 17,3 g, bữa phụ 32 g
│ Chưa tính đường bổ sung của 2 món…│
│ ──────────────────────────────── │
│ Xem lại liều bổ sung; hỏi bác sĩ… │
└──────────────────────────────────┘
```

**Sau:**

```
┌──────────────────────────────────┐  nền hổ phách nhạt, như hiện nay
│ Cảnh báo hôm nay (3)          ✕  │
│ Natri                3324 mg   › │  ← cả mục là một nút, cao ≥ 48 dp
│ Giới hạn 2300 mg · vượt 45%      │
│ ──────────────────────────────── │
│ Kẽm                  48,2 mg   › │
│ Giới hạn 40 mg · vượt 21%        │
│ ──────────────────────────────── │
│ Magie                 529 mg   › │
│ Giới hạn 350 mg · vượt 51% · chỉ │  ← chất có phạm vi riêng: nối câu phạm vi,
│ tính từ thuốc, thực phẩm bổ sung │     xuống dòng tự do
│ ──────────────────────────────── │
│ Đường bổ sung        49,3 g hôm nay  ← không chạm được, không có ›
│ Vượt 10 g mỗi bữa: bữa sáng 17,3 g,
│ bữa phụ 32 g                     │
│ Chưa tính đường bổ sung của 2 món│  ← chỉ khi có món như vậy
│ (nhãn không ghi riêng).          │
│ ──────────────────────────────── │
│ Xem lại liều bổ sung; hỏi bác sĩ │  ← câu khuyên một lần, như hiện nay
│ hoặc dược sĩ nếu đang dùng theo  │
│ đơn.                             │
└──────────────────────────────────┘
```

- **Mục một chất:**
  - Dòng 1: tên chất (`titleMedium`, màu chữ của khung) bên trái; lượng tính giới hạn (`titleMedium`, đỏ `error`) bên phải; mũi tên › (màu chữ của khung) ở cuối.
  - Dòng 2: "Giới hạn {ul} {đơn vị} · vượt {pct}%" (`bodyMedium`, màu chữ của khung). Chữ "vượt {pct}%" đỏ, đậm 500, như phần lượng vượt hiện nay.
  - Chất có phạm vi riêng (magie; vitamin A theo retinol; folate theo axit folic; niacin, vitamin E theo dạng tổng hợp): dòng 2 nối thêm " · " và câu phạm vi đang dùng, chữ thường.
  - **Chạm bất kỳ chỗ nào trong mục:** gợn phủ cả mục; ghi đã đọc chất đó, rồi mở Chi tiết chất. Quay lại thì mục đã ẩn, như nút "Xem chi tiết" hiện nay.
  - Số và đơn vị nối bằng khoảng trắng không ngắt.
- **Mục đường bổ sung:**
  - Dòng 1: "Đường bổ sung" bên trái; "{g} g hôm nay" bên phải, đậm 500.
  - Dòng 2: "Vượt 10 g mỗi bữa: …" như hiện nay.
  - Dòng 3 "Chưa tính…" chỉ khi có món như vậy.
  - Không chạm được, không có ›. Khoảng cách trong mục bằng mục một chất.
- **Giữ như hiện nay:** tiêu đề và ✕, thứ tự mục (chất vừa vượt gần nhất trước, đường sau cùng), đường kẻ mảnh giữa các mục, câu khuyên cuối khung đổi theo nguồn, khung chỉ hiện khi xem hôm nay.
- **Không còn trong khung:** dòng nguồn "Từ bổ sung … · từ món ăn …", "Tất cả từ món ăn", lượng vượt theo đơn vị ("vượt 1024 mg"; có lại từ 16/12/2026 theo [ul-card-unify](ul-card-unify.md): "Giới hạn … /ngày · vượt … (…%)"), nút "Xem chi tiết". Dòng nguồn vẫn có ở bảng chuông; Chi tiết chất vẫn có phần thực phẩm và bổ sung.

### Phần 2. "Đã ghi hôm nay"

```
Đã ghi hôm nay
🍴 Trà sữa trân châu              10:19
   1 gói · bữa phụ               320 kcal
🍴 Mì gói tôm chua cay            10:14
   1 gói · bữa phụ               350 kcal
💧 Nước                           09:40
   250 ml
                        Xem tất cả (9) ›
```

- Tối đa **3** dòng mới nhất; kiểu dòng, chạm để sửa, vuốt để xóa, Hoàn tác giữ như hiện nay.
- Nút cuối: "Xem tất cả ({n})" khi ngày có hơn 3 lần ghi; "Mở Nhật ký ngày" khi có từ 3 trở xuống.
- Xem ngày khác: tiêu đề "Đã ghi ngày {d/m}", như hiện nay.

### Phần 3. Thẻ Năng lượng

**Cả ba nhóm trong khoảng, thu gọn (mặc định):**

```
┌──────────────────────────────────┐
│ Năng lượng                       │
│  ◠◠◠◠  1137 kcal   Mục tiêu calo │  ← phần calo không đổi
│        đã nạp      2782 kcal     │
│                    Tiêu hao khi  │
│                    tập 185 kcal  │
│ ──────────────────────────────── │
│ Năng lượng đến từ                │
│ [■■■■▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘]  │
│ ■ Đạm 13%  ▨ Béo 27%  ⁘ Carb 60% │  ← chú thích, tự xuống dòng khi chữ lớn
│ ✓ Cả ba trong khoảng khuyến   ⌄  │  ← một nút, cao ≥ 48 dp
│   nghị                           │
│ □ Chất xơ   3 g   ≥ 38 g  ↓ Thấp hơn  ← như hiện nay, chạm mở Chi tiết chất
│ Chất xơ tính theo gam, so với    │
│ mức ước tính.                    │
└──────────────────────────────────┘
```

**Sau khi chạm dòng ✓ (mở bảng):**

```
│ Năng lượng đến từ                │
│ [■■■■▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘]  │
│ ✓ Cả ba trong khoảng khuyến   ⌃  │  ← giữ chỗ cũ, mũi tên đổi chiều
│   nghị                           │
│                  Khuyến nghị     │
│ ■ Đạm      13%   10–35%  ✓ Trong khoảng
│ ▨ Béo      27%   20–35%  ✓ Trong khoảng
│ ⁘ Carb     60%   45–65%  ✓ Trong khoảng
│ □ Chất xơ   3 g  ≥ 38 g  ↓ Thấp hơn
│ Chất xơ tính theo gam, so với    │
│ mức ước tính.                    │
```

- Khi mở, hàng chú thích ẩn đi vì bảng đã có ô màu và phần trăm. Dòng ✓ vẫn ở chỗ cũ, nên chạm lần nữa là thu lại.
- Dòng ✓: biểu tượng `check_circle` màu `inRange`, như trạng thái "Trong khoảng" hiện nay; chữ `bodyMedium`.
- **Có ít nhất một nhóm ngoài khoảng:** không có hàng chú thích, không có dòng ✓, bảng đầy đủ như hiện nay.
- **Chưa có món, hoặc chưa đánh giá được tỷ lệ:** như hiện nay.
- **Bật "Ẩn số calo":** phần calo ẩn như hiện nay; phần "Năng lượng đến từ" vẫn theo thiết kế trên.
- Trạng thái mở nhớ trong lần mở app: đổi ngày, ghi thêm, sang tab khác rồi về vẫn giữ; đóng hẳn app thì về thu gọn.

### Phần 4. Tôi → Hiển thị

Sửa sau khi gộp (chủ dự án yêu cầu 09/12/2026): "Ẩn số calo" đổi thành "Hiện số calo" (bật là hiện), vào nhóm "Thẻ ở màn
Hôm nay" ngay dưới "Năng lượng"; "Đơn vị vitamin D" xuống dưới nhóm.

```
┌──────────────────────────────────┐
│ ←  Hiển thị                      │
├──────────────────────────────────┤
│ Thẻ ở màn Hôm nay                │
│ Lần uống sắp tới          [●   ] │
│ Hiện thẻ từ 1 giờ trước giờ uống.│
│ Tắt thì thẻ chỉ hiện từ đúng giờ.│
│ Nước uống                 [●   ] │  ← mới
│ Lượng nước đã uống và nút thêm   │
│ nhanh. Tắt thì vẫn ghi nước bằng │
│ nút Ghi.                         │
│ Năng lượng                [●   ] │  ← mới
│ Calo, đạm, béo, carb và chất xơ  │
│ của ngày. Tắt thì app vẫn tính;  │
│ cảnh báo vẫn hiện.               │
│ Hiện số calo              [●   ] │  ← thay "Ẩn số calo", bật là hiện
│ Tắt thì app vẫn tính, chỉ không  │
│ hiện con số calo ở mọi màn.      │
│ Bạn có biết               [●   ] │  ← dời xuống cuối nhóm
│ Mỗi ngày một câu từ quy tắc lịch │
│ dùng sản phẩm trong kho.         │
│                                  │
│ Đơn vị vitamin D                 │  ← dưới nhóm thẻ
│ [   µg    |    IU   ]            │
└──────────────────────────────────┘
```

- Công tắc theo thứ tự thẻ trên Hôm nay, từ trên xuống; "Hiện số calo" cạnh "Năng lượng" (áp cho mọi màn). Mặc định đều bật.
- Đổi công tắc thì Hôm nay đổi ngay, không cần quay lại.
- **Hôm nay khi tắt "Nước uống":** không có thẻ Nước; mục "Vitamin và khoáng chất" lên ngay dưới phần trên.
- **Hôm nay khi tắt "Năng lượng":** không có thẻ Năng lượng; "Đã ghi hôm nay" nằm ngay dưới mục vi chất. Khung cảnh báo, kể cả mục đường bổ sung, không đổi.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Khung cảnh báo | Không còn mục chưa đọc: không có khung, như hiện nay | — | — | Là chính khung này |
| "Đã ghi hôm nay" | Ngày chưa ghi gì: không có mục, như hiện nay | — | Xóa lỗi: như hiện nay | — |
| Thẻ Năng lượng | Chưa có món, kể cả khi đã ghi viên bổ sung: "Chưa ghi bữa ăn nào hôm nay."; không có dòng ✓. Đã uống chất xơ thì có thêm dòng chất xơ ở dưới (sửa 26/12/2026) | — | — | Nhóm ngoài khoảng: bảng đầy đủ, ↑/↓ màu hổ phách như hiện nay |
| Tôi → Hiển thị | Bốn công tắc bật | — | Ghi lỗi: snack "Chưa lưu được. Thử lại", công tắc giữ nguyên | — |
| Hôm nay khi tắt thẻ | Tắt cả hai thẻ và ngày chưa ghi gì: chỉ còn phần trên, mục vi chất (chỉ có mục tiêu) và phần cuối | — | — | Khung cảnh báo và dòng thận trọng không bị ảnh hưởng |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Khung cảnh báo, dòng 2 | Giới hạn {ul} {đơn vị} · vượt {pct}% |
| Khung cảnh báo, dòng 2, chất có phạm vi riêng | Giới hạn {ul} {đơn vị} · vượt {pct}% · {câu phạm vi đang có} |
| Khung cảnh báo, trình đọc, mục một chất | {tên}, {lượng} {đơn vị}, giới hạn {ul} {đơn vị}, vượt {pct}%. Xem chi tiết |
| Khung cảnh báo, mục đường | Đường bổ sung · {g} g hôm nay · Vượt 10 g mỗi bữa: … (như hiện nay) |
| "Đã ghi hôm nay", nút cuối | Xem tất cả ({n}) · Mở Nhật ký ngày (như hiện nay) |
| Thẻ Năng lượng, chú thích | Đạm {a}% · Béo {b}% · Carb {c}% (dùng lại tên nhóm và phần trăm của bảng) |
| Thẻ Năng lượng, dòng tóm tắt | Cả ba trong khoảng khuyến nghị |
| Thẻ Năng lượng, trình đọc, dòng tóm tắt | Đạm {a}%, béo {b}%, carb {c}%, cả ba trong khoảng khuyến nghị (kèm trạng thái mở hoặc thu của nút) |
| Hiển thị, công tắc mới | Nước uống · Năng lượng |
| Giải thích "Nước uống" | Lượng nước đã uống và nút thêm nhanh. Tắt thì vẫn ghi nước bằng nút Ghi. |
| Giải thích "Năng lượng" | Calo, đạm, béo, carb và chất xơ của ngày. Tắt thì app vẫn tính; cảnh báo vẫn hiện. |
| Bỏ | Dòng nguồn và "Xem chi tiết" trong khung cảnh báo trên Hôm nay; "vượt {lượng} {đơn vị} ({pct}%)" thay bằng "vượt {pct}%" |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn:** "giới hạn", "khoảng khuyến nghị", không có RDA, UL, AMDR.
- [x] **Cảnh báo nói rõ chất nào, bao nhiêu, từ nguồn nào, và gợi ý hỏi bác sĩ:**
  - Tên chất và lượng có trên dòng 1; giới hạn và phần trăm vượt trên dòng 2.
  - Chất chỉ tính một nguồn có câu phạm vi trên dòng 2.
  - Phần tách bổ sung và món ăn có ở chuông và Chi tiết chất (quyết định 1 của đặc tả).
  - Câu khuyên hỏi bác sĩ hoặc dược sĩ giữ ở cuối khung.
- [x] **Ẩn số calo được tôn trọng:** phần calo vẫn theo công tắc cũ; dòng tóm tắt chỉ có phần trăm năng lượng, không có calo, như bảng hiện nay.
- [x] **Tối đa 3 lần chạm cho thao tác chính:** không đổi; mở chi tiết một cảnh báo vẫn là một chạm.
- [x] **Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:**
  - Mục cảnh báo và dòng ✓ cao tối thiểu 48 dp; chữ xuống dòng, không cắt.
  - Màu đỏ trên nền hổ phách và màu `inRange` dùng lại màu đã kiểm.
  - Trạng thái có cả biểu tượng và chữ, không dùng chỉ màu.
- [x] **Không quảng cáo ở màn cảnh báo:** không có quảng cáo.
