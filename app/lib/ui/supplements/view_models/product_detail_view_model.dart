/// ViewModel của màn Chi tiết sản phẩm (PR 6.7a): thành phần, kho, lịch đang áp dụng, sắp áp dụng và tạm dừng, lưu ý
/// theo lịch hôm nay, lượng mỗi ngày theo lịch, hàng khác và cách dùng trên nhãn (thư viện DSLD theo mã vạch); lưu trữ
/// sản phẩm; tạo ViewModel cho màn Sửa sản phẩm, Đặt lịch và các bảng tạm dừng.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/dsld_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/services/speech_output_service.dart';
import '../../../domain/omega3_purity.dart';
import '../../../domain/household.dart' show productUsage;
import '../../../domain/label_panel.dart';
import '../../../domain/label_serving.dart' show ServingMismatch, labelVersionOf;
import '../../../domain/models/journal_entry_ref.dart' show UndoAction;
import '../../../domain/product_day_use.dart';
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../../domain/use_cases/serving_check_use_case.dart';
import '../../../domain/use_cases/supplement_overlap_use_case.dart';
import '../../common/view_models/schedule_pause_view_model.dart';
import '../../schedule/view_models/edit_schedule_view_model.dart';
import 'confirm_ingredients_view_model.dart';
import 'product_info_view_model.dart';
import 'speech_lang_view_model.dart';

export '../../../data/repositories/dsld_repository.dart' show DsldProductDetail;
export '../../../domain/label_panel.dart' show LabelPanelRow;
export '../../../domain/label_serving.dart' show ServingMismatch, isPillUnit;
export '../../../domain/omega3_purity.dart'
    show Omega3Purity, Omega3PurityIssue, Omega3PurityResult, Omega3PurityUnavailable;
export '../../../domain/product_day_use.dart' show ProductDayUse;
export '../../../domain/use_cases/schedule_totals_use_case.dart' show ScheduleTotal;
export '../../../domain/use_cases/supplement_overlap_use_case.dart' show ProductOverlap;
export '../../../domain/timetable.dart' show PausedGroup, ScheduleRowState, TimetableRow, canEditSchedule;
export '../../common/view_models/schedule_pause_view_model.dart';
export 'speech_lang_view_model.dart';

/// Một người dùng sản phẩm: người nhà (null là chủ máy), lượng mỗi ngày hay mỗi tuần (`weekly`).
typedef ProductUser = ({HouseholdMember? member, double units, bool weekly});

class ProductDetailViewModel extends ChangeNotifier {
  ProductDetailViewModel({
    required this.productId,
    required SupplementRepository supplements,
    required ScheduleRepository schedules,
    required SettingsRepository settings,
    required DsldRepository dsld,
    required this.pack,
    HouseholdRepository? household,
    SpeechOutputService? speech,
  }) : _supplements = supplements,
       _schedulesRepo = schedules,
       _settingsRepo = settings,
       _speech = speech,
       _dsld = dsld,
       _safety = ScheduleSafetyUseCase(pack),
       _servingCheck = ServingCheckUseCase(dsld, pack),
       _overlap = SupplementOverlapUseCase(pack) {
    _detail = supplements.watchProduct(productId, _onDetail);
    _catalog = supplements.watchCatalog(notifyListeners, includeArchived: true);
    _archived = supplements.watchArchived(notifyListeners);
    _bindDay(clock.now());
    _settings = settings.watch(notifyListeners);
    _household = household?.watch(dayKey(clock.now()), notifyListeners);
    archive = Command0(() => supplements.archiveProduct(productId));
    unarchive = Command0(() => supplements.unarchiveProduct(productId));
    readDeleteSummary = Command0(() => supplements.productDeleteSummary(productId));
    delete = Command0(_delete);
    fixServing = Command0(_fixServing);
    keepServing = Command0(() => supplements.confirmServing(productId));
    dsld.addListener(_onLibrary);
    _onDetail();
  }

  final int productId;
  final ReferencePack pack;
  final SupplementRepository _supplements;
  final ScheduleRepository _schedulesRepo;
  final SettingsRepository _settingsRepo;
  final SpeechOutputService? _speech;
  final DsldRepository _dsld;
  final ScheduleSafetyUseCase _safety;
  final SupplementOverlapUseCase _overlap;
  final ServingCheckUseCase _servingCheck;

