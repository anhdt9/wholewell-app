/// ViewModel của màn Chi tiết chất (PR 6.8c), route `/nutrient/:id`: hai tổng (mức khuyến nghị và giới hạn an toàn)
/// của ngày đang xem hoặc trung bình 7 ngày, đóng góp từng mục trong ngày, cột 7 ngày; lịch sử 30 ngày đọc lười khi
/// người dùng chọn (đặc tả nutrient-history-30d).
///
/// Ngày là ngày đang xem lúc mở màn (màn mở từ Hôm nay, không đổi ngày khi màn đang mở). Báo cáo tính lại khi cache
/// nhật ký hoặc cài đặt đổi.
///
/// Mở màn khi đang xem hôm nay và chất đang vượt giới hạn an toàn: ghi chất đó là đã đọc (thẻ vượt giới hạn ở Hôm nay
/// ẩn, chuông bớt huy hiệu; đặc tả alerts-improve-1, mục D).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart' show DoseEntry, FoodEntry, Product, dayKey;

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/form_highlight.dart';
import '../../../domain/models/food_data_coverage.dart';
import '../../../domain/supplement_label_parser.dart';
import '../../../domain/use_cases/daily_report_use_case.dart';
import '../../../domain/use_cases/nutrient_history_use_case.dart';
import '../../../domain/home_recipe_food.dart' show isEstimateFoodRef;

export '../../../domain/form_highlight.dart' show FormName;
export '../../../domain/use_cases/nutrient_history_use_case.dart' show NutrientHistoryDay, nutrientHistoryDays;

/// Một mục trong ngày góp vào chất đang xem.
sealed class NutrientContribution {
  const NutrientContribution({required this.at, required this.amount, required this.countsTowardUl});

  /// Giờ ghi của lần uống hoặc món.
  final DateTime at;
  final double amount;

  /// Lượng này tính vào giới hạn an toàn (theo phạm vi giới hạn của chất).
  final bool countsTowardUl;
}

/// Một dòng thành phần của lần uống bổ sung.
class DoseContribution extends NutrientContribution {
  const DoseContribution({
    required this.doseId,
    required this.productId,
    required super.at,
    required this.name,
    required this.servings,
    required this.formName,
    required this.formCode,
    required this.formUncertain,
    required this.labelAmount,
    required this.labelUnit,
    required super.amount,
    required super.countsTowardUl,
    this.formNames = const [],
  });

  final int doseId;

  /// null: lần uống không theo sản phẩm đã lưu.
  final int? productId;

  /// null: lần uống không có tên.
  final String? name;
  final double servings;

  /// Chữ nêu dạng in trên nhãn, hoặc tên hợp chất trong gói dữ liệu (vd. canxi carbonat); null khi không có.
  final String? formName;

  /// Mã dạng do app xếp khi không có [formName] (vd. `beta_carotene`): màn đổi sang tên bằng `vitaminFormName`, không
  /// hiện mã; null khi chưa rõ dạng hoặc không ghi dạng.
  final String? formCode;

  /// Dạng chưa rõ (giới hạn tính theo cách thận trọng nhất).
  final bool formUncertain;

  /// Lượng và đơn vị ghi trên nhãn, khi khác cách app quy đổi.
  final double? labelAmount;
  final String? labelUnit;

  /// Các tên trong chữ dạng trên nhãn, kèm kết quả so với danh sách làm nổi bật và câu chuyển đổi (đặc tả
  /// dang-chat-hap-thu); rỗng khi nhãn không ghi dạng.
  final List<FormName> formNames;

  /// Có tên là dạng cơ thể chuyển sang dạng hoạt động (vd. cyanocobalamin).
  bool get converts => formNames.any((n) => n.conversion != null);
}

/// Một dạng ở mục "Dạng được làm nổi bật" của Chi tiết chất.
class HighlightFormItem {
  const HighlightFormItem({required this.nameVi, required this.active, this.noteVi, this.url, this.pageName});

  final String nameVi;

  /// NIH ODS gọi là dạng hoạt động: dưới tên ghi "Dạng hoạt động".
  final bool active;

  /// Câu NIH ODS đi kèm (vd. "Không gây đỏ bừng da."); null khi không có.
  final String? noteVi;

