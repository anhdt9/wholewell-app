# Thiết kế UX: Báo tiến độ khi đọc nhiều ảnh nhãn

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/label-read-progress.md](../specs/label-read-progress.md) (đã duyệt 16/12/2026)

Không thêm màn, không đổi luồng. Chỉ đổi chữ và thanh trong **thẻ kết quả** của màn Thêm sản phẩm lúc đang đọc ảnh ([scan-screen-layout](scan-screen-layout.md)). Mọi thứ khác (khóa nút trong lúc đọc, mở màn xác nhận khi xong, báo lỗi) giữ như hiện nay.

## Luồng người dùng

```mermaid
flowchart LR
  A[Thêm sản phẩm: có 3 ảnh] -- Đọc 3 ảnh --> B[Đang đọc ảnh 1/3]
  B --> C[Đang đọc ảnh 2/3] --> D[Đang đọc ảnh 3/3]
  D -- đọc được --> E[Xác nhận thành phần]
  D -- không đọc được --> F[Thẻ lỗi như hiện nay]
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Thêm sản phẩm, thẻ kết quả khi đang đọc ảnh | Chữ theo ảnh đang đọc; thanh đầy theo số ảnh đã xong | Nút "Đọc {n} ảnh" | Xác nhận thành phần, hoặc thẻ lỗi |

## Wireframe

Khung 360 dp, chữ 100%. Thẻ kết quả nằm dưới khu quét mã, trên "Ảnh đã chọn", như hiện nay.

### Ba ảnh, đang đọc ảnh thứ hai

```
│ ┌────────────────────────────────────────┐ │  thẻ thông tin, như hiện nay
│ │ ⓘ  Đang đọc ảnh 2/3...                 │ │  ← đổi khi sang ảnh mới
│ │    ━━━━━━━━━━━━━━──────────────────────  │ │  ← thanh xác định: 1/3 (một ảnh đã xong)
│ └────────────────────────────────────────┘ │
│                                            │
│ Ảnh đã chọn (3)                            │
│ 🖼 Ảnh 1                                 ✕ │  ← ✕ khóa trong lúc đọc (như hiện nay)
│ 🖼 Ảnh 2                                 ✕ │
│ 🖼 Ảnh 3                                 ✕ │
│ [            Đọc 3 ảnh                  ]  │  ← khóa trong lúc đọc
```

- Ảnh 1: "Đang đọc ảnh 1/3...", thanh rỗng (0).
- Ảnh 2: "Đang đọc ảnh 2/3...", thanh 1/3.
- Ảnh 3: "Đang đọc ảnh 3/3...", thanh 2/3.
- Xong ảnh 3: thẻ biến mất, mở màn Xác nhận thành phần (như hiện nay).
- Thanh nhảy khi xong mỗi ảnh, có hiệu ứng chạy ngắn của thanh tiến độ Material, không chạy lùi.

### Một ảnh

```
│ ┌────────────────────────────────────────┐ │
│ │ ⓘ  Đang đọc chữ trên ảnh...            │ │  ← không ghi "1/1"
│ │    ━━━━━━━━━──────━━━━━━━━──────────── │ │  ← thanh chạy không xác định (như hiện nay)
│ └────────────────────────────────────────┘ │
```

### Chữ 200%, 360 dp

```
│ ┌────────────────────────────────────────┐ │
│ │ ⓘ  Đang đọc ảnh                        │ │
│ │    2/3...                              │ │  ← xuống dòng tự do, "2/3" không tách
│ │    ━━━━━━━━━━━━━━──────────────────────  │ │
│ └────────────────────────────────────────┘ │
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thêm sản phẩm | Chưa có ảnh: không có thẻ đọc | Một ảnh: chữ "Đang đọc chữ trên ảnh...", thanh không xác định. Từ hai ảnh: "Đang đọc ảnh {i}/{n}...", thanh xác định | Như hiện nay: một ảnh lỗi thì đọc tiếp ảnh khác (vẫn đếm ảnh đó); mọi ảnh lỗi thì thẻ lỗi | — |

## Trợ năng

- Dòng chữ của thẻ là vùng tự đọc khi đổi: trình đọc màn hình đọc "Đang đọc ảnh 2/3" một lần mỗi ảnh, không đọc lại khi thanh nhảy.
- Thanh tiến độ có nhãn trùng chữ (giá trị đọc theo phần trăm của Material), không đọc riêng.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ kết quả, một ảnh | Đang đọc chữ trên ảnh... |
| Thẻ kết quả, từ hai ảnh | Đang đọc ảnh {i}/{n}... |

Chuỗi cũ "Đang đọc chữ trên {n} ảnh..." bỏ.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ thường, không thuật ngữ ("đọc ảnh", không "OCR")
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm không đổi, tương phản AA (màu đang dùng)
- [x] Không quảng cáo
