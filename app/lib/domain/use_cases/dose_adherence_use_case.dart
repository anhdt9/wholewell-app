/// Xem lại lịch uống (đặc tả dose-adherence): mỗi lịch (gộp theo sản phẩm và giờ) có các ngày đến hạn trong khoảng
/// kết thúc ở hôm qua, trạng thái mỗi ngày (đã uống, bỏ qua, chưa đánh dấu, không đến hạn) và các tổng. Ngày đến hạn
/// tính từ lịch bằng `Schedule.runsOn`, như màn "Lần chưa đánh dấu". Chỉ đếm, không chấm điểm. Không giữ state.
library;

import 'package:journal_db/models.dart';

import '../fold_text.dart';
import '../models/adherence_data.dart';

export '../models/adherence_data.dart';

/// Trạng thái của một lịch trong một ngày.
enum AdherenceStatus { taken, skipped, unmarked, notDue }

/// Một lịch đã gộp (cùng sản phẩm, cùng giờ; lịch không giờ cố định gộp theo sản phẩm). Các phiên bản nối tiếp của một
/// lịch (sửa giờ, lượng) chung một dòng; hai lịch chạy song song cùng giờ là hai dòng, phân biệt bằng [lane].
class AdherenceRow {
  const AdherenceRow({
    required this.productId,
    required this.productName,
    required this.timeOfDay,
    this.lane = 0,
    required this.statuses,
    required this.endedOn,
    required this.pausedFrom,
    required this.pausedTo,
    required this.pausedNow,
  });

  final int productId;
  final String productName;

  /// Phút trong ngày; null khi không có giờ cố định.
  final int? timeOfDay;

  /// Thứ tự của dòng khi sản phẩm có nhiều lịch chạy song song cùng giờ (rà soát code và luồng 18/12/2026, mục 2).
  final int lane;

  /// Trạng thái từng ngày của khoảng, cũ trước.
  final List<AdherenceStatus> statuses;

  /// Ngày cuối lịch chạy khi lịch đã kết thúc trước hôm nay (`YYYY-MM-DD`); null khi còn chạy.
  final String? endedOn;

  /// Khoảng tạm dừng trong khoảng xem (ngày đầu, ngày cuối không đến hạn); null khi không có.
  final String? pausedFrom;
  final String? pausedTo;

  /// Đang tạm dừng (lịch chạy lại sau hôm nay hoặc chưa rõ ngày).
  final bool pausedNow;

  int _count(AdherenceStatus s) => statuses.where((x) => x == s).length;
  int get taken => _count(AdherenceStatus.taken);
  int get skipped => _count(AdherenceStatus.skipped);
  int get unmarked => _count(AdherenceStatus.unmarked);
  int get due => statuses.length - _count(AdherenceStatus.notDue);
}

/// Kết quả cho một khoảng.
class DoseAdherence {
  const DoseAdherence({
    required this.days,
    required this.rows,
    required this.extra,
    required this.todayMarked,
    required this.todayDue,
  });

  /// Các ngày của khoảng (`YYYY-MM-DD`), cũ trước, ngày cuối là hôm qua.
  final List<String> days;

  /// Các lịch có ít nhất một ngày đến hạn, theo giờ (không có giờ cố định ở cuối) rồi theo tên sản phẩm.
  final List<AdherenceRow> rows;

  /// Số lần uống ghi ngoài lịch trong khoảng (không tính vào đến hạn).
  final int extra;

  /// Hôm nay: số lần đã đánh dấu (đã uống hoặc bỏ qua) trên số lần đến hạn.
  final int todayMarked;
  final int todayDue;

  int get taken => rows.fold(0, (s, r) => s + r.taken);
  int get skipped => rows.fold(0, (s, r) => s + r.skipped);
  int get unmarked => rows.fold(0, (s, r) => s + r.unmarked);
  int get due => rows.fold(0, (s, r) => s + r.due);

  /// Tỷ lệ đã uống trên đến hạn (0–100, làm tròn); null khi không có lần đến hạn.
  int? get percent => due == 0 ? null : (taken * 100 / due).round();
}

class DoseAdherenceUseCase {
  const DoseAdherenceUseCase();