  /// Trang NIH ODS và tên trang cho dòng "Nguồn"; null khi mục không có câu NIH ODS.
  final String? url;
  final String? pageName;
}

/// Một câu tham khảo có nguồn NIH ODS (câu chuyển đổi, câu so sánh dạng).
class FormReference {
  const FormReference({required this.textVi, required this.url, required this.pageName, this.amountNote});

  final String textVi;
  final String url;
  final String pageName;

  /// Ghi chú về lượng app tính ([FormAmountNote.same] hay [FormAmountNote.vitaminE]); null khi không cần.
  final FormAmountNote? amountNote;
}

/// Ghi chú về lượng app tính dưới câu so sánh dạng.
enum FormAmountNote {
  /// "Lượng app tính không đổi theo dạng."
  same,

  /// Vitamin E: "App đã tính theo dạng trên nhãn khi nhãn ghi rõ."
  vitaminE,
}

/// Một món ăn (cộng mọi dòng của món).
class FoodContribution extends NutrientContribution {
  const FoodContribution({
    required this.entryId,
    required super.at,
    required this.name,
    required this.portionQty,
    required this.portionUnit,
    required this.fortified,
    this.estimate = false,
    required super.amount,
    required super.countsTowardUl,
  });

  /// Món là ước tính (công thức mẫu, món nhà nấu).
  final bool estimate;

  final int entryId;
  final String name;
  final double portionQty;
  final String portionUnit;

  /// Có dòng thực phẩm tăng cường.
  final bool fortified;
}

/// Một lần uống hoặc một món trong nhóm (cộng mọi dòng cùng chất của lần đó).
class ContributionOccurrence {
  const ContributionOccurrence({required this.first, required this.amount});

  /// Dòng đầu của lần này (giờ, khẩu phần, lượng món).
  final NutrientContribution first;
  final double amount;
}

/// Các mục giống nhau trong ngày gộp thành một dòng (đặc tả later-batch-1, mục 2): lần uống cùng sản phẩm (không có
/// sản phẩm thì cùng tên), món cùng tên; dòng tính và không tính vào giới hạn không chung nhóm.
class ContributionGroup {
  const ContributionGroup({required this.key, required this.name, required this.lines, required this.occurrences});

  /// Khóa gộp (giữ trạng thái mở của nhóm khi dữ liệu ngày đổi).
  final Object key;

  /// Tên hiển thị; null: lần uống không có tên ("Bổ sung").
  final String? name;

  /// Mọi dòng của nhóm, sớm trước.
  final List<NutrientContribution> lines;

  /// Từng lần uống hoặc món, sớm trước.
  final List<ContributionOccurrence> occurrences;

  NutrientContribution get first => lines.first;
  bool get isDose => first is DoseContribution;
  bool get countsTowardUl => first.countsTowardUl;

  /// Số lần (theo lần uống hoặc món, không theo dòng).
  int get count => occurrences.length;
  double get amount => lines.fold(0, (s, l) => s + l.amount);

  /// Món có dòng thực phẩm tăng cường.
  bool get fortified => lines.any((l) => l is FoodContribution && l.fortified);
}

class NutrientDetailViewModel extends ChangeNotifier {
  NutrientDetailViewModel({
    required this.nutrientId,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required ViewedDayRepository viewedDay,
    required ReferencePack pack,
    SupplementRepository? supplements,
    FoodDataCoverage foodDataCoverage = FoodDataCoverage.none,
  }) : _pack = pack,
       _coverage = foodDataCoverage,
       _reports = DailyReportUseCase(pack),
       _historyUseCase = NutrientHistoryUseCase(pack),
       _journalDay = journalDay,
       _settingsRepo = settings,
       day = viewedDay.day,
       openedAt = clock.now() {
    _settings = settings.watch(_changed);
    _dayData = journalDay.watchDay(day, _journalChanged);
    _catalog = supplements?.watchCatalog(_changed, includeArchived: true);
    _markSeenOnce();
  }

  /// Ngày đang xem lúc mở màn.
  final DateTime day;

  /// Lúc mở màn: mốc để gọi [day] là hôm nay, hôm qua hay ngày khác.
  final DateTime openedAt;

