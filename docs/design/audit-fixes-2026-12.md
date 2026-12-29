# Thiết kế UX: Sửa các lỗi của đợt kiểm toán 02/12/2026

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/audit-fixes-2026-12.md](../specs/audit-fixes-2026-12.md)

Chỉ ghi phần giao diện đổi. Các phần B, C, E không đổi màn nào (B dùng nhãn "chưa rõ đường bổ sung" sẵn có; C dùng các câu báo khôi phục sẵn có).

## Luồng người dùng

Không đổi luồng. Thêm một bước xác nhận ở Drive khi cờ chờ xóa là dạng cũ:

```mermaid
flowchart LR
  A[Tôi → Sao lưu: Chưa xóa được bản trên Drive] --> B[Đăng nhập để xóa]
  B --> C{Tài khoản khớp yêu cầu?}
  C -- Khớp --> D[Xóa, báo đã xóa]
  C -- Khác --> E[Không xóa, báo không phải tài khoản đã yêu cầu]
  C -- Cờ cũ, chưa biết --> F[Hộp xác nhận kèm email] --> D
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Ghi một lần (bổ sung) | Vitamin E: thêm "Nhãn không ghi", mặc định |
| Xác nhận thành phần (từ quét, ảnh, DSLD) | Dòng số kiểu hàng nghìn, dòng DSLD khác lượng giữa các nhóm: đánh dấu "Cần kiểm" như dòng AI hiện nay |
| Thông tin sản phẩm (từ DSLD) | Khẩu phần theo thìa, lần xịt không ghi gam hay mL: ô số đơn vị trống, dòng nhắc |
| Ghi món theo nhãn | Niacin chỉ còn đơn vị mg |
| Phản hồi sau khi ghi món | Câu "vẫn vượt giới hạn" theo đơn vị đã chọn |
| Tôi → Sao lưu (Drive) | Báo khác tài khoản; hộp xác nhận cho cờ cũ |

## Wireframe

### Ghi một lần: dòng vitamin E

```
│ Vitamin E                                  │
│ [ 1200        ] [ IU ▾ ]                   │
│ Dạng: [ Nhãn không ghi              ▾ ]    │  ← mặc định
│        Nhãn không ghi                      │
│        Dạng tự nhiên (d-alpha)             │
│        Dạng tổng hợp (dl-alpha)            │
```

### Xác nhận thành phần: dòng cần kiểm

```
│ ⚠ Vitamin D  1.000 IU        Cần kiểm  ›   │  ← như dòng AI chưa khớp; chạm mở bảng sửa dòng
```

Cùng nhãn "Cần kiểm" và cùng quy tắc chặn lưu khi chưa mở bảng sửa dòng như hiện nay.

### Thông tin sản phẩm: chưa rõ khẩu phần

Dùng chung cho nhãn ghi theo thìa, lần xịt, lần bơm mà không ghi gam hay mL, và nhãn ghi nhiều khẩu phần (sửa câu 29/12/2026).

```
│ Đơn vị đếm        [ g ▾ ]                  │
│ Số đơn vị mỗi khẩu phần *                  │
│ [                ]                         │  ← trống, bắt buộc
│ Chưa rõ một khẩu phần là bao nhiêu. Nhập   │  ← chữ nhỏ, xám
│ theo nhãn hoặc chọn đơn vị khác.           │
```

### Tôi → Sao lưu: tài khoản khác

```
│ ⚠ Đây không phải tài khoản đã yêu cầu xóa. │
│   Chưa xóa gì trên tài khoản này.          │
│                        [ Đăng nhập lại ]   │
```

### Hộp xác nhận (cờ cũ)

```
┌────────────────────────────────────────┐
│ Xóa bản sao lưu trên Google Drive?     │
│                                        │
│ Tài khoản: a•••@gmail.com              │
│ Chỉ xóa các bản sao lưu của WholeWell  │
│ trong tài khoản này.                   │
│                                        │
│               [ Hủy ]  [ Xóa ]         │
└────────────────────────────────────────┘
```

Email che bớt như màn Drive hiện nay (nếu màn hiện đầy đủ email thì giữ cùng cách hiện).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi một lần | — | — | — | Vitamin E "Nhãn không ghi" có thể làm hiện cảnh báo vượt giới hạn sớm hơn trước (đúng theo cách tính thận trọng) |
| Xác nhận thành phần | — | — | — | Dòng "Cần kiểm" chặn lưu tới khi mở bảng sửa |
| Thông tin sản phẩm | Ô số đơn vị trống | — | "Số đơn vị mỗi khẩu phần phải lớn hơn 0." (sẵn có) | — |
| Sao lưu Drive | — | Đang xóa (sẵn có) | Khác tài khoản; xóa lỗi (sẵn có) | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Vitamin E, lựa chọn mới | Nhãn không ghi |
| Dòng nhắc chưa rõ khẩu phần | Chưa rõ một khẩu phần là bao nhiêu. Nhập theo nhãn hoặc chọn đơn vị khác. |
| Khác tài khoản | Đây không phải tài khoản đã yêu cầu xóa. Chưa xóa gì trên tài khoản này. |
| Nút | Đăng nhập lại |
| Hộp xác nhận, tiêu đề | Xóa bản sao lưu trên Google Drive? |
| Hộp xác nhận, nội dung | Tài khoản: {email}. Chỉ xóa các bản sao lưu của WholeWell trong tài khoản này. |
| Hộp xác nhận, nút | Hủy · Xóa |
| Câu vẫn vượt (không đổi chữ) | {chất} vẫn vượt giới hạn: {lượng} {đơn vị theo tùy chọn} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp (dùng lại thành phần sẵn có)
- [x] Không quảng cáo