  /// Khoảng [days] ngày kết thúc ở hôm qua của [today]; [data] phải phủ cả khoảng và hôm nay.
  DoseAdherence build(AdherenceData data, {required String today, required int days}) {
    final t = DateTime.parse(today);
    final window = [for (var i = days; i >= 1; i--) dayKey(DateTime(t.year, t.month, t.day - i, 12))];
    final names = {for (final p in data.products) p.product.id: p.product.name};
    // Lịch cùng sản phẩm, cùng giờ gộp một dòng khi nối tiếp nhau (không cùng chạy ngày nào); hai lịch chạy song song
    // (người dùng cố ý uống hai lần) tách làn, để một lần đã uống không che lần còn lại.
    final groups = <(int, int?, int), List<Schedule>>{};
    final evaluatedDays = [...window, today];
    for (final s in data.schedules) {
      if (!names.containsKey(s.productId)) continue;
      final time = s.anytime ? null : s.timeOfDay;
      var lane = 0;
      while (true) {
        final schedules = groups[(s.productId, time, lane)] ??= [];
        if (!schedules.any((other) => evaluatedDays.any((day) => s.runsOn(day) && other.runsOn(day)))) {
          schedules.add(s);
          break;
        }
        lane++;
      }
    }
    final status = <(int, String), OccurrenceStatus>{for (final o in data.occurrences) (o.scheduleId, o.day): o.status};

    AdherenceStatus statusOn(List<Schedule> schedules, String day) {
      final running = [
        for (final s in schedules)
          if (s.runsOn(day)) s,
      ];
      if (running.isEmpty) return AdherenceStatus.notDue;
      final marks = [for (final s in running) status[(s.id, day)]];
      if (marks.contains(OccurrenceStatus.taken)) return AdherenceStatus.taken;
      if (marks.contains(OccurrenceStatus.skipped)) return AdherenceStatus.skipped;
      return AdherenceStatus.unmarked;
    }

    final rows = <AdherenceRow>[];
    var todayDue = 0;
    var todayMarked = 0;
    for (final MapEntry(key: (productId, time, lane), value: schedules) in groups.entries) {
      final today0 = statusOn(schedules, today);
      if (today0 != AdherenceStatus.notDue) {
        todayDue++;
        if (today0 != AdherenceStatus.unmarked) todayMarked++;
      }
      final statuses = [for (final d in window) statusOn(schedules, d)];
      if (statuses.every((s) => s == AdherenceStatus.notDue)) continue;
      final pause = _pause(schedules, window, today);
      rows.add(
        AdherenceRow(
          productId: productId,
          productName: names[productId]!,
          timeOfDay: time,
          lane: lane,
          statuses: statuses,
          endedOn: _endedOn(schedules, today),
          pausedFrom: pause?.$1,
          pausedTo: pause?.$2,
          pausedNow: _pausedNow(schedules, today),
        ),
      );
    }
    rows.sort((a, b) {
      final ta = a.timeOfDay ?? 24 * 60;
      final tb = b.timeOfDay ?? 24 * 60;
      final c = ta.compareTo(tb);
      if (c != 0) return c;
      final n = foldVietnamese(a.productName).compareTo(foldVietnamese(b.productName));
      return n != 0 ? n : a.lane.compareTo(b.lane);
    });
    final from = window.first;
    final to = window.last;
    final extra = data.doses
        .where((d) => d.kind != DoseKind.scheduled && d.day.compareTo(from) >= 0 && d.day.compareTo(to) <= 0)
        .length;
    return DoseAdherence(days: window, rows: rows, extra: extra, todayMarked: todayMarked, todayDue: todayDue);
  }

  /// Ngày cuối lịch chạy khi mọi lịch của nhóm đã kết thúc trước hôm nay và không có lịch chạy lại sau.
  static String? _endedOn(List<Schedule> schedules, String today) {
    String? last;
    for (final s in schedules) {
      final to = s.validTo;
      if (to == null || to.compareTo(today) > 0) return null;
      if (s.suspended) continue;
      if (last == null || to.compareTo(last) > 0) last = to;
    }
    return last == null ? null : _prevDay(last);
  }

  /// Lịch của nhóm chạy lại sau hôm nay (đang tạm dừng): có lịch bắt đầu sau hôm nay và hôm nay không có lịch chạy.
  static bool _pausedNow(List<Schedule> schedules, String today) =>
      schedules.any((s) => s.validFrom.compareTo(today) > 0 && scheduleNotEnded(s, today)) &&
      !schedules.any((s) => s.validFrom.compareTo(today) <= 0 && scheduleNotEnded(s, today));

  /// Khoảng trống giữa hai lịch liên tiếp của nhóm (lịch cũ kết thúc, lịch mới bắt đầu sau đó) giao với [window]:
  /// ngày đầu và ngày cuối không đến hạn. Lấy khoảng gần nhất.
  static (String, String)? _pause(List<Schedule> schedules, List<String> window, String today) {
    final sorted = [...schedules]..sort((a, b) => a.validFrom.compareTo(b.validFrom));
    (String, String)? out;
    for (var i = 1; i < sorted.length; i++) {
      final prevEnd = sorted[i - 1].validTo;
      final next = sorted[i].validFrom;
      if (prevEnd == null || isIndefiniteResume(next) || next.compareTo(prevEnd) <= 0) continue;
      final from = prevEnd;
      final to = _prevDay(next);
      if (to.compareTo(window.first) < 0 || from.compareTo(window.last) > 0) continue;
      out = (from.compareTo(window.first) < 0 ? window.first : from, to.compareTo(window.last) > 0 ? window.last : to);
    }
    return out;
  }
}

String _prevDay(String day) {
  final d = DateTime.parse(day);
  return dayKey(DateTime(d.year, d.month, d.day - 1, 12));
}