  bool get isToday => dayKey(day) == dayKey(openedAt);
  bool get isYesterday => dayKey(day) == dayKey(DateTime(openedAt.year, openedAt.month, openedAt.day - 1));

  final FoodDataCoverage _coverage;

  /// Sản phẩm: tên cho lần uống không lưu tên, đơn vị của lượng uống; null khi không có repository (test cũ).
  CacheHandle<SupplementCatalog>? _catalog;

  /// Sản phẩm [id] trong kho, kể cả đã cất; null khi không có.
  Product? product(int? id) => _catalog?.value.products.where((s) => s.product.id == id).firstOrNull?.product;

  /// Thư viện món hầu như không có số liệu chất này: Chi tiết chất có dòng ghi chú (đặc tả later-batch-1, mục 4).
  bool get lacksFoodData => _coverage.lacksFoodData(nutrientId);

  final SettingsRepository _settingsRepo;
  bool _seenMarked = false;

  /// Một lần, khi đã đọc xong: chất đang vượt trong ngày (theo id của chính nó hoặc chất giới hạn của nó, vd. retinol
  /// của vitamin A) thì ghi đã đọc.
  void _markSeenOnce() {
    if (_seenMarked || !loaded) return;
    _seenMarked = true;
    if (!isToday) return;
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
  late final CacheHandle<DayJournalData> _dayData;

  DailyReport? _daily;
  PeriodReport? _period;
  bool _reportsFresh = false;

  void _changed() {
    _reportsFresh = false;
    notifyListeners();
    _markSeenOnce();
  }

  /// Nhật ký đổi: tính lại ngày đang xem, và đọc lại 30 ngày nếu đã mở chế độ đó.
  void _journalChanged() {
    _changed();
    if (_historyWanted) unawaited(_readHistory());
  }

  // ---- Lịch sử 30 ngày (đặc tả nutrient-history-30d) ----

  final JournalDayRepository _journalDay;
  final NutrientHistoryUseCase _historyUseCase;
  bool _historyWanted = false;
  bool _historyReading = false;
  bool _historyRereadPending = false;
  List<DayIntake>? _window;
  Object? _historyError;

  /// Lần đọc gần nhất lỗi và chưa có dữ liệu cũ để hiện.
  bool get historyFailed => _historyError != null && _window == null;

  /// Mở chế độ 30 ngày: đọc một lần (các lần đổi nhật ký sau đó tự đọc lại).
  Future<void> loadHistory() async {
    if (_historyWanted && _window != null) return;
    _historyWanted = true;
    _historyError = null;
    notifyListeners();
    await _readHistory();
  }

  Future<void> _readHistory() async {
    if (_historyReading) {
      _historyRereadPending = true;
      return;
    }
    _historyReading = true;
    try {
      do {
        _historyRereadPending = false;
        final r = await _journalDay.readIntakeWindow(day, nutrientHistoryDays);
        if (_disposed) return;
        switch (r) {
          case Ok(:final value):
            _window = value;
            _historyError = null;
          case Err(:final error):
            _historyError = error;
        }
      } while (_historyRereadPending && !_disposed);
    } finally {
      _historyReading = false;
    }
    if (!_disposed) notifyListeners();
  }

  List<DayIntake>? _historyFor;
  Object? _historyProfileFor;
  NutrientHistory? _history;

  /// Lịch sử 30 ngày tới ngày đang xem; null khi chưa đọc xong hoặc chưa có hồ sơ.
  NutrientHistory? get history {
    final w = _window;
    final p = _settings.value.profile;
    if (w == null || p == null) return null;
    if (!identical(w, _historyFor) || !identical(p, _historyProfileFor)) {
      _historyFor = w;
      _historyProfileFor = p;
      _history = _historyUseCase.build(p, nutrientId, [for (final d in w) (day: d.day, items: d.items)]);
    }
    return _history;
  }

  int? _selectedHistoryIndex;

  /// Cột đang chọn trong biểu đồ 30 ngày; null: chưa chọn.
  int? get selectedHistoryIndex => _selectedHistoryIndex;

  /// Chọn cột [index]; chọn lại cột đang chọn thì bỏ chọn.
  void selectHistoryDay(int? index) {
    _selectedHistoryIndex = index == _selectedHistoryIndex ? null : index;
    notifyListeners();
  }

  /// Chọn đúng ngày [day] (từ danh sách ngày vượt), không bỏ chọn khi đã chọn.
  void showHistoryDay(DateTime day) {
    final i = _window?.indexWhere((d) => dayKey(d.day) == dayKey(day)) ?? -1;
    if (i < 0) return;
    _selectedHistoryIndex = i;
    notifyListeners();
  }

  List<DayIntake>? _selectedGroupsWindow;
  int? _selectedGroupsIndex;
  SupplementCatalog? _selectedGroupsCatalog;
  List<ContributionGroup> _selectedGroups = const [];

  /// Đóng góp của ngày đang chọn trong biểu đồ 30 ngày, gộp như đóng góp trong ngày.
  List<ContributionGroup> get selectedDayGroups {
    final w = _window;
    final i = _selectedHistoryIndex;
    if (w == null || i == null || i >= w.length) return const [];
    final catalog = _catalog?.value;
    if (!identical(w, _selectedGroupsWindow) ||
        i != _selectedGroupsIndex ||
        !identical(catalog, _selectedGroupsCatalog)) {
      _selectedGroupsWindow = w;
      _selectedGroupsIndex = i;
      _selectedGroupsCatalog = catalog;
      _selectedGroups = List.unmodifiable(_computeGroups(_computeContributions(w[i].foods, w[i].doses), catalog));
    }
    return _selectedGroups;
  }

  void _ensureReports() {
    if (_reportsFresh) return;
    _reportsFresh = true;
    final p = _settings.value.profile;
    if (p == null || !_dayData.loaded) {
      _daily = null;
      _period = null;
      return;
    }
    _daily = _reports.daily(p, _dayData.value);
    _period = _reports.period7(p, _dayData.value);
  }

  /// Cache cài đặt và nhật ký đã đọc xong.
  bool get loaded => _settings.loaded && _dayData.loaded;

  bool _disposed = false;

  List<CacheHandle<Object?>?> get _loadHandles => [_settings, _dayData];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads(_loadHandles);
    if (_disposed) return;
    notifyListeners();
  }

