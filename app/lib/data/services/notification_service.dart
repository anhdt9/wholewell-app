/// Nhắc giờ uống bổ sung (refactor-plan 3.2): Android AlarmManager và Notification qua Pigeon, bản giả cho test.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:journal_db/models.dart' show allWeekdays;

import '../../domain/reminder_speech.dart' show SpeechPart;
import '../../platform/messages.g.dart';

enum NotificationActionKind {
  markTaken,
  openTodayDoses,
  openUlAlerts,
  openSupplements,
  openWaterSchedule,
  openStock,
  openWorkoutPlans,

  /// Thông báo hạn dùng (openStock là thông báo sắp hết).
  openExpiring,
}

class NotificationAction {
  final NotificationActionKind kind;
  final int? timeOfDayMinutes;
  final List<int> scheduleIds;

  /// Ngày của lần nhắc (`YYYY-MM-DD`); null với thông báo hiện trước bản có trường này.
  final String? day;

  const NotificationAction({required this.kind, this.timeOfDayMinutes, this.scheduleIds = const [], this.day});
}

/// Kết quả ghi từ nút "Đã uống" trên thông báo (đặc tả notification-log-dose).
enum ReminderLogResult { logged, nothingToLog, needsExpiredChoice, failed }

/// Yêu cầu ghi từ nút "Đã uống" (phần Android giữ hàng đợi): ngày của lần nhắc, giờ nhắc, lịch trên thông báo, lúc bấm
/// và hạn ghi (quá hạn thì phần Android đã báo chưa ghi được).
@immutable
class ReminderLogRequest {
  final int id;
  final String day;
  final int timeOfDayMinutes;
  final List<int> scheduleIds;
  final DateTime tappedAt;
  final DateTime deadline;

  /// Giờ uống nước trên thông báo "Đến giờ uống nước" (đặc tả water-schedule); null: lần uống bổ sung.
  final int? waterSlotId;

  const ReminderLogRequest({
    required this.id,
    required this.day,
    required this.timeOfDayMinutes,
    required this.scheduleIds,
    required this.tappedAt,
    required this.deadline,
    this.waterSlotId,
  });
}

/// Một lịch trong khung giờ nhắc: hiệu lực `[validFrom, validTo)` (`YYYY-MM-DD`); [name] chỉ có khi người dùng bật hiện
/// tên trên thông báo.
@immutable
class ReminderEntry {
  final int scheduleId;
  final String validFrom;
  final String? validTo;
  final String? name;

  /// Các thứ lịch chạy (mặt nạ 7 bit; 127: mỗi ngày).
  final int weekdays;

  /// Lượng đã đặt, đã định dạng ("2 viên nang"), ghi sau tên trên thông báo.
  final String? amount;

  /// Các đoạn đọc to của lịch này (đặc tả doc-to-nhac-uong); rỗng khi không bật đọc to.
  final List<SpeechPart> speech;

  const ReminderEntry({
    required this.scheduleId,
    required this.validFrom,
    this.validTo,
    this.name,
    this.weekdays = allWeekdays,
    this.amount,
    this.speech = const [],
  });

  @override
  bool operator ==(Object other) =>
      other is ReminderEntry &&
      other.scheduleId == scheduleId &&
      other.validFrom == validFrom &&
      other.validTo == validTo &&
      other.name == name &&
      other.weekdays == weekdays &&
      other.amount == amount &&
      listEquals(other.speech, speech);

  @override
  int get hashCode => Object.hash(scheduleId, validFrom, validTo, name, weekdays, amount, Object.hashAll(speech));
}

/// Một sản phẩm sắp hết: `day` là ngày bắt đầu sắp hết (`YYYY-MM-DD`; đã sắp hết thì hôm nay); `text` là dòng
/// "{tên}: còn {số} {đơn vị}" trên thông báo, null khi không hiện tên.
typedef LowStockEntry = ({int productId, String day, String? text});

/// Một hộp tới tháng hết hạn (đặc tả stock-overview-expiry): `day` là ngày nhắc (`YYYY-MM-DD`, ngày 1 của tháng hết
/// hạn); `text` là dòng "{tên} · hạn {MM/yyyy}" trên thông báo.
typedef ExpiryEntry = ({int boxId, String day, String? text});

/// Một giờ uống nước cần nhắc (đặc tả water-schedule): mã giờ, phút trong ngày, lượng đã định dạng ("200 ml"), ngày đầu
/// tiên giờ có hiệu lực (`YYYY-MM-DD`).
typedef WaterReminderSlot = ({int slotId, int timeOfDayMinutes, String amountText, String startsOn});

