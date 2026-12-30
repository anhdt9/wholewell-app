# Thiết kế UX: Kho dùng chung trong nhà

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/kho-dung-chung.md](../specs/kho-dung-chung.md)

## Luồng người dùng

Chủ dự án đổi bố cục ngày 20/12/2026 sau khi thử trên máy:
- Bật, tắt chỉ bằng công tắc ở tab Tôi.
- Màn Kho dùng chung chia mỗi người nhà một tab, tab cuối "+" để thêm người nhà.
- Tab của một người: trên cùng là thẻ "Thời gian biểu của {tên}", dưới là lịch sử uống (thay Màn một người nhà).
- Màn thời gian biểu chỉ hiện người đó.

Chủ dự án chọn bố cục A ngày 21/12/2026 (màn cũ "chưa đẹp, lủng củng"): tab của một người gồm hai thẻ. Thẻ trên có hồ
sơ (chạm để sửa), Thời gian biểu, cảnh báo. Thẻ dưới là lịch sử uống, mỗi lần một dòng có giờ ở cột trái và ô tích ở
cuối. Tab có lịch vượt giới hạn có chấm đỏ sau tên.

```mermaid
flowchart LR
  T[Tôi: công tắc Kho dùng chung] -- bật --> B
  B[Tab Bổ sung: dòng Kho dùng chung] --> S[Kho dùng chung: mỗi người một tab]
  S -- tab + --> A[Thêm người nhà: một màn nhập nhanh]
  A -- Lưu --> TT[Thời gian biểu của người vừa thêm]
  TT -- quay lại --> S
  S -- thẻ Thời gian biểu của tên --> TT
  TT -- Thêm giờ --> TS[Thêm giờ cho người đó, không nhắc]
  TT -- chạm một giờ --> TE[Sửa giờ cho người đó]
  TS -- lịch vượt giới hạn --> W[Bảng cảnh báo hiện có, tên người nhà ở tiêu đề]
  S -- ‹ › hoặc chọn ngày --> S
  S -- tích hoặc bỏ tích một lần --> SN[Thông báo nhỏ + Hoàn tác]
  S -- ⋮ Sửa thông tin / Xóa --> D[Màn Sửa thông tin / hộp thoại Xóa]
  P[Chi tiết sản phẩm: Ai đang dùng] -- chạm một người --> S
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Tôi (đổi) | Dòng công tắc "Kho dùng chung" trong nhóm "Hồ sơ và lịch sinh hoạt" | Thanh tab | (không mở màn) |
| Kho dùng chung (mới) | Mỗi người nhà một tab: thẻ Thời gian biểu của người đó, cảnh báo, lịch sử uống theo ngày (sửa được ngày cũ); tab "+" thêm người nhà | Tab Bổ sung, Chi tiết sản phẩm | Thời gian biểu của một người nhà, Thêm người nhà, Sửa thông tin |
| Thêm người nhà, Sửa thông tin (mới) | Hồ sơ vắn tắt nhập nhanh trên một màn | Tab "+", menu ⋮ của Kho dùng chung | Thời gian biểu của người vừa thêm (khi thêm), Kho dùng chung (khi sửa) |
| Thời gian biểu của một người nhà (mới) | Lịch của một người nhà; tách khỏi "Thời gian biểu uống" của chủ máy | Thẻ ở tab người đó, Thêm người nhà | Thêm giờ, Sửa giờ |
| Thêm giờ, Sửa giờ (đổi) | Dùng lại màn hiện có cho lịch của một người nhà: tiêu đề có tên, không có nhắc giờ, cảnh báo theo tuổi và giới của người đó | Thời gian biểu của một người nhà | Thời gian biểu của một người nhà |
| Tab Bổ sung (đổi) | Khi bật: dòng "Kho dùng chung" | Thanh tab | Kho dùng chung |
| Chi tiết sản phẩm (đổi) | Khi bật và có người nhà dùng: nhóm "Ai đang dùng" | Bổ sung | Kho dùng chung, chọn sẵn tab người đó |

**Tách biệt với của chủ máy:**
- Màn "Thời gian biểu uống" của chủ máy giữ nguyên: chỉ thời gian biểu của chủ máy, quy tắc "chỉ một cái chạy" như cũ.
- Lịch người nhà chỉ ở màn thời gian biểu của từng người. Mỗi người nhà có đúng một thời gian biểu, luôn chạy khi tính năng đang bật.

**Dùng lại widget trong code:**
- Dòng giờ của màn Thời gian biểu uống của chủ máy.
- Màn Thêm giờ, Sửa giờ.
- Bảng cảnh báo lịch.
- Hàng chọn ngày của Nhật ký.
- Màn chỉ ghép thành phần, không viết thêm kiểu riêng.

## Wireframe

### Tab Tôi: công tắc

```
│ Hồ sơ và lịch sinh hoạt                │
│ │ Hồ sơ                              › │
│ │ Nữ · 34 tuổi · 158 cm · 50 kg        │
│ │ Giờ trong ngày                     › │
│ │ Sáng 07:00 · Trưa 12:00 · Tối 19:00  │
│ │ ◉ Kho dùng chung              [○─]   │  ← SwitchRow có ô biểu tượng; chạm cả dòng để bật, tắt
│ │   Cả nhà dùng chung kho              │  ← đang tắt
```

- Đang bật: dòng phụ "Tôi và {n} người nhà", chưa có ai thì "Thêm người nhà ở tab Bổ sung".
- Bật thì lưu ngay; kho trừ bù các lần của người nhà đã tới giờ. Đồng ý của từng người nhà nằm ở màn Thêm người nhà.
- Tắt không hỏi lại, vì tắt không mất gì: dòng "Kho dùng chung" ở tab Bổ sung, bộ lọc "Dùng chung", nhóm "Ai đang dùng"
  ẩn; kho không trừ cho người nhà.

### Kho dùng chung: chưa có người nhà

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ Bạn mua và nhập kho cho cả nhà, đặt   │  ← chữ giải thích
│ lịch uống cho từng người. Kho tự trừ  │
│ theo lịch của mọi người và cho biết   │
│ khi nào hết.                          │
│                                       │
│ • Mỗi người nhà cần tên gọi, tuổi,    │
│   giới. Chỉ nhập khi người nhà đồng ý.│
│ • Mặc định ai cũng uống đúng lịch.    │
│   Hôm nào ai không uống thì bạn sửa   │
│   lịch sử uống của người đó.          │
│ • WholeWell báo khi lịch của người nhà│
│   vượt giới hạn an toàn theo tuổi và  │
│   giới của họ, không so mức khuyến    │
│   nghị.                               │
│ • Lần uống của người nhà không tính   │
│   vào số liệu của bạn. Không có nhắc  │
│   giờ cho người nhà.                  │
│                                       │
│ [ ＋ Thêm người nhà ]                  │  ← nút đặc
└───────────────────────────────────────┘
```

