/// ViewModel của màn Chi tiết chất (PR 6.8c), route `/nutrient/:id`: hai tổng (mức khuyến nghị và giới hạn an toàn)
/// của ngày đang xem hoặc trung bình 7 ngày, đóng góp từng mục trong ngày, cột 7 ngày.
///
/// Ngày là ngày đang xem lúc mở màn (màn mở từ Hôm nay, không đổi ngày khi màn đang mở). Báo cáo tính lại khi cache
/// nhật ký hoặc cài đặt đổi.
///
/// Mở màn khi đang xem hôm nay và chất đang vượt giới hạn an toàn: ghi chất đó là đã đọc (thẻ vượt giới hạn ở Hôm nay
/// ẩn, chuông bớt huy hiệu; đặc tả alerts-improve-1, mục D).
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart' show dayKey;

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/use_cases/daily_report_use_case.dart';

/// Một mục trong ngày góp vào chất đang xem.
sealed class NutrientContribution {
  const NutrientContribution({required this.amount, required this.countsTowardUl});

  final double amount;

  /// Lượng này tính vào giới hạn an toàn (theo phạm vi giới hạn của chất).
  final bool countsTowardUl;
}

/// Một dòng thành phần của lần uống bổ sung.
class DoseContribution extends NutrientContribution {
  const DoseContribution({
    required this.name,
    required this.servings,
    required this.formName,
    required this.formUncertain,
    required this.labelAmount,
    required this.labelUnit,
    required super.amount,
    required super.countsTowardUl,
  });

  /// null: lần uống không có tên.
  final String? name;
  final double servings;

  /// Tên dạng hợp chất (vd. magie citrat); null khi chưa rõ dạng hoặc không ghi dạng.
  final String? formName;

  /// Dạng chưa rõ (giới hạn tính theo cách thận trọng nhất).
  final bool formUncertain;

  /// Lượng và đơn vị ghi trên nhãn, khi khác cách app quy đổi.
  final double? labelAmount;
  final String? labelUnit;
}

/// Một món ăn (cộng mọi dòng của món).
class FoodContribution extends NutrientContribution {
  const FoodContribution({
    required this.name,
    required this.portionQty,
    required this.portionUnit,
    required this.fortified,
    required super.amount,
    required super.countsTowardUl,
  });

  final String name;
  final double portionQty;
  final String portionUnit;

  /// Có dòng thực phẩm tăng cường.
  final bool fortified;
}

class NutrientDetailViewModel extends ChangeNotifier {
  NutrientDetailViewModel({
    required this.nutrientId,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required ViewedDayRepository viewedDay,
    required ReferencePack pack,
  }) : _pack = pack,
       _reports = DailyReportUseCase(pack),
       _settingsRepo = settings,
       _isToday = dayKey(viewedDay.day) == dayKey(clock.now()) {
    _settings = settings.watch(_changed);
    _day = journalDay.watchDay(viewedDay.day, _changed);
    _markSeenOnce();
  }

  final SettingsRepository _settingsRepo;
  final bool _isToday;
  bool _seenMarked = false;

  /// Một lần, khi đã đọc xong: chất đang vượt trong ngày (theo id của chính nó hoặc chất giới hạn của nó, vd. retinol
  /// của vitamin A) thì ghi đã đọc.
  void _markSeenOnce() {
    if (_seenMarked || !loaded) return;
    _seenMarked = true;
    if (!_isToday) return;
    _ensureReports();
    final ids = {nutrientId, ?def?.ulKey};
    final hit = [
      for (final f in _daily?.ulFlags ?? const <UlFlag>[])
        if (f.kind == UlFlagKind.daily && ids.contains(f.nutrientId)) f.nutrientId,
    ];
    if (hit.isNotEmpty) unawaited(_settingsRepo.markUlSeen(clock.now(), hit));
  }

  final String nutrientId;
  final ReferencePack _pack;
  final DailyReportUseCase _reports;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<DayJournalData> _day;

  DailyReport? _daily;
  PeriodReport? _period;
  bool _reportsFresh = false;

  void _changed() {
    _reportsFresh = false;
    notifyListeners();
    _markSeenOnce();
  }

  void _ensureReports() {
    if (_reportsFresh) return;
    _reportsFresh = true;
    final p = _settings.value.profile;
    if (p == null || !_day.loaded) {
      _daily = null;
      _period = null;
      return;
    }
    _daily = _reports.daily(p, _day.value);
    _period = _reports.period7(p, _day.value);
  }

