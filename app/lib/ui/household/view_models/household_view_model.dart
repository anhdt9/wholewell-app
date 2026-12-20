/// ViewModel của màn Kho dùng chung (thiết kế kho-dung-chung): bật, tắt; người nhà kèm tóm tắt hôm nay và cảnh báo;
/// lối vào Thời gian biểu người nhà; sản phẩm dùng chung.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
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

/// Một người nhà ở màn Kho dùng chung.
typedef MemberSummary = ({HouseholdMember member, MemberToday today, List<UlFlag> ulFlags});

class HouseholdViewModel extends ChangeNotifier {
  HouseholdViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
  }) : _household = household,
       _safety = ScheduleSafetyUseCase(pack) {
    _bindDay(dayKey(clock.now()));
    _catalog = supplements.watchCatalog(notifyListeners);
    _rollover = DayRollover(refresh);
    setEnabled = Command1((enabled) async {
      final r = await _household.setEnabled(enabled);
      if (enabled) unawaited(_household.deductDue(clock.now()));
      return r;
    });
    // Mở màn: trừ kho các lần đã tới giờ để số trên màn đúng.
    unawaited(household.deductDue(clock.now()));
  }

  final HouseholdRepository _household;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Hôm nay (`YYYY-MM-DD`); đổi khi qua 0 giờ hay quay lại app vào ngày khác ([refresh]).
  late String today;

  late CacheHandle<HouseholdData> _data;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final DayRollover _rollover;
  bool _disposed = false;

  void _bindDay(String day) {
    today = day;
    _data = _household.watch(day, notifyListeners);
  }

  /// Qua 0 giờ, quay lại app: sang ngày mới thì nghe dữ liệu của ngày mới (tóm tắt hôm nay không lẫn lần hôm qua).
  void refresh() {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != today) {
      _data.cancel();
      _bindDay(day);
    }
    notifyListeners();
  }

  /// Bật, tắt tính năng; lưu ngay.
  late final Command1<void, bool> setEnabled;

  List<CacheHandle<Object?>> get _handles => [_data, _catalog];

  bool get loaded => _handles.every((h) => h.loaded);
  bool get loadFailed => !loaded && anyFirstLoadFailed(_handles);
  Future<void> retryLoad() => retryFailedLoads(_handles);

  bool get enabled => _data.value.enabled;

  List<MemberSummary> get members {
    final now = clock.now();
    final catalog = _catalog.value;
    return [
      for (final m in _data.value.members)
        (
          member: m.member,
          today: memberToday(m.upcoming, m.todayOccurrences, now),
          ulFlags: memberUlFlags(
            _safety,
            member: m.member,
            upcoming: m.upcoming,
            products: catalog.products,
            ingredients: catalog.ingredients,
            now: now,
          ),
        ),
    ];
  }

  bool get canAddMember => _data.value.members.length < maxHouseholdMembers;

  /// Tên chất của các cờ, cách nhau dấu phẩy.
  String nutrientNames(List<UlFlag> flags) =>
      flags.map((f) => pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId).join(', ');

  /// Số người nhà và số giờ uống của cả nhà.
  ({int people, int hours}) get timetableSummary {
    final members = _data.value.members;
    var hours = 0;
    for (final m in members) {
      hours += scheduleCounts(buildTimetable(m.upcoming, today).rows.map((r) => r.schedule)).hours;
    }
    return (people: members.length, hours: hours);
  }

  @override
  void dispose() {
    _disposed = true;
    _rollover.cancel();
    _data.cancel();
    _catalog.cancel();
    setEnabled.dispose();
    super.dispose();
  }
}
