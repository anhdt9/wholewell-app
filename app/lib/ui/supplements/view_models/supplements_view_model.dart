/// ViewModel của tab Bổ sung (PR 6.7b): kho từng sản phẩm, lần uống theo lịch hôm nay, tóm tắt thời gian biểu, sản phẩm
/// có lịch vượt giới hạn hoặc có lưu ý theo lịch.
///
/// Sản phẩm (không gồm đã lưu trữ), thành phần, số sản phẩm đã lưu trữ đọc từ `SupplementRepository`, lịch hôm nay thật từ
/// `ScheduleRepository`, hồ sơ và giờ trong ngày từ cache cài đặt. Chỉ bắt đầu nghe khi tab mở (`activate`). Tab được giữ
/// trong cây cả ngày nên qua 0 giờ thì tự chuyển sang hôm nay mới (`refresh`).
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/dsld_repository.dart';
import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/household.dart';
import '../../../domain/schedule_phase.dart';
import '../../../domain/use_cases/stock_overview_use_case.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../../domain/use_cases/serving_check_use_case.dart';

export '../../../domain/household.dart' show ProductUsage;
export '../../../domain/use_cases/stock_overview_use_case.dart' show ExpiryGroup, StockFilter, SupplementsRequest;

/// Một dòng xem trước trên thẻ lịch uống ở tab Bổ sung: giờ (`timeOfDay` null là lịch không giờ cố định) và tên các
/// sản phẩm của giờ đó, cách nhau bằng dấu phẩy.
typedef TodayPreviewLine = ({int? timeOfDay, String names});

class SupplementsViewModel extends ChangeNotifier {
  SupplementsViewModel({
    required SupplementRepository supplements,
    required ScheduleRepository schedules,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required ReferencePack pack,
    HouseholdRepository? household,
    DsldRepository? dsld,
  }) : _supplementsRepo = supplements,
       _householdRepo = household,
       _schedulesRepo = schedules,
       _settingsRepo = settings,
       _journalDayRepo = journalDay,
       _pack = pack,
       _dsld = dsld,
       _servingCheck = dsld == null ? null : ServingCheckUseCase(dsld, pack),
       _safety = ScheduleSafetyUseCase(pack);

  final SupplementRepository _supplementsRepo;
  final HouseholdRepository? _householdRepo;
  CacheHandle<HouseholdData>? _household;

  /// Số người nhà khi kho dùng chung đang bật; null khi tắt (không hiện dòng Kho dùng chung).
  int? get householdMembers {
    final d = _household?.value;
    return d == null || !d.enabled ? null : d.members.length;
  }

  final ScheduleRepository _schedulesRepo;
  final SettingsRepository _settingsRepo;
  final JournalDayRepository _journalDayRepo;
  final ReferencePack _pack;

  /// Thư viện nhãn để tìm sản phẩm đang lưu số viên khác nhãn; null thì không có nhãn "Kiểm lại".
  final DsldRepository? _dsld;
  final ServingCheckUseCase? _servingCheck;
  Set<int> _servingMismatches = const {};
  int _checkSeq = 0;

  /// Sản phẩm có thẻ nhắc "Số viên đang lưu khác nhãn" ở Chi tiết (thiết kế so-vien-thuc-uong).
  bool needsServingCheck(int productId) => _servingMismatches.contains(productId);

  void _onCatalog() {
    notifyListeners();
    _checkServings();
  }

  void _checkServings() => unawaited(_runServingCheck());

  Future<void> _runServingCheck() async {
    final check = _servingCheck;
    final catalog = _catalog?.value;
    if (_disposed || check == null || catalog == null) return;
    final seq = ++_checkSeq;
    final found = <int>{};
    for (final s in catalog.products) {
      if (await check(s.product, catalog.ingredients[s.product.id] ?? const []) != null) found.add(s.product.id);
      if (_disposed || seq != _checkSeq) return;
    }
    if (setEquals(found, _servingMismatches)) return;
    _servingMismatches = found;
    notifyListeners();
  }

  final ScheduleSafetyUseCase _safety;

