# Thiết kế UX: Kho dùng chung trong nhà

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/kho-dung-chung.md](../specs/kho-dung-chung.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Tôi: dòng Kho dùng chung] --> S[Kho dùng chung]
  S -- lần đầu: Bật --> S
  S -- Thêm người nhà --> A[Hộp thoại: tên, màu, tuổi, giới, hai câu hỏi, ô đồng ý]
  A -- Lưu --> M[Màn một người nhà]
  S -- chạm thẻ một người --> M
  M -- Thêm giờ --> TS[Thêm giờ uống, như hiện nay, không nhắc]
  TS -- lịch vượt giới hạn --> W[Bảng cảnh báo hiện có, tên người nhà ở tiêu đề]
  M -- chạm một giờ --> TE[Sửa giờ, như hiện nay]
  M -- chạm lần Đã trừ --> K[Bảng: Không uống]
  K --> SN[Thông báo nhỏ + Hoàn tác]
  M -- ⋮ Sửa thông tin / Xóa --> D[Hộp thoại]
  B[Tab Bổ sung: dòng Kho dùng chung] --> S
  P[Chi tiết sản phẩm: Ai đang dùng] -- chạm một người --> M
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Tôi (đổi) | Dòng "Kho dùng chung" trong nhóm "Hồ sơ và lịch sinh hoạt" | Thanh tab | Kho dùng chung |
| Kho dùng chung (mới) | Bật, tắt; danh sách người nhà kèm lịch hôm nay; sản phẩm đang dùng chung | Tab Tôi, tab Bổ sung | Màn một người nhà, Chi tiết sản phẩm, hộp thoại Thêm người nhà |
| Hộp thoại Thêm người nhà, Sửa thông tin (mới) | Hồ sơ vắn tắt: tên gọi, màu, tuổi, giới, câu mang thai hoặc cho con bú (nữ), câu thận trọng, ô đồng ý | Kho dùng chung, menu ⋮ của Màn một người nhà | Màn một người nhà |
| Màn một người nhà (mới) | Hồ sơ vắn tắt; lịch vượt giới hạn (nếu có); lịch hôm nay (Đã trừ, Chưa tới giờ, Không uống); thời gian biểu của người đó | Kho dùng chung, Chi tiết sản phẩm | Thêm giờ uống, Sửa giờ |
| Thêm giờ uống, Sửa giờ (đổi) | Dùng lại màn hiện có; khi là lịch của người nhà thì không có phần nhắc giờ, bảng cảnh báo vượt giới hạn so theo tuổi, giới của người nhà | Màn một người nhà | Màn một người nhà |
| Tab Bổ sung (đổi) | Khi bật: dòng "Kho dùng chung" dưới dòng "Kho" | Thanh tab | Kho dùng chung |
| Chi tiết sản phẩm (đổi) | Khi bật và có người nhà dùng: nhóm "Ai đang dùng" | Bổ sung, Kho | Màn một người nhà |

Thời gian biểu của người nhà **không** hiện ở màn "Thời gian biểu uống" của chủ máy. Màn đó vẫn chỉ có thời gian biểu của chủ máy và quy tắc "chỉ một cái chạy" như cũ. Thời gian biểu của người nhà luôn chạy khi tính năng đang bật.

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