  /// Cache cài đặt và nhật ký đã đọc xong.
  bool get loaded => _settings.loaded && _day.loaded;

  /// null khi gói dữ liệu không có chất này.
  NutrientDef? get def => _pack.nutrients[nutrientId];

  bool get caution => _settings.value.caution;

  /// Nhóm tham chiếu theo hồ sơ; null khi chưa có hồ sơ.
  GroupDef? get group {
    final p = _settings.value.profile;
    return p == null ? null : driGroupDefFor(_pack, p);
  }

  /// Trạng thái của chất trong ngày đang xem.
  NutrientStatus? get todayStatus {
    _ensureReports();
    return _daily?.nutrients.where((n) => n.nutrientId == nutrientId).firstOrNull;
  }

  /// Trạng thái trung bình 7 ngày (chỉ ngày có ghi).
  NutrientStatus? get periodStatus {
    _ensureReports();
    return _period?.nutrients.where((n) => n.nutrientId == nutrientId).firstOrNull;
  }

  /// Số ngày có ghi trong 7 ngày.
  int get loggedDaysCount {
    _ensureReports();
    return _period?.loggedDaysCount ?? 0;
  }

  /// Chất có giới hạn an toàn tính theo phạm vi riêng (không phải mọi nguồn).
  bool get hasScopedUl {
    final d = def;
    return d != null && (d.ulScope != UlScope.total || d.ulKey != null);
  }

  // Hai danh sách dưới tính một lần cho mỗi bản dữ liệu ngày (getter đọc trong build; rà soát P2-1).
  DayJournalData? _sevenDaysFor;
  List<({DateTime day, double amount})> _sevenDays = const [];
  DayJournalData? _contributionsFor;
  List<NutrientContribution> _contributions = const [];

  /// Lượng của chất theo từng ngày trong 7 ngày tới ngày đang xem (ngày cuối là ngày đang xem).
  List<({DateTime day, double amount})> get sevenDays {
    final data = _day.value;
    if (!identical(data, _sevenDaysFor)) {
      _sevenDaysFor = data;
      _sevenDays = List.unmodifiable([
        for (final d in data.window7Days)
          (day: d.day, amount: d.items.fold<double>(0, (s, it) => s + it.amount(nutrientId))),
      ]);
    }
    return _sevenDays;
  }

  /// Các mục trong ngày góp vào chất, nhiều nhất trước.
  List<NutrientContribution> get contributions {
    final data = _day.value;
    if (!identical(data, _contributionsFor)) {
      _contributionsFor = data;
      _contributions = List.unmodifiable(_computeContributions(data));
    }
    return _contributions;
  }

  List<NutrientContribution> _computeContributions(DayJournalData data) {
    final d = def;
    if (d == null) return const [];
    final list = <NutrientContribution>[];

    for (final dose in data.doses) {
      for (final l in dose.lines) {
        final amt = l.amounts[d.id] ?? 0;
        if (amt <= 0) continue;
        final form = l.form;
        final known = form != null && form != NutrientForm.unknown;
        list.add(
          DoseContribution(
            name: dose.name,
            servings: dose.servings,
            formName: known ? (_pack.compoundMeta[d.id]?[form]?.nameVi ?? form) : null,
            formUncertain: !known && l.uncertain,
            labelAmount: l.labelUnit == null ? null : l.labelAmount,
            labelUnit: l.labelAmount == null ? null : l.labelUnit,
            amount: amt,
            countsTowardUl: lineCountsTowardUl(d, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts),
          ),
        );
      }
    }

    for (final f in data.foods) {
      var sum = 0.0;
      var countsUl = false;
      var fortified = false;
      for (final l in f.lines) {
        if (lineCountsTowardUl(d, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts)) countsUl = true;
        final amt = l.amounts[d.id] ?? 0;
        if (amt <= 0) continue;
        sum += amt;
        if (l.source == IntakeSource.fortified) fortified = true;
      }
      if (sum <= 0) continue;
      list.add(
        FoodContribution(
          name: f.name,
          portionQty: f.portionQty,
          portionUnit: f.portionUnit,
          fortified: fortified,
          amount: sum,
          countsTowardUl: countsUl,
        ),
      );
    }

    list.sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  @override
  void dispose() {
    _settings.cancel();
    _day.cancel();
    super.dispose();
  }
}
