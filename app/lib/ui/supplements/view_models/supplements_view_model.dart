/// ViewModel của tab Bổ sung (PR 6.7b): kho từng sản phẩm, lần uống theo lịch hôm nay, sản phẩm có lịch vượt giới hạn
/// hoặc có lưu ý theo lịch.
///
/// Sản phẩm (không gồm đã lưu trữ) và thành phần đọc từ `SupplementRepository`, lịch hôm nay thật từ
/// `ScheduleRepository`, hồ sơ và giờ trong ngày từ cache cài đặt. Chỉ bắt đầu nghe khi tab mở (`activate`).
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';

class SupplementsViewModel extends ChangeNotifier {
  SupplementsViewModel({
    required SupplementRepository supplements,
    required ScheduleRepository schedules,
    required SettingsRepository settings,
    required ReferencePack pack,
  }) : _supplementsRepo = supplements,
       _schedulesRepo = schedules,
       _settingsRepo = settings,
       _safety = ScheduleSafetyUseCase(pack);

  final SupplementRepository _supplementsRepo;
  final ScheduleRepository _schedulesRepo;
  final SettingsRepository _settingsRepo;
  final ScheduleSafetyUseCase _safety;

  CacheHandle<SupplementCatalog>? _catalog;
  CacheHandle<ScheduleDay>? _today;
  CacheHandle<SettingsData>? _settings;

  /// Bắt đầu nghe (gọi lại không sao).
  void activate() {
    if (_catalog != null) return;
    _catalog = _supplementsRepo.watchCatalog(notifyListeners);
    _today = _schedulesRepo.watchDay(dayKey(clock.now()), notifyListeners);
    _settings = _settingsRepo.watch(notifyListeners);
  }

  bool get loaded => _catalog?.loaded ?? false;

  /// Đọc danh sách sản phẩm lỗi.
  bool get failed => _catalog?.error != null;

  List<ProductSummary> get products => _catalog?.value.products ?? const [];

  /// Lịch hôm nay của mọi sản phẩm.
  List<Schedule> get schedules => _today?.value.schedules ?? const [];

  OccurrenceStatus? statusOf(Schedule s) {
    for (final o in _today?.value.occurrences ?? const <Occurrence>[]) {
      if (o.scheduleId == s.id) return o.status;
    }
    return null;
  }

  String? productName(int productId) {
    for (final p in products) {
      if (p.product.id == productId) return p.product.name;
    }
    return null;
  }

  /// Sản phẩm có lịch hôm nay mà lịch hôm nay vượt giới hạn an toàn.
  Set<int> get overLimitProducts {
    final flags = _safety.ulFlags(
      profile: _settings?.value.profile,
      schedules: schedules,
      products: products,
      ingredients: _catalog?.value.ingredients ?? const {},
    );
    return flags.isEmpty ? const {} : {for (final s in schedules) s.productId};
  }

  /// Sản phẩm có lưu ý theo lịch hôm nay (không gồm gợi ý).
  Set<int> get noticeProducts => {
    for (final n in _safety.notices(
      schedules: schedules,
      ingredients: _catalog?.value.ingredients ?? const {},
      dayTimes: _settings?.value.dayTimes ?? const DayTimesSettings(),
    ))
      if (n.severity == 'notice') ...n.productIds,
  };

  /// Đọc lại danh sách sau khi lỗi.
  Future<void> retry() async {
    try {
      await _catalog?.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _catalog?.cancel();
    _today?.cancel();
    _settings?.cancel();
    super.dispose();
  }
}
