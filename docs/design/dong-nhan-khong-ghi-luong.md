# Thiết kế UX: Báo chất mà nhãn không ghi lượng

Trạng thái: Đã duyệt (chủ dự án duyệt 29/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/dong-nhan-khong-ghi-luong.md](../specs/dong-nhan-khong-ghi-luong.md)

Không có màn mới. Màn Xác nhận thành phần thêm một mục, dựng từ các thành phần đang có, giống mục "Chưa nhận ra" của ảnh nhãn ([label-reading-accuracy](label-reading-accuracy.md)).

## Luồng người dùng

```mermaid
flowchart LR
  A[Quét mã vạch hay tìm tên] --> B[Xác nhận thành phần]
  B -->|Tiếp tục| C[Thông tin sản phẩm]
  B -->|"chạm '2 chất không ghi lượng'"| D[Cuộn tới mục Nhãn không ghi lượng]
  D -->|Thêm| E[Bảng Thêm dòng, đã chọn chất]
  E -->|Xác nhận| B
```

Số lần chạm của luồng chính không đổi. Sản phẩm có chất ghi "<1 g" bớt được bước sửa hay xóa dòng.

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Xác nhận thành phần | Mục "Nhãn không ghi lượng"; dòng báo dưới bộ đếm | Quét mã vạch, tìm tên trong thư viện nhãn | Như cũ |
| Thêm dòng | Câu nói nhãn ghi gì, khi mở từ mục mới | Nút "Thêm" của mục | Xác nhận thành phần |

## Wireframe

### Xác nhận thành phần

```
┌────────────────────────────────────────┐
│ ←  Xác nhận thành phần                 │
├────────────────────────────────────────┤
│ Điền sẵn từ thư viện nhãn Mỹ (NIH      │
│ DSLD). Kiểm tra lại trước khi lưu.     │
│ [✓✓ Xác nhận tất cả (2)]               │
│ ┌────────────────────────────────────┐ │
│ │ ☐ Natri                    ✎   🗑  │ │
│ │   100 mg                           │ │
│ │ ☐ Kali                     ✎   🗑  │ │
│ │   90 mg                            │ │
│ │ ＋ Thêm dòng thành phần             │ │
│ └────────────────────────────────────┘ │
│                                        │
│ Nhãn không ghi lượng (2)               │  ← mục mới
│ App không tính các chất này vào tổng   │
│ và cảnh báo. Thêm nếu bạn biết lượng.  │
│ ┌────────────────────────────────────┐ │
│ │ Canxi                        Thêm  │ │
│ │ Nhãn chỉ ghi 8%                    │ │
│ │ Sắt                          Thêm  │ │
│ │ Nhãn chỉ ghi 4%                    │ │
│ └────────────────────────────────────┘ │
├────────────────────────────────────────┤
│         Đã xác nhận 0/2 dòng           │
│      ⌄ 2 chất không ghi lượng          │  ← dòng mới, luôn thấy
│ [              Tiếp tục              ] │
└────────────────────────────────────────┘
```

(Hình bớt các dòng khác của sản phẩm cho gọn.)

- **Vị trí:** ngay sau danh sách thành phần. Các chất xếp theo thứ tự trên nhãn.
- **Dòng dưới bộ đếm:** cần có vì nút "Xác nhận tất cả" ở đầu màn cho đi tiếp ngay, người dùng có thể không cuộn xuống cuối. Chạm thì cuộn tới mục, như dòng "Còn 2 dòng chưa nhận ra". Hết chất thì dòng và mục cùng ẩn.
- **Màu:** chữ thường, không dùng màu cảnh báo, vì đây là điều nhãn không cho biết, không phải lỗi hay nguy cơ. Không có ô chọn, nút sửa hay nút xóa: không bắt người dùng xử lý.
- **Không chặn:** "Xác nhận tất cả" và "Tiếp tục" chạy như khi không có mục này.

### Thêm dòng, mở từ mục mới

```
┌────────────────────────────────────────┐
│ ✕  Thêm dòng                  Xác nhận │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ ⓘ Nhãn chỉ ghi 8%, không ghi lượng.│ │  ← câu mới
│ └────────────────────────────────────┘ │
│ ┌ Chất dinh dưỡng ───────────────────┐ │
│ │ Canxi                            ▾ │ │
│ └────────────────────────────────────┘ │
│ ┌ Lượng mỗi khẩu phần ─┐ ┌ Đơn vị ───┐ │
│ │                      │ │         ▾ │ │
│ └──────────────────────┘ └───────────┘ │
│ ┌ Dạng trên nhãn (không bắt buộc) ───┐ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- Chất và dạng trên nhãn (nếu có) điền sẵn. Lượng và đơn vị để trống, app không gợi ý số.
- "Xác nhận": chất vào danh sách và đã đánh dấu xác nhận, rời khỏi mục. Đóng bảng: chất ở lại mục.
- Câu mới ở đầu bảng, cùng chỗ với các câu lưu ý đang có, nhưng là kiểu thông tin, không phải cảnh báo.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Xác nhận thành phần | Không có chất nào như vậy: không có mục, không có dòng dưới bộ đếm. Sản phẩm chỉ có mục này (29 sản phẩm): "Chưa có dòng thành phần nào.", mục mới ở dưới, "Tiếp tục" mờ tới khi thêm một dòng | Đang lưu: nút "Thêm" mờ như các nút khác | Như cũ | Không thêm cảnh báo |
| Thêm dòng | Ô lượng trống, "Xác nhận" xử lý như cũ | Như cũ | Như cũ | Như cũ |

- Mục "Chưa nhận ra" chỉ có khi chụp ảnh nhãn, mục mới chỉ có ở sản phẩm từ thư viện nhãn, nên hai mục không bao giờ hiện cùng lúc.
- Cỡ chữ 200%: tên chất và dòng phụ xuống dòng, nút "Thêm" vẫn ở bên phải, như mục "Chưa nhận ra".

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề mục | Nhãn không ghi lượng ({số}) |
| Câu đầu mục | App không tính các chất này vào tổng và cảnh báo. Thêm nếu bạn biết lượng. |
| Dòng phụ, nhãn ghi % | Nhãn chỉ ghi {số}% |
| Dòng phụ, nhãn ghi "<" | Nhãn chỉ ghi <{số} {đơn vị} |
| Nút của dòng | Thêm |
| Nút của dòng, trình đọc màn hình | Thêm {tên chất} |
| Dưới bộ đếm | {số} chất không ghi lượng |
| Bảng Thêm dòng | {Dòng phụ}, không ghi lượng. |
| Bảng Thêm dòng, nhãn ghi "<" | {Dòng phụ}, không ghi lượng chính xác. |

Trình đọc màn hình đọc "<1 g" thành "dưới 1 g".

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ nhắc lại chữ trên nhãn, không nói % của mức nào
- [x] Ẩn số calo được tôn trọng: mục không có calo
- [x] Tối đa 3 lần chạm cho thao tác chính: không thêm bước
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: dùng thành phần có sẵn, kèm test
- [x] Không quảng cáo ở màn cảnh báo
