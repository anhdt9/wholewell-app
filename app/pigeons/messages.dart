// Định nghĩa Pigeon riêng của WholeWell (ADR 0009, PR 4b): nhắc giờ uống, cắt ảnh nhãn, nhận giọng nói trên máy.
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
enum PbNotificationActionKind {
  markTaken,
  openTodayDoses,
  openUlAlerts,
  openSupplements,
  openWaterSchedule,
  openStock,
  openWorkoutPlans,

  /// Thông báo hạn dùng: tab Bổ sung, lọc "Sắp hết hạn" (openStock là thông báo sắp hết, lọc "Sắp hết").
  openExpiring,
}

class PbNotificationAction {
  PbNotificationAction({required this.kind, this.timeOfDayMinutes, required this.scheduleIds, this.day});
  PbNotificationActionKind kind;
  int? timeOfDayMinutes;
  List<int> scheduleIds;

  /// Ngày của lần nhắc (`YYYY-MM-DD`); null với thông báo hiện trước bản có trường này.
  String? day;
}

/// Kết quả ghi từ nút "Đã uống" trên thông báo (đặc tả notification-log-dose).
enum PbReminderLogResult { logged, nothingToLog, needsExpiredChoice, failed }

/// Yêu cầu ghi từ nút "Đã uống": ngày của lần nhắc, giờ nhắc, lịch trên thông báo, lúc bấm và hạn ghi (mili giây từ
/// epoch; quá hạn thì không ghi nữa).
class PbReminderLogRequest {
  PbReminderLogRequest({
    required this.id,
    required this.day,
    required this.timeOfDayMinutes,
    required this.scheduleIds,
    required this.tappedAtMillis,
    required this.deadlineMillis,
    this.waterSlotId,
  });
  int id;
  String day;
  int timeOfDayMinutes;
  List<int> scheduleIds;
  int tappedAtMillis;
  int deadlineMillis;

  /// Giờ uống nước cần ghi (đặc tả water-schedule); null: lần uống bổ sung, theo [scheduleIds].
  int? waterSlotId;
}

/// Một lịch trong khung giờ nhắc: mã lịch, ngày hiệu lực `[validFrom, validTo)` (`YYYY-MM-DD`), tên sản phẩm (chỉ khi
/// người dùng bật hiện tên trên thông báo).
class PbReminderEntry {
  PbReminderEntry({
    required this.scheduleId,
    required this.validFrom,
    this.validTo,
    this.name,
    required this.weekdays,
    this.amountText,
    required this.speech,
  });
  int scheduleId;
  String validFrom;
  String? validTo;
  String? name;

  /// Các thứ lịch chạy (mặt nạ 7 bit, bit 0 là thứ hai; 127 là mỗi ngày): chuông ngày khác không nhắc lịch này.
  int weekdays;

  /// Lượng đã đặt, đã định dạng ("2 viên nang"), ghi sau tên trên thông báo.
  String? amountText;

  /// Các đoạn đọc to của lịch này (tên rồi lượng; đặc tả doc-to-nhac-uong); rỗng khi không bật đọc to.
  List<PbSpeechPart> speech;
}

/// Một đoạn đọc bằng một giọng: mã ngôn ngữ (`vi`, `en`…) và chữ.
class PbSpeechPart {
  PbSpeechPart({required this.lang, required this.text});
  String lang;
  String text;
}

/// Một khung giờ nhắc: phút trong ngày và các lịch chưa kết thúc ở giờ đó (phần native tự chọn lịch theo ngày).
class PbReminderSlot {
  PbReminderSlot({required this.timeOfDayMinutes, required this.entries});
  int timeOfDayMinutes;
  List<PbReminderEntry> entries;
}

/// Một giờ uống nước cần nhắc (đặc tả water-schedule): mã giờ, phút trong ngày, lượng đã định dạng ("200 ml", để hiện
/// trên thông báo), ngày đầu tiên giờ có hiệu lực (`YYYY-MM-DD`).
class PbWaterSlot {
  PbWaterSlot({required this.slotId, required this.timeOfDayMinutes, required this.amountText, required this.startsOn});
  int slotId;
  int timeOfDayMinutes;
  String amountText;
  String startsOn;
}

/// Một lịch tập cần nhắc (đặc tả planner, đợt 4): mã lịch, phút trong ngày, hiệu lực `[validFrom, validTo)`, mặt nạ
/// thứ (bit 0 là thứ hai) và dòng dưới của thông báo ("2 hoạt động · 60 phút"; không tên lịch, không tên hoạt động).
class PbWorkoutPlan {
  PbWorkoutPlan({
    required this.planId,
    required this.timeOfDayMinutes,
    required this.validFrom,
    this.validTo,
    required this.weekdays,
    required this.text,
  });
  int planId;
  int timeOfDayMinutes;
  String validFrom;
  String? validTo;
  int weekdays;
  String text;
}

