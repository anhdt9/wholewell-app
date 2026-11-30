# Đặc tả: Đợt sửa lỗi giao diện 1

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/ui-fixes-batch-1.md](../design/ui-fixes-batch-1.md)
Thứ tự MVP: status.md, mục 71. Chủ dự án liệt kê lỗi khi dùng bản dev ngày 30/11/2026; mỗi lỗi một mục, thêm dần tới khi duyệt.

## Mục tiêu

Sửa triệt để các lỗi và chỗ khó dùng chủ dự án gặp khi dùng bản dev với 2 năm dữ liệu giả lập, trước khi làm tính năng mới.

## Người dùng và tình huống

- Người dùng có nhiều lịch uống bổ sung mỗi ngày mở các màn liên quan tới lịch và nhật ký.

## Ràng buộc

- Quy tắc trong AGENTS.md. Chỉ đổi cách hiện; không đổi engine, quy tắc lịch, gói dữ liệu, fixtures.
- Chữ mới vào ARB; chuỗi không còn dùng thì xóa.

## Nguồn

Không thêm số hay quy tắc.

## Thiết kế kỹ thuật

### 1. Lần uống hôm nay: bỏ lưu ý lịch

- **Hiện tại:** màn Lần uống hôm nay hiện lưu ý lịch dưới từng giờ (`TodayDosesViewModel.noticesByTime`, `SafetyNote` trong `today_doses_screen.dart`). Cùng một câu lặp ở nhiều giờ (ảnh chụp 30/11: 3 câu canxi–sắt và 1 câu sắt–kẽm chỉ trong giờ 07:15).
- **Sau:**
  - bỏ mọi lưu ý lịch khỏi màn này;
  - xóa `noticesByTime` và tham số `notices` của khối giờ.
- **Lưu ý lịch vẫn có ở:**
  - thẻ Lưu ý lịch ở Hôm nay (đã gộp, mỗi quy tắc một mục; PR #98);
  - Đặt lịch uống;
  - Chi tiết sản phẩm.
- Màn chỉ còn giờ, sản phẩm, trạng thái và nút đánh dấu.

### Lỗi và biên

- Lịch có lưu ý: màn Lần uống hôm nay vẫn không có lưu ý, các màn khác không đổi.

## Tiêu chí đạt

- [ ] Màn Lần uống hôm nay không có `SafetyNote` hay câu lưu ý lịch, kể cả khi lịch có lưu ý canxi–sắt, sắt–kẽm (test màn).
- [ ] Thẻ Lưu ý lịch ở Hôm nay và lưu ý ở Đặt lịch uống không đổi (giữ test cũ).

## Ngoài phạm vi

- Lưu ý ở Đặt lịch uống và Chi tiết sản phẩm.

## Câu hỏi còn mở

Không có.
