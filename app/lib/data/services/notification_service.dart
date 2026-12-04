/// Nhắc giờ uống bổ sung (refactor-plan 3.2): Android AlarmManager và Notification qua Pigeon, bản giả cho test.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;

import '../../platform/messages.g.dart';

enum NotificationActionKind { markTaken, openTodayDoses, openUlAlerts }

class NotificationAction {
  final NotificationActionKind kind;
  final int? timeOfDayMinutes;
  final List<int> scheduleIds;

  const NotificationAction({required this.kind, this.timeOfDayMinutes, this.scheduleIds = const []});

  factory NotificationAction.fromMap(Map<Object?, Object?> map) {
    final kindStr = map['kind'] as String? ?? 'openTodayDoses';
    final kind = switch (kindStr) {
      'markTaken' => NotificationActionKind.markTaken,
      'openUlAlerts' => NotificationActionKind.openUlAlerts,
      _ => NotificationActionKind.openTodayDoses,
    };
    final rawIds = (map['scheduleIds'] as List?) ?? const [];
    return NotificationAction(
      kind: kind,
      timeOfDayMinutes: (map['timeOfDayMinutes'] as num?)?.toInt(),
      scheduleIds: [for (final id in rawIds) (id as num).toInt()],
    );
  }
}

/// Một lịch trong khung giờ nhắc: hiệu lực `[validFrom, validTo)` (`YYYY-MM-DD`); [name] chỉ có khi người dùng bật hiện
/// tên trên thông báo.
@immutable
class ReminderEntry {
  final int scheduleId;
  final String validFrom;
  final String? validTo;
  final String? name;

  const ReminderEntry({required this.scheduleId, required this.validFrom, this.validTo, this.name});

  @override
  bool operator ==(Object other) =>
      other is ReminderEntry &&
      other.scheduleId == scheduleId &&
      other.validFrom == validFrom &&
      other.validTo == validTo &&
      other.name == name;

  @override
  int get hashCode => Object.hash(scheduleId, validFrom, validTo, name);

  Map<String, Object?> toMap() => {
    'scheduleId': scheduleId,
    'validFrom': validFrom,
    if (validTo != null) 'validTo': validTo,
    if (name != null && name!.isNotEmpty) 'name': name,
  };
}

/// Một khung giờ nhắc và các lịch chưa kết thúc ở giờ đó; phần native chọn lịch theo ngày chuông kêu.
class ScheduledReminderSlot {
  final int timeOfDayMinutes;
  final List<ReminderEntry> entries;

  const ScheduledReminderSlot({required this.timeOfDayMinutes, required this.entries});

  List<int> get scheduleIds => [for (final e in entries) e.scheduleId];

  Map<String, Object?> toMap() => {
    'timeOfDayMinutes': timeOfDayMinutes,
    'entries': [for (final e in entries) e.toMap()],
  };
}

abstract interface class NotificationService {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<bool> canScheduleExactAlarms();

  /// Mở màn cho phép đặt báo thức đúng giờ trong cài đặt máy (Android 12+).
  Future<void> openExactAlarmSettings();
  Future<void> openNotificationSettings();
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots);
  Future<void> cancelWindow(int timeOfDayMinutes);

  /// Mã lịch đã đánh dấu (uống hoặc bỏ qua) trong [day]; thay hẳn danh sách trước. Chuông ngày đó bỏ qua các lịch này.
  Future<void> markHandled(String day, List<int> scheduleIds);
  Future<void> showUlAlertNotice();
  Stream<NotificationAction> get onNotificationAction;
  Future<NotificationAction?> takePendingNotificationAction();
  Future<void> dispose();
}

/// Bản cài đặt Android qua Pigeon (`pigeons/messages.dart`; AlarmManager, Notification).
class PigeonNotificationService implements NotificationService {
  final _api = ReminderHostApi();
  final _ctrl = StreamController<NotificationAction>.broadcast();
  NotificationAction? _queued;

  PigeonNotificationService() {
    ReminderFlutterApi.setUp(_ReminderCallbacks(_receive));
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
    },
    timeOfDayMinutes: a.timeOfDayMinutes,
    scheduleIds: a.scheduleIds,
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
            PbReminderEntry(scheduleId: e.scheduleId, validFrom: e.validFrom, validTo: e.validTo, name: e.name),
        ],
      ),
  ]);

  @override
  Future<void> markHandled(String day, List<int> scheduleIds) => _api.markHandled(day, scheduleIds);

  @override
  Future<void> cancelWindow(int timeOfDayMinutes) => _api.cancelWindow(timeOfDayMinutes);

  @override
  Future<void> showUlAlertNotice() => _api.showUlAlertNotice();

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
  Future<void> dispose() async {
    ReminderFlutterApi.setUp(null);
    await _ctrl.close();
  }
}

class _ReminderCallbacks implements ReminderFlutterApi {
  _ReminderCallbacks(this._onAction);
  final void Function(PbNotificationAction) _onAction;

  @override
  void onNotificationAction(PbNotificationAction action) => _onAction(action);
}

/// Bản giả lập cho widget test (hỗ trợ cả warm start stream lẫn cold start `pendingAction`).
class FakeNotificationService implements NotificationService {
  bool granted;
  bool exactAlarmsGranted;
  NotificationAction? pendingAction;
  List<ScheduledReminderSlot> syncedSlots = const [];
  final List<int> canceledWindows = [];

  /// Lần gọi [markHandled] gần nhất (null: chưa gọi).
  ({String day, List<int> scheduleIds})? handled;
  int ulAlertCount = 0;
  int openedSettingsCount = 0;
  int openedExactAlarmSettingsCount = 0;
  final _ctrl = StreamController<NotificationAction>.broadcast();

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
  Future<void> markHandled(String day, List<int> scheduleIds) async {
    handled = (day: day, scheduleIds: List.unmodifiable(scheduleIds));
  }

  @override
  Future<void> showUlAlertNotice() async {
    ulAlertCount++;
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
  Future<void> dispose() => _ctrl.close();
}
