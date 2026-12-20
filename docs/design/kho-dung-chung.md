# Thiết kế UX: Kho dùng chung trong nhà

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/kho-dung-chung.md](../specs/kho-dung-chung.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Tôi: dòng Kho dùng chung] --> S[Kho dùng chung]
  B[Tab Bổ sung: dòng Kho dùng chung] --> S
  S -- lần đầu: Bật --> S
  S -- Thêm người nhà --> A[Thêm người nhà: một màn nhập nhanh]
  A -- Lưu --> TT
  S -- Thời gian biểu người nhà --> TT[Thời gian biểu người nhà: mọi người nhà, tập trung]
  TT -- Thêm giờ trong khối của một người --> TS[Thêm giờ cho người đó, không nhắc]
  TT -- chạm một giờ --> TE[Sửa giờ cho người đó]
  TS -- lịch vượt giới hạn --> W[Bảng cảnh báo hiện có, tên người nhà ở tiêu đề]
  S -- chạm một người --> M[Màn một người nhà: lịch sử uống]
  M -- ‹ › hoặc chọn ngày --> M
  M -- tích hoặc bỏ tích một lần --> SN[Thông báo nhỏ + Hoàn tác]
  M -- Sửa thời gian biểu --> TT
  M -- ⋮ Sửa thông tin / Xóa --> D[Màn Sửa thông tin / hộp thoại Xóa]
  P[Chi tiết sản phẩm: Ai đang dùng] -- chạm một người --> M
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Tôi (đổi) | Dòng "Kho dùng chung" trong nhóm "Hồ sơ và lịch sinh hoạt" | Thanh tab | Kho dùng chung |
| Kho dùng chung (mới) | Bật, tắt; người nhà kèm tóm tắt hôm nay; lối vào Thời gian biểu người nhà; sản phẩm dùng chung | Tab Tôi, tab Bổ sung | Màn một người nhà, Thời gian biểu người nhà, Thêm người nhà, Chi tiết sản phẩm |
| Thêm người nhà, Sửa thông tin (mới) | Hồ sơ vắn tắt nhập nhanh trên một màn | Kho dùng chung, menu ⋮ của Màn một người nhà | Thời gian biểu người nhà (khi thêm), Màn một người nhà (khi sửa) |
| Thời gian biểu người nhà (mới) | Quản lý tập trung lịch của mọi người nhà, mỗi người một khối; tách khỏi "Thời gian biểu uống" của chủ máy | Kho dùng chung, Màn một người nhà | Thêm giờ, Sửa giờ |
| Thêm giờ, Sửa giờ (đổi) | Dùng lại màn hiện có cho lịch của một người nhà: tiêu đề có tên, không có nhắc giờ, cảnh báo theo tuổi và giới của người đó | Thời gian biểu người nhà | Thời gian biểu người nhà |
| Màn một người nhà (mới) | Hồ sơ vắn tắt, cảnh báo; lịch sử uống theo ngày, sửa được ngày cũ | Kho dùng chung, Chi tiết sản phẩm | Thời gian biểu người nhà, Sửa thông tin |
| Tab Bổ sung (đổi) | Khi bật: dòng "Kho dùng chung" dưới dòng "Kho" | Thanh tab | Kho dùng chung |
| Chi tiết sản phẩm (đổi) | Khi bật và có người nhà dùng: nhóm "Ai đang dùng" | Bổ sung, Kho | Màn một người nhà |

**Tách biệt với của chủ máy:**
- Màn "Thời gian biểu uống" của chủ máy giữ nguyên: chỉ thời gian biểu của chủ máy, quy tắc "chỉ một cái chạy" như cũ.
- Lịch người nhà chỉ ở màn "Thời gian biểu người nhà". Mỗi người nhà có đúng một thời gian biểu, luôn chạy khi tính năng đang bật.

**Dùng lại widget trong code:**
- Khối thời gian biểu (dòng đầu, các nhóm giờ Mỗi ngày, Theo thứ, Trong ngày, dòng giờ, nút Thêm giờ) của màn chủ máy.
- Màn Thêm giờ, Sửa giờ.
- Bảng cảnh báo lịch.
- Hàng chọn ngày của Nhật ký.
- Màn chỉ ghép thành phần, không viết thêm kiểu riêng.

## Wireframe

### Tab Tôi: lối vào