  /// null khi gói dữ liệu không có chất này.
  NutrientDef? get def => _pack.nutrients[nutrientId];

  /// Tên trang NIH ODS của nguồn [sourceId] (vd. "Vitamin B12"), lấy từ tiêu đề nguồn trong gói.
  String _pageName(String? sourceId) {
    final title = _pack.sources[sourceId]?.title ?? '';
    final m = RegExp(r'–\s*(.+?)\s+Fact Sheet').firstMatch(title);
    return m?.group(1) ?? title;
  }

  /// Mục "Dạng được làm nổi bật" (đặc tả dang-chat-hap-thu); rỗng khi chất không có dạng nào trong danh sách.
  late final List<HighlightFormItem> highlightForms = List.unmodifiable([
    for (final h in _pack.highlightForms)
      if (h.nutrientId == nutrientId)
        HighlightFormItem(
          nameVi: h.nameVi,
          active: h.active,
          noteVi: h.noteVi,
          url: h.url,
          pageName: h.url == null ? null : _pageName(h.source),
        ),
  ]);

  /// Câu chuyển đổi của chất (vd. cyanocobalamin), hiện cuối mục "Dạng được làm nổi bật".
  late final List<FormReference> formConversions = List.unmodifiable([
    for (final c in _pack.formConversions)
      if (c.nutrientId == nutrientId)
        FormReference(textVi: c.textVi, url: c.url, pageName: _pageName(_sourceOfUrl(c.url))),
  ]);

  /// Mục "Dạng trong viên bổ sung": câu NIH ODS so sánh các dạng; rỗng khi chất không có câu nào.
  late final List<FormReference> formNotes = List.unmodifiable([
    for (final n in _pack.formNotes)
      if (n.nutrientId == nutrientId)
        FormReference(
          textVi: n.textVi,
          url: n.url,
          pageName: _pageName(n.source),
          amountNote: switch (n.kind) {
            FormNoteKind.absorption ||
            FormNoteKind.activity => n.sameAmount ? FormAmountNote.same : FormAmountNote.vitaminE,
            FormNoteKind.same || FormNoteKind.noData => null,
          },
        ),
  ]);

