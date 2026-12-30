# Thiết kế UX: ghi độ cồn khi nhập rượu, bia theo nhãn

Trạng thái: Tạm dừng, chưa duyệt (chủ dự án, 30/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/con-theo-nhan.md](../specs/con-theo-nhan.md)

## Luồng người dùng

```mermaid
flowchart LR
  GM[Ghi món] -- Nhập theo nhãn --> NL[Nhập theo nhãn]
  NL -- 'Thêm độ cồn' --> T[Thẻ Độ cồn hiện ra, con trỏ ở ô % vol]
  T -- Lưu --> K{Số có khớp không}
  K -- Khớp --> X[Về màn trước]
  K -- 'Cồn nhiều năng lượng hơn nhãn' --> H[Hộp Kiểm tra lại nhãn]
  H -- Kiểm tra lại --> T
  H -- Vẫn lưu --> X
```

Người không uống rượu, bia chỉ thấy thêm một dòng ở cuối màn. Không có bước nào mới cho họ.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Nhập theo nhãn (đổi) | Thêm dòng "Thêm độ cồn" và thẻ "Độ cồn" | Ghi món | Như hiện nay |
| Hộp "Kiểm tra lại nhãn" (đổi) | Thêm một câu cho số cồn không khớp | Bấm Lưu | Như hiện nay |
| Nguồn số liệu (đổi) | Thêm một dòng nguồn | Tôi | Như hiện nay |

Các màn sau **không đổi**: Hôm nay (phần "Cồn" ở thẻ Năng lượng đã có), Chọn khẩu phần, Sửa mục.

## Wireframe

### 1. Cuối màn Nhập theo nhãn, chưa thêm độ cồn

```
│ Natri         [      ] mg        │
│                                  │
│ Chất khác trên nhãn              │  ← đổi từ "Vi chất khác trên nhãn"
│ ┌──────────────────────────────┐ │
│ │ ＋ Thêm vi chất              │ │  ← như hiện nay
│ │ ──────────────────────────── │ │
│ │ ＋ Thêm độ cồn               │ │  ← mới
│ └──────────────────────────────┘ │
│ ┌──────────────────────────────┐ │
│ │ ☐ Lưu để dùng lại            │ │
│ └──────────────────────────────┘ │
```

- Hai dòng cùng kiểu, cùng biểu tượng, cùng một thẻ. Tên nhóm đổi vì cồn không phải vi chất.
- Chạm "Thêm độ cồn": dòng này ẩn đi, thẻ Độ cồn hiện ngay phía trên, con trỏ vào ô "Độ cồn", bàn phím số mở.

### 2. Thẻ Độ cồn, số trên nhãn tính theo ml

```
│ ┌──────────────────────────────┐ │
│ │ Độ cồn                    ✕  │ │  ← cùng kiểu thẻ vi chất
│ │ ┌──────────────────────────┐ │ │
│ │ │ 5                  % vol │ │ │
│ │ └──────────────────────────┘ │ │
│ │ Số ghi cạnh chữ "vol", "alc" │ │  ← chữ phụ dưới ô, luôn có
│ │ hoặc "độ" trên nhãn.         │ │
│ │                              │ │
│ │ 100 ml có 4 g cồn            │ │  ← hiện khi đủ số, đổi ngay khi gõ
│ └──────────────────────────────┘ │
```

- ✕ bỏ thẻ và số đã gõ, dòng "Thêm độ cồn" hiện lại. Giống bỏ một vi chất.
- Dòng "100 ml có 4 g cồn" tính cho đúng lượng ở "Số trên nhãn tính cho", để so được với nhãn.

### 3. Thẻ Độ cồn, số trên nhãn tính theo đơn vị khác

Ví dụ "Số trên nhãn tính cho" là 1 hộp:

```
│ │ Độ cồn                    ✕  │ │
│ │ [ 5                  % vol ] │ │
│ │ Số ghi cạnh chữ "vol", "alc" │ │
│ │ hoặc "độ" trên nhãn.         │ │
│ │ Thể tích của 1 hộp           │ │  ← tên ô đổi theo lượng và đơn vị ở trên
│ │ [ 330                   ml ] │ │
│ │                              │ │
│ │ 1 hộp có 13,1 g cồn          │ │
```

- Đổi đơn vị sang ml thì ô thể tích ẩn. Đổi lại thì hiện lại, giữ số đã gõ.
- Đơn vị là g cũng hỏi thể tích, tên ô là "Thể tích của 100 g".

### 4. Nhãn không ghi đủ số

Đã nhập độ cồn mà còn trống năng lượng, đạm, béo hoặc carb thì cuối thẻ có thêm một câu:

