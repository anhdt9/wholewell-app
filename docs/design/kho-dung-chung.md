# Thiết kế UX: Kho dùng chung trong nhà

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/kho-dung-chung.md](../specs/kho-dung-chung.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Tôi: dòng Kho dùng chung] --> S[Kho dùng chung]
  S -- lần đầu: Bật --> S
  S -- Thêm người nhà --> A[Hộp thoại: tên gọi, màu]
  A -- Lưu --> M[Màn một người nhà]
  S -- chạm thẻ một người --> M
  M -- Thêm giờ --> TS[Thêm giờ uống, như hiện nay, không nhắc, không cảnh báo]
  M -- chạm một giờ --> TE[Sửa giờ, như hiện nay]
  M -- chạm lần Đã trừ --> K[Bảng: Không uống]
  K --> SN[Thông báo nhỏ + Hoàn tác]
  M -- ⋮ Đổi tên / Xóa --> D[Hộp thoại]
  B[Tab Bổ sung: dòng Kho dùng chung] --> S
  P[Chi tiết sản phẩm: Ai đang dùng] -- chạm một người --> M
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Tôi (đổi) | Dòng "Kho dùng chung" trong nhóm "Hồ sơ và lịch sinh hoạt" | Thanh tab | Kho dùng chung |
| Kho dùng chung (mới) | Bật, tắt; danh sách người nhà kèm lịch hôm nay; sản phẩm đang dùng chung | Tab Tôi, tab Bổ sung | Màn một người nhà, Chi tiết sản phẩm, hộp thoại Thêm người nhà |
| Hộp thoại Thêm người nhà, Đổi tên (mới) | Tên gọi, màu | Kho dùng chung, menu ⋮ của Màn một người nhà | Màn một người nhà |
| Màn một người nhà (mới) | Lịch hôm nay (Đã trừ, Chưa tới giờ, Không uống); thời gian biểu của người đó | Kho dùng chung, Chi tiết sản phẩm | Thêm giờ uống, Sửa giờ |
| Thêm giờ uống, Sửa giờ (đổi) | Dùng lại màn hiện có; khi là lịch của người nhà thì không có phần nhắc giờ và không có bảng cảnh báo vượt giới hạn | Màn một người nhà | Màn một người nhà |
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
│ • Chỉ nhập tên gọi người nhà. Nên hỏi │
│   ý người nhà trước.                  │
│ • WholeWell không so lượng uống của   │
│   người nhà với mức khuyến nghị hay   │
│   giới hạn an toàn.                   │
│ • Lần uống của người nhà không tính   │
│   vào số liệu của bạn.                │
│ • Không có nhắc giờ cho người nhà.    │
└───────────────────────────────────────┘
```

- Bật công tắc thì lưu ngay. Không có màn đồng ý riêng, vì đây là dữ liệu của chủ máy nhập, không có số sức khỏe của người nhà. Chữ giải thích vẫn hiện bên dưới mỗi lần mở màn.

### Kho dùng chung: đang bật

```
┌───────────────────────────────────────┐
│ ‹  Kho dùng chung                     │
├───────────────────────────────────────┤
│ │ Dùng chung kho với người nhà  [─●] │
│                                       │
│ Người nhà (3)                         │  ← SectionHeader
│ ┌───────────────────────────────────┐ │
│ │ ● Mẹ                            › │ │  ← chấm màu + tên; chạm mở Màn một người nhà
│ │ Hôm nay: đã trừ 1/2 lần           │ │
│ │ Canxi D3 · 20:00                  │ │  ← lần kế tiếp chưa tới giờ; hết thì "Xong hôm nay"
│ ├───────────────────────────────────┤ │
│ │ ● Anh Minh                      › │ │
│ │ Hôm nay: đã trừ 1/1 lần           │ │
│ │ Xong hôm nay                      │ │
│ ├───────────────────────────────────┤ │
│ │ ● Bé Na                         › │ │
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
- **Thứ tự:** người nhà theo thứ tự thêm. Sản phẩm theo ngày hết gần nhất trước.
- **Tắt công tắc khi đã có người nhà:** danh sách và sản phẩm vẫn hiện nhưng mờ, kèm dòng "Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn." Không hỏi lại, vì tắt không mất gì.