/// Một lịch tập cần nhắc (đặc tả planner, đợt 4): mã lịch, phút trong ngày, hiệu lực `[validFrom, validTo)`, mặt nạ thứ
/// và dòng dưới của thông báo ("2 hoạt động · 60 phút").
typedef WorkoutReminderPlan = ({
  int planId,
  int timeOfDayMinutes,
  String validFrom,
  String? validTo,
  int weekdays,
  String text,
});

/// Một khung giờ nhắc và các lịch chưa kết thúc ở giờ đó; phần native chọn lịch theo ngày chuông kêu.
class ScheduledReminderSlot {
  final int timeOfDayMinutes;
  final List<ReminderEntry> entries;

  const ScheduledReminderSlot({required this.timeOfDayMinutes, required this.entries});
}

abstract interface class NotificationService {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<bool> canScheduleExactAlarms();

  /// Mở màn cho phép đặt báo thức đúng giờ trong cài đặt máy (Android 12+).
  Future<void> openExactAlarmSettings();
  Future<void> openNotificationSettings();
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots);

  /// Thông báo chung "Có sản phẩm sắp hết" lúc 9 giờ sáng (đặc tả planner, đợt 2): [entries] là sản phẩm sắp hết hoặc
  /// sắp sắp hết kèm ngày bắt đầu, [lowProductIds] là sản phẩm đang sắp hết; mỗi sản phẩm một lần mỗi đợt sắp hết.
  /// [enabled] false: hủy chuông và xóa danh sách.
  Future<void> syncLowStock({
    required bool enabled,
    required List<LowStockEntry> entries,
    required List<int> lowProductIds,
  });

  /// Thông báo chung "Có hộp tới tháng hết hạn" lúc 9 giờ sáng (đặc tả stock-overview-expiry), cùng kênh với "sắp hết":
  /// [entries] là hộp còn số có hạn dùng từ tháng này trở đi, [dueBoxIds] là hộp đã tới ngày nhắc; mỗi hộp một lần.
  /// [enabled] false: hủy chuông và xóa danh sách.
  Future<void> syncExpiry({required bool enabled, required List<ExpiryEntry> entries, required List<int> dueBoxIds});

  /// Nhắc uống nước (đặc tả water-schedule): thay toàn bộ các giờ và các giờ đã đánh dấu (uống hoặc bỏ qua) trong [day].
  /// Kênh riêng, mỗi lúc một thông báo. [enabled] false: hủy chuông, thông báo và lần nhắc lại.
  Future<void> syncWater({
    required bool enabled,
    required List<WaterReminderSlot> slots,
    required String day,
    required List<int> handledSlotIds,
  });

  /// Nhắc tập (đặc tả planner, đợt 4): thay toàn bộ các lịch có nhắc và các lịch đã đánh dấu (đã tập hay bỏ qua) trong
  /// [day]. Kênh riêng, chạm mở Lịch tập. [enabled] false: hủy chuông và thông báo.
  Future<void> syncWorkouts({
    required bool enabled,
    required List<WorkoutReminderPlan> plans,
    required String day,
    required List<int> handledPlanIds,
  });

  Future<void> cancelWindow(int timeOfDayMinutes);

  /// Mã lịch đã đánh dấu (uống hoặc bỏ qua) trong [day]; thay hẳn danh sách trước. Chuông ngày đó bỏ qua các lịch này.
  Future<void> markHandled(String day, List<int> scheduleIds);

  /// Thông báo chung "Có thông tin mới cần xem"; [doseLogged]: vừa ghi từ nút "Đã uống", thêm dòng báo đã ghi.
  Future<void> showUlAlertNotice({bool doseLogged = false});
  Stream<NotificationAction> get onNotificationAction;
  Future<NotificationAction?> takePendingNotificationAction();

  /// Có yêu cầu ghi mới từ nút "Đã uống" đang chờ app lấy.
  Stream<void> get onReminderLogRequests;

  /// Lấy yêu cầu ghi kế tiếp; null khi hết.
  Future<ReminderLogRequest?> takeReminderLogRequest();

  /// Báo kết quả của yêu cầu đã lấy; phần Android đóng hoặc đổi thông báo. [confirmCount]: số lần vừa ghi để báo
  /// "Đã ghi" trên thông báo của giờ nhắc; 0: không báo.
  Future<void> completeReminderLogRequest(int id, ReminderLogResult result, {int confirmCount = 0});

  /// Chờ phần ghi nền (chạy khi app đã đóng) xong; trả ngay khi không có.
  Future<void> waitForBackgroundLog();

  /// Phần ghi nền gọi khi hết việc, sau khi đã đóng CSDL; true nếu vừa có thêm yêu cầu.
  Future<bool> finishBackgroundLog();

  Future<void> dispose();
}