### Kho dùng chung: lần đầu (đang tắt)

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ │ Dùng chung kho với người nhà  [○─] │  ← SwitchRow
│                                       │
│ Bạn mua và nhập kho cho cả nhà, đặt   │  ← chữ giải thích (bodySmall)
│ lịch uống cho từng người. Kho tự trừ  │
│ theo lịch của mọi người và cho biết   │
│ khi nào hết.                          │
│                                       │
│ • Mỗi người nhà cần tên gọi, tuổi,    │
│   giới. Chỉ nhập khi người nhà đồng ý.│
│ • WholeWell báo khi lịch của người nhà│
│   vượt giới hạn an toàn theo tuổi và  │
│   giới của họ, không so mức khuyến    │
│   nghị.                               │
│ • Lần uống của người nhà không tính   │
│   vào số liệu của bạn.                │
│ • Không có nhắc giờ cho người nhà.    │
└───────────────────────────────────────┘
```

- Bật công tắc thì lưu ngay. Đồng ý của từng người nhà nằm ở hộp thoại Thêm người nhà. Chữ giải thích vẫn hiện bên dưới mỗi lần mở màn.

### Kho dùng chung: đang bật

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ │ Dùng chung kho với người nhà  [─●] │
│                                       │
│ Người nhà (3)                         │  ← SectionHeader
│ ┌───────────────────────────────────┐ │
│ │ ● Mẹ · Nữ 66                    › │ │  ← chấm màu + tên + giới, tuổi; chạm mở Màn một người nhà
│ │ ⚠ Lịch vượt giới hạn: Vitamin D   │ │  ← chỉ khi có; cùng kiểu dòng cảnh báo của thẻ lịch uống
│ │ Hôm nay: đã trừ 1/2 lần           │ │
│ │ Canxi D3 · 20:00                  │ │  ← lần kế tiếp chưa tới giờ; hết thì "Xong hôm nay"
│ ├───────────────────────────────────┤ │
│ │ ● Anh Minh · Nam 38             › │ │
│ │ Hôm nay: đã trừ 1/1 lần           │ │
│ │ Xong hôm nay                      │ │
│ ├───────────────────────────────────┤ │
│ │ ● Bé Na · Nữ 20                 › │ │
│ │ Hôm nay nghỉ                      │ │  ← không có lịch hôm nay
│ └───────────────────────────────────┘ │
│ [ ＋ Thêm người nhà ]                  │  ← nút tonal; đủ 5 thì tắt kèm dòng giải thích
│                                       │
│ Sản phẩm dùng chung (3)               │  ← SectionHeader; sản phẩm có lịch của ít nhất 1 người nhà
│ │ Canxi D3                          › │
│ │ Còn 38 viên · đủ tới 08/01          │  ← cùng dòng hai của màn Kho
│ │ Mẹ 2 viên/ngày                      │  ← người dùng và lượng; chủ máy ghi "Bạn"
│ │ Omega-3                           › │
│ │ Còn 120 viên · đủ tới 18/03         │
│ │ Anh Minh 2 viên/ngày · Bạn 1 viên/… │  ← dài thì cắt "…"; đủ ở Chi tiết sản phẩm
│ │ Sắt                               › │
│ │ Còn 2 viên · đủ tới 22/12           │
│ │ Bé Na 3 viên/tuần                   │
│                                       │
│ Kho tự trừ khi tới giờ. Ai bỏ liều thì│  ← chữ phụ cuối màn
│ mở người đó và chọn "Không uống".     │
└───────────────────────────────────────┘
```

- **Lượng mỗi ngày:** lịch hằng ngày ghi "{n} viên/ngày". Lịch theo thứ ghi "{n} viên/tuần". Đơn vị lấy theo đơn vị đếm của sản phẩm (viên, gói, ml…), như các màn hiện có.
- **Người chưa so giới hạn** (dưới 18 tuổi, mang thai, cho con bú): dòng đầu chỉ có tên, không có giới, tuổi. Dòng phụ thêm "Không so giới hạn".
- **Thứ tự:** người nhà theo thứ tự thêm. Sản phẩm theo ngày hết gần nhất trước.
- **Tắt công tắc khi đã có người nhà:** danh sách và sản phẩm vẫn hiện nhưng mờ, kèm dòng "Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn." Không hỏi lại, vì tắt không mất gì.

### Hộp thoại Thêm người nhà