/// Một sản phẩm sắp hết: mã sản phẩm và ngày bắt đầu sắp hết (`YYYY-MM-DD`; đã sắp hết thì hôm nay); [text] là dòng
/// "{tên}: còn {số} {đơn vị}" trên thông báo (chỉ khi người dùng bật hiện tên trên thông báo).
class PbLowStockEntry {
  PbLowStockEntry({required this.productId, required this.day, this.text});
  int productId;
  String day;
  String? text;
}

/// Một hộp tới tháng hết hạn (đặc tả stock-overview-expiry): mã hộp, ngày nhắc (`YYYY-MM-DD`, ngày 1 của tháng hết
/// hạn) và [text] là dòng "{tên} · hạn {MM/yyyy}" trên thông báo.
class PbExpiryEntry {
  PbExpiryEntry({required this.boxId, required this.day, this.text});
  int boxId;
  String day;
  String? text;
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

  /// Thông báo chung "Có sản phẩm sắp hết" (đặc tả planner, đợt 2): [entries] là các sản phẩm sắp hết hoặc sắp sắp hết
  /// kèm ngày bắt đầu; [lowProductIds] là các sản phẩm đang sắp hết (để quên sản phẩm đã nhập thêm hàng, báo được lại).
  /// Chuông 9 giờ sáng; mỗi sản phẩm một lần mỗi đợt sắp hết. [enabled] false: hủy chuông và xóa danh sách.
  void syncLowStock(bool enabled, List<PbLowStockEntry> entries, List<int> lowProductIds);

  /// Thông báo chung "Có hộp tới tháng hết hạn" (đặc tả stock-overview-expiry): [entries] là các hộp còn số có hạn dùng
  /// từ tháng này trở đi; [dueBoxIds] là các hộp đã tới ngày nhắc (để quên hộp đã đổi hạn dùng, nhắc được lại). Chuông 9
  /// giờ sáng, cùng kênh với "sắp hết"; mỗi hộp một lần. [enabled] false: hủy chuông và xóa danh sách.
  void syncExpiry(bool enabled, List<PbExpiryEntry> entries, List<int> dueBoxIds);

  /// Nhắc uống nước (đặc tả water-schedule): thay toàn bộ các giờ, kèm các giờ đã đánh dấu (uống hoặc bỏ qua) trong
  /// ngày [day]. Mỗi lúc một thông báo, kênh riêng; giờ đã đánh dấu không kêu, thông báo đang hiện của nó bị hủy.
  /// [enabled] false: hủy chuông, thông báo, lần nhắc lại.
  void syncWater(bool enabled, List<PbWaterSlot> slots, String day, List<int> handledSlotIds);

  /// Nhắc tập (đặc tả planner, đợt 4): thay toàn bộ các lịch có nhắc, kèm các lịch đã đánh dấu (đã tập hay bỏ qua) trong
  /// ngày [day]. Kênh riêng, mỗi lúc một thông báo; chạm mở Lịch tập. [enabled] false: hủy chuông và thông báo.
  void syncWorkouts(bool enabled, List<PbWorkoutPlan> plans, String day, List<int> handledPlanIds);

  /// Hủy thông báo đang hiện của khung giờ (đã xử lý).
  void cancelWindow(int timeOfDayMinutes);

  /// Mã lịch đã đánh dấu (uống hoặc bỏ qua) trong ngày [day]; thay hẳn danh sách trước. Chuông của ngày đó bỏ qua
  /// các lịch này.
  void markHandled(String day, List<int> scheduleIds);

  /// Thông báo chung "Có thông tin mới cần xem"; [doseLogged]: vừa ghi từ nút "Đã uống", thêm dòng báo đã ghi.
  void showUlAlertNotice(bool doseLogged);

  /// Thao tác từ thông báo lúc khởi động nguội (null nếu không có).
  PbNotificationAction? takePendingAction();

  /// Lấy yêu cầu ghi kế tiếp từ nút "Đã uống"; null khi hết.
  PbReminderLogRequest? takeLogRequest();

  /// Báo kết quả của yêu cầu đã lấy; phần Android đóng hoặc đổi thông báo. [confirmCount]: số lần vừa ghi để báo
  /// "Đã ghi" trên thông báo của giờ nhắc; 0: không báo.
  void completeLogRequest(int requestId, PbReminderLogResult result, int confirmCount);

  /// Chờ phần ghi nền (chạy khi app đã đóng) xong; trả ngay khi không có.
  @async
  void waitForBackgroundLog();

  /// Phần ghi nền gọi khi hết việc, sau khi đã đóng CSDL. true: vừa có thêm yêu cầu, làm tiếp.
  bool finishBackgroundLog();
}

/// Thao tác từ thông báo khi app đang chạy.
@FlutterApi()
abstract class ReminderFlutterApi {
  void onNotificationAction(PbNotificationAction action);

  /// Có yêu cầu ghi mới từ nút "Đã uống" đang chờ app lấy.
  void onLogRequestsPending();
}