  String? _sourceOfUrl(String url) => _pack.sources.values.where((s) => s.url == url).firstOrNull?.id;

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

  /// Số ngày có món ăn trong 7 ngày.
  int get foodDaysCount => foodDaysOf(_dayData.value.window7Days.map((d) => d.items));

  /// Ngày đang xem có món ăn.
  bool get dayHasFood => _dayData.value.foods.isNotEmpty;

  /// Folate: trong ngày có viên ghi 5-MTHF theo µg hay mg (không phải µg DFE) mà app tính vào giới hạn của axit folic
  /// (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 7).
  bool get methylfolateCountedAsFolicAcid =>
      nutrientId == 'folate' &&
      contributions.any(
        (c) =>
            c is DoseContribution &&
            c.countsTowardUl &&
            c.formUncertain &&
            (c.labelUnit == 'ug' || c.labelUnit == 'mg') &&
            namesMethylfolate(c.formNames),
      );

  /// Chất có giới hạn an toàn tính theo phạm vi riêng (không phải mọi nguồn).
  bool get hasScopedUl {
    final d = def;
    return d != null && (d.ulScope != UlScope.total || d.ulKey != null);
  }

  /// Định nghĩa mang giới hạn an toàn của chất (vitamin A: retinol, theo `ulKey`).
  /// Chất dùng để xét giới hạn: retinol của vitamin A, axit folic của folate (đơn vị riêng, µg); chất khác là chính nó.
  NutrientDef? get ulDef => _ulDef;

  NutrientDef? get _ulDef {
    final d = def;
    final key = d?.ulKey;
    return key == null ? d : _pack.nutrients[key];
  }

  /// Phần xét giới hạn của ngày đang xem (hoặc của cả 7 ngày khi [average]) không có gì từ bổ sung: câu khuyên về món
  /// ăn thay câu về liều bổ sung, như bảng cảnh báo (rà soát UX 04/12/2026, mục 13).
  bool ulFromFoodOnly({required bool average}) {
    final ul = _ulDef;
    final window = _dayData.value.window7Days;
    if (ul == null || window.isEmpty) return false;
    return (average ? window : [window.last]).every(
      (d) => amountForUl(ul, d.items.where((it) => it.source == IntakeSource.supplement)) == 0,
    );
  }

  /// Trong ngày có thành phần bổ sung chỉ ghi tên hợp chất của chất này (bo, vanadi): con số tính vào tổng và giới hạn
  /// là cả khối lượng trên nhãn.
  bool get hasCompoundNameAmount =>
      SupplementLabelParser.compoundNameNutrients.contains(nutrientId) &&
      contributions.any((c) => c is DoseContribution && c.formUncertain);

  // Hai danh sách dưới tính một lần cho mỗi bản dữ liệu ngày (getter đọc trong build; rà soát P2-1).
  DayJournalData? _sevenDaysFor;
  List<({DateTime day, double amount, double ulAmount})> _sevenDays = const [];
  DayJournalData? _contributionsFor;
  List<NutrientContribution> _contributions = const [];
  List<NutrientContribution>? _groupsFor;
  SupplementCatalog? _groupsCatalog;
  List<ContributionGroup> _groups = const [];

  /// Lượng của chất theo từng ngày trong 7 ngày tới ngày đang xem (ngày cuối là ngày đang xem): tổng mọi nguồn, và
  /// phần xét giới hạn an toàn đúng phạm vi của chất (rà soát UX 04/12/2026, mục 2).
  List<({DateTime day, double amount, double ulAmount})> get sevenDays {
    final data = _dayData.value;
    if (!identical(data, _sevenDaysFor)) {
      _sevenDaysFor = data;
      final ul = _ulDef;
      _sevenDays = List.unmodifiable([
        for (final d in data.window7Days)
          (
            day: d.day,
            amount: d.items.fold<double>(0, (s, it) => s + it.amount(nutrientId)),
            ulAmount: ul == null ? 0.0 : amountForUl(ul, d.items),
          ),
      ]);
    }
    return _sevenDays;
  }

  /// Các mục trong ngày góp vào chất, nhiều nhất trước.
  List<NutrientContribution> get contributions {
    final data = _dayData.value;
    if (!identical(data, _contributionsFor)) {
      _contributionsFor = data;
      _contributions = List.unmodifiable(_computeContributions(data.foods, data.doses));
    }
    return _contributions;
  }