```
┌──────────────────────────────────┐
│ ✕  Thêm người nhà           Lưu  │
├──────────────────────────────────┤
│ ┌ Tên gọi ──────────────────────┐│
│ │ Mẹ                            ││
│ └───────────────────────────────┘│
│ Màu                              │
│ (●) (○) (○) (○) (○) (○)          │  ← 6 màu của design_system, nhãn trợ năng "Màu 1"…
│ ┌ Tuổi ─────────┐                │
│ │ 66            │                │  ← ô số, bàn phím số
│ └───────────────┘                │
│ Giới                             │
│ [ Nam ][■ Nữ ]                   │  ← nút chọn hai lựa chọn như màn Điều kiện
│ Đang mang thai hoặc cho con bú?  │  ← chỉ khi chọn Nữ
│ [■ Không ][ Có ]                 │
│ Đang dùng thuốc theo chỉ định của│
│ bác sĩ, hoặc có bệnh mạn tính?   │
│ [■ Không ][ Có ]                 │
│ ──────────────────────────────── │
│ ☐ Mẹ đồng ý cho tôi nhập tuổi,   │  ← ô không tích sẵn; tên tự điền theo ô Tên gọi
│   giới và lịch uống của Mẹ vào   │
│   app.                           │
│                                  │
│ Không cần chiều cao, cân nặng.   │  ← chữ phụ
│ Tuổi và giới chỉ dùng để báo khi │
│ lịch vượt giới hạn an toàn. Dữ   │
│ liệu chỉ ở trên máy này.         │
└──────────────────────────────────┘
```

- **Mặc định:**
  - Chọn màu chưa ai dùng.
  - Giới chưa chọn.
  - Hai câu có/không chưa chọn, giống màn Điều kiện: không chọn sẵn câu trả lời.
- **"Lưu" luôn bấm được.** Thiếu gì thì báo lỗi ngay dưới mục đó: tên trống hoặc trùng, tuổi trống, chưa chọn giới, chưa trả lời câu hỏi, chưa tích ô đồng ý.
- **Tuổi dưới 18, hoặc chọn Có ở câu mang thai, cho con bú:**
  - Hiện ngay dòng thông tin (không phải lỗi): "Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được."
  - Câu thận trọng ẩn đi.
  - Lưu chỉ giữ tên, màu, ngày đồng ý, như đặc tả.
- **Tuổi:** từ 1 tới 120. Ngoài khoảng thì lỗi "Nhập tuổi từ 1 đến 120.", như màn Điều kiện.
- **Lưu xong** mở luôn Màn một người nhà để đặt lịch.
- **Sửa thông tin** dùng cùng hộp thoại, tiêu đề "Sửa thông tin", điền sẵn những gì đã lưu, không có ô đồng ý (đã lưu ngày đồng ý). Người chưa so giới hạn thì tuổi, giới, câu hỏi để trống.

### Màn một người nhà

```
┌───────────────────────────────────────┐
│ ‹  ● Mẹ                            ⋮  │  ← ⋮: Sửa thông tin · Xóa người nhà (màu lỗi)
├───────────────────────────────────────┤
│ Nữ · 66 tuổi · Thận trọng             │  ← dòng hồ sơ vắn tắt; "Thận trọng" chỉ khi trả lời Có
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Lịch của Mẹ vượt giới hạn an    │ │  ← thẻ cảnh báo hiện có (K4 thu gọn), chỉ khi có
│ │ toàn: Vitamin D                 › │ │  ← chạm mở bảng cảnh báo lịch: chất, lượng, giới hạn, vào thứ nào
│ └───────────────────────────────────┘ │
│ Các mức trong app dành cho người khỏe │  ← chỉ khi thận trọng; chữ của chế độ thận trọng, đổi "bạn" thành tên
│ mạnh. Với tình trạng của Mẹ, mức phù  │
│ hợp có thể khác; hãy hỏi bác sĩ.      │
│                                       │
│ Hôm nay                               │  ← SectionHeader
│ │ 08:00 Canxi D3 · 1 viên             │
│ │ Đã trừ                              │  ← chạm mở bảng Không uống
│ │ 20:00 Canxi D3 · 1 viên             │
│ │ Chưa tới giờ                        │  ← chạm: không làm gì
│                                       │
│ Lịch uống                             │  ← SectionHeader
│ Mỗi ngày                              │  ← nhóm giờ như màn Thời gian biểu
│ │ 08:00                            ✎  │  ← chạm mở Sửa giờ
│ │ Canxi D3 · 1 viên                   │
│ │ 20:00                            ✎  │
│ │ Canxi D3 · 1 viên                   │
│ [ ＋ Thêm giờ ]                        │
│                                       │
│ Kho trừ cho Mẹ từ 20/12. Cảnh báo tính│  ← chữ phụ
│ theo lịch, chưa tính thức ăn.         │
└───────────────────────────────────────┘
```