  late final CacheHandle<ProductDetail?> _detail;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<List<ArchivedProduct>> _archived;
  late CacheHandle<ScheduleDay> _today;
  late CacheHandle<List<Schedule>> _upcoming;
  late CacheHandle<List<UnmarkedDose>> _unmarked;
  late String _day;
  Timer? _midnight;
  late final CacheHandle<SettingsData> _settings;
  CacheHandle<HouseholdData>? _household;

  /// Ai đang dùng sản phẩm khi kho dùng chung bật và có người nhà có lịch (`member` null là chủ máy); rỗng thì không
  /// hiện nhóm (thiết kế kho-dung-chung).
  List<ProductUser> get users {
    final d = _household?.value;
    final p = detail?.product;
    if (d == null || !d.enabled || p == null) return const [];
    final today = dayKey(clock.now());
    final members = <ProductUser>[
      for (final m in d.members)
        if (productUsage(m.upcoming, p, today) case final u?) (member: m.member, units: u.units, weekly: u.weekly),
    ];
    if (members.isEmpty) return const [];
    final own = productUsage(_upcoming.value, p, today);
    return [if (own != null) (member: null, units: own.units, weekly: own.weekly), ...members];
  }

  /// Nghe lịch và lần chưa đánh dấu của ngày chứa [now], hẹn chuyển ngày lúc 0 giờ tới.
  void _bindDay(DateTime now) {
    _day = dayKey(now);
    _today = _schedulesRepo.watchDay(_day, notifyListeners);
    _upcoming = _schedulesRepo.watchFrom(_day, notifyListeners);
    _unmarked = _schedulesRepo.watchUnmarked(_day, notifyListeners);
    _midnight?.cancel();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), _rollDay);
  }

  /// Màn mở qua 0 giờ: lịch, lưu ý và số lần chưa đánh dấu chuyển sang ngày mới (rà soát logic các luồng 17/12/2026,
  /// mục 9).
  void _rollDay() {
    if (_disposed) return;
    final old = <CacheHandle<Object?>>[_today, _upcoming, _unmarked];
    _bindDay(clock.now());
    for (final h in old) {
      h.cancel();
    }
    notifyListeners();
  }

  /// Có dòng "Giọng đọc tên": đang nhắc giờ và bật đọc to (đặc tả doc-to-nhac-uong), sản phẩm chưa lưu trữ.
  bool get canPickSpeechLang =>
      _speech != null && !archived && _settings.value.reminderSpeech && _settings.value.notificationConsent != null;

  /// ViewModel của bảng "Giọng đọc tên"; null khi chưa đọc xong sản phẩm. Màn mở bảng hủy khi bảng đóng.
  SpeechLangViewModel? createSpeechLang() {
    final p = detail?.product;
    final speech = _speech;
    return p == null || speech == null
        ? null
        : SpeechLangViewModel(product: p, supplements: _supplements, speech: speech);
  }

  /// Ẩn sản phẩm khỏi danh sách.
  late final Command0<void> archive;

  /// "Dùng lại" sản phẩm đã lưu trữ: về lại danh sách.
  late final Command0<void> unarchive;

  /// Đếm lần uống đã ghi và lịch đang chạy cho hộp thoại hỏi trước khi xóa hẳn.
  late final Command0<ProductDeleteSummary> readDeleteSummary;

  /// Xóa hẳn sản phẩm, đang dùng hay đã lưu trữ (đặc tả product-delete); xong thì màn đóng.
  late final Command0<void> delete;

  /// Bản giữ lại lúc xóa hẳn: màn đang đóng vẫn vẽ sản phẩm thay vì vòng tải hay lỗi khi đọc lại không còn sản phẩm.
  ({ProductDetail detail, ArchivedProduct? info})? _frozen;

  Future<Result<void>> _delete() async {
    final d = detail;
    if (d == null) return Result.error(Exception('product $productId is not loaded'));
    _frozen = (detail: d, info: archivedInfo);
    final r = await _supplements.deleteProduct(productId);
    if (r is Err<void>) _frozen = null;
    return r;
  }

  /// Sửa số đơn vị trên nhãn theo thư viện nhãn; lịch và lần đã uống giữ nguyên số viên. Kết quả là việc Hoàn tác.
  late final Command0<UndoAction> fixServing;

  /// Giữ số đang lưu, không nhắc lại.
  late final Command0<void> keepServing;

  ServingMismatch? _mismatch;
  int _checkSeq = 0;

  /// Số đơn vị trên nhãn đang lưu khác thư viện nhãn (thẻ nhắc, đặc tả so-vien-thuc-uong); null khi không có gì cần nhắc.
  ServingMismatch? get servingMismatch {
    final p = _frozen == null ? _detail.value?.product : null;
    final m = _mismatch;
    return p == null || m == null || p.archived || p.servingChecked || p.unitsPerServing != m.savedUnits ? null : m;
  }

  void _checkServing() => unawaited(_runServingCheck());

  /// Thư viện nhãn mở xong sau khi màn đã mở.
  void _onLibrary() {
    _checkServing();
    if (_labels.isEmpty && _labelBarcode != null) unawaited(_loadLabels(_labelBarcode!));
  }

  Future<void> _runServingCheck() async {
    final d = _detail.value;
    if (_disposed || d == null) return;
    final seq = ++_checkSeq;
    final found = await _servingCheck(d.product, d.ingredients);
    if (_disposed || seq != _checkSeq || identical(found, _mismatch)) return;
    _mismatch = found;
    notifyListeners();
  }

  Future<Result<UndoAction>> _fixServing() async {
    final p = detail?.product;
    final m = servingMismatch;
    if (p == null || m == null) return Result.error(Exception('product $productId has no serving mismatch'));
    Future<Result<void>> write(double units) => _supplements.updateProduct(
      productId,
      name: p.name,
      countUnit: p.countUnit,
      unitsPerServing: units,
      usualUnits: p.usualUnits,
      barcode: p.barcode,
    );
    return switch (await write(m.labelUnits)) {
      Ok() => Result.ok(() => write(p.unitsPerServing)),
      Err(:final error) => Result.error(error),
    };
  }

  String? _labelBarcode;
  List<DsldProductDetail> _labels = const [];
  DsldProductDetail? _label;
  List<LabelPanelRow> _panel = const [];
  String? _printedServing;

  /// Thành phần và các nhãn đã dùng để chọn [_label].
  (ProductDetail?, List<DsldProductDetail>?) _pickedFor = (null, null);
  bool _disposed = false;

  /// Sản phẩm đã lưu trữ thì chờ cả lần đã uống (đọc lỗi thì thôi), để dòng đó không hiện sau làm nhảy màn.
  bool get loaded => _detail.loaded && (!archived || _archived.loaded || _archived.error != null);

  List<Schedule>? _overlapSchedules;
  SupplementCatalog? _overlapCatalog;
  Profile? _overlapProfile;
  List<ProductOverlap> _overlaps = const [];

  /// Chất của sản phẩm này cũng có trong sản phẩm khác đang có lịch (đặc tả overlap-and-food-preview); rỗng khi sản
  /// phẩm không có lịch hoặc không có chất trùng. Sản phẩm đã lưu trữ không tính.
  List<ProductOverlap> get overlaps {
    final schedules = _upcoming.value;
    final catalog = _catalog.value;
    final profile = _settings.value.profile;
    if (identical(schedules, _overlapSchedules) &&
        identical(catalog, _overlapCatalog) &&
        identical(profile, _overlapProfile)) {
      return _overlaps;
    }
    _overlapSchedules = schedules;
    _overlapCatalog = catalog;
    _overlapProfile = profile;
    return _overlaps = _overlap.forProduct(
      productId: productId,
      profile: profile,
      schedules: schedules,
      products: [
        for (final p in catalog.products)
          if (!p.product.archived) p,
      ],
      ingredients: catalog.ingredients,
      today: dayKey(clock.now()),
    );
  }

  /// Sản phẩm đã lưu trữ: chỉ xem lại và "Dùng lại", không có lịch, không ghi lần uống (đặc tả archived-products).
  bool get archived => detail?.product.archived ?? false;

  /// Các lần đã uống của sản phẩm đã lưu trữ; null khi sản phẩm đang dùng.
  ArchivedProduct? get archivedInfo {
    final frozen = _frozen;
    if (frozen != null) return frozen.info;
    if (!archived) return null;
    for (final a in _archived.value) {
      if (a.product.id == productId) return a;
    }
    return null;
  }

  List<CacheHandle<Object?>?> get _loadHandles => [_detail];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => _frozen == null && anyFirstLoadFailed(_loadHandles);

  /// Đọc xong mà không còn sản phẩm: màn báo lỗi thay vì vòng tải mãi.
  bool get missing => _frozen == null && _detail.loaded && _detail.value == null;

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    if (missing) {
      try {
        await _detail.refresh();
      } on Exception {
        // Giữ lỗi trong handle.
      }
    } else {
      await retryFailedLoads(_loadHandles);
    }
    if (_disposed) return;
    notifyListeners();
  }

  /// null khi chưa đọc xong hoặc sản phẩm không còn.
  ProductDetail? get detail => _frozen?.detail ?? _detail.value;

  /// EPA + DHA trên lượng dầu của nhãn (đặc tả omega3-purity, chỉ tính, không đánh giá); null khi sản phẩm không có
  /// dòng EPA hay DHA (không hiện thẻ).
  Omega3PurityResult? get fishOilPurity {
    final d = detail;
    return d == null ? null : omega3Purity(d.ingredients);
  }

  /// Sản phẩm cùng mã vạch trong thư viện nhãn DSLD; nhiều phiên bản nhãn thì là bản trùng lượng chất đang lưu.
  DsldProductDetail? get label => _label;

  /// Các hàng của nhãn [label] mà thành phần đang lưu chưa ghi, đúng thứ tự; bỏ hàng năng lượng khi người dùng ẩn số
  /// calo. Rỗng khi sản phẩm không có trong thư viện.
  List<LabelPanelRow> get otherLabelLines => _settings.value.hideCalories ?? false
      ? [
          for (final r in _panel)
            if (!r.isEnergy) r,
        ]
      : _panel;

  /// Khẩu phần như nhãn in, khi nói nhiều hơn số đơn vị đang lưu.
  String? get printedServing => _printedServing;

  (List<Schedule>, ProductDetail, String)? _dayUseKey;
  ProductDayUse? _dayUse;

  /// Lượng chủ máy uống mỗi ngày từ sản phẩm này theo lịch; null khi không có lịch trong 7 ngày tới hay đã lưu trữ.
  ProductDayUse? get dayUse {
    final d = detail;
    final s = summary;
    if (d == null || s == null || archived) return null;
    final schedules = _upcoming.value;
    if (_dayUseKey case (final a, final b, final c) when identical(a, schedules) && identical(b, d) && c == _day) {
      return _dayUse;
    }
    _dayUseKey = (schedules, d, _day);
    return _dayUse = productDayUse(pack, summary: s, ingredients: d.ingredients, schedules: schedules, today: _day);
  }

  /// Kho, hạn dùng gần nhất; chưa có trong danh sách thì tính từ hộp.
  ProductSummary? get summary {
    final d = detail;
    if (d == null) return null;
    for (final s in _catalog.value.products) {
      if (s.product.id == productId) return s;
    }
    return summarizeProduct(product: d.product, boxes: d.boxes, recentDoses14Days: const [], now: clock.now());
  }

  /// Số lần theo lịch của sản phẩm trong các ngày trước chưa đánh dấu.
  int get unmarkedCount => _unmarked.value.where((d) => d.schedule.productId == productId).length;

  Timetable get _timetable => buildTimetable(_upcoming.value, dayKey(clock.now()));

  /// Lịch của sản phẩm còn áp dụng hôm nay hoặc sau đó, theo giờ. Lịch xóa trước khi bắt đầu thì không hiện.
  List<TimetableRow> get schedules => [
    for (final r in _timetable.rows)
      if (r.schedule.productId == productId) r,
  ];

  /// Sản phẩm có lịch đang chạy: tạm dừng được.
  bool get canPause => _timetable.runningProducts.contains(productId);

  /// Nhóm lịch đang tạm dừng của sản phẩm chứa lịch [scheduleId].
  PausedGroup? pausedGroupOf(int scheduleId) {
    for (final g in _timetable.paused) {
      if (g.schedules.any((s) => s.id == scheduleId)) return g;
    }
    return null;
  }

  /// Bảng tạm dừng. Bên gọi hủy ViewModel khi bảng đóng.
  SchedulePauseViewModel createPause() =>
      SchedulePauseViewModel(schedules: _schedulesRepo, supplements: _supplements, settings: _settingsRepo, pack: pack);

  /// Lưu ý theo lịch hôm nay liên quan sản phẩm (không gồm gợi ý), mỗi quy tắc một mục.
  List<GroupedScheduleNotice> get notices => ScheduleSafetyUseCase.group([
    for (final n in _safety.notices(
      day: _day,
      schedules: _today.value.schedules,
      ingredients: _catalog.value.ingredients,
      dayTimes: _settings.value.dayTimes,
    ))
      if (n.severity == 'notice' && n.productIds.contains(productId)) n,
  ]);

  /// Các lần liên quan của [notice] kèm tên sản phẩm.
  List<ScheduleNoticePart> noticeDetail(GroupedScheduleNotice notice) => notice.parts(_productName);

  String? _productName(int id) {
    for (final s in _catalog.value.products) {
      if (s.product.id == id) return s.product.name;
    }
    return null;
  }

  /// Đã xác nhận giờ trong ngày (trước lần đặt lịch đầu tiên phải xác nhận).
  bool get dayTimesConfirmed => _settings.value.dayTimes.dayTimesConfirmed;

  void _onDetail() {
    final bc = detail?.product.barcode;
    if (bc != _labelBarcode) {
      _labelBarcode = bc;
      _labels = const [];
      if (bc != null && bc.isNotEmpty) unawaited(_loadLabels(bc));
    }
    _pickLabel();
    _checkServing();
    notifyListeners();
  }

  Future<void> _loadLabels(String barcode) async {
    final List<DsldProductDetail> found;
    try {
      found = await _dsld.matchesByBarcode(barcode);
    } on Exception {
      return;
    }
    if (_disposed || _labelBarcode != barcode || found.isEmpty) return;
    _labels = found;
    _pickLabel();
    notifyListeners();
  }

  /// Chọn lại phiên bản nhãn khi đọc xong thư viện hay khi thành phần đổi.
  void _pickLabel() {
    final d = detail;
    if (identical(d, _pickedFor.$1) && identical(_labels, _pickedFor.$2)) return;
    _pickedFor = (d, _labels);
    final found = d == null ? null : labelVersionOf(d.product, d.ingredients, _labels, pack);
    _label = found;
    _panel = found == null ? const [] : otherLabelRows(found, d!.ingredients, pack);
    _printedServing = found == null ? null : printedServingOf(found, d!.product, pack);
  }

  /// Màn Sửa sản phẩm: thông tin và thành phần đang lưu. Bên gọi hủy ViewModel khi màn đóng.
  ProductInfoViewModel createEdit() => ProductInfoViewModel(
    supplements: _supplements,
    dsld: _dsld,
    editing: detail!.product,
    lines: ConfirmIngredientsViewModel.saved(settings: _settingsRepo, pack: pack, ingredients: detail!.ingredients),
  );

  /// Màn Đặt lịch (thêm, hoặc sửa [existing]). Bên gọi hủy ViewModel khi màn đóng.
  EditScheduleViewModel createEditSchedule([Schedule? existing]) => EditScheduleViewModel(
    schedules: _schedulesRepo,
    supplements: _supplements,
    settings: _settingsRepo,
    pack: pack,
    product: detail!.product,
    existing: existing,
  );

  @override
  void dispose() {
    _disposed = true;
    _dsld.removeListener(_onLibrary);
    _midnight?.cancel();
    _detail.cancel();
    _catalog.cancel();
    _archived.cancel();
    _today.cancel();
    _upcoming.cancel();
    _unmarked.cancel();
    _settings.cancel();
    _household?.cancel();
    archive.dispose();
    unarchive.dispose();
    readDeleteSummary.dispose();
    delete.dispose();
    fixServing.dispose();
    keepServing.dispose();
    super.dispose();
  }
}