```
│ Hồ sơ và lịch sinh hoạt                │
│ │ Hồ sơ                              › │
│ │ Nữ · 34 tuổi · 158 cm · 50 kg        │
│ │ Giờ trong ngày                     › │
│ │ Sáng 07:00 · Trưa 12:00 · Tối 19:00  │
│ │ Kho dùng chung                     › │  ← dòng mới, ListRow 2 dòng
│ │ Đang tắt                             │  ← bật: "3 người nhà" · bật mà chưa ai: "Đang bật · chưa có người nhà"
```

### Kho dùng chung: đang tắt

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ │ Dùng chung kho với người nhà  [○─] │  ← SwitchRow
│                                       │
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
└───────────────────────────────────────┘
```

- Bật công tắc thì lưu ngay. Đồng ý của từng người nhà nằm ở màn Thêm người nhà.
- **Tắt khi đã có người nhà:** các phần bên dưới vẫn hiện nhưng mờ, kèm dòng "Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn." Không hỏi lại, vì tắt không mất gì.

### Kho dùng chung: đang bật

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ │ Dùng chung kho với người nhà  [─●] │
│                                       │
│ Người nhà (3)                         │  ← SectionHeader
│ │ ● Mẹ · Nữ 66                      › │  ← chạm mở Màn một người nhà
│ │ ⚠ Lịch vượt giới hạn: Vitamin D     │  ← chỉ khi có; kiểu dòng cảnh báo của thẻ lịch uống
│ │ Hôm nay: 1/2 lần · kế tiếp 20:00    │
│ │ ● Anh Minh · Nam 38               › │
│ │ Hôm nay: 1/1 lần · xong             │
│ │ ● Bé Na · Nữ 20                   › │
│ │ Hôm nay nghỉ                        │
│ [ ＋ Thêm người nhà ]                  │  ← nút tonal; đủ 5 thì tắt kèm "Tối đa 5 người nhà."
│                                       │
│ │ ▤ Thời gian biểu người nhà        › │  ← ListRow; dòng phụ tóm tắt
│ │ 3 người · 6 giờ uống                │
│                                       │
│ Sản phẩm dùng chung (3)               │  ← sản phẩm có lịch của ít nhất 1 người nhà
│ │ Canxi D3                          › │
│ │ Còn 38 viên · đủ tới 08/01          │  ← cùng dòng hai của màn Kho
│ │ Mẹ 2 viên/ngày                      │  ← người dùng và lượng; chủ máy ghi "Bạn"
│ │ Omega-3                           › │
│ │ Còn 120 viên · đủ tới 18/03         │
│ │ Anh Minh 2 viên/ngày · Bạn 1 viên/… │  ← dài thì cắt "…"; đủ ở Chi tiết sản phẩm
│ │ Sắt                               › │
│ │ Còn 2 viên · đủ tới 22/12           │
│ │ Bé Na 3 viên/tuần                   │
└───────────────────────────────────────┘
```

- **"Hôm nay: {n}/{m} lần":** n là số lần đã ghi đã uống (lần tới giờ được tự trừ ngay cả khi app đang mở, nên cùng số với kho và lịch sử uống); m là tổng số lần hôm nay. Màn đang mở qua 0 giờ, hay quay lại app vào ngày khác, thì tính theo ngày mới.
- **Người chưa so giới hạn** (dưới 18 tuổi, mang thai, cho con bú): dòng đầu chỉ có tên; dòng phụ thêm "Không so giới hạn".
- **Lượng:** lịch hằng ngày ghi "{n} viên/ngày", lịch theo thứ ghi "{n} viên/tuần". Đơn vị theo đơn vị đếm của sản phẩm.
- **Thứ tự:** người nhà theo thứ tự thêm, sản phẩm theo ngày hết gần nhất trước.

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
- **Lưu xong:** mở Thời gian biểu người nhà, chọn sẵn tab của người vừa thêm để đặt lịch ngay.
- **Sửa thông tin:** cùng màn, tiêu đề "Sửa thông tin", điền sẵn, không có ô đồng ý.

### Thời gian biểu người nhà (quản lý tập trung)

Mỗi người nhà một tab (chủ dự án 20/12/2026, thay danh sách dài khi cả nhà cùng uống nhiều loại): hàng thẻ tên ở trên,
màn chỉ hiện thẻ của người đang chọn. Thẻ gồm tên, cảnh báo, các giờ liền nhau (không có tiêu đề nhóm) và nút Thêm giờ.