### Hộp thoại Thêm người nhà

```
┌──────────────────────────────┐
│ ✕  Thêm người nhà       Lưu  │
├──────────────────────────────┤
│ ┌ Tên gọi ──────────────────┐│
│ │ Mẹ                        ││
│ └───────────────────────────┘│
│ Màu                          │
│ (●) (○) (○) (○) (○) (○)      │  ← 6 màu của design_system, có nhãn trợ năng "Màu 1"…
│                              │
│ Chỉ dùng để phân biệt trong  │
│ app. Không cần tuổi hay sức  │
│ khỏe.                        │
└──────────────────────────────┘
```

- Mặc định chọn màu chưa ai dùng. "Lưu" luôn bấm được. Tên trống hoặc trùng thì báo lỗi dưới ô.
- Lưu xong mở luôn Màn một người nhà để đặt lịch.
- Đổi tên dùng cùng hộp thoại, tiêu đề "Đổi tên".

### Màn một người nhà

```
┌───────────────────────────────────────┐
│ ‹  ● Mẹ                            ⋮  │  ← ⋮: Đổi tên · Xóa người nhà (màu lỗi)
├───────────────────────────────────────┤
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
│ Kho trừ cho Mẹ từ 20/12. WholeWell    │  ← chữ phụ
│ không so lượng uống của người nhà với │
│ mức khuyến nghị hay giới hạn an toàn. │
└───────────────────────────────────────┘
```

- **Lần đã đánh dấu Không uống** hiện "Không uống". Chạm vào thì mở bảng "Trừ lại kho".
- **Lần không trừ được vì hết hàng** hiện "Đã tới giờ · kho đã hết".
- **Hôm nay** chỉ có lịch của hôm nay. Ngày cũ không có màn xem; sửa ngày cũ ngoài phạm vi.
  - Hôm qua quên đánh dấu "Không uống" thì chỉnh số còn lại của hộp ở Chi tiết sản phẩm, như hiện nay.
  - Xem câu hỏi 1.