- **Lần đã đánh dấu Không uống** hiện "Không uống". Chạm vào thì mở bảng "Trừ lại kho".
- **Lần không trừ được vì hết hàng** hiện "Đã tới giờ · kho đã hết".
- **Hôm nay** chỉ có lịch của hôm nay. Ngày cũ không có màn xem; sửa ngày cũ ngoài phạm vi.
  - Hôm qua quên đánh dấu "Không uống" thì chỉnh số còn lại của hộp ở Chi tiết sản phẩm, như hiện nay.
  - Xem câu hỏi 1.
- Chưa có lịch: "Chưa có giờ uống nào cho Mẹ." cùng nút "Thêm giờ".
- **Người chưa so giới hạn:** dòng hồ sơ là "Không so giới hạn an toàn", không có thẻ cảnh báo, chữ phụ cuối chỉ còn "Kho trừ cho {tên} từ {ngày}."

### Bảng Không uống

```
┌───────────────────────────────────────┐
│ 08:00 · Canxi D3 · 1 viên             │
│ Đã trừ 1 viên khỏi kho.               │
│                                       │
│ [ Không uống: trả lại kho ]           │  ← nút chính
│ [ Đóng ]                              │
└───────────────────────────────────────┘
```

- Chọn thì đóng bảng, cộng lại kho và hiện thông báo nhỏ "Đã trả 1 viên Canxi D3 vào kho" kèm "Hoàn tác".
- Lần "Không uống" mở bảng ngược lại: "Mẹ đã uống: trừ lại kho".

### Thêm giờ uống, Sửa giờ cho người nhà

```
┌──────────────────────────────────┐
│ ✕  Thêm giờ cho Mẹ           Lưu │  ← tiêu đề có tên người nhà
├──────────────────────────────────┤
│ Giờ        [ 08:00 ]             │
│ Lặp lại    Mỗi ngày ▾            │
│ Sản phẩm                         │
│ ☑ Canxi D3        [ 1 ] viên     │
│ ☐ Omega-3         [ 1 ] viên     │
│ ☐ Sắt             [ 1 ] viên     │
└──────────────────────────────────┘
```

- Dùng đúng màn hiện có, chỉ khác 3 điểm:
  - Tiêu đề "Thêm giờ cho {tên}" hoặc "Sửa giờ cho {tên}".
  - Không có phần nhắc giờ, không mở bước bật nhắc giờ lần đầu.
  - Bảng cảnh báo vượt giới hạn khi lưu so theo tuổi, giới của người nhà, tiêu đề "Lịch của {tên} vượt giới hạn an toàn". Nội dung, chữ "Chưa tính thức ăn", nút "Vẫn lưu" giống bảng hiện có. Người chưa so giới hạn thì không có bảng.
- Danh sách sản phẩm giống của chủ máy: mọi sản phẩm chưa lưu trữ.

### Tab Bổ sung: lối vào

```
│ │ Kho · 1 sắp hết                   › │
│ │ Kho dùng chung · 3 người nhà      › │  ← chỉ khi đang bật
```

### Chi tiết sản phẩm: Ai đang dùng