```
┌───────────────────────────────────────┐
│ ‹  Thời gian biểu người nhà           │
├───────────────────────────────────────┤
│ [ Mẹ ] ( ⚠ Bố ) ( Bé Na )        →    │  ← PillChip, vuốt ngang khi không đủ chỗ
│ ┌───────────────────────────────────┐ │
│ │ ● Mẹ · Nữ 66                    › │ │  ← chạm mở Màn một người nhà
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
│ └───────────────────────────────────┘ │
└───────────────────────────────────────┘
```

- **Tab chọn sẵn:** người vừa thêm, hay người của Màn một người nhà vừa mở màn này; không thì người đầu tiên. Người đang
  chọn bị xóa thì về người đầu tiên. Chỉ một người nhà thì không có hàng tab.
- **Dấu cảnh báo trên tab:** lịch của người đó vượt giới hạn an toàn thì tab có biểu tượng cảnh báo trước tên; trình đọc
  màn hình đọc "{tên}, lịch vượt giới hạn an toàn".
- **Thứ tự các giờ trong thẻ:** mỗi ngày, theo thứ ("{giờ} · Thứ 2, 4, 6"), không giờ cố định (sản phẩm, dòng phụ
  "Trong ngày · {các thứ}"), chỉ hôm nay ("{giờ} · Chỉ hôm nay"). Dòng giờ dùng chung với màn Thời gian biểu uống của chủ
  máy; màn của chủ máy giữ tiêu đề nhóm và gập được.
- **Không có công tắc từng khối:** lịch người nhà luôn chạy khi tính năng bật. Muốn ngừng một sản phẩm thì sửa giờ hoặc bỏ tích sản phẩm đó.
- **Người chưa có giờ nào:** thẻ ghi "Chưa có giờ uống nào." cùng nút "Thêm giờ cho {tên}".
- **Chưa có người nhà:** "Chưa có người nhà." kèm nút "Thêm người nhà".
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

### Màn một người nhà: lịch sử uống

```
┌───────────────────────────────────────┐
│ ‹  ● Mẹ                            ⋮  │  ← ⋮: Sửa thông tin · Xóa người nhà (màu lỗi)
├───────────────────────────────────────┤
│ Nữ · 66 tuổi · Thận trọng             │  ← "Thận trọng" chỉ khi trả lời Có
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Lịch của Mẹ vượt giới hạn an    │ │  ← chỉ khi có; chạm mở bảng cảnh báo lịch
│ │ toàn: Vitamin D                 › │ │
│ └───────────────────────────────────┘ │
│ Các mức trong app dành cho người khỏe │  ← chỉ khi thận trọng
│ mạnh. Với tình trạng của Mẹ, mức phù  │
│ hợp có thể khác; hãy hỏi bác sĩ.      │
│                                       │
│ Lịch sử uống                          │  ← SectionHeader
│ [‹]   Thứ Ba, 16/12   [📅]   [›]      │  ← hàng chọn ngày của Nhật ký
│ │ ☑ 08:00 Canxi D3 · 1 viên           │  ← tích = đã uống; chạm cả dòng để đổi
│ │ ☑ 08:00 Vitamin D3 · 1 viên         │
│ │ ☐ 20:00 Canxi D3 · 1 viên           │  ← bỏ tích = không uống
│ │   Không uống                        │
│ [ Cả ngày không uống ]                │  ← nút viền; khi cả ngày đã bỏ tích: "Cả ngày đã uống"
│                                       │
│ │ ▤ Sửa thời gian biểu của Mẹ       › │  ← mở Thời gian biểu người nhà, chọn sẵn tab của Mẹ
│                                       │
│ Kho trừ cho Mẹ từ 20/12. Cảnh báo tính│  ← chữ phụ
│ theo lịch, chưa tính thức ăn.         │
└───────────────────────────────────────┘
```

- **Mở màn** thì chọn sẵn hôm nay.
- **Chọn ngày:**
  - ‹ › lùi, tiến một ngày; 📅 mở bảng chọn ngày.
  - Chọn được từ ngày thêm người nhà tới hôm nay, kể cả khi đã tắt rồi bật lại. › tắt ở hôm nay, ‹ tắt ở ngày đầu.
  - Dưới danh sách: "Lượng dùng tính theo lịch. Hôm nào {tên} không uống thì bỏ tích để trả lại kho."
