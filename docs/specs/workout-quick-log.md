# Đặc tả: Ghi nhanh buổi tập từ "Gần đây"

Trạng thái: Đã duyệt (chủ dự án gộp PR #306 ngày 18/12/2026)
Thiết kế UX: [docs/design/workout-quick-log.md](../design/workout-quick-log.md)
Thứ tự MVP: chủ dự án giao 18/12/2026 ("tôi muốn làm tất cả mọi thứ ở MVP luôn"); trước đó là ngoài phạm vi của [ux-thao-tac-2026-12-18](ux-thao-tac-2026-12-18.md)

## Mục tiêu

Ghi lại một hoạt động đã tập gần đây với đúng số phút lần trước bằng một chạm, như nút "Ghi" của [ghi nhanh bổ sung](supplement-quick-log.md).

## Người dùng và tình huống

- Đi bộ 45 phút mỗi tối, không đặt lịch tập. Mở Ghi → Buổi tập, bấm "Ghi" trên dòng Đi bộ: ghi 45 phút lúc này, quay về màn trước, có Hoàn tác.

## Ràng buộc

- Chỉ chép số phút của lần ghi gần nhất của chính người dùng (`lastWorkoutMinutes`); không gợi ý số phút, không gợi ý hoạt động.
- Ghi theo giờ ở dòng Giờ của màn (mặc định giờ hiện tại trên ngày đang xem). Giờ chưa tới (sẽ thành lịch một lần) thì không có nút ghi nhanh.
- Có buổi theo lịch chưa đánh dấu cùng hoạt động, lệch giờ ghi không quá 2 giờ (như ghi lần uống gần giờ lịch), thì ghi nhanh đánh dấu buổi đó như "Thay cho buổi theo lịch", thông báo nêu buổi. Xa hơn thì ghi thêm: buổi theo lịch vẫn chờ, vẫn nhắc ([kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 9).
- Calo tính như khi Lưu (MET theo hồ sơ, hoạt động tự thêm theo số người dùng nhập).

## Nguồn

Không có số hay quy tắc mới.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. `JournalDayRepository.addWorkout` trả mã buổi tập vừa ghi (`Result<int>`) để Hoàn tác.
- **ViewModel (`WorkoutLogViewModel`):** khi đã chụp danh sách "Gần đây", đọc `lastWorkoutMinutes` cho từng hoạt động (tối đa 5). `quickMinutes(code)`: số phút lần trước hay null. `canQuickLog`: thêm mới, không phải màn chọn hoạt động, giờ không ở tương lai. `quickLog` (`Command1<int, ActivityChoice>`): ghi qua cùng đường với Lưu. `undoQuickLog(id)`: xóa buổi vừa ghi.
- **Giao diện:** `RadioRow` của `design_system` thêm tham số `action` (nút nằm ngoài phần gộp trợ năng của dòng; chữ từ 130% thì xuống dưới tên).
- **Lỗi:** ghi lỗi thì ở lại màn, báo "Chưa lưu được". Hoàn tác lỗi thì báo "Chưa hoàn tác được." như mọi nút Hoàn tác.

## Tiêu chí đạt

- [x] Đi bộ lần trước 45 phút: dòng Đi bộ ở "Gần đây" có nút "Ghi"; bấm thì ghi 45 phút đúng giờ ở dòng Giờ, đóng màn, báo "Đã ghi Đi bộ · 45 phút" kèm Hoàn tác; Hoàn tác xóa buổi đó.
- [x] Đổi giờ sang giờ chưa tới: không có nút "Ghi".
- [x] Màn Sửa buổi tập, màn chọn hoạt động cho lịch tập: không có nút.
- [x] Có buổi theo lịch chưa đánh dấu cùng hoạt động, lệch không quá 2 giờ: ghi nhanh đánh dấu buổi đó; xa hơn thì ghi thêm.
- [x] Trình đọc màn hình đọc nút "Ghi Đi bộ 45 phút"; dòng vẫn là ô chọn một.
- [x] Đang ghi: mọi nút "Ghi" tắt, bấm hai lần không ghi đôi.

## Ngoài phạm vi

- Nút ghi nhanh ở nhóm "Hoạt động của bạn", "Hoạt động khác" (chưa có số phút lần trước thì không có gì để chép).
- Ghi nhanh từ Hôm nay.
