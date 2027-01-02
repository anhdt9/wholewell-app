# ADR 0016: Ghi nền từ thông báo nhắc giờ

Trạng thái: Đã duyệt việc chạy nền (04/12/2026, câu 4 của [đặc tả notification-log-dose](../specs/notification-log-dose.md)); chi tiết thực hiện duyệt cùng PR.

## Quyết định

Nút "Đã uống" (Android 12 trở lên) phát tới `ReminderReceiver`. App đang có giao diện thì **app ghi** bằng repository đang chạy (Pigeon: `onLogRequestsPending` → `takeLogRequest` / `completeLogRequest`). App đã đóng thì Android mở một **Flutter engine không giao diện** chạy điểm vào Dart `reminderLogMain`: chỉ nạp gói dữ liệu, mở CSDL mã hóa và phần nhắc giờ, ghi bằng cùng `LogReminderDosesUseCase`, đóng CSDL, đóng engine. Phần Android không đọc, ghi CSDL.

Chạy nền **chỉ cho việc này**. Việc chạy nền khác (`BackgroundJobs`) vẫn để giai đoạn sau và cần quyết định riêng. Việc thứ hai, đọc to lời nhắc, ở [ADR 0017](0017-doc-to-nhac-uong.md).

**Mở rộng cho uống nước (10/12/2026, đặc tả [water-schedule](../specs/water-schedule.md) đã duyệt):** nút "Đã uống" trên thông báo "Đến giờ uống nước" đi cùng một hàng chờ, cùng engine nền, cùng hạn 8 giây; yêu cầu mang mã giờ uống nước (`waterSlotId`) và phần Dart ghi bằng `LogReminderWaterUseCase` (lần nước và dấu trong một giao dịch). Không thêm việc chạy nền định kỳ nào.

Widget lần uống (18/12/2026) dùng cùng hàng chờ, engine và giao dịch ghi. Widget kiểm tra ngày, khung giờ và khóa máy trước khi chuyển yêu cầu.

## Không chọn

- Ghi CSDL từ Kotlin: phải viết lại khớp lịch, trừ kho, kiểm giới hạn an toàn và mã hóa SQLite; hai đường ghi dễ lệch nhau.
- `workmanager`, `flutter_background_service` hay dịch vụ chạy liên tục: thêm phụ thuộc, không cần cho một lần ghi vài giây.
- Mở một activity trong suốt rồi đóng: app vẫn hiện lên, và Android 12 trở lên chặn mở activity từ receiver.

## Lý do và hệ quả

- **Một đường ghi duy nhất:** ghi từ thông báo giống hệt "Ghi đã chọn" trong app.
- **Hạn 8 giây** (thời gian Android cho một broadcast). Quá hạn thì thay thông báo bằng "Chưa ghi được lần uống"; phần Dart nhận yêu cầu quá hạn thì không ghi nữa. Kết quả tới muộn mà đã ghi thì gỡ thông báo đó.
- **Không hai kết nối CSDL cùng lúc:** app mở khi engine nền đang chạy thì chờ (`waitForBackgroundLog`, tối đa 10 giây) rồi mới mở CSDL; app đang có giao diện thì không mở engine nền. Một tiến trình duy nhất, hàng chờ yêu cầu ở phía Android (`ReminderLogQueue`), mỗi yêu cầu chỉ được lấy một lần.
- **Khóa máy:** Android 12 trở lên đặt `setAuthenticationRequired` cho nút, nên máy đã mở khóa khi đọc khóa CSDL (Keystore `setUnlockedDeviceRequired` giữ nguyên). Android 9 tới 11 không có cờ này: giữ cách mở app.
- Engine nền tự đăng ký plugin; mã chạy trong đó không được cần `Activity`.

## Thực hiện

Ngày 18/12/2026 đã rà các nhu cầu chạy định kỳ. Nhắc theo lịch, sắp hết và hết hạn dùng báo thức đặt trước. Bản này không thêm dịch vụ chạy định kỳ. Xem [đặc tả việc nền](../specs/background-jobs.md).

PR của [đặc tả notification-log-dose](../specs/notification-log-dose.md) (04/12/2026): `ReminderReceiver`, `ReminderLogRunner`, `ReminderLogQueue` (Kotlin); `runBackgroundReminderLog`, `runReminderLogWorker`, `LogReminderDosesUseCase` (Dart).
