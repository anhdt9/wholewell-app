/// Tổng các chất theo lịch uống của chủ máy (đặc tả tong-chat-theo-lich).
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/schedule_totals_use_case.dart' show ScheduleTotalsUseCase;
import '../../common/view_models/schedule_totals_view_model.dart';
import '../../core/midnight_timer.dart';

class OwnScheduleTotalsViewModel extends ScheduleTotalsViewModel {
  OwnScheduleTotalsViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
  }) : _useCase = ScheduleTotalsUseCase(pack),
       _schedules = schedules,
       _today = dayKey(clock.now()) {
    _midnight = MidnightTimer(_rollDay);
    _upcoming = schedules.watchFrom(_today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
  }

  @override
  final ReferencePack pack;
  final ScheduleTotalsUseCase _useCase;
  final ScheduleRepository _schedules;
  late final MidnightTimer _midnight;

  /// Hôm nay (`YYYY-MM-DD`): xét 7 ngày từ ngày này.
  String _today;

  late CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  bool _disposed = false;

  /// Qua 0 giờ: xét 7 ngày từ ngày mới.
  void _rollDay() {
    _today = dayKey(clock.now());
    final old = _upcoming;
    _upcoming = _schedules.watchFrom(_today, notifyListeners);
    old.cancel();
    notifyListeners();
  }

  @override
  bool get loaded => _upcoming.loaded && _catalog.loaded && _settings.loaded;
  @override
  bool get failed => _upcoming.error != null || _catalog.error != null || _settings.error != null;

  @override
  Future<void> retry() async {
    await retryFailedLoads([_upcoming, _catalog, _settings]);
    if (!_disposed) notifyListeners();
  }

  @override
  String? get memberName => null;
  @override
  bool get limitsChecked => _settings.value.profile != null;
  @override
  bool get gone => false;

  (List<Schedule>, SupplementCatalog, Profile?, String)? _memoKey;
  ScheduleTotals _memo = ScheduleTotals.empty;

  /// Tính lại khi lịch, sản phẩm, hồ sơ hay ngày đổi.
  @override
  ScheduleTotals get totals {
    final (schedules, catalog, profile) = (_upcoming.value, _catalog.value, _settings.value.profile);
    if (_memoKey case (final s, final c, final p, final d)
        when identical(s, schedules) && identical(c, catalog) && identical(p, profile) && d == _today) {
      return _memo;
    }
    _memoKey = (schedules, catalog, profile, _today);
    return _memo = _useCase(
      subject: profile,
      schedules: schedules,
      products: catalog.products,
      ingredients: catalog.ingredients,
      today: _today,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _midnight.cancel();
    _upcoming.cancel();
    _catalog.cancel();
    _settings.cancel();
    super.dispose();
  }
}
