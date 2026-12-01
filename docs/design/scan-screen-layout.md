# Thiết kế UX: Bố cục màn Thêm sản phẩm

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/scan-screen-layout.md](../specs/scan-screen-layout.md)

## Luồng người dùng

Không đổi: quét mã → sản phẩm đã lưu / kết quả thư viện / mã không có; hoặc tìm theo tên, chụp ảnh nhãn, chọn ảnh, nhập tay.

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Thêm sản phẩm | Ba phần: quét mã, kết quả quét (thẻ), cách khác (một thẻ danh sách) |

## Wireframe

### Hiện nay

```
│ [ khung camera ]                           │
│ Đưa mã vạch sản phẩm vào khung để …        │
│ Mã vạch đã quét: 096619416073              │
│ ⟳ Quét mã khác                              │
│ Chưa thấy trong thư viện nhãn. Hãy chụp …  │
│ [ 🔍 Tìm theo tên sản phẩm               ] │
│ [ 📷 Chụp ảnh nhãn (tên, thành phần)     ] │
│ [ 🖼 Chọn ảnh từ thư viện                ] │
│   ✎ Nhập tay từng dòng                     │
```

### Mới

```
┌ ← Thêm sản phẩm ──────────────────────────┐
│ ┌────────────────────────────────────────┐ │
│ │            [ khung camera ]            │ │
│ └────────────────────────────────────────┘ │
│ Đưa mã vạch vào khung để tìm sản phẩm đã   │  ← chữ nhỏ, xám, căn giữa
│ lưu hoặc trong thư viện nhãn.              │
│                                            │
│ ┌────────────────────────────────────────┐ │  ← thẻ kết quả, chỉ khi có
│ │ ⓘ  Mã 096619416073 chưa có trong thư   │ │
│ │    viện nhãn.                          │ │
│ │    Hãy chụp bảng thành phần hoặc nhập  │ │  ← xám
│ │    tay.                                │ │
│ │                      [ ⟳ Quét mã khác ] │ │
│ └────────────────────────────────────────┘ │
│                                            │
│ Cách khác                                  │  ← tiêu đề nhỏ
│ ┌────────────────────────────────────────┐ │
│ │ 🔍  Tìm theo tên sản phẩm            › │ │
│ │ ────────────────────────────────────── │ │
│ │ 📷  Chụp ảnh nhãn (tên, thành phần)  › │ │
│ │ ────────────────────────────────────── │ │
│ │ 🖼  Chọn ảnh từ thư viện             › │ │
│ │ ────────────────────────────────────── │ │
│ │ ✎   Nhập tay từng dòng               › │ │
│ └────────────────────────────────────────┘ │
```

### Có ảnh đã chọn

```
│ Ảnh đã chọn (2)                            │
│ 🖼 Ảnh 1                                 ✕ │
│ 🖼 Ảnh 2                                 ✕ │
│ [      Đọc thông tin từ 2 ảnh           ]  │  ← nút đặc, nổi nhất
│                                            │
│ Cách khác                                  │
│ │ 📷  Chụp thêm ảnh khác               › │ │
│ │ 🖼  Chọn thêm ảnh                    › │ │
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thêm sản phẩm | Chưa quét: không có thẻ kết quả | Đang tra hoặc đọc: vòng xoay trong thẻ kết quả, danh sách mờ | Câu lỗi trong thẻ kết quả (màu lỗi); từ chối quyền máy ảnh kèm nút Mở cài đặt | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ kết quả, mã không có | Mã {mã} chưa có trong thư viện nhãn. |
| Dòng phụ | Hãy chụp bảng thành phần hoặc nhập tay. |
| Tiêu đề danh sách | Cách khác |
| Các dòng | như hiện nay |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp
- [x] Không quảng cáo