```
│ Ai đang dùng                          │  ← SectionHeader, chỉ khi đang bật và có người nhà có lịch
│ │ Bạn                     1 viên/ngày │  ← chỉ khi chủ máy có lịch
│ │ ● Mẹ                    2 viên/ngày›│  ← chạm mở Màn một người nhà
│ │ ● Anh Minh              2 viên/ngày›│
│ Ngày hết tính theo lịch của mọi người.│  ← chữ phụ dưới nhóm
```

- Nhóm "Lịch uống" hiện có của Chi tiết sản phẩm vẫn chỉ có lịch của chủ máy.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Kho dùng chung | Bật mà chưa có người nhà: "Chưa có người nhà. Thêm người đầu tiên để đặt lịch." + nút "Thêm người nhà". Có người nhà mà chưa lịch nào: không có nhóm "Sản phẩm dùng chung" | Công tắc có vòng quay nhỏ khi đang ghi | Thông báo nhỏ "Chưa lưu được. Thử lại.", công tắc giữ trạng thái cũ | Sản phẩm sắp hết dùng đúng dòng hai của màn Kho ("không đủ cho hôm nay"…), không thêm màu mới |
| Thêm người nhà | Mọi ô trống, chưa chọn gì | Nút Lưu có vòng quay | Lỗi dưới từng mục: "Nhập tên gọi.", "Tên này đã có.", "Nhập tuổi từ 1 đến 120.", "Chọn giới.", "Chọn Có hoặc Không.", "Cần người nhà đồng ý trước khi lưu." | Đủ 5 người: nút "Thêm người nhà" tắt, dòng "Tối đa 5 người nhà." |
| Màn một người nhà | "Chưa có giờ uống nào cho {tên}." + "Thêm giờ". Hôm nay không có lịch: "Hôm nay nghỉ." | — | "Chưa lưu được. Thử lại." | Thẻ "Lịch của {tên} vượt giới hạn an toàn: {chất}". Lần không trừ được: "Đã tới giờ · kho đã hết" |
| Bảng Không uống | — | Nút có vòng quay | "Chưa lưu được. Thử lại." | — |
| Xóa người nhà | — | — | — | Hộp thoại: "Xóa {tên}? Thông tin và lịch uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên." [Hủy] [Xóa] |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tab Tôi, dòng | Kho dùng chung · Đang tắt · {n} người nhà · Đang bật · chưa có người nhà |
| Tiêu đề màn | Kho dùng chung |
| Công tắc | Dùng chung kho với người nhà |
| Giải thích | Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết. |
| Gạch đầu dòng | Mỗi người nhà cần tên gọi, tuổi, giới. Chỉ nhập khi người nhà đồng ý. · WholeWell báo khi lịch của người nhà vượt giới hạn an toàn theo tuổi và giới của họ, không so mức khuyến nghị. · Lần uống của người nhà không tính vào số liệu của bạn. · Không có nhắc giờ cho người nhà. |
| Đang tắt, có người nhà | Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn. |
| Nhóm | Người nhà ({n}) · Sản phẩm dùng chung ({n}) · Hôm nay · Lịch uống · Ai đang dùng |
| Thẻ người nhà | {tên} · Nam {tuổi} · {tên} · Nữ {tuổi} · Lịch vượt giới hạn: {chất} · Không so giới hạn · Hôm nay: đã trừ {n}/{m} lần · {sản phẩm} · {giờ} · Xong hôm nay · Hôm nay nghỉ · Chưa có giờ uống |
| Lượng | {n} {đơn vị}/ngày · {n} {đơn vị}/tuần · Bạn |
| Chữ phụ cuối màn | Kho tự trừ khi tới giờ. Ai bỏ liều thì mở người đó và chọn "Không uống". |
| Nút | Thêm người nhà · Thêm giờ · Không uống: trả lại kho · {tên} đã uống: trừ lại kho · Đóng |
| Hộp thoại | Thêm người nhà · Sửa thông tin · Tên gọi · Màu · Tuổi · Giới · Nam · Nữ · Đang mang thai hoặc cho con bú? · Đang dùng thuốc theo chỉ định của bác sĩ, hoặc có bệnh mạn tính? · Có · Không · {tên} đồng ý cho tôi nhập tuổi, giới và lịch uống của {tên} vào app. · Không cần chiều cao, cân nặng. Tuổi và giới chỉ dùng để báo khi lịch vượt giới hạn an toàn. Dữ liệu chỉ ở trên máy này. |
| Không so giới hạn | Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được. |
| Lỗi | Nhập tên gọi. · Tên này đã có. · Nhập tuổi từ 1 đến 120. · Chọn giới. · Chọn Có hoặc Không. · Cần người nhà đồng ý trước khi lưu. · Tối đa 5 người nhà. · Chưa lưu được. Thử lại. |
| Trạng thái lần uống | Đã trừ · Chưa tới giờ · Không uống · Đã tới giờ · kho đã hết |
| Thông báo nhỏ | Đã trả {n} {đơn vị} {sản phẩm} vào kho · Đã trừ lại {n} {đơn vị} {sản phẩm} · Đã xóa {tên} · Hoàn tác |
| Màn một người nhà | {Nam/Nữ} · {tuổi} tuổi · Thận trọng · Không so giới hạn an toàn · Lịch của {tên} vượt giới hạn an toàn: {chất} · Các mức trong app dành cho người khỏe mạnh. Với tình trạng của {tên}, mức phù hợp có thể khác; hãy hỏi bác sĩ. · Kho trừ cho {tên} từ {ngày}. · Cảnh báo tính theo lịch, chưa tính thức ăn. |
| Trống | Chưa có người nhà. Thêm người đầu tiên để đặt lịch. · Chưa có giờ uống nào cho {tên}. · Hôm nay nghỉ. |
| Menu ⋮ | Sửa thông tin · Xóa người nhà |
| Xác nhận xóa | Xóa {tên}? Thông tin và lịch uống của {tên} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên. |
| Thêm giờ, Sửa giờ | Thêm giờ cho {tên} · Sửa giờ cho {tên} · Lịch của {tên} vượt giới hạn an toàn |
| Chi tiết sản phẩm | Ngày hết tính theo lịch của mọi người. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn.** Không có chữ "nên uống". Cảnh báo dùng đúng lời của bảng cảnh báo lịch hiện có, kèm "hỏi bác sĩ hoặc dược sĩ".
- [x] **Ẩn số calo:** không liên quan, các màn mới không có calo.
- [x] **Tối đa 3 lần chạm cho thao tác chính:**
  - Đánh dấu Không uống: Tôi hoặc Bổ sung → Kho dùng chung → người → lần → nút, tức là 4 chạm từ tab.
  - Chấp nhận được, vì đây là thao tác phụ (mặc định là tự trừ). Xem câu hỏi 2.
- [ ] **Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:** sẽ kiểm bằng `pumpApp` khi code. Chấm màu luôn đi kèm tên, không dùng chỉ màu để truyền nghĩa.
- [x] **Không quảng cáo.**
- [x] **Thông báo trên màn hình khóa:** không có thông báo mới. Cảnh báo của người nhà chỉ ở các màn Kho dùng chung, không vào chuông của chủ máy.

## Câu hỏi còn mở

1. **Sửa ngày cũ:** Màn một người nhà chỉ hiện hôm nay. Quên đánh dấu "Không uống" từ hôm qua thì chỉnh số còn lại của hộp ở Chi tiết sản phẩm. Đề xuất như vậy để màn gọn. Phương án khác: thêm hàng chọn ngày (7 ngày gần nhất).
2. **Lối tắt ở Hôm nay:** đề xuất không thêm gì vào màn Hôm nay, vì Hôm nay là của chủ máy. Lối vào là tab Bổ sung và tab Tôi. Phương án khác: một dòng nhỏ "Người nhà: 3/5 lần đã trừ" ở cuối thẻ lần uống hôm nay.
