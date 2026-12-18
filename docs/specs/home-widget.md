# Đặc tả: Widget màn hình chính

Trạng thái: Đã duyệt
Thiết kế UX: [Widget màn hình chính](../design/home-widget.md) (chờ duyệt)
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

- **Dữ liệu cho widget (bản chụp):** app ghi một bản chụp nhỏ vào `SharedPreferences` riêng của widget (bộ nhớ riêng của app, đã loại khỏi sao lưu hệ điều hành) mỗi khi lịch hoặc lần uống đổi và mỗi lần app về nền:
  `{ngày: "YYYY-MM-DD", giờ: [{giờ: "08:00", số_sản_phẩm: 3, mã_khung: "...", đã_đánh_dấu: false}], có_lịch: bool}`.
  Bản chụp chỉ chứa ngày, giờ, số đếm, mã khung và trạng thái cần cho thao tác. Không lưu tên chất, liều hay tên sản phẩm.
- **Widget (Kotlin, `RemoteViews`):** tự chọn khung giờ kế tiếp từ bản chụp theo giờ máy; đổi ngày mà bản chụp cũ thì hiện "Mở app để xem lịch hôm nay". Tự làm mới lúc tới giờ của khung kế tiếp bằng báo thức không chính xác (`AlarmManager.set`, không cần quyền báo thức chính xác) và lúc nửa đêm.
- **Nút "Đã uống":** `PendingIntent` broadcast tới `ReminderReceiver` với cùng yêu cầu như nút trên thông báo (mã khung giờ, ngày). Ghi xong thì engine nền hoặc app ghi lại bản chụp và gọi cập nhật widget.
- **Interface:** `HomeWidgetBridge` (service trong `app/lib/data/services/`, kèm `FakeHomeWidgetBridge`): `publish(WidgetSnapshot)`, `clear()`. Kênh Pigeon trong `app/pigeons/messages.dart`. Phần Android dùng widget native.
- **Luồng:** đổi lịch, ghi, hoàn tác, xóa dữ liệu, khôi phục → repository phát sự kiện đổi dữ liệu → use case dựng `WidgetSnapshot` từ `buildTimetable` của hôm nay → `HomeWidgetBridge.publish`.
- **Lỗi và biên:** xóa toàn bộ dữ liệu hoặc rút đồng ý → `clear()`, widget về trạng thái "Mở app". Khôi phục bản sao lưu → dựng lại bản chụp. Khung có sản phẩm chỉ còn hộp hết hạn: engine nền đã có cách xử lý (không ghi, thông báo mời mở app), widget theo cùng kết quả.

## Tiêu chí đạt

- [ ] Có lịch: widget hiện khung giờ kế tiếp chưa đánh dấu (giờ, số sản phẩm), không có tên chất hay liều.
- [ ] Bấm "Đã uống" (Android 12+, đã mở khóa): ghi cả khung đúng như nút trên thông báo, kho trừ đúng, widget chuyển sang khung kế tiếp; bấm hai lần không ghi đôi.
- [ ] Hết khung trong ngày: widget hiện "Đã xong hôm nay" (chữ chốt ở thiết kế).
- [ ] Không có lịch: widget mời mở app.
- [ ] Xóa toàn bộ dữ liệu: bản chụp bị xóa, widget về trạng thái trống.
- [ ] Bản chụp không chứa tên chất, liều (test đọc bản chụp).
- [ ] Không có mã quảng cáo hay chỗ chừa quảng cáo (luật kiểm toán).

## Ngoài phạm vi

- Widget nước, buổi tập, tổng chất trong ngày (có thể làm sau nếu chủ dự án muốn).
- Widget màn hình khóa, iOS, Wear OS.
- Cấu hình nhiều cỡ widget phức tạp: bản đầu một cỡ 4×1 hoặc 2×2 (chốt ở thiết kế).