```
│ │ 100 ml có 4 g cồn            │ │
│ │ Nhãn không ghi đủ năng lượng,│ │
│ │ đạm, béo, carb thì chưa tính │ │
│ │ được tỷ lệ của ngày. Có thể  │ │
│ │ chọn món có sẵn, ví dụ "Bia".│ │
```

- Chỉ là chữ phụ, màu trung tính, không chặn lưu, không chạm được.
- Đặc tả chỉ nêu trường hợp thiếu calo. Thiếu đạm, béo hoặc carb cũng dẫn tới cùng kết quả nên gộp vào một câu.

### 5. Số cồn không khớp năng lượng trên nhãn

Xảy ra khi cồn cho nhiều năng lượng hơn số trên nhãn quá 10%, thường do nhãn ghi cho 100 ml còn thể tích gõ của cả lon.

```
┌──────────────────────────────────┐
│ Kiểm tra lại nhãn                │
│                                  │
│ Độ cồn 5% của 330 ml cho nhiều   │
│ năng lượng hơn số trên nhãn.     │
│                                  │
│          [Kiểm tra lại] [Vẫn lưu]│
└──────────────────────────────────┘
```

- Dùng lại hộp nhắc hiện có. Có thêm lỗi đường, folate thì các câu xếp trong cùng một hộp.
- Chọn "Kiểm tra lại": màn cuộn tới thẻ Độ cồn, dưới ô có câu đỏ "Nhiều năng lượng hơn số trên nhãn. Kiểm tra lại." Sửa độ cồn, thể tích, năng lượng, lượng hoặc đơn vị trên nhãn thì câu đỏ mất.
- Câu không ghi số kcal, nên dùng được cả khi đang ẩn số calo.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ Độ cồn | Mở thẻ mà để trống cả hai ô: lưu bình thường, không có cồn | Như hiện nay | Độ cồn ngoài 0–100: "Nhập số từ 0 đến 100". Có độ cồn mà thiếu thể tích: "Nhập số > 0" dưới ô thể tích. Có thể tích mà thiếu độ cồn: "Nhập số từ 0 đến 100" dưới ô độ cồn | Không khớp năng lượng: hộp ở mục 5 |

- Nhập 0: lưu như món không cồn, dòng "… có … g cồn" không hiện.
- Rời màn khi đã gõ độ cồn: hỏi "Bỏ thay đổi?" như các ô khác.
- Chữ từ 130%: các ô đã xếp dọc sẵn, chữ xuống dòng, không cắt.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tên nhóm | Chất khác trên nhãn |
| Dòng mở thẻ | Thêm độ cồn |
| Tiêu đề thẻ, tên ô | Độ cồn |
| Đuôi ô | % vol |
| Chữ phụ dưới ô | Số ghi cạnh chữ "vol", "alc" hoặc "độ" trên nhãn. |
| Ô thể tích | Thể tích của {lượng} {đơn vị} · đuôi ô: ml |
| Kết quả | {lượng} {đơn vị} có {gam} g cồn |
| Nhãn thiếu số | Nhãn không ghi đủ năng lượng, đạm, béo, carb thì chưa tính được tỷ lệ của ngày. Có thể chọn món có sẵn, ví dụ "Bia". |
| Hộp nhắc | Độ cồn {số}% của {thể tích} ml cho nhiều năng lượng hơn số trên nhãn. |
| Câu đỏ dưới ô | Nhiều năng lượng hơn số trên nhãn. Kiểm tra lại. |
| Sai khoảng | Nhập số từ 0 đến 100 |
| Nút ✕ (trình đọc màn hình) | Xóa độ cồn |
| Nguồn số liệu | TTB (Bộ Tài chính Mỹ) – khối lượng riêng của cồn, để đổi độ cồn ra gam |

## Đồng bộ với màn khác

| Phần | Dùng lại |
|---|---|
| Dòng "Thêm độ cồn" | Dòng "Thêm vi chất" ngay trên |
| Thẻ Độ cồn, nút ✕ | Thẻ vi chất của cùng màn |
| Ô số có đơn vị ở đuôi | Ô Năng lượng, Đạm… của cùng màn |
| Hộp nhắc, câu đỏ | Các cặp số mâu thuẫn đang có (đường, folate) |
| Tên "Cồn" | Thẻ Năng lượng ở Hôm nay |

Không cần thành phần mới trong `design_system`.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không khuyên, không phán xét việc uống rượu, bia
- [x] Ẩn số calo được tôn trọng: không câu nào mới ghi số kcal
- [x] Tối đa 3 lần chạm cho thao tác chính: thêm một lần chạm, chỉ với người ghi rượu, bia
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
