/// ViewModel của màn Thời gian biểu của một người nhà (thiết kế kho-dung-chung), mở từ thẻ ở tab người đó; tách khỏi
/// thời gian biểu của chủ máy.
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/household.dart';
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../../domain/use_cases/schedule_totals_use_case.dart';
import 'day_rollover.dart';

export '../../../domain/timetable.dart' show Timetable;

/// Khối của một người nhà.
/// `nutrients`: số chất trong lịch 7 ngày tới (dòng mở màn Tổng các chất theo lịch).
typedef MemberBlock = ({
  HouseholdMember member,
  Timetable timetable,
  int hours,
  int products,
  List<UlFlag> ulFlags,
  int nutrients,
});

class HouseholdTimetableViewModel extends ChangeNotifier {
  HouseholdTimetableViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
    required this.memberId,
  }) : _household = household,
       _safety = ScheduleSafetyUseCase(pack),
       _totals = ScheduleTotalsUseCase(pack),
       today = dayKey(clock.now()) {
    _data = household.watch(today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _rollover = DayRollover(refresh);
    unawaited(household.deductDue(clock.now()));
  }

  final HouseholdRepository _household;
  final ScheduleSafetyUseCase _safety;
  final ScheduleTotalsUseCase _totals;
  final ReferencePack pack;

  /// Người nhà của màn.
  final int memberId;

  /// Hôm nay (`YYYY-MM-DD`); đổi khi qua 0 giờ hay quay lại app vào ngày khác ([refresh]).
  String today;
  late CacheHandle<HouseholdData> _data;
  late final DayRollover _rollover;
  bool _disposed = false;

  /// Qua 0 giờ, quay lại app: sang ngày mới thì nghe lịch tính từ ngày mới.
  void refresh() {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != today) {
      today = day;
      _data.cancel();
      _data = _household.watch(day, notifyListeners);
    }
    notifyListeners();
  }

  late final CacheHandle<SupplementCatalog> _catalog;

  List<CacheHandle<Object?>> get _handles => [_data, _catalog];
  bool get loaded => _handles.every((h) => h.loaded);
  bool get loadFailed => !loaded && anyFirstLoadFailed(_handles);
  Future<void> retryLoad() => retryFailedLoads(_handles);

  /// Khối của người nhà; null khi người đó đã bị xóa (màn đóng lại).
  MemberBlock? get block {
    final now = clock.now();
    final catalog = _catalog.value;
    final m = _data.value.memberData(memberId);
    if (m == null) return null;
    final timetable = buildTimetable(m.upcoming, today);
    final c = scheduleCounts([
      for (final r in timetable.rows)
        if (r.state != ScheduleRowState.paused) r.schedule,
    ]);
    return (
      member: m.member,
      timetable: timetable,
      hours: c.hours,
      products: c.products,
      ulFlags: memberUlFlags(
        _safety,
        member: m.member,
        upcoming: m.upcoming,
        products: catalog.products,
        ingredients: catalog.ingredients,
        now: now,
      ),
      nutrients: _totals(
        subject: null,
        schedules: m.upcoming,
        products: catalog.products,
        ingredients: catalog.ingredients,
        today: today,
      ).count,
    );
  }

  Product? productOf(int id) {
    for (final p in _catalog.value.products) {
      if (p.product.id == id) return p.product;
    }
    return null;
  }

  String nutrientNames(List<UlFlag> flags) =>
      flags.map((f) => pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId).join(', ');

  @override
  void dispose() {
    _disposed = true;
    _rollover.cancel();
    _data.cancel();
    _catalog.cancel();
    super.dispose();
  }
}
