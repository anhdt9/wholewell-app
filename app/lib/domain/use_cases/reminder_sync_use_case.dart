/// Đồng bộ nhắc giờ uống (ADR 0015, PR 5a-3c): Schedule (lịch hôm nay thật) + Supplement (tên sản phẩm) + Settings
/// (đồng ý, tùy chọn hiện tên). Không giữ state; từ PR 5d `AppCoordinator` gọi.
library;

import 'package:journal_db/journal_db.dart';

import '../../platform/notification_scheduler.dart';

class ReminderSyncUseCase {
  const ReminderSyncUseCase(this._scheduler);

  final NotificationScheduler _scheduler;

  /// Khung giờ nhắc: gom lịch theo giờ; hiện tên sản phẩm khi người dùng bật [showDetails].
  static List<ScheduledReminderSlot> slots({
    required List<Schedule> todaySchedules,
    required List<ProductSummary> products,
    required bool showDetails,
  }) {
    final prodNames = {for (final p in products) p.product.id: p.product.name};
    final byTime = <int, List<int>>{};
    final namesByTime = <int, List<String>>{};
    for (final s in todaySchedules) {
      (byTime[s.timeOfDay] ??= []).add(s.id);
      final name = prodNames[s.productId]?.trim();
      if (name != null && name.isNotEmpty) {
        final list = namesByTime[s.timeOfDay] ??= [];
        if (!list.contains(name)) list.add(name);
      }
    }
    final times = byTime.keys.toList()..sort();
    return [
      for (final t in times)
        ScheduledReminderSlot(
          timeOfDayMinutes: t,
          itemCount: byTime[t]!.length,
          scheduleIds: byTime[t]!,
          detailText: showDetails && (namesByTime[t]?.isNotEmpty ?? false) ? namesByTime[t]!.join(', ') : null,
        ),
    ];
  }

  /// Chưa đồng ý nhắc giờ: hủy mọi khung. Đã đồng ý mà chưa có quyền thông báo: không đổi gì.
  Future<void> sync({required bool enabled, required List<ScheduledReminderSlot> slots}) async {
    if (!enabled) {
      await _scheduler.syncSchedules(const []);
      return;
    }
    if (!await _scheduler.hasPermission()) return;
    await _scheduler.syncSchedules(slots);
  }

  /// Hủy thông báo của khung [timeOfDay] khi mọi lịch trong khung đã đánh dấu (uống hoặc bỏ qua).
  Future<void> cancelWindowIfHandled(
    int timeOfDay, {
    required List<Schedule> todaySchedules,
    required List<Occurrence> todayOccurrences,
  }) async {
    final slots = todaySchedules.where((s) => s.timeOfDay == timeOfDay).toList();
    if (slots.isEmpty) return;
    final markedIds = {for (final o in todayOccurrences) o.scheduleId};
    if (slots.every((s) => markedIds.contains(s.id))) {
      await _scheduler.cancelWindow(timeOfDay);
    }
  }
}