### Kho dùng chung: mỗi người một tab

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                  ⋮  │  ← ⋮: Sửa thông tin · Xóa {tên} (màu lỗi), cho tab đang chọn
├───────────────────────────────────────┤
│ [ bố Tuấn • ] ( mẹ Duệ • ) ( + )  →   │  ← PillChip; • chấm đỏ: lịch vượt giới hạn; vuốt ngang khi không đủ chỗ
│ ┌───────────────────────────────────┐ │
│ │ ● bố Tuấn                       › │ │  ← hồ sơ: chấm màu người nhà; chạm mở Sửa thông tin
│ │   Nam · 67 tuổi                   │ │    "Thận trọng" chỉ khi trả lời Có; chưa so: "Không so giới hạn an toàn"
│ │ ───────────────────────────────── │ │
│ │ ▤ Thời gian biểu                › │ │  ← mở lịch của bố Tuấn
│ │   6 giờ · 4 sản phẩm              │ │    không có lịch: "Chưa có giờ uống nào."
│ │ ───────────────────────────────── │ │
│ │ ⚠ Lịch vượt giới hạn: Kẽm       › │ │  ← chỉ khi có, chữ màu lỗi; chạm mở bảng cảnh báo lịch
│ └───────────────────────────────────┘ │
│ Các mức trong app dành cho người khỏe │  ← chỉ khi thận trọng
│ mạnh. Với tình trạng của bố Tuấn, mức │
│ phù hợp có thể khác; hãy hỏi bác sĩ.  │
│                                       │
│ Lịch sử uống     [‹] Thứ hai 21/12 [›]│  ← cụm ngày ở đuôi tiêu đề nhóm; chạm ngày mở bảng chọn ngày
│ ┌───────────────────────────────────┐ │
│ │ 07:00  Calcium Citrate          ☑ │ │  ← giờ ở cột trái (mọi tên thẳng cột); tích = đã uống; chạm cả dòng
│ │        1 viên                     │ │
│ │ 12:00  Prenatal                 ☐ │ │  ← bỏ tích = không uống, không có chữ "Không uống"
│ │        1 viên                     │ │
│ │ 21:00  Magnesium                ☐ │ │  ← chưa tới giờ: ô tắt, chữ mờ
│ │        1 viên · Chưa tới giờ      │ │
│ │ ───────────────────────────────── │ │
│ │ ◎ Đánh dấu cả ngày: Không uống    │ │  ← dòng cuối thẻ; cả ngày đã bỏ tích: "Đánh dấu cả ngày: Đã uống"
│ └───────────────────────────────────┘ │
│ Kho trừ theo lịch từ 18/12. Bỏ tích   │  ← một ghi chú duy nhất
│ lần nào bố Tuấn không uống để trả lại │
│ kho. Cảnh báo chưa tính thức ăn.      │
└───────────────────────────────────────┘
```

- **Hàng tab:** mỗi người nhà một tab, tên là tên gọi; theo thứ tự thêm. Tab cuối "+" mở Thêm người nhà; đủ 5 người
  thì không có tab "+". Trình đọc màn hình đọc tab "+" là "Thêm người nhà".
- **Tab chọn sẵn:** người vừa thêm (thêm xong, quay lại từ thời gian biểu của người đó), hay người vừa chạm ở "Ai đang
  dùng"; không thì người đầu tiên. Người đang chọn bị xóa thì về người đầu tiên; xóa hết thì về màn chưa có người nhà.
- **Dấu trên tab:** lịch của người đó vượt giới hạn an toàn thì tab có chấm đỏ nhỏ sau tên; trình đọc màn hình đọc
  "{tên}, lịch vượt giới hạn an toàn".
- **Thẻ trên cùng:** dòng hồ sơ (tên, giới, tuổi; chạm mở Sửa thông tin, như mục Sửa thông tin của ⋮), dòng Thời gian
  biểu (số giờ, số sản phẩm của lịch đang chạy), dòng cảnh báo khi có.
- **Đang tắt** (màn còn mở khi vừa tắt ở tab Tôi): trên hàng tab thêm dòng "Đang tắt: kho không trừ cho người nhà, ngày
  hết chỉ tính lịch của bạn."
- **Sản phẩm dùng chung không liệt kê ở màn này** (chủ dự án 20/12/2026, bỏ trùng với danh sách Sản phẩm): ở tab Bổ sung, thẻ sản phẩm có lịch của người nhà thêm dòng ai dùng, bao nhiêu ("Mẹ 2 viên/ngày · Bạn 1 viên/ngày", chủ máy ghi "Bạn", dài thì cắt "…"); bộ lọc "Dùng chung ({n})" trên danh sách Sản phẩm chỉ hiện các sản phẩm đó. Xem [thiết kế stock-overview-expiry](stock-overview-expiry.md).
- **Lượng:** lịch hằng ngày ghi "{n} viên/ngày", lịch theo thứ ghi "{n} viên/tuần". Đơn vị theo đơn vị đếm của sản phẩm.
- **Lịch sử uống:**
  - Mở tab thì chọn sẵn hôm nay. Màn đang mở qua 0 giờ, hay quay lại app vào ngày khác, thì đang xem hôm nay chuyển sang
    ngày mới.
  - ‹ › lùi, tiến một ngày; chạm ngày mở bảng chọn ngày. Chọn được từ ngày thêm người nhà tới hôm nay, kể cả khi đã tắt
    rồi bật lại. › tắt ở hôm nay, ‹ tắt ở ngày đầu.
  - Mỗi dòng là một lần theo lịch có hiệu lực vào ngày ấy: giờ ở cột trái, tên sản phẩm, dòng phụ là lượng; ô tích ở
    cuối. Lịch không giờ cố định để trống cột giờ, dòng phụ thêm "Trong ngày". Lần đã qua giờ: mặc định đã tích (kho tự
    trừ đúng giờ, kể cả khi app đang mở). Lần chưa tới giờ (chỉ hôm nay): ô tắt, chữ mờ, dòng phụ thêm "Chưa tới giờ",
    chạm không làm gì.
  - Chạm một dòng: đổi ngay, không hỏi, rồi hiện thông báo nhỏ có "Hoàn tác". Bỏ tích: "Đã đánh dấu không uống · trả 1
    viên Canxi D3 vào kho"; tích lại: "Đã đánh dấu đã uống · trừ 1 viên Canxi D3". Số là lượng thực đã trả hay đã trừ (kho
    thiếu thì ít hơn lịch). Kho không đổi: "Đã đánh dấu không uống", hay "Đã đánh dấu đã uống · kho đã hết, không trừ
    được".
  - Dòng cuối thẻ "Đánh dấu cả ngày: Không uống" bỏ tích mọi lần đã qua giờ của ngày đó, thông báo nhỏ có Hoàn tác; khi
    mọi lần đã bỏ tích thì dòng là "Đánh dấu cả ngày: Đã uống". Chỉ có khi ngày có lần đã qua giờ. Còn lần chưa tới
    giờ thì dòng là "Đánh dấu các lần đã qua: Không uống" ("…: Đã uống"), thông báo nói đúng số lần đã đổi và giờ còn giữ: "Đã bỏ 1 lần. Lịch 20:00 vẫn giữ nguyên.", "Đã đánh dấu 1 lần
    đã uống. Lịch 20:00 vẫn giữ nguyên." (rà soát luồng 21/12/2026, mục 7).
  - Kho đã hết thì dòng phụ thêm "Kho đã hết, không trừ được"; sản phẩm chưa thêm hộp nào thì "Chưa có hộp, không trừ được". Không uống thể hiện bằng ô không tích.
  - Đổi tab hiện ngay (mở màn thì tải sẵn mọi người nhà). Đổi ngày: giữ danh sách của ngày vừa xem tới khi ngày mới tải
    xong, trong lúc đó không chạm được.
- **Người chưa so giới hạn** (dưới 18 tuổi, mang thai, cho con bú): dòng hồ sơ là "Không so giới hạn an toàn", không có
  dòng cảnh báo, ghi chú cuối bỏ câu "Cảnh báo chưa tính thức ăn."
- **Ngày không có lịch:** "Không có lịch uống ngày này."

### Thêm người nhà (nhập nhanh, một màn)

```
┌──────────────────────────────────┐
│ ✕  Thêm người nhà           Lưu  │
├──────────────────────────────────┤
│ ┌ Tên gọi ─────────┐┌ Tuổi ┐     │  ← tên và tuổi cùng một hàng; ô tuổi bàn phím số
│ │ Mẹ               ││ 66   │     │
│ └──────────────────┘└──────┘     │
│ [ Nam ][■ Nữ ]   (●)(○)(○)(○)(○)(○)  ← giới và màu cùng một hàng; màu tự chọn màu chưa dùng
│                                  │
│ Mang thai hoặc cho con bú? [Không][Có]   ← chỉ khi chọn Nữ; nút chọn nhỏ
│ Dùng thuốc theo chỉ định của     │
│ bác sĩ, hoặc bệnh mạn tính?      │
│                      [Không][Có] │
│ ──────────────────────────────── │
│ ☐ Mẹ đồng ý cho tôi nhập tuổi,   │  ← không tích sẵn; tên tự điền theo ô Tên gọi
│   giới và lịch uống của Mẹ.      │
│                                  │
│ Tuổi và giới chỉ dùng để báo khi │  ← chữ phụ
│ lịch vượt giới hạn an toàn. Dữ   │
│ liệu chỉ ở trên máy này.         │
└──────────────────────────────────┘
```

- **Nhập nhanh:**
  - Con trỏ ở ô Tên gọi, bàn phím mở sẵn. Nút "Tiếp" trên bàn phím chuyển sang ô Tuổi.
  - Mọi mục nằm gọn trên một màn, không cuộn ở cỡ chữ thường.
  - Ít nhất 7 chạm cho một người: tên, tuổi, giới, 1–2 câu, ô đồng ý, Lưu.
- **Giới và hai câu có/không chưa chọn sẵn**, giống màn Điều kiện, vì đây là câu trả lời về sức khỏe.
- **"Lưu" luôn bấm được.** Thiếu gì thì báo lỗi ngay dưới mục đó.
- **Tuổi dưới 18, hoặc chọn Có ở câu mang thai, cho con bú:**
  - Hiện ngay dòng thông tin (không phải lỗi): "Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được."
  - Câu thận trọng ẩn đi.
  - Lưu chỉ giữ tên, màu, ngày đồng ý.
- **Tuổi:** từ 1 tới 120, như màn Điều kiện.
- **Lưu xong:** mở thời gian biểu của người vừa thêm để đặt lịch ngay; quay lại là màn Kho dùng chung ở tab người đó.
- **Sửa thông tin:** cùng màn, tiêu đề "Sửa thông tin", điền sẵn, không có ô đồng ý.

### Thời gian biểu của một người nhà

Mở từ thẻ "Thời gian biểu của {tên}" ở tab người đó; chỉ hiện người đó, không có hàng tab (chủ dự án 20/12/2026). Một
thẻ gồm tóm tắt, cảnh báo, các giờ liền nhau (không có tiêu đề nhóm) và nút Thêm giờ.

```
┌───────────────────────────────────────┐
│ ‹  Thời gian biểu của Mẹ              │
├───────────────────────────────────────┤
│ ┌───────────────────────────────────┐ │
│ │ ● Mẹ · Nữ 66                      │ │
│ │   2 giờ · 2 sản phẩm              │ │
│ │ ───────────────────────────────── │ │
│ │ ⚠ Lịch vượt giới hạn: Vitamin D › │ │  ← chỉ khi có; chạm mở bảng cảnh báo lịch
│ │ ───────────────────────────────── │ │
│ │ 08:00                           › │ │  ← chạm mở Sửa giờ cho Mẹ
│ │ Canxi D3 · 1 viên · Vitamin D3 …  │ │
│ │ ───────────────────────────────── │ │
│ │ 20:30 · Thứ 2, 4, 6             › │ │  ← giờ theo thứ ghi kèm các thứ
│ │ Canxi D3 · 1 viên                 │ │
│ │ ───────────────────────────────── │ │
│ │ ＋ Thêm giờ cho Mẹ              › │ │
│ │ ───────────────────────────────── │ │
│ │ ▤ Tổng các chất theo lịch (9)   › │ │  ← thêm 30/12/2026, thiết kế tong-chat-theo-lich
│ └───────────────────────────────────┘ │
└───────────────────────────────────────┘
```

- **Thứ tự các giờ trong thẻ:** mỗi ngày, theo thứ ("{giờ} · Thứ 2, 4, 6"), không giờ cố định (sản phẩm, dòng phụ
  "Trong ngày · {các thứ}"), chỉ hôm nay ("{giờ} · Chỉ hôm nay"). Dòng giờ dùng chung với màn Thời gian biểu uống của chủ
  máy; màn của chủ máy giữ tiêu đề nhóm và gập được.
- **Không có công tắc từng người:** lịch người nhà luôn chạy khi tính năng bật. Muốn ngừng một sản phẩm thì sửa giờ hoặc bỏ tích sản phẩm đó.
- **Người chưa có giờ nào:** thẻ ghi "Chưa có giờ uống nào." cùng nút "Thêm giờ cho {tên}".
- **Người nhà vừa bị xóa:** màn đóng lại.
- **Tạm dừng theo sản phẩm** của chủ máy không áp vào lịch người nhà.

### Thêm giờ, Sửa giờ cho người nhà

```
┌──────────────────────────────────┐
│ ✕  Thêm giờ cho Mẹ           Lưu │
├──────────────────────────────────┤
│ Giờ        [ 08:00 ]             │
│ Lặp lại    Mỗi ngày ▾            │
│ Sản phẩm                         │
│ ☑ Canxi D3        [ 1 ] viên     │
│ ☐ Omega-3         [ 1 ] viên     │
│ ☐ Sắt             [ 1 ] viên     │
└──────────────────────────────────┘
```

- Dùng đúng màn hiện có, khác 3 điểm:
  - Tiêu đề "Thêm giờ cho {tên}" hoặc "Sửa giờ cho {tên}".
  - Không có phần nhắc giờ.
  - Bảng cảnh báo khi lưu so theo tuổi, giới của người đó, tiêu đề "Lịch của {tên} vượt giới hạn an toàn". Nội dung, chữ "Chưa tính thức ăn", nút "Vẫn lưu" giống bảng hiện có. Người chưa so giới hạn thì không có bảng.

### Tab Bổ sung: lối vào

```
│ │ ◉ Kho dùng chung                  › │  ← chỉ khi đang bật; thẻ riêng dưới thẻ lịch uống
│ │   3 người nhà                       │
```

- Chưa có sản phẩm nào (hay đã lưu trữ hết) mà đang bật: thẻ này vẫn ở trên cùng, màn trống "Chưa có sản phẩm bổ sung
  nào." ở dưới, vì tab Tôi chỉ đường sang đây (rà soát luồng 21/12/2026, mục 4).

### Chi tiết sản phẩm: Ai đang dùng

```
│ Ai đang dùng                          │  ← chỉ khi đang bật và có người nhà có lịch
│ │ ◉ Bạn                   1 viên/ngày │  ← chỉ khi chủ máy có lịch; ô biểu tượng như dòng Hồ sơ ở tab Tôi
│ │ ● Mẹ                    2 viên/ngày›│  ← chạm mở Kho dùng chung, chọn sẵn tab của Mẹ
│ │ ● Anh Minh              2 viên/ngày›│
│ Ngày hết tính theo lịch của mọi người.│
```

- Nhóm "Lịch uống" hiện có của Chi tiết sản phẩm vẫn chỉ có lịch của chủ máy.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tab Tôi, công tắc | — | Công tắc tắt tạm khi đang ghi | Công tắc giữ trạng thái cũ | — |
| Kho dùng chung | Chưa có người nhà: chữ giải thích + nút "Thêm người nhà". Ngày không có lịch: "Không có lịch uống ngày này." | Mở tab, đổi ngày: phần trên hiện ngay, chỉ danh sách lịch sử chờ tải; hàng tab không xô | "Chưa lưu được. Thử lại.", ô giữ trạng thái cũ | Chấm đỏ sau tên trên tab; dòng "⚠ Lịch vượt giới hạn: {chất}" trong thẻ trên cùng |
| Thêm người nhà | Mọi ô trống, chưa chọn gì | Nút Lưu có vòng quay | Lỗi dưới từng mục: "Nhập tên gọi.", "Tên này đã có.", "Nhập tuổi từ 1 đến 120.", "Chọn giới.", "Chọn Có hoặc Không.", "Cần người nhà đồng ý trước khi lưu." | Đủ 5 người: không có tab "+" |
| Thời gian biểu của một người nhà | Không có giờ: "Chưa có giờ uống nào." | — | "Chưa lưu được. Thử lại." | Dòng "⚠ Lịch vượt giới hạn: {chất}" trong thẻ |
| Xóa người nhà | — | — | — | Hộp thoại: "Xóa {tên}? Thông tin, thời gian biểu và lịch sử uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên." [Hủy] [Xóa] |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tab Tôi, công tắc | Kho dùng chung · Cả nhà dùng chung kho · Tôi và {n} người nhà · Thêm người nhà ở tab Bổ sung |
| Tab Bổ sung, dòng | Kho dùng chung · {n} người nhà · Đang bật · chưa có người nhà |
| Tiêu đề màn | Kho dùng chung · Thêm người nhà · Sửa thông tin · Thời gian biểu của {tên} |
| Giải thích | Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết. |
| Gạch đầu dòng | Mỗi người nhà cần tên gọi, tuổi, giới. Chỉ nhập khi người nhà đồng ý. · Mặc định ai cũng uống đúng lịch. Hôm nào ai không uống thì bạn sửa lịch sử uống của người đó. · WholeWell báo khi lịch của người nhà vượt giới hạn an toàn theo tuổi và giới của họ, không so mức khuyến nghị. · Lần uống của người nhà không tính vào số liệu của bạn. Không có nhắc giờ cho người nhà. |
| Đang tắt | Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn. |
| Nhóm | Lịch sử uống · Ai đang dùng |
| Tab | {tên} · + (đọc "Thêm người nhà") · {tên}, lịch vượt giới hạn an toàn (trình đọc màn hình) · Thêm người nhà (nút khi chưa có ai) |
| Thẻ trên cùng | {tên} · Thời gian biểu · {n} giờ · {m} sản phẩm · Chưa có giờ uống nào. |
| Màn thời gian biểu | {tên} · Nam {tuổi} · {tên} · Nữ {tuổi} · {n} giờ · {m} sản phẩm · ⚠ Lịch vượt giới hạn: {chất} · Thêm giờ cho {tên} · Chưa có giờ uống nào. |
| Lượng | {n} {đơn vị}/ngày · {n} {đơn vị}/tuần · Bạn |
| Thêm người nhà | Tên gọi · Tuổi · Nam · Nữ · Mang thai hoặc cho con bú? · Dùng thuốc theo chỉ định của bác sĩ, hoặc bệnh mạn tính? · Không · Có · {tên} đồng ý cho tôi nhập tuổi, giới và lịch uống của {tên}. · Tuổi và giới chỉ dùng để báo khi lịch vượt giới hạn an toàn. Dữ liệu chỉ ở trên máy này. |
| Không so giới hạn | Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được. |
| Lỗi | Nhập tên gọi. · Tên này đã có. · Nhập tuổi từ 1 đến 120. · Chọn giới. · Chọn Có hoặc Không. · Cần người nhà đồng ý trước khi lưu. · Chưa lưu được. Thử lại. |
| Tab một người nhà | {Nam/Nữ} · {tuổi} tuổi · Thận trọng · Không so giới hạn an toàn · Lịch vượt giới hạn: {chất} · Các mức trong app dành cho người khỏe mạnh. Với tình trạng của {tên}, mức phù hợp có thể khác; hãy hỏi bác sĩ. · Kho trừ theo lịch từ {ngày}. Bỏ tích lần nào {tên} không uống để trả lại kho. Cảnh báo chưa tính thức ăn. |
| Lịch sử uống | {n} {đơn vị} · Trong ngày · Chưa tới giờ · Kho đã hết, không trừ được · Chưa có hộp, không trừ được · Đánh dấu cả ngày: Không uống · Đánh dấu cả ngày: Đã uống · Đánh dấu các lần đã qua: Không uống · Đánh dấu các lần đã qua: Đã uống · Không có lịch uống ngày này. |
| Thông báo nhỏ | Đã đánh dấu không uống · trả {n} {đơn vị} {sản phẩm} vào kho · Đã đánh dấu đã uống · trừ {n} {đơn vị} {sản phẩm} · Đã đánh dấu không uống · Đã đánh dấu đã uống · kho đã hết, không trừ được · Đã đánh dấu đã uống · chưa có hộp, không trừ được · Đã đánh dấu cả ngày không uống · Đã đánh dấu cả ngày đã uống · Đã bỏ {n} lần. Lịch {giờ} vẫn giữ nguyên. · Đã đánh dấu {n} lần đã uống. Lịch {giờ} vẫn giữ nguyên. · Đã xóa {tên} (không có Hoàn tác: xóa hẳn) · Hoàn tác (sau mỗi lần đổi lịch sử) |
| Menu ⋮ | Sửa thông tin · Xóa {tên} (tên người của tab đang chọn, vd. "Xóa bố Tuấn") |
| Xác nhận xóa | Xóa {tên}? Thông tin, thời gian biểu và lịch sử uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên. |
| Thêm giờ, Sửa giờ | Thêm giờ cho {tên} · Sửa giờ cho {tên} · Lịch của {tên} vượt giới hạn an toàn |
| Chi tiết sản phẩm | Ngày hết tính theo lịch của mọi người. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn.** Không có chữ "nên uống". Cảnh báo dùng đúng lời của bảng cảnh báo lịch hiện có, kèm "hỏi bác sĩ hoặc dược sĩ".
- [x] **Ẩn số calo:** không liên quan, các màn mới không có calo.
- [x] **Tối đa 3 lần chạm cho thao tác chính:**
  - Đánh dấu không uống hôm nay: Bổ sung → Kho dùng chung → tab người đó → dòng, tức là 3 chạm sau khi mở tab (người đầu tiên chỉ 2).
  - Ngày cũ thêm số chạm lùi ngày.
- [ ] **Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:** kiểm bằng `pumpApp` khi code.
  - Ở cỡ chữ lớn, hàng tên–tuổi và hàng giới–màu của màn Thêm người nhà xuống dòng.
  - Chấm màu luôn đi kèm tên, không dùng chỉ màu để truyền nghĩa.
- [x] **Không quảng cáo.**
- [x] **Thông báo trên màn hình khóa:** không có thông báo mới. Cảnh báo của người nhà chỉ ở các màn của kho dùng chung, không vào chuông của chủ máy.

## Câu hỏi đã chốt

Chủ dự án duyệt thiết kế ngày 20/12/2026:

1. **Sửa ngày cũ:** có. Mặc định uống đúng lịch, người nhà nhắc hôm nào không uống thì chủ máy sửa lịch sử uống.
2. **Màn Hôm nay:** không thêm gì. Lối vào là tab Bổ sung và tab Tôi.

Chủ dự án đổi bố cục ngày 20/12/2026 sau khi thử trên máy:

3. **Bật, tắt:** chỉ có công tắc trên dòng ở tab Tôi; chạm dòng không mở màn. Màn Kho dùng chung mở từ tab Bổ sung.
4. **Mỗi người một tab:** tab tên người nhà, tab cuối "+" thêm người nhà. Tab gồm thẻ "Thời gian biểu của {tên}" ở trên,
   lịch sử uống ở dưới; bỏ Màn một người nhà và danh sách người nhà kèm tóm tắt hôm nay.
5. **Sửa, xóa người nhà:** nút ⋮ trên thanh trên, cho tab đang chọn.
6. **Thời gian biểu:** chỉ người đã chọn, không có hàng tab.
7. **Ngày 21/12/2026:** dòng cảnh báo vượt giới hạn gộp vào thẻ Thời gian biểu của người đó; dòng phụ công tắc ở tab Tôi
   là "Cả nhà dùng chung kho" (tắt), "Tôi và {n} người nhà" (bật); lịch sử uống bỏ dòng phụ "Không uống", nút cả ngày
   đổi tên "Không uống" / "Đã uống" và nằm cùng hàng chọn ngày (nút trái, cụm ngày phải); đổi tab không nháy.
8. **Bố cục A, ngày 21/12/2026:** hai thẻ. Thẻ trên gồm hồ sơ (chạm để sửa), Thời gian biểu, cảnh báo. Cụm ngày ở tiêu
   đề "Lịch sử uống". Mỗi lần một dòng, giờ ở cột trái, ô tích ở cuối (lần chưa tới giờ có ô tắt). Đánh dấu cả ngày là
   dòng cuối thẻ. Một ghi chú ở cuối. Tab có lịch vượt giới hạn có chấm đỏ sau tên (thay tam giác cảnh báo).
