// Định nghĩa Pigeon riêng của WholeWell (ADR 0009, PR 4b): nhắc giờ uống, AI đọc nhãn trên máy.
// Sửa tệp này rồi sinh lại mã (từ thư mục app/):
//   dart run pigeon --input pigeons/messages.dart && dart format lib/platform/messages.g.dart
// Mã sinh được commit; CI sinh lại và kiểm `git diff --exit-code`.
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'wholewell',
    dartOut: 'lib/platform/messages.g.dart',
    kotlinOut: 'android/app/src/main/kotlin/vn/wholewell/app/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'vn.wholewell.app'),
  ),
)
/// Thao tác từ thông báo nhắc giờ.
enum PbNotificationActionKind { markTaken, openTodayDoses, openUlAlerts }

class PbNotificationAction {
  PbNotificationAction({required this.kind, this.timeOfDayMinutes, required this.scheduleIds});
  PbNotificationActionKind kind;
  int? timeOfDayMinutes;
  List<int> scheduleIds;
}

/// Một khung giờ nhắc: phút trong ngày, số món, các lịch, dòng chi tiết (tùy chọn hiện tên).
class PbReminderSlot {
  PbReminderSlot({required this.timeOfDayMinutes, required this.itemCount, required this.scheduleIds, this.detailText});
  int timeOfDayMinutes;
  int itemCount;
  List<int> scheduleIds;
  String? detailText;
}

/// Nhắc giờ uống bổ sung (AlarmManager, Notification).
@HostApi()
abstract class ReminderHostApi {
  bool hasPermission();

  /// Xin quyền thông báo (Android 13+); chờ người dùng trả lời.
  @async
  bool requestPermission();

  bool canScheduleExactAlarms();

  void openNotificationSettings();

  /// Thay toàn bộ khung giờ nhắc; khung không còn thì hủy chuông và thông báo.
  void syncSchedules(List<PbReminderSlot> slots);

  /// Hủy thông báo đang hiện của khung giờ (đã xử lý).
  void cancelWindow(int timeOfDayMinutes);

  void showUlAlertNotice();

  /// Thao tác từ thông báo lúc khởi động nguội (null nếu không có).
  PbNotificationAction? takePendingAction();
}

/// Thao tác từ thông báo khi app đang chạy.
@FlutterApi()
abstract class ReminderFlutterApi {
  void onNotificationAction(PbNotificationAction action);
}

/// Gemini Nano trên máy (Android AICore): gợi ý tách thành phần từ chữ OCR. Null khi máy chưa có sẵn mô hình,
/// không hỗ trợ hoặc lỗi (không tự tải mô hình).
@HostApi()
abstract class LabelAiHostApi {
  @async
  String? extractLabelJson(String ocrText);
}
