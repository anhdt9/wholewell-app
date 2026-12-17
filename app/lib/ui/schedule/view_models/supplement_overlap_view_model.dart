/// ViewModel của màn Chất có trong nhiều sản phẩm (đặc tả overlap-and-food-preview): mỗi chất có trong từ 2 sản phẩm
/// đang có lịch, lượng theo lịch mỗi ngày của từng sản phẩm, tổng và giới hạn an toàn.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/supplement_overlap_use_case.dart';
import '../../core/midnight_timer.dart';

export '../../../domain/use_cases/supplement_overlap_use_case.dart' show NutrientOverlap, OverlapUlScope;

class SupplementOverlapViewModel extends ChangeNotifier {
  SupplementOverlapViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
  }) : _useCase = SupplementOverlapUseCase(pack),
       _schedules = schedules,
       today = dayKey(clock.now()) {
    _midnight = MidnightTimer(_rollDay);
    _upcoming = schedules.watchFrom(today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
  }

  final ReferencePack pack;
  final SupplementOverlapUseCase _useCase;

  final ScheduleRepository _schedules;
  late final MidnightTimer _midnight;

  /// Qua 0 giờ: xét 7 ngày từ ngày mới.
  void _rollDay() {
    today = dayKey(clock.now());
    final old = _upcoming;
    _upcoming = _schedules.watchFrom(today, notifyListeners);
    old.cancel();
    _memoSchedules = null;
    notifyListeners();
  }

  /// Hôm nay (`YYYY-MM-DD`): xét 7 ngày từ ngày này.
  String today;

  late CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  bool _disposed = false;

  bool get loaded => _upcoming.loaded && _catalog.loaded && _settings.loaded;
  bool get failed => _upcoming.error != null || _catalog.error != null || _settings.error != null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    await retryFailedLoads([_upcoming, _catalog, _settings]);
    if (!_disposed) notifyListeners();
  }

  List<Schedule>? _memoSchedules;
  SupplementCatalog? _memoCatalog;
  Profile? _memoProfile;
  List<NutrientOverlap> _memo = const [];

  /// Các chất trùng; tính lại khi lịch, sản phẩm hay hồ sơ đổi.
  List<NutrientOverlap> get overlaps {
    final schedules = _upcoming.value;
    final catalog = _catalog.value;
    final profile = _settings.value.profile;
    if (identical(schedules, _memoSchedules) && identical(catalog, _memoCatalog) && identical(profile, _memoProfile)) {
      return _memo;
    }
    _memoSchedules = schedules;
    _memoCatalog = catalog;
    _memoProfile = profile;
    return _memo = _useCase.byNutrient(
      profile: profile,
      schedules: schedules,
      products: catalog.products,
      ingredients: catalog.ingredients,
      today: today,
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