- **Mỗi dòng** là một lần theo lịch của ngày đó, theo lịch có hiệu lực vào ngày ấy.
  - Lần đã qua giờ: ô tích, mặc định đã tích.
  - Lần chưa tới giờ (chỉ hôm nay): không có ô, ghi "Chưa tới giờ", chạm không làm gì.
- **Chạm một dòng:** đổi ngay, không hỏi, rồi hiện thông báo nhỏ có "Hoàn tác". Sửa nhanh nhiều lần liền nhau được.
  - Bỏ tích: "Đã đánh dấu không uống · trả 1 viên Canxi D3 vào kho".
  - Tích lại: "Đã đánh dấu đã uống · trừ 1 viên Canxi D3".
  - Số trong thông báo là lượng thực đã trả hay đã trừ (kho thiếu thì ít hơn lịch). Kho không đổi: "Đã đánh dấu không uống", hay "Đã đánh dấu đã uống · kho đã hết, không trừ được".
- **"Cả ngày không uống"** bỏ tích mọi lần đã qua giờ của ngày đó, thông báo nhỏ có Hoàn tác.
- **Dòng phụ dưới một lần** chỉ khi cần: "Không uống", "Kho đã hết, không trừ được".
- **Người chưa so giới hạn:** dòng hồ sơ là "Không so giới hạn an toàn", không có thẻ cảnh báo, chữ phụ chỉ còn "Kho trừ cho {tên} từ {ngày}."
- **Ngày không có lịch:** "Không có lịch uống ngày này."

### Tab Bổ sung: lối vào

```
│ │ Kho · 1 sắp hết                   › │
│ │ Kho dùng chung · 3 người nhà      › │  ← chỉ khi đang bật
```

### Chi tiết sản phẩm: Ai đang dùng

```
│ Ai đang dùng                          │  ← chỉ khi đang bật và có người nhà có lịch
│ │ Bạn                     1 viên/ngày │  ← chỉ khi chủ máy có lịch
│ │ ● Mẹ                    2 viên/ngày›│  ← chạm mở Màn một người nhà
│ │ ● Anh Minh              2 viên/ngày›│
│ Ngày hết tính theo lịch của mọi người.│
```

