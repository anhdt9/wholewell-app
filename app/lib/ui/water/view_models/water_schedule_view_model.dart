/// ViewModel của màn Thời gian biểu uống nước (đặc tả water-schedule, thiết kế water-schedule): thời gian biểu, các giờ
/// của hôm nay kèm dấu và pha, bật tắt, xóa và Hoàn tác, đánh dấu từng giờ.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/schedule_phase.dart';
import '../../../domain/water_schedule.dart';

export '../../../domain/schedule_phase.dart' show DoseSlotStatus, ScheduleWindowPhase;
export '../../../domain/water_schedule.dart' show WaterSlotState;

class WaterScheduleViewModel extends ChangeNotifier {
  WaterScheduleViewModel({
    required WaterScheduleRepository waterSchedule,
    required JournalDayRepository journalDay,
    required SettingsRepository settings,
    required this.pack,
    NotificationService? notifications,
  }) : _repo = waterSchedule,
       _journalDay = journalDay,
       _notifications = notifications,
       _now = clock.now() {
    _settings = settings.watch(notifyListeners);
    _listenDay();
    setEnabled = Command1(_setEnabled);
    delete = Command0(_repo.delete);
    undoDelete = Command1(_repo.undoDelete);
    take = Command1(_take);
    skip = Command1((slotId) => _repo.skip(slotId, day));
    clearSkip = Command1((slotId) => _repo.clearSkip(slotId, day));
    unawaited(refreshPermissions());
  }

  final WaterScheduleRepository _repo;
  final JournalDayRepository _journalDay;
  final NotificationService? _notifications;
  final ReferencePack pack;
  late final CacheHandle<SettingsData> _settings;
  CacheHandle<WaterScheduleDay>? _day;
  CacheHandle<List<WaterRecord>>? _waters;
  DateTime _now;
  bool _disposed = false;

  /// Bật hoặc tắt thời gian biểu.
  late final Command1<void, bool> setEnabled;

  /// Xóa thời gian biểu; kết quả là dữ liệu để Hoàn tác (null khi chưa có).
  late final Command0<WaterScheduleDeletion?> delete;
  late final Command1<void, WaterScheduleDeletion> undoDelete;

  /// Ghi lượng của một giờ: "Đã uống" ghi đúng giờ hẹn, "Uống sớm?" ghi lúc bấm; kết quả là lần nước đã ghi để Hoàn
  /// tác, null khi giờ đó đã đánh dấu đã uống.
  late final Command1<WaterRecord?, WaterSlot> take;
  late final Command1<void, int> skip;
  late final Command1<void, int> clearSkip;

  void _listenDay() {
    _day?.cancel();
    _waters?.cancel();
    _day = _repo.watchDay(day, _onDay);
    _waters = _journalDay.watchWater(DateTime(_now.year, _now.month, _now.day), notifyListeners);
  }

  /// Công tắc vừa gạt, đang chờ thời gian biểu đọc lại đúng giá trị đó: công tắc gạt ngay, không nháy về chỗ cũ.
  bool? _pendingEnabled;

  void _onDay() {
    if (_pendingEnabled != null && _day?.value.schedule?.enabled == _pendingEnabled) _pendingEnabled = null;
    notifyListeners();
  }

  Future<Result<void>> _setEnabled(bool enabled) async {
    _pendingEnabled = enabled;
    notifyListeners();
    final r = await _repo.setEnabled(enabled, now: clock.now());
    if (r is Err<void> || _day?.value.schedule?.enabled == enabled) _pendingEnabled = null;
    return r;
  }

  /// Ngày đang xem (`YYYY-MM-DD`): luôn là hôm nay.
  String get day => dayKey(_now);

  /// Đọc lại giờ máy (màn gọi ở mốc đổi pha kế tiếp, xem [nextPhaseChange]); sang ngày mới thì nghe ngày mới.
  void tick() {
    final before = day;
    _now = clock.now();
    if (day != before) _listenDay();
    notifyListeners();
  }

  /// Mốc gần nhất mà nút hay dấu của một giờ hôm nay đổi (hoặc nửa đêm).
  DateTime get nextPhaseChange => nextSchedulePhaseChange([for (final s in todaySlots) s.slot.timeOfDay], _now);