  CacheHandle<SupplementCatalog>? _catalog;
  CacheHandle<List<ArchivedProduct>>? _archived;
  CacheHandle<ScheduleDay>? _today;
  String _day = '';
  CacheHandle<List<UnmarkedDose>>? _unmarked;
  CacheHandle<SettingsData>? _settings;
  CacheHandle<ScheduleSetsData>? _sets;
  CacheHandle<DayJournalData>? _journal;

  /// Lịch của chủ máy từ hôm nay (cho dòng ai dùng của sản phẩm dùng chung); chỉ khi có kho dùng chung.
  CacheHandle<List<Schedule>>? _owner;
  Timer? _midnight;
  bool _disposed = false;

  /// Bắt đầu nghe (gọi lại không sao).
  void activate() {
    if (_catalog != null || _disposed) return;
    _catalog = _supplementsRepo.watchCatalog(_onCatalog);
    _dsld?.addListener(_checkServings);
    _checkServings();
    _archived = _supplementsRepo.watchArchived(notifyListeners);
    _settings = _settingsRepo.watch(notifyListeners);
    _sets = _schedulesRepo.watchSets(notifyListeners);
    _household = _householdRepo?.watch(dayKey(clock.now()), notifyListeners);
    _bindDay(clock.now());
  }

  /// Nghe lịch, lần chưa đánh dấu và nhật ký của ngày chứa [now].
  void _bindDay(DateTime now) {
    final today = _day = dayKey(now);
    _today = _schedulesRepo.watchDay(today, notifyListeners);
    _unmarked = _schedulesRepo.watchUnmarked(today, notifyListeners);
    _journal = _journalDayRepo.watchDay(now, notifyListeners);
    if (_householdRepo != null) _owner = _schedulesRepo.watchFrom(today, notifyListeners);
    _armMidnight(now);
  }

