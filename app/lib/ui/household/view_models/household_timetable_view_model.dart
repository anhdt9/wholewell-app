/// ViewModel của màn Thời gian biểu người nhà (thiết kế kho-dung-chung): mỗi người nhà một tab, tách khỏi thời gian
/// biểu của chủ máy.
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
import 'day_rollover.dart';

export '../../../domain/timetable.dart' show Timetable;

/// Khối của một người nhà.
typedef MemberBlock = ({HouseholdMember member, Timetable timetable, int hours, int products, List<UlFlag> ulFlags});

class HouseholdTimetableViewModel extends ChangeNotifier {
  HouseholdTimetableViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
    this.focusMemberId,
  }) : _household = household,
       _safety = ScheduleSafetyUseCase(pack),
       today = dayKey(clock.now()) {
    _data = household.watch(today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _rollover = DayRollover(refresh);
    unawaited(household.deductDue(clock.now()));
  }

  final HouseholdRepository _household;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Người nhà chọn sẵn khi mở (vừa thêm, hay mở từ Màn một người nhà).
  final int? focusMemberId;

  /// Tab người dùng vừa chọn; null: chưa chọn.
  int? _picked;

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

  bool get canAddMember => _data.value.members.length < maxHouseholdMembers;

  List<MemberBlock> get blocks {
    final now = clock.now();
    final catalog = _catalog.value;
    return [
      for (final m in _data.value.members)
        () {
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
          );
        }(),
    ];
  }

  /// Khối của tab đang chọn: người vừa chọn, không thì người chọn sẵn khi mở, không thì người đầu tiên (người đang
  /// chọn bị xóa thì về người đầu tiên). null: chưa có người nhà.
  MemberBlock? get selected {
    final all = blocks;
    if (all.isEmpty) return null;
    for (final id in [_picked, focusMemberId]) {
      for (final b in all) {
        if (b.member.id == id) return b;
      }
    }
    return all.first;
  }

  void select(int memberId) {
    if (_picked == memberId) return;
    _picked = memberId;
    notifyListeners();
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
