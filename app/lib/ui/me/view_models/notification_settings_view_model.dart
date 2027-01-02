/// ViewModel của màn Nhắc giờ (`Tôi -> Nhắc giờ`, màn xin đồng ý lần đầu sau khi đặt lịch), PR 6.8b.
///
/// Bật nhắc giờ: xin quyền rồi lưu đồng ý; `AppCoordinator` thấy đồng ý mới thì đặt lịch nhắc. Tắt: hủy lịch nhắc
/// trên máy rồi rút đồng ý. Quyền gửi thông báo và báo thức chính xác đọc lại sau mỗi thao tác.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart' show CountUnit, Schedule, WaterSchedule, dayKey;

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../data/services/speech_output_service.dart';
import '../../../domain/reminder_speech.dart';
import '../../../domain/use_cases/reminder_sync_use_case.dart';
import '../../common/view_models/speech_preview_view_model.dart';

class NotificationSettingsViewModel extends ChangeNotifier {
  NotificationSettingsViewModel({
    required SettingsRepository settings,
    required NotificationService notifications,
    WaterScheduleRepository? waterSchedule,
    SpeechOutputService? speech,
    ScheduleRepository? schedules,
    SupplementRepository? supplements,
  }) : _settingsRepo = settings,
       _notifications = notifications {
    _settings = settings.watch(notifyListeners);
    _water = waterSchedule?.watchDay(dayKey(clock.now()), notifyListeners);
    enable = Command0(_enable);
    disable = Command0(_disable);
    setLowStock = Command1(_settingsRepo.setLowStockNotice);
    setSpeech = Command1(_settingsRepo.setReminderSpeech);
    if (speech != null) {
      _preview = SpeechPreviewViewModel(speech)..addListener(notifyListeners);
      unawaited(_preview!.refresh());
      // Câu nghe thử lấy từ lịch thật: nghe sẵn để bấm là đọc ngay.
      _schedules = schedules?.watchFrom(dayKey(clock.now()), _ignoreChange);
      _catalog = supplements?.watchCatalog(_ignoreChange);
    }
    unawaited(refreshPermissions());
  }

  /// Bản nội dung của đồng ý nhận thông báo. `notif-2` (10/12/2026): thêm nhắc uống nước, hiện giờ và lượng nước trên màn
  /// hình khóa. `notif-3` (11/12/2026): luôn hiện tên sản phẩm, thông báo sắp hết nêu tên và số còn lại. Ai đã đồng ý bản
  /// cũ thì giữ nguyên. `notif-4` (02/01/2027): thông báo hiện thêm lượng đã đặt.
  static const consentVersion = 'notif-4';

  final SettingsRepository _settingsRepo;
  final NotificationService _notifications;
  late final CacheHandle<SettingsData> _settings;
  CacheHandle<WaterScheduleDay>? _water;
  CacheHandle<List<Schedule>>? _schedules;
  CacheHandle<SupplementCatalog>? _catalog;
  SpeechPreviewViewModel? _preview;
  bool _disposed = false;
  bool _hasPermission = true;
  bool _exactAlarmsOk = true;

  /// Bật nhắc giờ; kết quả `true` khi máy cho quyền gửi thông báo.
  late final Command0<bool> enable;

  /// Tắt nhắc giờ.
  late final Command0<void> disable;

  /// Bật hay tắt thông báo "Có sản phẩm sắp hết" (đặc tả planner, đợt 2).
  late final Command1<void, bool> setLowStock;

  /// Bật hay tắt đọc to khi đến giờ uống (đặc tả doc-to-nhac-uong).
  late final Command1<void, bool> setSpeech;

  /// Có công tắc đọc to (app có bộ đọc của máy để hỏi).
  bool get hasSpeech => _preview != null;

  bool get speechOn => hasSpeech && _settings.value.reminderSpeech;

  /// Đang đọc thử.
  bool get speaking => _preview?.speaking ?? false;

  /// Đang bật mà máy không có giọng Việt: chưa đọc được.
  bool get missingVietnamese => speechOn && (_preview?.languages?.contains('vi') == false);

  /// Đang bật, có giọng Việt nhưng không có giọng Anh: tên tiếng Anh đọc bằng giọng Việt.
  bool get missingEnglish {
    final langs = _preview?.languages;
    return speechOn && langs != null && langs.contains('vi') && !langs.contains('en');
  }

  /// Hỏi lại máy rồi trả lời có giọng Việt không, trước khi bật.
  Future<bool> checkVietnameseVoice() async {
    await _preview?.refresh();
    return _preview?.languages?.contains('vi') ?? false;
  }