  /// Hẹn [refresh] lúc 0 giờ tới; tính lại mốc mỗi lần (đúng cả ở nơi có đổi giờ mùa hè).
  void _armMidnight(DateTime now) {
    _midnight?.cancel();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), refresh);
  }

  /// Qua 0 giờ (hẹn giờ, app trở lại): lịch, trạng thái từng lần, lần chưa đánh dấu và giới hạn an toàn chuyển sang
  /// hôm nay mới (rà soát Flutter best practices 08/12/2026, mục 4.2). Chưa qua ngày thì hẹn lại và dựng lại.
  void refresh() {
    if (_disposed || _catalog == null) return;
    final now = clock.now();
    if (dayKey(now) == _day) {
      _armMidnight(now);
      // Giờ đã trôi: dòng xem trước có thể vừa quá giờ.
      notifyListeners();
      return;
    }
    final old = [_today, _unmarked, _journal, _owner];
    _bindDay(now);
    for (final h in old) {
      h?.cancel();
    }
    notifyListeners();
  }

  /// Chờ cả danh sách đã lưu trữ (đọc lỗi thì thôi) để màn trống không đổi câu ngay sau khi hiện.
  bool get loaded => (_catalog?.loaded ?? false) && ((_archived?.loaded ?? false) || _archived?.error != null);

  /// Đọc danh sách sản phẩm lỗi.
  bool get failed => _catalog?.error != null;

  List<ProductSummary> get products => _catalog?.value.products ?? const [];

  List<ProductSummary>? _overviewOf;
  String? _overviewDay;
  StockOverview _overview = StockOverview.empty;

  /// Các nhóm kho của bộ lọc (đặc tả stock-overview-expiry); tính lại khi danh sách sản phẩm hoặc ngày đổi.
  StockOverview get stockOverviewSummary {
    final list = products;
    final now = clock.now();
    final today = dayKey(now);
    if (!identical(list, _overviewOf) || _overviewDay != today) {
      _overviewOf = list;
      _overviewDay = today;
      _overview = stockOverview(list, now);
    }
    return _overview;
  }

  StockFilter _filter = StockFilter.all;

  /// Bộ lọc đang chọn; mục đang chọn không còn sản phẩm nào (vd. vừa thêm hộp) thì là [StockFilter.all].
  StockFilter get filter => _filter == StockFilter.all || filterCount(_filter) > 0 ? _filter : StockFilter.all;

  /// Chọn bộ lọc (chạm hàng lọc, hay mở từ thông báo kho).
  void setFilter(StockFilter f) {
    if (_filter == f) return;
    _filter = f;
    notifyListeners();
  }

  /// Số sản phẩm của bộ lọc [f].
  int filterCount(StockFilter f) {
    final o = stockOverviewSummary;
    return switch (f) {
      StockFilter.all => products.length,
      StockFilter.low => o.low.length,
      StockFilter.expiring => StockOverview.productsOf(o.expiringSoon).length,
      StockFilter.expired => StockOverview.productsOf(o.expired).length,
      StockFilter.shared => usages.length,
    };
  }

  /// Sản phẩm hiện trong danh sách theo [filter]: Tất cả, Dùng chung giữ thứ tự sẵn có; các nhóm kho theo thứ tự của nhóm.
  List<ProductSummary> get visibleProducts {
    final o = stockOverviewSummary;
    return switch (filter) {
      StockFilter.all => products,
      StockFilter.low => o.low,
      StockFilter.expiring => StockOverview.productsOf(o.expiringSoon),
      StockFilter.expired => StockOverview.productsOf(o.expired),
      StockFilter.shared => [
        for (final p in products)
          if (usages.containsKey(p.product.id)) p,
      ],
    };
  }

  /// Các nhóm hộp theo hạn của sản phẩm [productId] khi đang lọc theo hạn (dòng hộp trên thẻ); không thì rỗng.
  List<ExpiryGroup> expiryGroupsOf(int productId) {
    final o = stockOverviewSummary;
    final groups = switch (filter) {
      StockFilter.expiring => o.expiringSoon,
      StockFilter.expired => o.expired,
      _ => const <ExpiryGroup>[],
    };
    return [
      for (final g in groups)
        if (g.summary.product.id == productId) g,
    ];
  }

  List<ProductSummary>? _usagesOf;
  List<Schedule>? _usagesOwner;
  HouseholdData? _usagesHousehold;
  Map<int, List<ProductUsage>> _usages = const {};

  /// Ai dùng, bao nhiêu, theo sản phẩm có lịch của người nhà; rỗng khi kho dùng chung tắt.
  Map<int, List<ProductUsage>> get usages {
    final household = _household?.value;
    if (household == null || !household.enabled) return const {};
    final list = products;
    final owner = _owner?.value ?? const <Schedule>[];
    if (!identical(list, _usagesOf) || !identical(owner, _usagesOwner) || !identical(household, _usagesHousehold)) {
      _usagesOf = list;
      _usagesOwner = owner;
      _usagesHousehold = household;
      _usages = sharedUsages(
        members: [for (final m in household.members) (name: m.member.name, upcoming: m.upcoming)],
        ownerSchedules: owner,
        products: [for (final p in list) p.product],
        today: _day,
      );
    }
    return _usages;
  }

  /// Số sản phẩm đã lưu trữ (dòng "Đã lưu trữ" ở cuối danh sách; đặc tả archived-products).
  int get archivedCount => _archived?.value.length ?? 0;

  /// Lịch hôm nay của mọi sản phẩm.
  List<Schedule> get schedules => _today?.value.schedules ?? const [];

  List<ScheduleSet>? _runningSetOf;
  ScheduleSet? _runningSet;

  /// Thời gian biểu đang chạy: tại một thời điểm chỉ một cái chạy, hoặc không cái nào (null).
  ScheduleSet? get runningSet {
    final sets = _sets?.value.sets;
    if (!identical(sets, _runningSetOf)) {
      _runningSetOf = sets;
      _runningSet = null;
      for (final s in sets ?? const <ScheduleSet>[]) {
        if (s.enabled) {
          _runningSet = s;
          break;
        }
      }
    }
    return _runningSet;
  }

  /// Đã có ít nhất một thời gian biểu (đang chạy hoặc đang tắt).
  bool get hasSets => _sets?.value.sets.isNotEmpty ?? false;

  /// Số lần theo lịch của các ngày trước chưa đánh dấu.
  int get unmarkedCount => _unmarked?.value.length ?? 0;

  List<Occurrence>? _statusOfSource;
  Map<int, OccurrenceStatus> _statusById = const {};

  Map<int, OccurrenceStatus> get _statusMap {
    final occurrences = _today?.value.occurrences;
    if (!identical(occurrences, _statusOfSource)) {
      _statusOfSource = occurrences;
      final map = <int, OccurrenceStatus>{};
      for (final o in occurrences ?? const <Occurrence>[]) {
        map.putIfAbsent(o.scheduleId, () => o.status);
      }
      _statusById = map;
    }
    return _statusById;
  }

  OccurrenceStatus? statusOf(Schedule s) => _statusMap[s.id];

  List<Schedule>? _countsSchedules;
  List<Occurrence>? _countsOccurrences;
  int _takenToday = 0;
  int _plannedToday = 0;

  void _syncCounts() {
    final list = schedules;
    final occ = _today?.value.occurrences;
    if (identical(list, _countsSchedules) && identical(occ, _countsOccurrences)) return;
    _countsSchedules = list;
    _countsOccurrences = occ;
    final statuses = _statusMap;
    var taken = 0;
    var planned = 0;
    for (final s in list) {
      final st = statuses[s.id];
      if (st == OccurrenceStatus.taken) taken++;
      if (st != OccurrenceStatus.skipped) planned++;
    }
    _takenToday = taken;
    _plannedToday = planned;
  }

  /// Số lần theo lịch hôm nay đã uống, và số lần theo lịch không tính lần đã bỏ qua.
  int get takenToday {
    _syncCounts();
    return _takenToday;
  }

  int get plannedToday {
    _syncCounts();
    return _plannedToday;
  }

  List<Schedule>? _previewSchedules;
  List<Occurrence>? _previewOccurrences;
  List<ProductSummary>? _previewProducts;
  ({TodayPreviewLine? taken, TodayPreviewLine? next}) _todayPreview = (taken: null, next: null);

  /// Xem trước hai dòng trên thẻ lịch uống (chủ dự án 07/12/2026): `taken` là giờ đã uống gần nhất hôm nay (theo thứ tự
  /// giờ) kèm tên các sản phẩm đã uống ở giờ đó; `next` là giờ chưa uống đầu tiên kèm tên các sản phẩm còn chưa uống
  /// (kể cả giờ đã qua mà chưa đánh dấu). Lần bỏ qua không tính; lịch không giờ cố định ("Trong ngày", giờ null) xếp
  /// cuối. Dòng nào không có thì null.
  ({TodayPreviewLine? taken, TodayPreviewLine? next}) get todayPreview {
    final list = schedules;
    final occ = _today?.value.occurrences;
    final prods = products;
    if (identical(list, _previewSchedules) &&
        identical(occ, _previewOccurrences) &&
        identical(prods, _previewProducts)) {
      return _todayPreview;
    }
    _previewSchedules = list;
    _previewOccurrences = occ;
    _previewProducts = prods;
    final statuses = _statusMap;
    final byTime = <int?, List<Schedule>>{};
    for (final s in list) {
      byTime.putIfAbsent(s.anytime ? null : s.timeOfDay, () => []).add(s);
    }
    final order = <int?>[...byTime.keys.whereType<int>().toList()..sort(), if (byTime.containsKey(null)) null];
    final nameOf = {for (final p in prods) p.product.id: p.product.name};
    TodayPreviewLine? line(int? time, OccurrenceStatus? status) {
      final ids = <int>{
        for (final s in byTime[time]!)
          if (statuses[s.id] == status) s.productId,
      };
      if (ids.isEmpty) return null;
      return (timeOfDay: time, names: [for (final id in ids) ?nameOf[id]].join(', '));
    }

    TodayPreviewLine? taken;
    TodayPreviewLine? next;
    for (final time in order) {
      taken = line(time, OccurrenceStatus.taken) ?? taken;
      next ??= line(time, null);
    }
    return _todayPreview = (taken: taken, next: next);
  }

  /// Dòng xem trước chưa uống đã quá giờ (quên đánh dấu): màn làm nổi.
  bool get nextPreviewOverdue {
    final time = todayPreview.next?.timeOfDay;
    return time != null && isDoseOverdue(timeOfDay: time, day: _day, now: clock.now());
  }

  Profile? _overProfile;
  List<Schedule>? _overSchedules;
  List<Occurrence>? _overOccurrences;
  List<DoseEntry>? _overDoses;
  List<ProductSummary>? _overProducts;
  Map<int, List<ProductIngredient>>? _overIngredients;
  String? _overDay;
  List<String> _overLimitNutrients = const [];

  /// Tên các chất vượt giới hạn an toàn trong ngày hôm nay (các lần bổ sung đã ghi hôm nay, của mọi thời gian biểu, cộng
  /// phần chưa uống của lịch đang chạy; không tính thức ăn), chất vượt nhiều nhất trước; rỗng khi không có chất nào vượt
  /// hoặc chưa có hồ sơ.
  List<String> get overLimitNutrients {
    final profile = _settings?.value.profile;
    final list = schedules;
    final occ = _today?.value.occurrences;
    final doses = _journal?.value.doses ?? const <DoseEntry>[];
    final prods = products;
    final ingredients = _catalog?.value.ingredients ?? const <int, List<ProductIngredient>>{};
    if (identical(profile, _overProfile) &&
        identical(list, _overSchedules) &&
        identical(occ, _overOccurrences) &&
        identical(doses, _overDoses) &&
        identical(prods, _overProducts) &&
        identical(ingredients, _overIngredients) &&
        _overDay == _day) {
      return _overLimitNutrients;
    }
    _overProfile = profile;
    _overSchedules = list;
    _overOccurrences = occ;
    _overDoses = doses;
    _overProducts = prods;
    _overIngredients = ingredients;
    _overDay = _day;
    final statuses = _statusMap;
    return _overLimitNutrients = List<String>.unmodifiable([
      for (final f in _safety.todayUlFlags(
        profile: profile,
        pending: [
          for (final s in list)
            if (statuses[s.id] == null) s,
        ],
        taken: doses,
        products: prods,
        ingredients: ingredients,
      ))
        _pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
    ]);
  }

  List<Schedule>? _noticeSchedules;
  Map<int, List<ProductIngredient>>? _noticeIngredients;
  DayTimesSettings? _noticeDayTimes;
  Set<int> _noticeProducts = const {};

  /// Sản phẩm có lưu ý theo lịch hôm nay (không gồm gợi ý).
  Set<int> get noticeProducts {
    final list = schedules;
    final ingredients = _catalog?.value.ingredients ?? const <int, List<ProductIngredient>>{};
    final dayTimes = _settings?.value.dayTimes ?? const DayTimesSettings();
    if (identical(list, _noticeSchedules) &&
        identical(ingredients, _noticeIngredients) &&
        identical(dayTimes, _noticeDayTimes)) {
      return _noticeProducts;
    }
    _noticeSchedules = list;
    _noticeIngredients = ingredients;
    _noticeDayTimes = dayTimes;
    return _noticeProducts = Set<int>.unmodifiable({
      for (final n in _safety.notices(day: _day, schedules: list, ingredients: ingredients, dayTimes: dayTimes))
        if (n.severity == 'notice') ...n.productIds,
    });
  }

  /// Đọc lại danh sách sau khi lỗi.
  Future<void> retry() async {
    try {
      await _catalog?.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_catalog != null) _dsld?.removeListener(_checkServings);
    _midnight?.cancel();
    _catalog?.cancel();
    _archived?.cancel();
    _today?.cancel();
    _unmarked?.cancel();
    _settings?.cancel();
    _sets?.cancel();
    _journal?.cancel();
    _household?.cancel();
    _owner?.cancel();
    super.dispose();
  }
}
