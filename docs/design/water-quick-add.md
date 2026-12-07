# Thiết kế UX: Ghi nước nhanh, cộng dồn 50 ml

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/water-quick-add.md](../specs/water-quick-add.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay: thẻ Nước] -- chạm +50 ml --> G[Ghi hoặc gộp ngay, thông báo nhỏ có Hoàn tác]
  H -- Khác… --> B[Bảng nhập số ml] -- Thêm --> G
  H -- chạm tiêu đề thẻ --> F[Ghi nước đầy đủ: chọn giờ, ngày khác]
  G -- Hoàn tác --> H
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, thẻ Nước | Thêm hai nút "+50 ml" và "Khác…" (chỉ hôm nay) | Tab Hôm nay | Thông báo nhỏ, bảng nhập số |
| Bảng "Thêm nước" (mới) | Ô số ml, nút Thêm | Khác… | Hôm nay |
| Ghi nước đầy đủ | Mặc định 50 ml, chọn nhanh 50, 100, 150, 200; ô chỉ ghi số, tiêu đề nhóm "Chọn nhanh (ml)" (để bốn ô vừa một hàng trên máy hẹp 320 dp như yêu cầu 05/12/2026; trình đọc màn hình đọc "50 ml") | Chạm tiêu đề thẻ, nút Ghi, Nhật ký | Như cũ |

## Wireframe

### Thẻ Nước (hôm nay)

```
┌───────────────────────────────────────────┐
│ (💧) Nước uống            [＋ 50 ml] Khác… │  ← một hàng, cao 56 dp
│      300 ml                                │
│      Tham chiếu 3,7 L/ngày, tính cả thức ăn│
└───────────────────────────────────────────┘
```

- **Gọn (chủ dự án 07/12/2026, sau hai lần thử trên S24: thẻ chiếm quá nhiều chỗ của tab):** tên "Nước uống" (chữ nhỏ, màu nhạt), lượng đã uống ("300 ml", nổi hơn; chưa ghi thì "Chưa ghi") và hai nút cùng một hàng; dòng tham chiếu rút gọn ("Tham chiếu 3,7 L/ngày, tính cả thức ăn") nằm dưới, thẳng lề chữ "Nước uống". Không mũi tên. Thẻ cao khoảng 80 dp (trước gần 190 dp).
- Nút gọn: "+ 50 ml" (tonal, lề trong 12 dp) và "Khác…" (nút chữ); vùng chạm vẫn 48 dp. Chữ từ 130% thì hai nút xuống hàng riêng dưới tên, không ép chữ.
- Chạm thân thẻ (hôm nay) vẫn mở Ghi nước đầy đủ. Ngày khác hôm nay: không nút, không chạm được, chỉ "Nước uống" và lượng của ngày đó.
- "+50 ml" là nút chính, chạm một lần ghi một lần. Tổng trên thẻ tăng ngay (hiệu ứng chuyển số như hiện nay).

### Thông báo nhỏ sau khi ghi

```
┌──────────────────────────────────┐
│ Đã thêm 50 ml · tổng 450 ml  Hoàn tác │
└──────────────────────────────────┘
```

- Chạm liên tiếp: thông báo nhỏ cập nhật thành "Đã thêm 50 ml · tổng 500 ml", không chồng nhiều cái; "Hoàn tác" chỉ hoàn lần chạm cuối.
- Tự mất sau vài giây như các thông báo nhỏ khác.

### Bảng "Thêm nước"

```
┌──────────────────────────────────┐
│ Thêm nước                      ✕ │
│ ┌──────────────────────── ml ┐   │
│ │ 250                        │   │
│ └────────────────────────────┘   │
│ [          Thêm            ]     │
└──────────────────────────────────┘
```

- Ô số mở sẵn bàn phím số, trống (không điền sẵn). Nút Thêm tắt khi số không hợp lệ; dòng lỗi "Nhập từ 1 đến 5.000 ml."

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ Nước | Chưa uống: "Chưa ghi nước hôm nay" như hiện nay | Nút không khóa (ghi xếp hàng tuần tự) | Thông báo nhỏ "Chưa lưu được" | — |
| Bảng Thêm nước | Ô trống, Thêm tắt | Nút có vòng quay | Dòng lỗi dưới ô | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút nhanh | + 50 ml |
| Nút số khác | Khác… |
| Thông báo nhỏ | Đã thêm {n} ml · tổng {t} ml · Hoàn tác |
| Tiêu đề bảng | Thêm nước |
| Nút bảng | Thêm |
| Lỗi số | Nhập lượng nước từ 1 đến 5.000 ml. (dùng lại chuỗi của màn Ghi nước) |
| Nhãn trợ năng nút nhanh | Thêm 50 mililit nước |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (một chạm cho +50 ml; Khác…, gõ số, Thêm = ba chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
