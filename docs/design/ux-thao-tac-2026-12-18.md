# Thiết kế UX: Rút ngắn thao tác (rà soát 18/12/2026)

Trạng thái: Đã duyệt (chủ dự án gộp PR #302 ngày 18/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ux-thao-tac-2026-12-18.md](../specs/ux-thao-tac-2026-12-18.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Chưa đánh dấu] -->|Đã uống cả 3| A2[Thông báo nhỏ + Hoàn tác]
  B[Thêm sản phẩm] --> C[Chi tiết sản phẩm: nút chính Đặt lịch] --> D[Đặt lịch]
  E[Bảng cảnh báo sau khi ghi] -->|Thêm hộp| F[Biểu mẫu Thêm hộp] -->|Lưu| E2[Màn trước]
  G[Thẻ Lần uống quá giờ] -->|Đánh dấu| H[Chọn giờ] -->|OK| G2[Đã ghi]
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Chưa đánh dấu | Nút "Đã uống cả {n}" dưới tiêu đề ngày có từ 2 lần | Bổ sung, Chi tiết sản phẩm, Xem lại lịch uống | Như cũ |
| Chi tiết sản phẩm | Chưa có lịch: nút ghim "Đặt lịch" + nút chữ "Ghi lần uống" | Như cũ | Đặt lịch, Ghi lần uống |
| Thêm hộp (mở thẳng) | Biểu mẫu Thêm hộp như trong Quản lý hộp | Nút "Thêm hộp" của bảng cảnh báo | Màn trước |
| Kho | Dòng nhóm "Sắp hết" mở Quản lý hộp | Như cũ | Quản lý hộp |
| Thêm buổi tập | Ô phút đổi theo lần ghi trước của hoạt động vừa chọn | Như cũ | Như cũ |
| Xác nhận thành phần → Thông tin sản phẩm | Sản phẩm từ thư viện: ô "Số còn lại" điền sẵn | Thêm sản phẩm | Như cũ |
| Thẻ Lần uống ở Hôm nay | Quá giờ: "Đánh dấu" / "Đánh dấu cả {n}" mở bộ chọn giờ ngay | Hôm nay | Hôm nay |

## Wireframe

### Chưa đánh dấu

```
┌────────────────────────────────────┐
│ ←  Chưa đánh dấu                   │
├────────────────────────────────────┤
│ Hôm qua, thứ sáu 04/12             │
│ ‹Đã uống cả 3›                     │  ← nút tông nhạt, thẳng lề chữ
│ ┌ 08:00  Sản phẩm A · 1 viên     ┐ │
│ │        ‹Đã uống› ‹Bỏ qua› ‹Sửa›│ │
│ │ 12:00  Sản phẩm B · 1 viên     │ │
│ │ 20:00  Sản phẩm A · 1 viên     ┘ │
│ Thứ năm 03/12                      │  ← 1 lần: không có nút ngày
└────────────────────────────────────┘
```

- Đang ghi cả ngày: chữ của nút thành vòng quay, các nút khác của ngày đó tắt.
- Nhãn trợ năng: "Đánh dấu đã uống cả {n} lần của {ngày}".

### Chi tiết sản phẩm chưa có lịch

```
│ Lịch                               │
│ [+] Đặt lịch                     › │
│     Chưa có lịch uống              │
│ ...                                │
├────────────────────────────────────┤
│ [          Đặt lịch          ]     │  ← nút chính ghim đáy
│           Ghi lần uống             │  ← nút chữ
└────────────────────────────────────┘
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chưa đánh dấu | Như cũ | Nút ngày quay, các nút của ngày tắt | Ghi lỗi: "Chưa lưu được" (thông báo nhỏ) | Bảng vượt giới hạn một lần cho cả nhóm; hộp hết hạn hỏi một lần |
| Thêm hộp (mở thẳng) | — | Đang đọc sản phẩm: vòng quay | "Không đọc được kho" + "Thử lại" | — |
| Thẻ Lần uống | — | Nút tắt trong lúc ghi | Giờ chưa tới: "Giờ này chưa tới" | Bảng vượt giới hạn như nút nhóm |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút ngày ở Chưa đánh dấu | Đã uống cả {n} |
| Trợ năng nút ngày | Đánh dấu đã uống cả {n} lần của {ngày} |
| Chi tiết sản phẩm chưa có lịch | Đặt lịch · Ghi lần uống |
| Phản hồi sau khi ghi cả ngày | Đã ghi {n} lần uống (như nút nhóm hiện có) |
| Nút quá giờ ở thẻ Lần uống | Đánh dấu (1 sản phẩm) · Đánh dấu cả {n} (từ 2 sản phẩm) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