  /// Các mục trong ngày gộp theo sản phẩm hoặc tên món, tổng nhiều nhất trước.
  List<ContributionGroup> get contributionGroups {
    final list = contributions;
    final catalog = _catalog?.value;
    if (!identical(list, _groupsFor) || !identical(catalog, _groupsCatalog)) {
      _groupsFor = list;
      _groupsCatalog = catalog;
      _groups = List.unmodifiable(_computeGroups(list, catalog));
    }
    return _groups;
  }

  static List<ContributionGroup> _computeGroups(List<NutrientContribution> list, SupplementCatalog? catalog) {
    String? productName(int? id) {
      if (id == null || catalog == null) return null;
      return catalog.products.where((p) => p.product.id == id).firstOrNull?.product.name;
    }

    String? nonEmpty(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

    final byKey = <(String, Object?, bool), List<NutrientContribution>>{};
    final names = <(String, Object?, bool), String?>{};
    for (final c in list) {
      final (key, name) = switch (c) {
        DoseContribution() when c.productId != null => (
          ('product', c.productId, c.countsTowardUl),
          nonEmpty(c.name) ?? productName(c.productId),
        ),
        DoseContribution() => (('dose', nonEmpty(c.name), c.countsTowardUl), nonEmpty(c.name)),
        FoodContribution() => (('food', c.name, c.countsTowardUl), c.name),
      };
      byKey.putIfAbsent(key, () => []).add(c);
      names[key] ??= name;
    }

    final groups = <ContributionGroup>[];
    for (final MapEntry(:key, value: lines) in byKey.entries) {
      lines.sort((a, b) => a.at.compareTo(b.at));
      final byOccurrence = <int, List<NutrientContribution>>{};
      for (final l in lines) {
        final id = switch (l) {
          DoseContribution() => l.doseId,
          FoodContribution() => l.entryId,
        };
        byOccurrence.putIfAbsent(id, () => []).add(l);
      }
      groups.add(
        ContributionGroup(
          key: key,
          name: names[key],
          lines: List.unmodifiable(lines),
          occurrences: List.unmodifiable([
            for (final ls in byOccurrence.values)
              ContributionOccurrence(first: ls.first, amount: ls.fold(0, (s, l) => s + l.amount)),
          ]),
        ),
      );
    }
    groups.sort((a, b) => b.amount.compareTo(a.amount));
    return groups;
  }

  List<NutrientContribution> _computeContributions(List<FoodEntry> foods, List<DoseEntry> doses) {
    final d = def;
    if (d == null) return const [];
    final list = <NutrientContribution>[];

    for (final dose in doses) {
      for (final l in dose.lines) {
        final amt = l.amounts[d.id] ?? 0;
        if (amt <= 0) continue;
        final form = l.form;
        final known = form != null && form != NutrientForm.unknown;
        // Dạng trên nhãn của lần uống (chữ in trên nhãn) thế chỗ tên dạng của app (thiết kế label-reading-accuracy).
        final formName = l.labelForm ?? _pack.compoundMeta[d.id]?[form]?.nameVi;
        list.add(
          DoseContribution(
            doseId: dose.id,
            productId: dose.productId,
            at: dose.at,
            name: dose.name,
            servings: dose.servings,
            formName: formName,
            formCode: formName == null && known ? form : null,
            formUncertain: !known && l.uncertain,
            labelAmount: l.labelUnit == null ? null : l.labelAmount,
            labelUnit: l.labelAmount == null ? null : l.labelUnit,
            amount: amt,
            countsTowardUl: lineCountsTowardUl(d, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts),
            formNames: formNamesOf(_pack, d.id, l.labelForm),
          ),
        );
      }
    }

    for (final f in foods) {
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
          entryId: f.id,
          at: f.at,
          name: f.name,
          portionQty: f.portionQty,
          portionUnit: f.portionUnit,
          fortified: fortified,
          estimate: isEstimateFoodRef(f.foodRef),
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
    _disposed = true;
    _settings.cancel();
    _dayData.cancel();
    _catalog?.cancel();
    super.dispose();
  }
}
