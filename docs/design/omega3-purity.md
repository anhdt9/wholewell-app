# Thiết kế UX: Độ tinh khiết dầu cá (Omega-3) của sản phẩm

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/omega3-purity.md](../specs/omega3-purity.md)

## Luồng người dùng

```mermaid
flowchart LR
  K[Kho / tab Bổ sung] -- chạm sản phẩm dầu cá --> C[Chi tiết sản phẩm]
  C --> T[Mục Thành phần: thẻ Độ tinh khiết]
  T -- chạm Cách tính --> G[Giải thích nhỏ]
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Chi tiết sản phẩm | Thêm thẻ "EPA + DHA trong lượng dầu" ở mục Thành phần (chỉ sản phẩm có EPA hoặc DHA) | Tab Bổ sung | Bảng giải thích cách tính |

## Wireframe

```
Thành phần
  EPA                     360 mg
  DHA                     240 mg
  Dầu cá                1.000 mg
  Tổng chất béo         1.200 mg
┌──────────────────────────────────┐
│ EPA + DHA trong lượng dầu        │
│ 50%                              │
│ 600 mg trong 1.200 mg            │
│ Cách tính ⓘ                      │
└──────────────────────────────────┘
```

- Thẻ nằm dưới danh sách thành phần. Dòng lớn: phần trăm; dòng nhỏ: "{EPA+DHA} mg trong {mẫu số} mg".
- **Cách tính ⓘ** mở bảng nhỏ: "EPA + DHA chia cho số lớn hơn giữa Dầu cá và Tổng chất béo trên nhãn. Đây là cách tính của app để so các nhãn, không phải chuẩn của cơ quan nào."
- **Không có** nhãn đánh giá, màu tốt xấu, hay biểu tượng cảnh báo.
- Thiếu số liệu: thẻ ghi "Chưa đủ số liệu trên nhãn để tính" và dòng phụ cho biết thiếu gì ("thiếu dòng Dầu cá hoặc Tổng chất béo"); số không khớp: "Số trên nhãn chưa khớp, kiểm lại thành phần".

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ độ tinh khiết | Không có EPA, DHA: không hiện thẻ | — | — | "Chưa đủ số liệu trên nhãn", "Số trên nhãn chưa khớp" |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề thẻ | EPA + DHA trong lượng dầu |
| Giá trị | {n}% |
| Dòng phụ | {a} mg trong {b} mg |
| Chỉ có một | Chỉ có {EPA / DHA} trên nhãn |
| Liên kết | Cách tính |
| Thiếu số | Chưa đủ số liệu trên nhãn để tính |
| Không khớp | Số trên nhãn chưa khớp, kiểm lại thành phần |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn, không khuyên chọn nhãn hàng
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (xem tỷ lệ: 0 chạm trên Chi tiết; xem cách tính: 1 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
