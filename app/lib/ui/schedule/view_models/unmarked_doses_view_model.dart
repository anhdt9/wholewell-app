/// ViewModel của màn Chưa đánh dấu (đặc tả planner, đợt 0): lần theo lịch của các ngày trước chưa đánh dấu; đánh dấu bù
/// đã uống hoặc bỏ qua.
///
/// Danh sách đọc từ `ScheduleRepository`, sản phẩm từ `SupplementRepository`, ghi qua [ScheduledDoseActions] như màn
/// Lần uống hôm nay. Builder của route tạo.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import 'scheduled_dose_actions.dart';
import '../../core/midnight_timer.dart';
import '../../../domain/schedule_phase.dart';

export '../../../data/repositories/supplement_dose_repository.dart' show DosePrefill;
export 'scheduled_dose_actions.dart';

/// Một lần chưa đánh dấu kèm sản phẩm của nó.
typedef UnmarkedRow = ({UnmarkedDose dose, Product product});

/// Các lần chưa đánh dấu của một ngày, mới nhất trước.
typedef UnmarkedDay = ({String day, List<UnmarkedRow> rows});

class UnmarkedDosesViewModel extends ChangeNotifier {
  UnmarkedDosesViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required JournalDayRepository journalDay,
    required SupplementDoseRepository doses,
    required this.pack,
    this.productId,
    this.day,
  }) : _schedules = schedules,
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay),
       skip = Command1(schedules.skipOccurrence) {
    _unmarked = schedules.watchUnmarked(dayKey(clock.now()), notifyListeners);
    _midnight = MidnightTimer(_rollDay);
    _catalog = supplements.watchCatalog(notifyListeners);
    actions.take.addListener(notifyListeners);
    actions.takeGroup.addListener(notifyListeners);
    skip.addListener(notifyListeners);
  }

  final ScheduleRepository _schedules;
  final ReferencePack pack;

  /// Chỉ các lần của sản phẩm này; null là mọi sản phẩm.
  final int? productId;

  /// Chỉ các lần của ngày này (`YYYY-MM-DD`); null là cả 7 ngày.
  final String? day;

  final ScheduledDoseActions actions;

  /// Bỏ qua một lần (không trừ kho).
  final Command1<void, OccurrenceRef> skip;

  late CacheHandle<List<UnmarkedDose>> _unmarked;
  late final MidnightTimer _midnight;

  /// Qua 0 giờ: 7 ngày trước hôm nay mới.
  void _rollDay() {
    final old = _unmarked;
    _unmarked = _schedules.watchUnmarked(dayKey(clock.now()), notifyListeners);
    old.cancel();
    notifyListeners();
  }

  late final CacheHandle<SupplementCatalog> _catalog;
  UnmarkedDose? _writing;
  String? _writingDay;

  bool get loaded => _unmarked.loaded && _catalog.loaded;

  bool _disposed = false;

  List<CacheHandle<Object?>?> get _loadHandles => [_unmarked, _catalog];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads(_loadHandles);
    if (_disposed) return;
    notifyListeners();
  }

  List<UnmarkedDay> get days {
    final products = {for (final s in _catalog.value.products) s.product.id: s.product};
    final out = <UnmarkedDay>[];
    for (final d in _unmarked.value) {
      final product = products[d.schedule.productId];
      if (product == null || (productId != null && product.id != productId)) continue;
      if (day != null && d.day != day) continue;
      if (out.isEmpty || out.last.day != d.day) out.add((day: d.day, rows: []));
      out.last.rows.add((dose: d, product: product));
    }
    return out;
  }

  /// Dòng đang ghi hoặc bỏ qua (vòng quay, nút của dòng tắt); null khi không.
  UnmarkedDose? get writing => actions.take.running || skip.running ? _writing : null;

  /// Ngày đang ghi cả ("Đã uống cả N"): nút của ngày quay, các nút khác của ngày đó tắt; null khi không.
  String? get writingDay => actions.takeGroup.running ? _writingDay : null;

  /// Đang ghi một dòng hay cả một ngày: lần chạm khác bỏ qua.
  bool get busy => writing != null || writingDay != null;

  /// Bắt đầu ghi cả ngày [day]; false khi đang ghi (bỏ qua lần chạm).
  bool startWritingDay(String day) {
    if (busy) return false;
    _writingDay = day;
    return true;
  }

  /// Đang bỏ qua (vòng quay nằm ở nút Bỏ qua, không phải "Đã uống").
  bool get skipping => skip.running;

  /// Bắt đầu ghi [dose]; false khi một dòng khác đang ghi (bỏ qua lần chạm).
  bool startWriting(UnmarkedDose dose) {
    if (busy) return false;
    _writing = dose;
    return true;
  }

  /// Đúng ngày và giờ của lần theo lịch.
  static DateTime atOf(UnmarkedDose d) => scheduledAt(d.day, d.schedule.timeOfDay);

  static OccurrenceRef refOf(UnmarkedDose d) => OccurrenceRef(d.schedule.id, d.day);

  /// Hoàn tác "Bỏ qua"; dùng được cả khi màn đã đóng (không giữ ViewModel).
  UndoAction undoSkip(UnmarkedDose d) {
    final schedules = _schedules;
    final ref = refOf(d);
    return () => schedules.clearOccurrence(ref);
  }

  @override
  void dispose() {
    _disposed = true;
    _midnight.cancel();
    _unmarked.cancel();
    _catalog.cancel();
    actions.take.removeListener(notifyListeners);
    actions.takeGroup.removeListener(notifyListeners);
    skip.removeListener(notifyListeners);
    actions.dispose();
    skip.dispose();
    super.dispose();
  }
}
