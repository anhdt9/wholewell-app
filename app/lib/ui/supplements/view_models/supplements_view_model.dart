/// ViewModel của tab Bổ sung (PR 6.7b): kho từng sản phẩm, lần uống theo lịch hôm nay, tóm tắt thời gian biểu, sản phẩm
/// có lịch vượt giới hạn hoặc có lưu ý theo lịch.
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
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';

export '../../../domain/timetable.dart' show PausedGroup, Timetable;

class SupplementsViewModel extends ChangeNotifier {
  SupplementsViewModel({
    required SupplementRepository supplements,
    required ScheduleRepository schedules,
    required SettingsRepository settings,
    required ReferencePack pack,
  }) : _supplementsRepo = supplements,
       _schedulesRepo = schedules,
       _settingsRepo = settings,
       _pack = pack,
       _safety = ScheduleSafetyUseCase(pack);

  final SupplementRepository _supplementsRepo;
  final ScheduleRepository _schedulesRepo;
  final SettingsRepository _settingsRepo;
  final ReferencePack _pack;
  final ScheduleSafetyUseCase _safety;

  CacheHandle<SupplementCatalog>? _catalog;
  CacheHandle<ScheduleDay>? _today;
  CacheHandle<List<Schedule>>? _upcoming;
  String _day = '';
  CacheHandle<List<UnmarkedDose>>? _unmarked;
  CacheHandle<SettingsData>? _settings;

  /// Bắt đầu nghe (gọi lại không sao).
  void activate() {
    if (_catalog != null) return;
    _catalog = _supplementsRepo.watchCatalog(notifyListeners);
    final today = _day = dayKey(clock.now());
    _today = _schedulesRepo.watchDay(today, notifyListeners);
    _upcoming = _schedulesRepo.watchFrom(today, notifyListeners);
    _unmarked = _schedulesRepo.watchUnmarked(today, notifyListeners);
    _settings = _settingsRepo.watch(notifyListeners);
  }

  bool get loaded => _catalog?.loaded ?? false;

  /// Đọc danh sách sản phẩm lỗi.
  bool get failed => _catalog?.error != null;

  List<ProductSummary> get products => _catalog?.value.products ?? const [];

  /// Lịch hôm nay của mọi sản phẩm.
  List<Schedule> get schedules => _today?.value.schedules ?? const [];

  /// Thời gian biểu hằng ngày (giờ đang có lịch, lịch đang tạm dừng).
  Timetable get timetable => buildTimetable(_upcoming?.value ?? const [], _day);

  /// Số lần theo lịch của các ngày trước chưa đánh dấu.
  int get unmarkedCount => _unmarked?.value.length ?? 0;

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

  /// Tên các chất vượt giới hạn an toàn theo lịch hôm nay (cộng lịch của mọi sản phẩm, không tính thức ăn), chất vượt
  /// nhiều nhất trước; rỗng khi không có chất nào vượt hoặc chưa có hồ sơ.
  List<String> get overLimitNutrients => [
    for (final f in _safety.scheduleUlFlags(
      profile: _settings?.value.profile,
      schedules: schedules,
      products: products,
      ingredients: _catalog?.value.ingredients ?? const {},
    ))
      _pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
  ];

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
    _upcoming?.cancel();
    _unmarked?.cancel();
    _settings?.cancel();
    super.dispose();
  }
}
