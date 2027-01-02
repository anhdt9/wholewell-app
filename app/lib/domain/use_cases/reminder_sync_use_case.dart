/// Đồng bộ nhắc giờ uống (ADR 0015, PR 5a-3c): Schedule (lịch hôm nay thật) + Supplement (tên sản phẩm) + Settings
/// (đồng ý). Không giữ state; `AppCoordinator` gọi (PR 5d).
library;

import 'package:journal_db/journal_db.dart';

import '../../data/services/notification_service.dart';
import '../number_format.dart';
import '../reminder_speech.dart';

class ReminderSyncUseCase {
  const ReminderSyncUseCase(this._scheduler);

  final NotificationService _scheduler;

  /// Khung giờ nhắc từ mọi lịch chưa kết thúc ([schedules], `schedulesFrom(hôm nay)`): gom theo giờ, mỗi lịch kèm
  /// ngày hiệu lực, tên sản phẩm (luôn kèm từ 11/12/2026, chủ dự án bỏ công tắc ẩn tên) và lượng đã đặt khi có
  /// [unitLabel] (tên đơn vị đếm; từ 02/01/2027, đặc tả doc-to-nhac-uong). [speech]: kèm câu đọc to.
  static List<ScheduledReminderSlot> slots({
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    String Function(CountUnit unit)? unitLabel,
    bool speech = false,
  }) {
    final byId = {for (final p in products) p.product.id: p.product};
    final byTime = <int, List<ReminderEntry>>{};
    for (final s in [...schedules]..sort((a, b) => a.id.compareTo(b.id))) {
      // Lịch không giờ cố định mà không nhắc thì không có chuông.
      if (s.anytime && !s.remind) continue;
      final product = byId[s.productId];
      final name = product?.name.trim();
      final units = product == null ? 0.0 : doseUnits(s.servings, product.unitsPerServing);
      final unit = product == null || unitLabel == null ? null : unitLabel(product.countUnit);
      (byTime[s.timeOfDay] ??= []).add(
        ReminderEntry(
          scheduleId: s.id,
          validFrom: s.validFrom,
          validTo: s.validTo,
          name: name == null || name.isEmpty ? null : name,
          weekdays: s.weekdays,
          amount: unit == null ? null : '${fmt(units)} $unit',
          speech: [
            if (speech && product != null && unit != null)
              if (nameSpeech(product.name, language: product.speechLang) case final spoken when spoken.isNotEmpty) ...[
                ...spoken,
                amountSpeech(units, product.countUnit, unit),
              ],
          ],
        ),
      );
    }
    final times = byTime.keys.toList()..sort();
    return [for (final t in times) ScheduledReminderSlot(timeOfDayMinutes: t, entries: byTime[t]!)];
  }

  /// Câu đọc của lần nhắc gần nhất sau [now] trong 7 ngày tới, để nghe thử; null khi không có lịch nào. Mỗi lịch trong
  /// [slots] phải kèm câu đọc.
  static ({int minutesOfDay, List<SpeechPart> parts})? nextSpeech(List<ScheduledReminderSlot> slots, DateTime now) {
    final minute = now.hour * 60 + now.minute;
    for (var ahead = 0; ahead <= 7; ahead++) {
      final day = dayKey(DateTime(now.year, now.month, now.day + ahead));
      for (final slot in slots) {
        if (ahead == 0 && slot.timeOfDayMinutes <= minute) continue;
        final parts = [
          for (final e in slot.entries)
            if (e.validFrom.compareTo(day) <= 0 &&
                (e.validTo == null || day.compareTo(e.validTo!) < 0) &&
                e.weekdays & (1 << weekdayIndexOf(day)) != 0)
              ...e.speech,
        ];
        if (parts.isNotEmpty) return (minutesOfDay: slot.timeOfDayMinutes, parts: parts);
      }
    }
    return null;
  }

  /// Mã lịch đã đánh dấu (uống hoặc bỏ qua) trong ngày, xếp tăng.
  static List<int> handledIds(List<Occurrence> occurrences) =>
      ({for (final o in occurrences) o.scheduleId}.toList()..sort());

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