/// Bản cài đặt Android qua Pigeon (`pigeons/messages.dart`; AlarmManager, Notification).
class PigeonNotificationService implements NotificationService {
  final _api = ReminderHostApi();
  final _ctrl = StreamController<NotificationAction>.broadcast();
  final _logCtrl = StreamController<void>.broadcast();
  NotificationAction? _queued;

  PigeonNotificationService() {
    ReminderFlutterApi.setUp(_ReminderCallbacks(_receive, () => _logCtrl.add(null)));
  }

  /// Thao tác từ thông báo khi app đang chạy (native gọi qua [ReminderFlutterApi]).
  void _receive(PbNotificationAction action) {
    final a = _fromPigeon(action);
    if (_ctrl.hasListener) {
      _ctrl.add(a);
    } else {
      _queued = a;
    }
  }

  static NotificationAction _fromPigeon(PbNotificationAction a) => NotificationAction(
    kind: switch (a.kind) {
      PbNotificationActionKind.markTaken => NotificationActionKind.markTaken,
      PbNotificationActionKind.openUlAlerts => NotificationActionKind.openUlAlerts,
      PbNotificationActionKind.openTodayDoses => NotificationActionKind.openTodayDoses,
      PbNotificationActionKind.openSupplements => NotificationActionKind.openSupplements,
      PbNotificationActionKind.openWaterSchedule => NotificationActionKind.openWaterSchedule,
      PbNotificationActionKind.openStock => NotificationActionKind.openStock,
      PbNotificationActionKind.openWorkoutPlans => NotificationActionKind.openWorkoutPlans,
      PbNotificationActionKind.openExpiring => NotificationActionKind.openExpiring,
    },
    timeOfDayMinutes: a.timeOfDayMinutes,
    scheduleIds: a.scheduleIds,
    day: a.day,
  );

  @override
  Future<bool> hasPermission() => _api.hasPermission();

  @override
  Future<bool> requestPermission() => _api.requestPermission();

  @override
  Future<bool> canScheduleExactAlarms() => _api.canScheduleExactAlarms();

  @override
  Future<void> openExactAlarmSettings() => _api.openExactAlarmSettings();

  @override
  Future<void> openNotificationSettings() => _api.openNotificationSettings();