/// Phiên bản app và Android, ghi ở đầu tệp nhật ký lỗi khi xuất (đặc tả error-log-export). Không có định danh máy.
class PbAppInfo {
  PbAppInfo({required this.versionName, required this.versionCode, required this.osRelease, required this.sdkInt});

  String versionName;
  int versionCode;

  /// `Build.VERSION.RELEASE`, vd. "15".
  String osRelease;
  int sdkInt;
}

@HostApi()
abstract class AppInfoHostApi {
  PbAppInfo appInfo();
}

/// Cắt vùng bảng của ảnh nhãn để đọc chữ lần hai (đặc tả label-reading-accuracy, mục 1).
@HostApi()
abstract class LabelImageHostApi {
  /// Cắt hộp [left], [top], [right], [bottom] (tọa độ ảnh đã xoay theo EXIF, như ML Kit trả) của ảnh [path], phóng
  /// [scale] lần (cạnh dài không quá [maxSide]), ghi JPEG vào [outPath]. Trả false (không ghi) khi không đọc được ảnh,
  /// thiếu bộ nhớ, hay vùng gần bằng cả ảnh mà không phải phóng (đọc lại cũng như lần đầu).
  @async
  bool cropForOcr(
    String path,
    double left,
    double top,
    double right,
    double bottom,
    double scale,
    int maxSide,
    String outPath,
  );
}

/// Quyền camera cho khung quét mã vạch.
@HostApi()
abstract class CameraHostApi {
  /// Đã có quyền camera. Chỉ kiểm, không hỏi: khung quét dùng để biết người dùng vừa cấp quyền trong Cài đặt mà không
  /// bật hộp hỏi quyền mỗi lần app quay lại.
  bool hasCameraPermission();
}

/// Nhận giọng nói tiếng Việt **chỉ trên máy** (đặc tả voice-input): `SpeechRecognizer.createOnDeviceSpeechRecognizer`,
/// từ Android 13. Không dùng bộ nhận dạng mặc định (có thể gửi âm thanh ra ngoài).
@HostApi()
abstract class SpeechHostApi {
  /// Máy có bộ nhận dạng trên máy và đã cài gói tiếng Việt.
  @async
  bool isAvailable();

  /// Có quyền micro (chưa có thì hỏi; từ chối thì false).
  @async
  bool ensureMicPermission();

  /// Bắt đầu nghe; kết quả về qua [SpeechFlutterApi]. Đang nghe thì bỏ lần trước.
  void startListening();

  /// Thôi nghe, lấy chữ đã nghe được.
  void stopListening();

  /// Hủy, không trả chữ.
  void cancelListening();
}

@FlutterApi()
abstract class SpeechFlutterApi {
  void onSpeechPartial(String text);

  /// Chữ cuối (rỗng khi không nghe ra chữ nào).
  void onSpeechFinal(String text);

  /// Mã lỗi `SpeechRecognizer.ERROR_*` của Android.
  void onSpeechError(int code);
}

/// Đọc to bằng bộ đọc có sẵn trên máy (đặc tả doc-to-nhac-uong), chỉ dùng giọng đã tải, không cần mạng. Phần đọc khi
/// chuông kêu nằm ở Android; kênh này để hỏi giọng và nghe thử.
@HostApi()
abstract class ReminderSpeechHostApi {
  /// Mã ngôn ngữ các giọng dùng được khi không có mạng; rỗng khi máy không có bộ đọc.
  @async
  List<String> languages();

  /// Đọc thử [parts]. Trả khi đọc xong hoặc bị dừng; false khi máy không đọc được. Đang đọc thì bỏ lần trước.
  @async
  bool speak(List<PbSpeechPart> parts);

  void stop();

  /// Mở phần giọng đọc trong cài đặt máy.
  void openVoiceSettings();
}

/// Một mức của thanh cỡ chữ trong Cài đặt của máy (đặc tả co-chu-rieng): hệ số và cỡ hiện ra của chữ cỡ 1, 2, 3…
class PbTextScaleLevel {
  PbTextScaleLevel({required this.scale, required this.sizes});
  double scale;
  List<double> sizes;
}

@HostApi()
abstract class TextScaleHostApi {
  /// Mở tài nguyên của app Cài đặt nên chạy ở luồng nền.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  List<PbTextScaleLevel> levels();
}

/// Bản chụp lịch hôm nay cho widget 4×1: giờ, nhóm mã lịch và mô tả sản phẩm, thành phần chất đã xác nhận.
@HostApi()
abstract class HomeWidgetHostApi {
  void updateDoseWidget(
    String slotsJson,
    String day,
    bool hasSchedule,
    List<int> handledScheduleIds,
    String detailsJson,
  );

  /// Xóa toàn bộ dữ liệu, rút đồng ý: widget về "Chưa có lịch".
  void clearDoseWidget();

  /// Màn hình chính đang có ít nhất một widget lần uống. Chỉ khi có mới gửi tên sản phẩm, lượng uống, thành phần (đặc tả
  /// kiem-toan-s24-muc-2-9-10, mục 10).
  bool hasDoseWidget();
}
