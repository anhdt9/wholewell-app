# Thiết kế UX: Lịch uống chưa tới ngày bắt đầu

Trạng thái: Nháp (làm cùng code theo yêu cầu của chủ dự án 17/12/2026; duyệt khi gộp PR)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/schedule-start-later.md](../specs/schedule-start-later.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Đặt lịch, Bắt đầu 22/12] --> B[Chi tiết sản phẩm: Bắt đầu từ thứ ba 22/12]
  B -->|chạm| C[Sửa lịch]
  A --> D[Thời gian biểu uống: nằm trong giờ của nó]
  D -->|chạm giờ| E[Sửa giờ]
```

## Danh sách màn hình

Không có màn mới. Hai màn đổi cách ghi một dòng: Chi tiết sản phẩm, Thời gian biểu uống.

## Wireframe

### Chi tiết sản phẩm, nhóm Lịch

```
┌────────────────────────────────────┐
│ [◷] Mỗi ngày 1 viên lúc 19:00    › │
│ [◷] Mỗi ngày 1 viên lúc 12:00    › │
│     Bắt đầu từ thứ ba 22/12        │
│     Đến hết 30/12                  │  ← chỉ khi có ngày kết thúc
│ [+] Thêm lịch                    › │
└────────────────────────────────────┘
```

- Biểu tượng đồng hồ như lịch đang chạy. Biểu tượng tạm dừng và bảng "Uống lại từ hôm nay" chỉ dành cho lịch tạm dừng thật.

### Thời gian biểu uống

```
┌────────────────────────────────────┐
│ 12:00                            › │
│ Magie · 1 viên                     │
│ Bắt đầu từ thứ ba 22/12            │
└────────────────────────────────────┘
```

- Lịch nằm ở đúng giờ của nó, không nằm ở mục "Đang tạm dừng".

## Trạng thái

Trống, đang xử lý, lỗi và cảnh báo của hai màn giữ như cũ.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Lịch bắt đầu sau ngày mai | Bắt đầu từ {thứ} {ngày} |
| Lịch bắt đầu ngày mai | Từ ngày mai (như cũ) |
| Lịch có ngày kết thúc, chưa bắt đầu | thêm dòng: Đến hết {ngày} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (dòng có sẵn, thêm một dòng chữ phụ)
- [x] Không quảng cáo ở màn cảnh báo