  @override
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots) => _api.syncSchedules([
    for (final s in slots)
      PbReminderSlot(
        timeOfDayMinutes: s.timeOfDayMinutes,
        entries: [
          for (final e in s.entries)
            PbReminderEntry(
              scheduleId: e.scheduleId,
              validFrom: e.validFrom,
              validTo: e.validTo,
              name: e.name,
              weekdays: e.weekdays,
              amountText: e.amount,
              speech: [for (final p in e.speech) PbSpeechPart(lang: p.lang, text: p.text)],
            ),
        ],
      ),
  ]);

  @override
  Future<void> syncLowStock({
    required bool enabled,
    required List<LowStockEntry> entries,
    required List<int> lowProductIds,
  }) => _api.syncLowStock(enabled, [
    for (final e in entries) PbLowStockEntry(productId: e.productId, day: e.day, text: e.text),
  ], lowProductIds);

  @override
  Future<void> syncExpiry({required bool enabled, required List<ExpiryEntry> entries, required List<int> dueBoxIds}) =>
      _api.syncExpiry(enabled, [
        for (final e in entries) PbExpiryEntry(boxId: e.boxId, day: e.day, text: e.text),
      ], dueBoxIds);

  @override
  Future<void> syncWater({
    required bool enabled,
    required List<WaterReminderSlot> slots,
    required String day,
    required List<int> handledSlotIds,
  }) => _api.syncWater(
    enabled,
    [
      for (final s in slots)
        PbWaterSlot(
          slotId: s.slotId,
          timeOfDayMinutes: s.timeOfDayMinutes,
          amountText: s.amountText,
          startsOn: s.startsOn,
        ),
    ],
    day,
    handledSlotIds,
  );

  @override
  Future<void> syncWorkouts({
    required bool enabled,
    required List<WorkoutReminderPlan> plans,
    required String day,
    required List<int> handledPlanIds,
  }) => _api.syncWorkouts(
    enabled,
    [
      for (final p in plans)
        PbWorkoutPlan(
          planId: p.planId,
          timeOfDayMinutes: p.timeOfDayMinutes,
          validFrom: p.validFrom,
          validTo: p.validTo,
          weekdays: p.weekdays,
          text: p.text,
        ),
    ],
    day,
    handledPlanIds,
  );

  @override
  Future<void> markHandled(String day, List<int> scheduleIds) => _api.markHandled(day, scheduleIds);

  @override
  Future<void> cancelWindow(int timeOfDayMinutes) => _api.cancelWindow(timeOfDayMinutes);

  @override
  Future<void> showUlAlertNotice({bool doseLogged = false}) => _api.showUlAlertNotice(doseLogged);

  @override
  Stream<NotificationAction> get onNotificationAction => _ctrl.stream;

  @override
  Future<NotificationAction?> takePendingNotificationAction() async {
    final local = _queued;
    _queued = null;
    if (local != null) return local;
    final raw = await _api.takePendingAction();
    return raw == null ? null : _fromPigeon(raw);
  }

  @override
  Stream<void> get onReminderLogRequests => _logCtrl.stream;

  @override
  Future<ReminderLogRequest?> takeReminderLogRequest() async {
    final r = await _api.takeLogRequest();
    if (r == null) return null;
    return ReminderLogRequest(
      id: r.id,
      day: r.day,
      timeOfDayMinutes: r.timeOfDayMinutes,
      scheduleIds: r.scheduleIds,
      tappedAt: DateTime.fromMillisecondsSinceEpoch(r.tappedAtMillis),
      deadline: DateTime.fromMillisecondsSinceEpoch(r.deadlineMillis),
      waterSlotId: r.waterSlotId,
    );
  }

  @override
  Future<void> completeReminderLogRequest(int id, ReminderLogResult result, {int confirmCount = 0}) =>
      _api.completeLogRequest(id, switch (result) {
        ReminderLogResult.logged => PbReminderLogResult.logged,
        ReminderLogResult.nothingToLog => PbReminderLogResult.nothingToLog,
        ReminderLogResult.needsExpiredChoice => PbReminderLogResult.needsExpiredChoice,
        ReminderLogResult.failed => PbReminderLogResult.failed,
      }, confirmCount);

  @override
  Future<void> waitForBackgroundLog() => _api.waitForBackgroundLog();

  @override
  Future<bool> finishBackgroundLog() => _api.finishBackgroundLog();

  @override
  Future<void> dispose() async {
    ReminderFlutterApi.setUp(null);
    await _ctrl.close();
    await _logCtrl.close();
  }
}

class _ReminderCallbacks implements ReminderFlutterApi {
  _ReminderCallbacks(this._onAction, this._onLogRequests);
  final void Function(PbNotificationAction) _onAction;
  final void Function() _onLogRequests;

  @override
  void onNotificationAction(PbNotificationAction action) => _onAction(action);

  @override
  void onLogRequestsPending() => _onLogRequests();
}

/// Bản giả lập cho widget test (hỗ trợ cả warm start stream lẫn cold start `pendingAction`).
class FakeNotificationService implements NotificationService {
  bool granted;
  bool exactAlarmsGranted;
  NotificationAction? pendingAction;
  List<ScheduledReminderSlot> syncedSlots = const [];

  /// Lần [syncLowStock] gần nhất (null: chưa gọi).
  ({bool enabled, List<LowStockEntry> entries, List<int> lowProductIds})? lowStock;

  /// Lần [syncExpiry] gần nhất (null: chưa gọi).
  ({bool enabled, List<ExpiryEntry> entries, List<int> dueBoxIds})? expiry;
  final List<int> canceledWindows = [];

  /// Lần [syncWater] gần nhất (null: chưa gọi) và số lần đã gọi.
  ({bool enabled, List<WaterReminderSlot> slots, String day, List<int> handledSlotIds})? water;
  int waterSyncs = 0;

  /// Lần [syncWorkouts] gần nhất (null: chưa gọi) và số lần đã gọi.
  ({bool enabled, List<WorkoutReminderPlan> plans, String day, List<int> handledPlanIds})? workouts;
  int workoutSyncs = 0;

  /// Lần gọi [markHandled] gần nhất (null: chưa gọi).
  ({String day, List<int> scheduleIds})? handled;
  int ulAlertCount = 0;

  /// Thông báo cảnh báo gần nhất có dòng "Đã ghi lần uống." hay không.
  bool ulAlertSaysLogged = false;

