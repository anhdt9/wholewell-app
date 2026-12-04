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

/// Một lịch trong khung giờ nhắc: mã lịch, ngày hiệu lực `[validFrom, validTo)` (`YYYY-MM-DD`), tên sản phẩm (chỉ khi
/// người dùng bật hiện tên trên thông báo).
class PbReminderEntry {
  PbReminderEntry({required this.scheduleId, required this.validFrom, this.validTo, this.name});
  int scheduleId;
  String validFrom;
  String? validTo;
  String? name;
}

/// Một khung giờ nhắc: phút trong ngày và các lịch chưa kết thúc ở giờ đó (phần native tự chọn lịch theo ngày).
class PbReminderSlot {
  PbReminderSlot({required this.timeOfDayMinutes, required this.entries});
  int timeOfDayMinutes;
  List<PbReminderEntry> entries;
}

/// Nhắc giờ uống bổ sung (AlarmManager, Notification).
@HostApi()
abstract class ReminderHostApi {
  bool hasPermission();

  /// Xin quyền thông báo (Android 13+); chờ người dùng trả lời.
  @async
  bool requestPermission();

  bool canScheduleExactAlarms();

  /// Mở màn cho phép "Báo thức và lời nhắc" của app trong cài đặt máy (Android 12+; máy cũ hơn không cần quyền này).
  void openExactAlarmSettings();

  void openNotificationSettings();

  /// Thay toàn bộ khung giờ nhắc; khung không còn thì hủy chuông và thông báo.
  void syncSchedules(List<PbReminderSlot> slots);

  /// Hủy thông báo đang hiện của khung giờ (đã xử lý).
  void cancelWindow(int timeOfDayMinutes);

  /// Mã lịch đã đánh dấu (uống hoặc bỏ qua) trong ngày [day]; thay hẳn danh sách trước. Chuông của ngày đó bỏ qua
  /// các lịch này.
  void markHandled(String day, List<int> scheduleIds);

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
