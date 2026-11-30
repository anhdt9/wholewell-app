/// Đồng bộ nhắc giờ uống (ADR 0015, PR 5a-3c): Schedule (lịch hôm nay thật) + Supplement (tên sản phẩm) + Settings
/// (đồng ý, tùy chọn hiện tên). Không giữ state; `AppCoordinator` gọi (PR 5d).
library;

import 'package:journal_db/journal_db.dart';

import '../../data/services/notification_service.dart';

class ReminderSyncUseCase {
  const ReminderSyncUseCase(this._scheduler);

  final NotificationService _scheduler;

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
  /// Trả `false` khi chưa đặt được (chưa có quyền), để lần sau thử lại.
  Future<bool> sync({required bool enabled, required List<ScheduledReminderSlot> slots}) async {
    if (!enabled) {
      await _scheduler.syncSchedules(const []);
      return true;
    }
    if (!await _scheduler.hasPermission()) return false;
    await _scheduler.syncSchedules(slots);
    return true;
  }

  /// Khung giờ đã xử lý hết: mọi lịch trong khung đã đánh dấu (uống hoặc bỏ qua) trong ngày.
  static Set<int> handledWindows({required List<Schedule> todaySchedules, required List<Occurrence> todayOccurrences}) {
    final markedIds = {for (final o in todayOccurrences) o.scheduleId};
    final byTime = <int, bool>{};
    for (final s in todaySchedules) {
      byTime[s.timeOfDay] = (byTime[s.timeOfDay] ?? true) && markedIds.contains(s.id);
    }
    return {
      for (final e in byTime.entries)
        if (e.value) e.key,
    };
  }
}
