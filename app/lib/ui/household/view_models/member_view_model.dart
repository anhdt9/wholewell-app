/// ViewModel của Màn một người nhà (thiết kế kho-dung-chung): hồ sơ vắn tắt, cảnh báo lịch, lịch sử uống theo ngày,
/// sửa được ngày cũ.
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

export '../../../domain/household.dart' show MemberDose, MemberDoseRow, MemberDoseState;

class MemberViewModel extends ChangeNotifier {
  MemberViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
    required this.memberId,
    bool deductOnOpen = true,
  }) : _household = household,
       _safety = ScheduleSafetyUseCase(pack),
       _today = dayKey(clock.now()),
       _day = dayKey(clock.now()) {
    _data = household.watch(_today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _dayHandle = household.watchMemberDay(memberId, _day, notifyListeners);
    _rollover = DayRollover(refresh);
    setTaken = Command1((a) => _household.setTaken(memberId, a.doses, taken: a.taken));
    delete = Command0(() => _household.deleteMember(memberId));
    // Màn Kho dùng chung đã trừ khi mở thì không trừ lại (bớt một lần ghi chen trước lần đọc lịch sử uống).
    if (deductOnOpen) unawaited(household.deductDue(clock.now()));
  }

  final HouseholdRepository _household;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;
  final int memberId;
  String _today;
  String _day;
  late final DayRollover _rollover;
  bool _disposed = false;

  late CacheHandle<HouseholdData> _data;
  late final CacheHandle<SupplementCatalog> _catalog;
  late CacheHandle<MemberDay> _dayHandle;

  /// Đánh dấu các lần đã uống hay không uống (cả Hoàn tác); kết quả là lượng thực đã trừ hay đã trả vào kho.
  late final Command1<double, ({List<MemberDose> doses, bool taken})> setTaken;

  /// Xóa người nhà.
  late final Command0<void> delete;

  List<CacheHandle<Object?>> get _handles => [_data, _catalog, _dayHandle];
  bool get loaded => _handles.every((h) => h.loaded);

  /// Đã có người nhà và danh mục sản phẩm (phần trên của tab hiện được); lịch sử uống của ngày có thể chưa tải xong.
  bool get memberLoaded => _data.loaded && _catalog.loaded;

  /// Có danh sách lịch sử để hiện: của ngày đang xem, hay của ngày vừa xem khi ngày mới chưa tải xong (đổi ngày không
  /// nháy).
  bool get dayLoaded => _dayHandle.loaded || _lastRows != null;

  /// Lịch sử uống của ngày đang xem đã tải xong (mới cho đánh dấu).
  bool get dayReady => _dayHandle.loaded;

  List<MemberDoseRow>? _lastRows;
  bool get loadFailed => !loaded && anyFirstLoadFailed(_handles);
  Future<void> retryLoad() => retryFailedLoads(_handles);

  HouseholdMemberData? get _memberData => _data.value.memberData(memberId);

  /// null khi người nhà đã bị xóa (màn đóng lại).
  HouseholdMember? get member => _memberData?.member;

  /// Ngày đầu chọn được: ngày thêm người nhà, kể cả khi đã tắt rồi bật lại (vẫn sửa được lần đã ghi trước khi tắt). Xem
  /// lịch sử không trừ kho; quãng đã tắt hiện như không uống, tích vào thì mới ghi.
  String get firstDay {
    final created = member?.createdDay ?? _today;
    return created.compareTo(_today) > 0 ? _today : created;
  }

  String get day => _day;
  bool get canPrev => _day.compareTo(firstDay) > 0;
  bool get canNext => _day.compareTo(_today) < 0;
  bool get isToday => _day == _today;

  /// Qua 0 giờ, quay lại app: sang ngày mới thì nghe dữ liệu của ngày mới. Đang xem hôm nay thì chuyển sang ngày mới;
  /// đang xem ngày cũ do người dùng chọn thì giữ ngày đó (giới hạn chọn ngày tính lại theo hôm nay mới).
  void refresh() {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != _today) {
      final wasToday = _day == _today;
      _today = day;
      _data.cancel();
      _data = _household.watch(day, notifyListeners);
      if (wasToday) {
        _day = day;
        _dayHandle.cancel();
        _dayHandle = _household.watchMemberDay(memberId, day, notifyListeners);
      }
    }
    notifyListeners();
  }

  void setDay(String day) {
    var d = day;
    if (d.compareTo(firstDay) < 0) d = firstDay;
    if (d.compareTo(_today) > 0) d = _today;
    if (d == _day) return;
    _day = d;
    _dayHandle.cancel();
    _dayHandle = _household.watchMemberDay(memberId, _day, notifyListeners);
    notifyListeners();
  }

  void prevDay() {
    final d = DateTime.parse(_day);
    setDay(dayKey(DateTime(d.year, d.month, d.day - 1)));
  }

  void nextDay() {
    final d = DateTime.parse(_day);
    setDay(dayKey(DateTime(d.year, d.month, d.day + 1)));
  }

  List<UlFlag> get ulFlags {
    final m = _memberData;
    if (m == null) return const [];
    return memberUlFlags(
      _safety,
      member: m.member,
      upcoming: m.upcoming,
      products: _catalog.value.products,
      ingredients: _catalog.value.ingredients,
      now: clock.now(),
    );
  }

  /// Số giờ uống và số sản phẩm của thời gian biểu người đó (bỏ lịch đang tạm ngưng), cho dòng Thời gian biểu.
  ({int hours, int products}) get timetableCounts {
    final m = _memberData;
    if (m == null) return (hours: 0, products: 0);
    final timetable = buildTimetable(m.upcoming, _today);
    return scheduleCounts([
      for (final r in timetable.rows)
        if (r.state != ScheduleRowState.paused) r.schedule,
    ]);
  }

  String nutrientNames(List<UlFlag> flags) =>
      flags.map((f) => pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId).join(', ');

  /// Các lần của ngày đang xem; ngày mới chưa tải xong thì giữ các lần của ngày vừa xem.
  List<MemberDoseRow> get rows {
    if (!_dayHandle.loaded) return _lastRows ?? const [];
    final d = _dayHandle.value;
    return _lastRows = memberDoseRows(
      day: _day,
      schedules: d.schedules,
      occurrences: d.occurrences,
      doses: d.doses,
      unitsPerServing: {for (final p in _catalog.value.products) p.product.id: p.product.unitsPerServing},
      now: clock.now(),
    );
  }

  List<DoseEntry>? _lastDeleted;

  /// Lần đã uống trong ngày đang xem của sản phẩm đã xóa hẳn (lịch mất cùng sản phẩm, lần uống giữ tên; đặc tả
  /// product-delete): chỉ xem. Ngày mới chưa tải xong thì giữ của ngày vừa xem, như [rows].
  List<DoseEntry> get deletedProductDoses {
    if (!_dayHandle.loaded) return _lastDeleted ?? const [];
    return _lastDeleted = [
      for (final d in _dayHandle.value.doses)
        if (d.productId == null) d,
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  Product? productOf(int id) {
    for (final p in _catalog.value.products) {
      if (p.product.id == id) return p.product;
    }
    return null;
  }

  /// Sản phẩm chưa có hộp nào: lần không trừ được kho ghi "Chưa có hộp", không phải "Kho đã hết".
  bool hasNoBoxes(int productId) => _catalog.value.products.any((p) => p.product.id == productId && p.boxes.isEmpty);

  /// Các lần đã qua giờ của ngày đang xem.
  List<MemberDoseRow> get _past => [
    for (final r in rows)
      if (r.state != MemberDoseState.notYet) r,
  ];

  /// Các lần chưa tới giờ của ngày đang xem: nút cả ngày không đổi các lần này (giờ sắp xếp, lần không giờ cố định là
  /// `null`, cuối cùng).
  List<int?> get upcomingTimes {
    final times = {
      for (final r in rows)
        if (r.state == MemberDoseState.notYet) r.schedule.anytime ? null : r.schedule.timeOfDay,
    };
    return [...times.whereType<int>().toList()..sort(), if (times.contains(null)) null];
  }

  /// Nút cả ngày: mọi lần đã qua giờ đều không uống thì nút là "Cả ngày đã uống".
  bool get allSkipped => _past.isNotEmpty && _past.every((r) => r.state == MemberDoseState.skipped);
  bool get hasPast => _past.isNotEmpty;

  /// Các lần cần đổi khi bấm nút cả ngày, và đổi thành đã uống hay không.
  ({List<MemberDose> doses, bool taken}) get dayToggle {
    final taken = allSkipped;
    return (
      doses: [
        for (final r in _past)
          if ((r.state == MemberDoseState.taken) != taken) (schedule: r.schedule, day: _day),
      ],
      taken: taken,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _rollover.cancel();
    _data.cancel();
    _catalog.cancel();
    _dayHandle.cancel();
    setTaken.dispose();
    delete.dispose();
    super.dispose();
  }
}