  /// true: gửi thông báo cảnh báo bị lỗi.
  bool ulAlertFails = false;
  int openedSettingsCount = 0;
  int openedExactAlarmSettingsCount = 0;
  final _ctrl = StreamController<NotificationAction>.broadcast();
  final _logCtrl = StreamController<void>.broadcast();

  /// Yêu cầu ghi đang chờ lấy và kết quả đã báo.
  final List<ReminderLogRequest> logRequests = [];
  final List<({int id, ReminderLogResult result, int confirmCount})> completedLogs = [];

  /// Phần ghi nền đang chạy: [waitForBackgroundLog] chờ nó; null thì trả ngay.
  Completer<void>? backgroundLog;
  int finishedBackgroundLogs = 0;

  /// Thêm yêu cầu ghi và báo cho app như phần Android.
  void emitLogRequest(ReminderLogRequest request) {
    logRequests.add(request);
    _logCtrl.add(null);
  }

  FakeNotificationService({this.granted = true, this.exactAlarmsGranted = true, this.pendingAction});

  void emitAction(NotificationAction action) {
    if (_ctrl.hasListener) {
      _ctrl.add(action);
    } else {
      pendingAction = action;
    }
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<bool> requestPermission() async => granted;

  @override
  Future<bool> canScheduleExactAlarms() async => exactAlarmsGranted;

  @override
  Future<void> openExactAlarmSettings() async {
    openedExactAlarmSettingsCount++;
  }

  @override
  Future<void> openNotificationSettings() async {
    openedSettingsCount++;
  }

  @override
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots) async {
    syncedSlots = List.unmodifiable(slots);
  }

  @override
  Future<void> cancelWindow(int timeOfDayMinutes) async {
    canceledWindows.add(timeOfDayMinutes);
  }

  @override
  Future<void> syncLowStock({
    required bool enabled,
    required List<LowStockEntry> entries,
    required List<int> lowProductIds,
  }) async {
    lowStock = (enabled: enabled, entries: List.unmodifiable(entries), lowProductIds: List.unmodifiable(lowProductIds));
  }

  @override
  Future<void> syncExpiry({
    required bool enabled,
    required List<ExpiryEntry> entries,
    required List<int> dueBoxIds,
  }) async {
    expiry = (enabled: enabled, entries: List.unmodifiable(entries), dueBoxIds: List.unmodifiable(dueBoxIds));
  }

  @override
  Future<void> syncWater({
    required bool enabled,
    required List<WaterReminderSlot> slots,
    required String day,
    required List<int> handledSlotIds,
  }) async {
    waterSyncs++;
    water = (
      enabled: enabled,
      slots: List.unmodifiable(slots),
      day: day,
      handledSlotIds: List.unmodifiable(handledSlotIds),
    );
  }

  @override
  Future<void> syncWorkouts({
    required bool enabled,
    required List<WorkoutReminderPlan> plans,
    required String day,
    required List<int> handledPlanIds,
  }) async {
    workoutSyncs++;
    workouts = (
      enabled: enabled,
      plans: List.unmodifiable(plans),
      day: day,
      handledPlanIds: List.unmodifiable(handledPlanIds),
    );
  }

  @override
  Future<void> markHandled(String day, List<int> scheduleIds) async {
    handled = (day: day, scheduleIds: List.unmodifiable(scheduleIds));
  }

  @override
  Future<void> showUlAlertNotice({bool doseLogged = false}) async {
    if (ulAlertFails) throw StateError('không gửi được thông báo');
    ulAlertCount++;
    ulAlertSaysLogged = doseLogged;
  }

  @override
  Stream<NotificationAction> get onNotificationAction => _ctrl.stream;

  @override
  Future<NotificationAction?> takePendingNotificationAction() async {
    final p = pendingAction;
    pendingAction = null;
    return p;
  }

  @override
  Stream<void> get onReminderLogRequests => _logCtrl.stream;

  @override
  Future<ReminderLogRequest?> takeReminderLogRequest() async => logRequests.isEmpty ? null : logRequests.removeAt(0);

  @override
  Future<void> completeReminderLogRequest(int id, ReminderLogResult result, {int confirmCount = 0}) async {
    completedLogs.add((id: id, result: result, confirmCount: confirmCount));
  }

  @override
  Future<void> waitForBackgroundLog() => backgroundLog?.future ?? Future<void>.value();

  @override
  Future<bool> finishBackgroundLog() async {
    finishedBackgroundLogs++;
    return logRequests.isNotEmpty;
  }

  @override
  Future<void> dispose() async {
    await _ctrl.close();
    await _logCtrl.close();
  }
}
