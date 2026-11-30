/// ViewModel của tab Hôm nay và nút đổi ngày của màn chính (PR 6.8d).
///
/// Nghe nhật ký và lịch của ngày đang xem, danh mục bổ sung, cài đặt, trạng thái Drive. Báo cáo ngày tính lại khi
/// cache đổi. Nước có kênh báo riêng (`waterChanges`, PR 7): ghi nước chỉ dựng lại thẻ Nước, không tính lại báo cáo.
/// Phần theo lịch (cờ vượt giới hạn theo lịch, câu nhắc lịch, lần uống kế tiếp, "Bạn có biết") chỉ có khi đang xem
/// hôm nay.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/use_cases/daily_report_use_case.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../schedule/view_models/scheduled_dose_actions.dart';

export '../../../domain/schedule_phase.dart';
export '../../schedule/view_models/scheduled_dose_actions.dart';

/// Lượng nước mặc định của nút nhanh khi chưa ghi nước lần nào.
const _defaultWaterMl = 250.0;

class TodayViewModel extends ChangeNotifier {
  TodayViewModel({
    required ViewedDayRepository viewedDay,
    required JournalDayRepository journalDay,
    required SettingsRepository settings,
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SupplementDoseRepository doses,
    required BackupRepository backup,
    required this.pack,
  }) : _viewedDay = viewedDay,
       _journalDay = journalDay,
       _scheduleRepo = schedules,
       _settingsRepo = settings,
       _backup = backup,
       _reports = DailyReportUseCase(pack),
       _safety = ScheduleSafetyUseCase(pack),
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay) {
    _settings = settings.watch(_changed);
    _catalog = supplements.watchCatalog(_changed);
    _backup.addListener(notifyListeners);
    _viewedDay.addListener(_onDayChanged);
    _watchDay();
    quickAddWater = Command0(_quickAddWater);
    resolvePendingDriveDelete = Command1(
      (interactive) => _backup.resolvePendingDriveDelete(interactiveSignIn: interactive),
    );
  }

  final ReferencePack pack;
  final ViewedDayRepository _viewedDay;
  final JournalDayRepository _journalDay;
  final ScheduleRepository _scheduleRepo;
  final SettingsRepository _settingsRepo;
  final BackupRepository _backup;
  final DailyReportUseCase _reports;
  final ScheduleSafetyUseCase _safety;

  /// Ghi lần uống theo lịch từ thẻ lần uống kế tiếp, và hoàn tác.
  final ScheduledDoseActions actions;

  /// Ghi nhanh lượng nước của lần gần nhất; kết quả là mã lần ghi (để hoàn tác).
  late final Command0<int> quickAddWater;

  /// Thẻ chờ xóa Drive: `true` đăng nhập lại để xóa, `false` bỏ cờ. Kết quả `true` khi xong.
  late final Command1<bool, bool> resolvePendingDriveDelete;

  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<SupplementCatalog> _catalog;
  CacheHandle<DayJournalData>? _journal;
  CacheHandle<List<WaterRecord>>? _water;
  CacheHandle<ScheduleDay>? _schedules;
  final _waterChanges = _Notifier();
  bool _hadWater = false;
  bool _disposed = false;

  /// Báo khi nước của ngày đang xem hoặc lượng của nút nhanh đổi (thẻ Nước nghe riêng).
  Listenable get waterChanges => _waterChanges;

  DailyReport? _report;
  bool _reportFresh = false;
  double _lastWaterMl = _defaultWaterMl;
  int _waterReadSeq = 0;

  void _watchDay() {
    _journal?.cancel();
    _water?.cancel();
    _schedules?.cancel();
    final day = _viewedDay.day;
    _journal = _journalDay.watchDay(day, _changed);
    _water = _journalDay.watchWater(day, _onWater);
    _schedules = _scheduleRepo.watchDay(dayKey(day), _changed);
    _reportFresh = false;
    _hadWater = hasWater;
    unawaited(_readLastWater());
  }

  void _onDayChanged() {
    _watchDay();
    notifyListeners();
  }

  /// Nước đổi: chỉ báo thẻ Nước; báo cả màn khi ngày vừa có hoặc hết nước (thẻ gợi ý khi chưa ghi gì).
  void _onWater() {
    unawaited(_readLastWater());
    _waterChanges.notify();
    final has = hasWater;
    if (has != _hadWater) {
      _hadWater = has;
      notifyListeners();
    }
  }

  void _changed() {
    _reportFresh = false;
    notifyListeners();
  }

  Future<void> _readLastWater() async {
    final seq = ++_waterReadSeq;
    final res = await _journalDay.lastWaterMl();
    if (_disposed || seq != _waterReadSeq) return;
    final ml = switch (res) {
      Ok(:final value) => value ?? _defaultWaterMl,
      Err() => _lastWaterMl,
    };
    if (ml == _lastWaterMl) return;
    _lastWaterMl = ml;
    _waterChanges.notify();
  }

  /// Lần đọc nhật ký, cài đặt hoặc lịch gần nhất lỗi (số cũ giữ nguyên trên màn).
  bool get readFailed =>
      _journal?.error != null || _water?.error != null || _settings.error != null || _schedules?.error != null;

  /// Đọc lại nhật ký, cài đặt và lịch sau lỗi đọc ("Thử lại").
  Future<void> retryRead() async {
    for (final h in <CacheHandle<Object?>?>[_journal, _water, _settings, _schedules]) {
      try {
        await h?.refresh();
      } on Exception {
        // Lỗi giữ trong [readFailed].
      }
    }
  }

  DayJournalData get _data => _journal?.value ?? DayJournalData.empty;
  SettingsData get _s => _settings.value;
  List<Schedule> get _daySchedules => _schedules?.value.schedules ?? const [];

  // ---------------------------------------------------------------------------------------------------------------
  // Ngày đang xem

  DateTime get day => _viewedDay.day;
  bool get viewingToday => dayKey(_viewedDay.day) == dayKey(clock.now());

  /// Đổi ngày đang xem (không quá hôm nay).
  void setDay(DateTime d) => _viewedDay.setDay(d);

  void resetToToday() => _viewedDay.setDay(clock.now());

  // ---------------------------------------------------------------------------------------------------------------
  // Báo cáo và cài đặt

  /// Đã đọc xong cài đặt và nhật ký của ngày đang xem.
  bool get loaded => _settings.loaded && (_journal?.loaded ?? false);

  /// Báo cáo của ngày đang xem; null khi chưa có hồ sơ.
  DailyReport? get report {
    if (!_reportFresh) {
      _reportFresh = true;
      final p = _s.profile;
      _report = p == null ? null : _reports.daily(p, _data);
    }
    return _report;
  }

  bool get caution => _s.caution;
  bool get hideCalories => _s.hideCalories ?? false;

  /// Tuổi mới sau khi app tự tăng tuổi (hiện dòng nhắc); null khi không nhắc.
  int? get ageBumpedNotice => _s.ageBumpedNotice;

  bool get pendingDriveDelete => _backup.pendingDriveDelete;
  bool get pendingDriveDeleteNeedsReauth => _backup.pendingDriveDeleteNeedsReauth;

  // ---------------------------------------------------------------------------------------------------------------
  // Mục trong ngày

  /// Có món hoặc lần uống bổ sung trong ngày.
  bool get hasIntake => _data.foods.isNotEmpty || _data.doses.isNotEmpty;
  bool get hasDoses => _data.doses.isNotEmpty;
  bool get hasWorkouts => _data.workouts.isNotEmpty;
  List<WaterRecord> get _waters => _water?.value ?? const [];
  bool get hasWater => _waters.isNotEmpty;
  double get waterTotalMl => _waters.fold<double>(0, (s, w) => s + w.ml);

  /// Lượng của nút ghi nước nhanh (lần gần nhất, mặc định 250 ml).
  double get quickWaterMl => _lastWaterMl;

  /// Xóa lần ghi nước [id] (Hoàn tác của nút nhanh).
  Future<Result<void>> undoWater(int id) => _journalDay.deleteWater(id);

  Future<Result<int>> _quickAddWater() {
    final now = clock.now();
    final d = _viewedDay.day;
    final at = viewingToday
        ? DateTime(d.year, d.month, d.day, now.hour, now.minute, now.second)
        : DateTime(d.year, d.month, d.day, 12);
    return _journalDay.addWater(at, _lastWaterMl);
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Lịch uống (chỉ khi đang xem hôm nay)

  /// Lịch của ngày đang xem (rỗng khi không phải hôm nay).
  List<Schedule> get todaySchedules => viewingToday ? _daySchedules : const [];

  /// Lịch hôm nay chưa đánh dấu (đã uống hoặc bỏ qua), theo giờ.
  List<Schedule> get pendingSchedules {
    final marked = {for (final o in _schedules?.value.occurrences ?? const <Occurrence>[]) o.scheduleId};
    return [
      for (final s in todaySchedules)
        if (!marked.contains(s.id)) s,
    ];
  }

  Product? productOf(int productId) {
    for (final p in _catalog.value.products) {
      if (p.product.id == productId) return p.product;
    }
    return null;
  }

  /// Cờ vượt giới hạn an toàn: của ngày và (khi xem hôm nay) theo tổng lịch hằng ngày.
  List<UlFlag> get ulFlags => [
    ...?report?.ulFlags,
    if (viewingToday)
      ..._safety.ulFlags(
        profile: _s.profile,
        schedules: _daySchedules,
        products: _catalog.value.products,
        ingredients: _catalog.value.ingredients,
      ),
  ];

  List<ScheduleNotice> get _allNotices =>
      _safety.notices(schedules: _daySchedules, ingredients: _catalog.value.ingredients, dayTimes: _s.dayTimes);

  /// Câu nhắc lịch (mức "notice") khi xem hôm nay.
  List<ScheduleNotice> get scheduleNotices => viewingToday
      ? [
          for (final n in _allNotices)
            if (n.severity == 'notice') n,
        ]
      : const [];

  /// Bộ câu nhắc lịch hiện tại đã được thu gọn.
  bool noticesCollapsed(List<ScheduleNotice> notices) =>
      ScheduleSafetyUseCase.signature(notices) == _s.uiState[UiStateKeys.dismissedScheduleNoticeSig];

  /// Câu "Bạn có biết" của ngày; null khi không hiện.
  ScheduleRule? tipRule({required bool hasUlWarnings}) => _safety.tipRule(
    day: _viewedDay.day,
    isViewingToday: viewingToday,
    dayTimes: _s.dayTimes,
    hasUlWarnings: hasUlWarnings,
    tipHidden: _s.uiState[UiStateKeys.hiddenTipDay] == dayKey(_viewedDay.day),
    notices: _allNotices,
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
  );

  // Trạng thái giao diện: ghi lỗi thì bỏ qua như trước (lần sau vẫn hiện lại).

  Future<void> dismissScheduleNotices(List<ScheduleNotice> notices) =>
      _settingsRepo.dismissScheduleNotices(ScheduleSafetyUseCase.signature(notices));

  Future<void> hideTipForToday() => _settingsRepo.hideTipForDay(dayKey(_viewedDay.day));

  Future<void> dismissAgeBumpedNotice() => _settingsRepo.dismissAgeBumpedNotice();

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    _catalog.cancel();
    _journal?.cancel();
    _water?.cancel();
    _schedules?.cancel();
    _waterChanges.dispose();
    _backup.removeListener(notifyListeners);
    _viewedDay.removeListener(_onDayChanged);
    actions.dispose();
    quickAddWater.dispose();
    resolvePendingDriveDelete.dispose();
    super.dispose();
  }
}

/// `ChangeNotifier` báo từ ngoài lớp (kênh riêng của thẻ Nước).
class _Notifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