  Future<void> openVoiceSettings() async => _preview?.openVoiceSettings();

  /// Nghe thử câu của giờ uống sắp tới; chưa có lịch thì [sample]. `false` khi máy không đọc được.
  Future<bool> playNextReminder({
    required String Function(CountUnit unit) unitLabel,
    required ({int minutesOfDay, List<SpeechPart> parts}) sample,
  }) async {
    final preview = _preview;
    if (preview == null) return false;
    final next = ReminderSyncUseCase.nextSpeech(
      ReminderSyncUseCase.slots(
        schedules: _schedules?.value ?? const [],
        products: _catalog?.value.products ?? const [],
        unitLabel: unitLabel,
        speech: true,
      ),
      clock.now(),
    );
    final say = next ?? sample;
    return preview.play(say.parts, minutesOfDay: say.minutesOfDay);
  }

  Future<void> stopSpeaking() async => _preview?.stop();

  static void _ignoreChange() {}

  bool get enabled => _settings.value.notificationConsent != null;

  /// Có dòng "Thời gian biểu uống nước" (đặc tả water-schedule): khi app có thời gian biểu uống nước để mở.
  bool get hasWaterSchedule => _water != null;

  /// Thời gian biểu uống nước (dòng phụ "Đang bật · n giờ mỗi ngày", "Đang tắt", "Chưa có"); null khi chưa tạo.
  WaterSchedule? get waterSchedule => _water?.value.schedule;

  /// Thông báo "Có sản phẩm sắp hết" đang bật (mặc định bật; chỉ có tác dụng khi nhắc giờ bật).
  bool get lowStockNotice => _settings.value.uiState[UiStateKeys.lowStockNotice] != '0';

  /// Máy cho quyền gửi thông báo (trước khi đọc xong thì coi là có, để không nháy cảnh báo).
  bool get hasPermission => _hasPermission;

  /// Máy cho đặt báo thức chính xác (tắt thì Android được hoãn thông báo, nhất là khi app đã đóng).
  bool get exactAlarmsOk => _exactAlarmsOk;

  /// Đã bật nhắc giờ và có quyền thông báo nhưng chưa được đặt báo thức chính xác: cần xin thêm.
  bool get needsExactAlarms => enabled && _hasPermission && !_exactAlarmsOk;

  /// Đang lưu một thay đổi bất kỳ của màn (bật, tắt, một công tắc): chạm thêm vào công tắc thì bỏ qua.
  bool get busy => enable.running || disable.running || setLowStock.running || setSpeech.running;

  /// Đọc lại quyền gửi thông báo và báo thức chính xác, cả giọng đọc của máy (vừa tải xong trong cài đặt).
  Future<void> refreshPermissions() async {
    unawaited(_preview?.refresh());
    final hasPerm = await _notifications.hasPermission();
    final exactOk = await _notifications.canScheduleExactAlarms();
    if (_disposed) return;
    _hasPermission = hasPerm;
    _exactAlarmsOk = exactOk;
    notifyListeners();
  }

  /// Màn đang mở như lời mời sau khi đặt lịch: ghi lại để lần đặt lịch sau không mời nữa.
  Future<void> markInvited() async => _settingsRepo.markRemindersInvited();

  /// Mở cài đặt thông báo của hệ điều hành, quay lại thì đọc lại quyền.
  Future<void> openSystemSettings() async {
    await _notifications.openNotificationSettings();
    await refreshPermissions();
  }

  /// Mở màn cho phép báo thức chính xác. Cấp xong hệ thống báo cho phần native đặt lại chuông; màn đọc lại quyền khi
  /// người dùng quay lại app.
  Future<void> openExactAlarmSettings() async {
    await _notifications.openExactAlarmSettings();
    await refreshPermissions();
  }

  Future<Result<bool>> _enable() async {
    final granted = await _notifications.requestPermission();
    final saved = await _settingsRepo.grantNotificationConsent(consentVersion);
    await refreshPermissions();
    return switch (saved) {
      Ok() => Result.ok(granted),
      Err(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _disable() async {
    // Ghi trước rồi mới hủy chuông: ghi lỗi thì nhắc giờ vẫn bật và chuông còn nguyên.
    final res = await _settingsRepo.withdrawNotificationConsent();
    if (res is Ok) await _notifications.syncSchedules(const []);
    await refreshPermissions();
    return res;
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    _water?.cancel();
    _schedules?.cancel();
    _catalog?.cancel();
    _preview?.dispose();
    enable.dispose();
    disable.dispose();
    setLowStock.dispose();
    setSpeech.dispose();
    super.dispose();
  }
}
