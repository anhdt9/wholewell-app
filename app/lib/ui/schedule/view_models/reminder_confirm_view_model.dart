/// ViewModel của sheet Đến giờ uống (PR 6.6b): mở từ thông báo "chưa ghi được", và từ nút "Đã uống" trên Android 9 tới
/// 11 (đặc tả notification-log-dose).
///
/// Lấy các lần theo lịch chưa đánh dấu của thông báo, đúng ngày của lần nhắc. `AppCoordinator` tạo khi mở sheet và hủy
/// khi sheet đóng.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../domain/schedule_phase.dart' show doseTimeAtTap, isDoseOverdue, scheduledAt;
import '../../../domain/use_cases/log_reminder_doses_use_case.dart';
import 'scheduled_dose_actions.dart';

export 'scheduled_dose_actions.dart';

/// Một lần theo lịch trên sheet; `product` null khi sản phẩm không còn trong danh sách.
typedef ReminderItem = ({Schedule schedule, String day, Product? product});

class ReminderConfirmViewModel extends ChangeNotifier {
  ReminderConfirmViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required JournalDayRepository journalDay,
    required SupplementDoseRepository doses,
    required this.pack,
    required this.timeOfDay,
    this.scheduleIds = const [],
    String? day,
    DateTime Function()? now,
  }) : _day = day,
       _schedules = schedules,
       _supplements = supplements,
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay) {
    _now = now ?? (() => clock.now());
    _openedAt = _now();
    final at = _defaultAt;
    _pickedMinutes = at.hour * 60 + at.minute;
    load = Command0(_load);
  }

  final ScheduleRepository _schedules;
  final SupplementRepository _supplements;
  final ReferencePack pack;

  /// Giờ của thông báo (phút từ 0 giờ).
  final int timeOfDay;

  /// Lịch của thông báo; rỗng thì mọi lịch ở [timeOfDay].
  final List<int> scheduleIds;

  /// Ngày của lần nhắc theo thông báo; null thì suy theo [reminderDayFor].
  final String? _day;

  /// Ghi lần uống và hoàn tác.
  final ScheduledDoseActions actions;

  /// Đọc các lần chưa đánh dấu.
  late final Command0<void> load;

  late final DateTime Function() _now;
  late final DateTime _openedAt;
  late int _pickedMinutes;
  bool _timePicked = false;
  List<ReminderItem> _items = const [];
  final _selected = <int>{};

  List<ReminderItem> get items => _items;
  int get pickedMinutes => _pickedMinutes;
  bool isSelected(Schedule s) => _selected.contains(s.id);
  int get selectedCount => _items.where((it) => _selected.contains(it.schedule.id)).length;
  List<ReminderItem> get selectedItems => [
    for (final it in _items)
      if (_selected.contains(it.schedule.id)) it,
  ];

  /// Giờ điền sẵn: đúng giờ lịch; mở trước giờ lịch thì là lúc mở sheet.
  DateTime get _defaultAt => doseTimeAtTap(
    timeOfDay: timeOfDay,
    day: _reminderDay,
    now: DateTime(_openedAt.year, _openedAt.month, _openedAt.day, _openedAt.hour, _openedAt.minute),
  );

  /// Giờ ghi. Chưa đổi giờ thì là [_defaultAt]. Đã chọn giờ thì lấy ngày của lần nhắc hoặc ngày sau đó, ngày nào làm giờ
  /// chọn gần giờ lịch hơn mà chưa ở tương lai (00:30 xác nhận lần 23:00 hôm qua: chọn 23:00 là hôm qua, 00:20 là hôm
  /// nay). Null khi giờ chọn chưa tới: không tự lùi sang hôm trước (rà soát 03/12, L6; 17/12/2026, mục 2.5).
  DateTime? get logAt {
    if (!_timePicked) return _defaultAt;
    final now = _now();
    final day = DateTime.parse(_reminderDay);
    final scheduled = DateTime(day.year, day.month, day.day, timeOfDay ~/ 60, timeOfDay % 60);
    DateTime? best;
    for (final offset in const [0, 1]) {
      final at = DateTime(day.year, day.month, day.day + offset, _pickedMinutes ~/ 60, _pickedMinutes % 60);
      if (at.isAfter(now)) continue;
      if (best == null || at.difference(scheduled).abs() < best.difference(scheduled).abs()) best = at;
    }
    return best;
  }

  /// Giờ đang chọn chưa tới: chưa ghi được.
  bool get timeNotYet => logAt == null;

  bool get isEarly => _openedAt.isBefore(scheduledAt(_reminderDay, timeOfDay));

  bool get isOverdue => isDoseOverdue(timeOfDay: timeOfDay, day: _reminderDay, now: _openedAt);

  String get _reminderDay => _day ?? reminderDayFor(_openedAt, timeOfDay);

  void setSelected(Schedule s, bool selected) {
    selected ? _selected.add(s.id) : _selected.remove(s.id);
    notifyListeners();
  }

  void setPickedMinutes(int minutes) {
    _pickedMinutes = minutes;
    _timePicked = true;
    notifyListeners();
  }

  Future<Result<void>> _load() async {
    try {
      final day = _reminderDay;
      final (data, catalog) = await (_schedules.readDay(day), _supplements.readCatalog()).wait;
      final products = {for (final p in catalog.products) p.product.id: p.product};
      _items = [
        for (final s in pendingReminderSchedules(data, timeOfDay: timeOfDay, scheduleIds: scheduleIds))
          (schedule: s, day: day, product: products[s.productId]),
      ];
      _selected
        ..clear()
        ..addAll(_items.map((it) => it.schedule.id));
      notifyListeners();
      return const Result.ok(null);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  void dispose() {
    load.dispose();
    actions.dispose();
    super.dispose();
  }
}