- Nhóm "Lịch uống" hiện có của Chi tiết sản phẩm vẫn chỉ có lịch của chủ máy.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Kho dùng chung | Bật mà chưa có người nhà: "Chưa có người nhà. Thêm người đầu tiên để đặt lịch." + nút "Thêm người nhà". Chưa có lịch nào: không có nhóm "Sản phẩm dùng chung" | Công tắc có vòng quay nhỏ khi đang ghi | Thông báo nhỏ "Chưa lưu được. Thử lại.", công tắc giữ trạng thái cũ | Dòng "⚠ Lịch vượt giới hạn: {chất}" dưới tên người đó |
| Thêm người nhà | Mọi ô trống, chưa chọn gì | Nút Lưu có vòng quay | Lỗi dưới từng mục: "Nhập tên gọi.", "Tên này đã có.", "Nhập tuổi từ 1 đến 120.", "Chọn giới.", "Chọn Có hoặc Không.", "Cần người nhà đồng ý trước khi lưu." | Đủ 5 người: nút "Thêm người nhà" tắt, "Tối đa 5 người nhà." |
| Thời gian biểu người nhà | "Chưa có người nhà." + nút. Khối không có giờ: "Chưa có giờ uống nào." | — | "Chưa lưu được. Thử lại." | Dòng "⚠ Lịch vượt giới hạn: {chất}" trong khối |
| Màn một người nhà | "Không có lịch uống ngày này." | Dòng đang đổi có vòng quay nhỏ thay ô tích | "Chưa lưu được. Thử lại.", ô giữ trạng thái cũ | Thẻ "Lịch của {tên} vượt giới hạn an toàn: {chất}" |
| Xóa người nhà | — | — | — | Hộp thoại: "Xóa {tên}? Thông tin, thời gian biểu và lịch sử uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên." [Hủy] [Xóa] |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tab Tôi, dòng | Kho dùng chung · Đang tắt · {n} người nhà · Đang bật · chưa có người nhà |
| Tiêu đề màn | Kho dùng chung · Thêm người nhà · Sửa thông tin · Thời gian biểu người nhà |
| Công tắc | Dùng chung kho với người nhà |
| Giải thích | Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết. |
| Gạch đầu dòng | Mỗi người nhà cần tên gọi, tuổi, giới. Chỉ nhập khi người nhà đồng ý. · Mặc định ai cũng uống đúng lịch. Hôm nào ai không uống thì bạn sửa lịch sử uống của người đó. · WholeWell báo khi lịch của người nhà vượt giới hạn an toàn theo tuổi và giới của họ, không so mức khuyến nghị. · Lần uống của người nhà không tính vào số liệu của bạn. Không có nhắc giờ cho người nhà. |
| Đang tắt, có người nhà | Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn. |
| Nhóm | Người nhà ({n}) · Sản phẩm dùng chung ({n}) · Lịch sử uống · Ai đang dùng |
| Dòng người nhà | {tên} · Nam {tuổi} · {tên} · Nữ {tuổi} · ⚠ Lịch vượt giới hạn: {chất} · Không so giới hạn · Hôm nay: {n}/{m} lần · kế tiếp {giờ} · Hôm nay: {n}/{m} lần · xong · Hôm nay nghỉ |
| Lối vào thời gian biểu | Thời gian biểu người nhà · {n} người · {m} giờ uống · Sửa thời gian biểu của {tên} |
| Khối thời gian biểu | {n} giờ · {m} sản phẩm · Thêm giờ cho {tên} · Chưa có giờ uống nào. |
| Lượng | {n} {đơn vị}/ngày · {n} {đơn vị}/tuần · Bạn |
| Thêm người nhà | Tên gọi · Tuổi · Nam · Nữ · Mang thai hoặc cho con bú? · Dùng thuốc theo chỉ định của bác sĩ, hoặc bệnh mạn tính? · Không · Có · {tên} đồng ý cho tôi nhập tuổi, giới và lịch uống của {tên}. · Tuổi và giới chỉ dùng để báo khi lịch vượt giới hạn an toàn. Dữ liệu chỉ ở trên máy này. |
| Không so giới hạn | Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được. |
| Lỗi | Nhập tên gọi. · Tên này đã có. · Nhập tuổi từ 1 đến 120. · Chọn giới. · Chọn Có hoặc Không. · Cần người nhà đồng ý trước khi lưu. · Tối đa 5 người nhà. · Chưa lưu được. Thử lại. |
| Màn một người nhà | {Nam/Nữ} · {tuổi} tuổi · Thận trọng · Không so giới hạn an toàn · Lịch của {tên} vượt giới hạn an toàn: {chất} · Các mức trong app dành cho người khỏe mạnh. Với tình trạng của {tên}, mức phù hợp có thể khác; hãy hỏi bác sĩ. · Kho trừ cho {tên} từ {ngày}. · Cảnh báo tính theo lịch, chưa tính thức ăn. |
| Lịch sử uống | Chưa tới giờ · Không uống · Kho đã hết, không trừ được · Cả ngày không uống · Cả ngày đã uống · Không có lịch uống ngày này. |
| Thông báo nhỏ | Đã đánh dấu không uống · trả {n} {đơn vị} {sản phẩm} vào kho · Đã đánh dấu đã uống · trừ {n} {đơn vị} {sản phẩm} · Đã đánh dấu không uống · Đã đánh dấu đã uống · kho đã hết, không trừ được · Đã đánh dấu cả ngày không uống · Đã đánh dấu cả ngày đã uống · Đã xóa {tên} (không có Hoàn tác: xóa hẳn) · Hoàn tác (sau mỗi lần đổi lịch sử) |
| Menu ⋮ | Sửa thông tin · Xóa người nhà |
| Xác nhận xóa | Xóa {tên}? Thông tin, thời gian biểu và lịch sử uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên. |
| Thêm giờ, Sửa giờ | Thêm giờ cho {tên} · Sửa giờ cho {tên} · Lịch của {tên} vượt giới hạn an toàn |
| Chi tiết sản phẩm | Ngày hết tính theo lịch của mọi người. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn.** Không có chữ "nên uống". Cảnh báo dùng đúng lời của bảng cảnh báo lịch hiện có, kèm "hỏi bác sĩ hoặc dược sĩ".
- [x] **Ẩn số calo:** không liên quan, các màn mới không có calo.
- [x] **Tối đa 3 lần chạm cho thao tác chính:**
  - Đánh dấu không uống hôm nay: Bổ sung → Kho dùng chung → người → dòng, tức là 3 chạm sau khi mở tab.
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