  bool get loaded => (_day?.loaded ?? false) && _settings.loaded && (_waters?.loaded ?? false);
  bool get failed => [_day, _waters, _settings].any((h) => h?.error != null);

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    await retryFailedLoads([_day, _waters, _settings]);
    if (!_disposed) notifyListeners();
  }

  /// Thời gian biểu; null khi chưa tạo.
  WaterSchedule? get schedule => _day?.value.schedule;

  bool get enabled => _pendingEnabled ?? schedule?.enabled ?? false;

  /// Các giờ của hôm nay kèm dấu và pha.
  List<WaterSlotState> get todaySlots {
    final s = schedule;
    final d = _day;
    if (s == null || d == null) return const [];
    return waterSlotStates(s, d.value.occurrences, day, _now);
  }

  /// Lần nước đã ghi theo dấu đã uống (để mở màn sửa); null khi không còn.
  WaterRecord? recordOf(int? waterEntryId) {
    if (waterEntryId == null) return null;
    for (final w in _waters?.value ?? const <WaterRecord>[]) {
      if (w.id == waterEntryId) return w;
    }
    return null;
  }

  /// Các lần nước hôm nay không thuộc giờ nào của thời gian biểu (ghi nhanh, Ghi nước), mới nhất trước.
  List<WaterRecord> get unscheduledWaters => [
    for (final w in _waters?.value ?? const <WaterRecord>[])
      if (!w.scheduled) w,
  ]..sort((a, b) => b.at.compareTo(a.at));

  /// Tổng nước đã ghi hôm nay (ml).
  double get waterTotalMl => (_waters?.value ?? const <WaterRecord>[]).fold(0, (sum, w) => sum + w.ml);

  /// Nhắc giờ ở tab Tôi đã bật (đã đồng ý nhận thông báo).
  bool get remindersOn => _settings.value.notificationConsent != null;

  /// Mời bật nhắc giờ sau khi lưu: chỉ một lần.
  bool get inviteReminders => _settings.value.inviteReminders;

  bool _hasPermission = true;
  bool _exactAlarmsOk = true;

  /// Nhắc giờ đã bật nhưng máy chặn thông báo của app: tới giờ không hiện gì. Trước khi đọc xong quyền thì coi là được, để
  /// không nháy thẻ báo.
  bool get notificationsBlocked => enabled && remindersOn && !_hasPermission;

  /// Nhắc giờ đã bật, có quyền thông báo nhưng máy chưa cho đặt báo thức đúng giờ: tới giờ có thể kêu trễ.
  bool get needsExactAlarms => enabled && remindersOn && _hasPermission && !_exactAlarmsOk;

  /// Đọc lại quyền thông báo và báo thức đúng giờ (lúc mở màn, lúc quay lại app từ cài đặt máy).
  Future<void> refreshPermissions() async {
    final service = _notifications;
    if (service == null) return;
    final hasPerm = await service.hasPermission();
    final exactOk = await service.canScheduleExactAlarms();
    if (_disposed || (hasPerm == _hasPermission && exactOk == _exactAlarmsOk)) return;
    _hasPermission = hasPerm;
    _exactAlarmsOk = exactOk;
    notifyListeners();
  }

  /// Mở cài đặt thông báo của máy; quay lại thì đọc lại quyền.
  Future<void> openSystemSettings() async {
    await _notifications?.openNotificationSettings();
    await refreshPermissions();
  }

  /// Mở màn cho phép báo thức đúng giờ của máy; quay lại thì đọc lại quyền.
  Future<void> openExactAlarmSettings() async {
    await _notifications?.openExactAlarmSettings();
    await refreshPermissions();
  }

  bool get caution => _settings.value.caution;

  /// Mức tham chiếu tổng nước (L/ngày, gồm cả nước trong thức ăn), như thẻ Nước; null khi chưa có hồ sơ.
  double? get referenceLiters {
    final p = _settings.value.profile;
    if (p == null) return null;
    return pack.nutrients['water']?.target[driGroupFor(pack, p)];
  }

  /// Giờ chưa tới đầu tiên của hôm nay còn nhắc (chưa đánh dấu); null khi hôm nay hết giờ. Dùng cho thông báo nhỏ khi
  /// bật ("Hôm nay nhắc từ …").
  int? get firstRemainingToday {
    final minute = _now.hour * 60 + _now.minute;
    for (final s in todaySlots) {
      if (s.mark == null && s.slot.timeOfDay >= minute) return s.slot.timeOfDay;
    }
    return null;
  }

  Future<Result<WaterRecord?>> _take(WaterSlot slot) async {
    final day = this.day;
    final at = doseTimeAtTap(timeOfDay: slot.timeOfDay, day: day, now: clock.now());
    final r = await _repo.logSlot(slot.id, day: day, at: at);
    return switch (r) {
      Ok(:final value) => Result.ok(value == null ? null : WaterRecord(value, at, slot.ml, scheduled: true)),
      Err(:final error) => Result.error(error),
    };
  }

  /// Hoàn tác một lần ghi theo giờ: xóa lần nước đó (giờ trở lại chưa đánh dấu).
  Future<Result<void>> undoTake(WaterRecord record) => _journalDay.deleteWater(record.id);

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    _day?.cancel();
    _waters?.cancel();
    setEnabled.dispose();
    delete.dispose();
    undoDelete.dispose();
    take.dispose();
    skip.dispose();
    clearSkip.dispose();
    super.dispose();
  }
}
