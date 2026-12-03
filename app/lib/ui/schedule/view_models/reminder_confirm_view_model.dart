/// ViewModel của sheet Đến giờ uống, mở khi chạm "Đã uống" trên thông báo nhắc giờ (PR 6.6b).
///
/// Lấy các lần theo lịch chưa đánh dấu ở giờ của thông báo hôm nay; không có thì của hôm qua (lịch qua nửa đêm).
/// `AppCoordinator` tạo khi mở sheet và hủy khi sheet đóng.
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
import '../../../data/services/notification_service.dart';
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
    required NotificationService notifications,
    required this.pack,
    required this.timeOfDay,
    this.scheduleIds = const [],
    DateTime Function()? now,
  }) : _schedules = schedules,
       _supplements = supplements,
       _notifications = notifications,
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay) {
    _now = now ?? (() => clock.now());
    _openedAt = _now();
    _pickedMinutes = _openedAt.hour * 60 + _openedAt.minute;
    load = Command0(_load);
  }

  final ScheduleRepository _schedules;
  final SupplementRepository _supplements;
  final NotificationService _notifications;
  final ReferencePack pack;

  /// Giờ của thông báo (phút từ 0 giờ).
  final int timeOfDay;

  /// Lịch của thông báo; rỗng thì mọi lịch ở [timeOfDay].
  final List<int> scheduleIds;

  /// Ghi lần uống và hoàn tác.
  final ScheduledDoseActions actions;

  /// Đọc các lần chưa đánh dấu.
  late final Command0<void> load;

  late final DateTime Function() _now;
  late final DateTime _openedAt;
  late int _pickedMinutes;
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

  /// Giờ ghi: ngày mở sheet, giờ đang chọn. Giờ chọn nằm sau lúc hiện tại (vd. 00:30 xác nhận lần 23:00 của hôm qua)
  /// thì lùi về ngày trước, không ghi vào giờ tương lai (rà soát 03/12, L6).
  DateTime get logAt {
    final at = DateTime(_openedAt.year, _openedAt.month, _openedAt.day, _pickedMinutes ~/ 60, _pickedMinutes % 60);
    final now = _now();
    final latest = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    return at.isAfter(latest) ? DateTime(at.year, at.month, at.day - 1, at.hour, at.minute) : at;
  }

  void setSelected(Schedule s, bool selected) {
    selected ? _selected.add(s.id) : _selected.remove(s.id);
    notifyListeners();
  }

  void setPickedMinutes(int minutes) {
    _pickedMinutes = minutes;
    notifyListeners();
  }

  /// Báo trên thông báo khi lần ghi từ thông báo làm vượt giới hạn an toàn.
  Future<void> showUlAlertNotice() => _notifications.showUlAlertNotice();

  Future<Result<void>> _load() async {
    try {
      final todayKey = dayKey(_openedAt);
      final prevKey = dayKey(_openedAt.subtract(const Duration(days: 1)));
      final (today, catalog) = await (_schedules.readDay(todayKey), _supplements.readCatalog()).wait;
      final products = {for (final p in catalog.products) p.product.id: p.product};
      var items = _pending(today, todayKey, products);
      if (items.isEmpty) items = _pending(await _schedules.readDay(prevKey), prevKey, products);
      _items = items;
      _selected
        ..clear()
        ..addAll(items.map((it) => it.schedule.id));
      notifyListeners();
      return const Result.ok(null);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  List<ReminderItem> _pending(ScheduleDay data, String day, Map<int, Product> products) {
    final marked = {for (final o in data.occurrences) o.scheduleId};
    return [
      for (final s in data.schedules)
        if (s.timeOfDay == timeOfDay && (scheduleIds.isEmpty || scheduleIds.contains(s.id)) && !marked.contains(s.id))
          (schedule: s, day: day, product: products[s.productId]),
    ];
  }

  @override
  void dispose() {
    load.dispose();
    actions.dispose();
    super.dispose();
  }
}
