# Thiết kế UX: Xuất nhật ký lỗi

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/error-log-export.md](../specs/error-log-export.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tôi] --> B[Quyền riêng tư]
  B -->|Xuất nhật ký lỗi| C{Có nội dung?}
  C -->|Không| D[Thông báo nhỏ: Chưa có lỗi nào được ghi.]
  C -->|Có| E[Hộp chọn chỗ lưu của hệ thống]
  E -->|Lưu| F[Thông báo nhỏ: Đã lưu nhật ký lỗi.]
  E -->|Hủy| B
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Quyền riêng tư (có sẵn) | Thêm một dòng trong nhóm "Dữ liệu của bạn" | Tôi | Hộp chọn chỗ lưu của hệ thống |

Không có màn mới.

## Wireframe

### Quyền riêng tư, nhóm "Dữ liệu của bạn"

```
Dữ liệu của bạn
╭──────────────────────────────────╮
│ [▤] Xuất báo cáo               › │
│     Tệp CSV theo khoảng ngày, …  │
│──────────────────────────────────│
│ [⇪] Xuất dữ liệu                 │
│──────────────────────────────────│
│ [⚠] Xuất nhật ký lỗi             │  ← mới
│     Tệp chữ để gửi khi app chạy  │
│     sai. Không có dữ liệu sức    │
│     khỏe.                        │
│──────────────────────────────────│
│     Xóa toàn bộ dữ liệu          │  (đỏ, giữ cuối)
╰──────────────────────────────────╯
```

- Dòng mới dùng `ListRow` như "Xuất dữ liệu": ô biểu tượng hai tông (`AppDuotone`, biểu tượng tài liệu có dấu cảnh báo hoặc con bọ; chọn trong bộ Phosphor đang dùng, khai ở `icons.dart`), tiêu đề, dòng phụ.
- Không mũi tên ›: chạm mở hộp chọn tệp, không mở màn mới (như "Xuất dữ liệu", rà soát UX 04/12, mục 28).
- Đang lưu: dòng tắt (như các dòng xuất khác khi `busy`), các dòng khác vẫn bấm được.
- Không có hộp thoại xác nhận: tệp không chứa dữ liệu sức khỏe.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Quyền riêng tư | Nhật ký trống: thông báo nhỏ "Chưa có lỗi nào được ghi." | Dòng "Xuất nhật ký lỗi" tắt tới khi hộp chọn đóng | Thông báo nhỏ "Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác." | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề dòng | Xuất nhật ký lỗi |
| Dòng phụ | Tệp chữ để gửi khi app chạy sai. Không có dữ liệu sức khỏe. |
| Nhật ký trống | Chưa có lỗi nào được ghi. |
| Lưu xong | Đã lưu nhật ký lỗi. |
| Lỗi | Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác. |
| Tên tệp gợi ý | wholewell-nhat-ky-loi-20261212-1030.txt |

Chính sách quyền riêng tư đã có câu về nhật ký lỗi trên máy (mục 152); thêm nửa câu: "bạn có thể tự xuất tệp này ở Tôi → Quyền riêng tư để gửi khi cần hỗ trợ".

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (Tôi → Quyền riêng tư → Xuất nhật ký lỗi)
- [ ] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (kiểm khi làm, 320 dp)
- [x] Không quảng cáo ở màn cảnh báo
