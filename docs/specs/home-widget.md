# Đặc tả: Widget màn hình chính

Trạng thái: Đã duyệt
Thiết kế UX: [Widget màn hình chính](../design/home-widget.md)
Thứ tự MVP: làm ngay theo yêu cầu ngày 18/12/2026.

## Mục tiêu

Người dùng thấy lần uống bổ sung kế tiếp ngay trên màn hình chính và đánh dấu "Đã uống" mà không mở app.

## Người dùng và tình huống

- Người có lịch uống bổ sung hằng ngày, đặt widget ở màn hình chính Android. Sáng mở máy thấy "08:00 · 3 sản phẩm", uống xong bấm "Đã uống".
- Người không có lịch nào: widget mời mở app để đặt lịch.

## Ràng buộc

- Quy tắc AGENTS.md: dữ liệu ở máy, **không bao giờ có quảng cáo trên widget**, không gợi ý liều, không gợi ý nhãn hàng.
- Widget chỉ hiện giờ và số sản phẩm của khung. Tùy chọn hiện tên trên thông báo chỉ áp dụng cho thông báo.
- Phần Android **không đọc, ghi CSDL**. Khi máy đã mở khóa, nút ghi trên Android 12 trở lên dùng hàng chờ và đường ghi của ADR 0016. Phải kiểm tra trạng thái khóa khi xử lý thao tác từ widget. Khi máy khóa hoặc trên Android 9–11, mở app để người dùng xác nhận.
- Không thêm chạy nền định kỳ (xem [background-jobs](background-jobs.md)).
- Chỉ Android (MVP chỉ Android).

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới. Hành vi nền tảng: [App widgets overview](https://developer.android.com/develop/ui/views/appwidgets/overview), [`updatePeriodMillis` tối thiểu 30 phút](https://developer.android.com/develop/ui/views/appwidgets#AppWidgetProviderInfo).

## Thiết kế kỹ thuật

- **Bản chụp:** chỉ lưu ngày, cờ có lịch, các mã lịch đã đánh dấu và mã lịch của từng khung giờ hôm nay trong SharedPreferences riêng. Các mã lịch cùng sản phẩm nằm trong một nhóm để đếm đúng số sản phẩm. Không lưu mã sản phẩm, tên hay liều.
- **Đồng bộ:** AppCoordinator nghe lịch và lần uống hôm nay qua ScheduleRepository. Khi dữ liệu đổi, mở lại app hoặc khôi phục, gửi bản chụp qua HomeWidgetService và kênh Pigeon. Ghi trong engine nền cập nhật danh sách đã đánh dấu. Xóa dữ liệu hoặc rút đồng ý sẽ xóa bản chụp.
- **Hiển thị:** RemoteViews chọn khung sớm nhất còn chờ. Báo thức một lần đổi nhãn sau phút của khung hoặc làm mới lúc nửa đêm. Nếu đổi ngày khi app đã đóng, widget mời mở app để tải lịch mới.
- **Thao tác:** mỗi nút gắn với ngày, giờ và danh sách mã lịch được vẽ. Activity không giao diện kiểm tra lại khung và trạng thái khóa lúc bấm. Android 12+ đã mở khóa chuyển việc cho ReminderReceiver và đường ghi của ADR 0016. Máy khóa hoặc phiên bản cũ mở bảng xác nhận. Khi lịch đã đổi, bỏ lần bấm cũ và vẽ lại.
- **Lỗi và biên:** engine kiểm tra lại những lần chưa đánh dấu, trừ kho và xử lý trường hợp chỉ còn hộp hết hạn như khi ghi từ thông báo.

## Tiêu chí đạt

- [x] Có lịch: widget hiện khung giờ kế tiếp chưa đánh dấu (giờ, số sản phẩm), không có tên chất hay liều.
- [ ] Bấm "Đã uống" (Android 12+, đã mở khóa): ghi cả khung đúng như nút trên thông báo, kho trừ đúng, widget chuyển sang khung kế tiếp; bấm hai lần không ghi đôi _(test JVM/hàng đợi đã qua; cần thử thêm trên máy Android thật)_.
- [x] Hết khung trong ngày: widget hiện "Đã xong hôm nay" (chữ chốt ở thiết kế).
- [x] Không có lịch: widget mời mở app.
- [x] Xóa toàn bộ dữ liệu: bản chụp bị xóa, widget về trạng thái trống.
- [x] Bản chụp không chứa tên chất, liều (test đọc bản chụp).
- [x] Không có mã quảng cáo hay chỗ chừa quảng cáo (luật kiểm toán).

## Ngoài phạm vi

- Widget nước, buổi tập, tổng chất trong ngày (có thể làm sau nếu chủ dự án muốn).
- Widget màn hình khóa, iOS, Wear OS.
- Cấu hình nhiều cỡ widget phức tạp: bản đầu 4×1, cho phép kéo cao khi dùng chữ lớn.