- Chưa có lịch: "Chưa có giờ uống nào cho Mẹ." cùng nút "Thêm giờ".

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
  - Không có bảng cảnh báo vượt giới hạn khi lưu, vì không có hồ sơ để so.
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
| Thêm người nhà | Tên trống | Nút Lưu có vòng quay | Lỗi dưới ô: "Nhập tên gọi.", "Tên này đã có." | Đủ 5 người: nút "Thêm người nhà" tắt, dòng "Tối đa 5 người nhà." |
| Màn một người nhà | "Chưa có giờ uống nào cho {tên}." + "Thêm giờ". Hôm nay không có lịch: "Hôm nay nghỉ." | — | "Chưa lưu được. Thử lại." | Lần không trừ được: "Đã tới giờ · kho đã hết" |
| Bảng Không uống | — | Nút có vòng quay | "Chưa lưu được. Thử lại." | — |
| Xóa người nhà | — | — | — | Hộp thoại: "Xóa {tên}? Lịch uống của {tên} bị xóa. Số đã trừ khỏi kho giữ nguyên." [Hủy] [Xóa] |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tab Tôi, dòng | Kho dùng chung · Đang tắt · {n} người nhà · Đang bật · chưa có người nhà |
| Tiêu đề màn | Kho dùng chung |
| Công tắc | Dùng chung kho với người nhà |
| Giải thích | Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết. |
| Gạch đầu dòng | Chỉ nhập tên gọi người nhà. Nên hỏi ý người nhà trước. · WholeWell không so lượng uống của người nhà với mức khuyến nghị hay giới hạn an toàn. · Lần uống của người nhà không tính vào số liệu của bạn. · Không có nhắc giờ cho người nhà. |
| Đang tắt, có người nhà | Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn. |
| Nhóm | Người nhà ({n}) · Sản phẩm dùng chung ({n}) · Hôm nay · Lịch uống · Ai đang dùng |
| Thẻ người nhà | Hôm nay: đã trừ {n}/{m} lần · {sản phẩm} · {giờ} · Xong hôm nay · Hôm nay nghỉ · Chưa có giờ uống |
| Lượng | {n} {đơn vị}/ngày · {n} {đơn vị}/tuần · Bạn |
| Chữ phụ cuối màn | Kho tự trừ khi tới giờ. Ai bỏ liều thì mở người đó và chọn "Không uống". |
| Nút | Thêm người nhà · Thêm giờ · Không uống: trả lại kho · {tên} đã uống: trừ lại kho · Đóng |
| Hộp thoại | Thêm người nhà · Đổi tên · Tên gọi · Màu · Chỉ dùng để phân biệt trong app. Không cần tuổi hay sức khỏe. |
| Lỗi | Nhập tên gọi. · Tên này đã có. · Tối đa 5 người nhà. · Chưa lưu được. Thử lại. |
| Trạng thái lần uống | Đã trừ · Chưa tới giờ · Không uống · Đã tới giờ · kho đã hết |
| Thông báo nhỏ | Đã trả {n} {đơn vị} {sản phẩm} vào kho · Đã trừ lại {n} {đơn vị} {sản phẩm} · Đã xóa {tên} · Hoàn tác |
| Màn một người nhà, chữ phụ | Kho trừ cho {tên} từ {ngày}. WholeWell không so lượng uống của người nhà với mức khuyến nghị hay giới hạn an toàn. |
| Trống | Chưa có người nhà. Thêm người đầu tiên để đặt lịch. · Chưa có giờ uống nào cho {tên}. · Hôm nay nghỉ. |
| Menu ⋮ | Đổi tên · Xóa người nhà |
| Xác nhận xóa | Xóa {tên}? Lịch uống của {tên} bị xóa. Số đã trừ khỏi kho giữ nguyên. |
| Thêm giờ, Sửa giờ | Thêm giờ cho {tên} · Sửa giờ cho {tên} |
| Chi tiết sản phẩm | Ngày hết tính theo lịch của mọi người. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn.** Không có chữ "nên uống"; ghi rõ không so mức cho người nhà.
- [x] **Ẩn số calo:** không liên quan, các màn mới không có calo.
- [x] **Tối đa 3 lần chạm cho thao tác chính:**
  - Đánh dấu Không uống: Tôi hoặc Bổ sung → Kho dùng chung → người → lần → nút, tức là 4 chạm từ tab.
  - Chấp nhận được, vì đây là thao tác phụ (mặc định là tự trừ). Xem câu hỏi 2.
- [ ] **Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:** sẽ kiểm bằng `pumpApp` khi code. Chấm màu luôn đi kèm tên, không dùng chỉ màu để truyền nghĩa.
- [x] **Không quảng cáo.**
- [x] **Thông báo trên màn hình khóa:** không có thông báo mới.

## Câu hỏi còn mở

1. **Sửa ngày cũ:** Màn một người nhà chỉ hiện hôm nay. Quên đánh dấu "Không uống" từ hôm qua thì chỉnh số còn lại của hộp ở Chi tiết sản phẩm. Đề xuất như vậy để màn gọn. Phương án khác: thêm hàng chọn ngày (7 ngày gần nhất).
2. **Lối tắt ở Hôm nay:** đề xuất không thêm gì vào màn Hôm nay, vì Hôm nay là của chủ máy. Lối vào là tab Bổ sung và tab Tôi. Phương án khác: một dòng nhỏ "Người nhà: 3/5 lần đã trừ" ở cuối thẻ lần uống hôm nay.
