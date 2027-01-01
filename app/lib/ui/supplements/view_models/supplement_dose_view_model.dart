/// ViewModel của màn Ghi bổ sung và Sửa lần uống (PR 6.7d): chọn sản phẩm trong Kho hoặc ghi một lần (nhập từng chất),
/// giờ uống, lượng uống theo đơn vị của sản phẩm; ghi, sửa, xóa lần uống. Gần giờ lịch thì chọn tính theo lịch hay
/// uống thêm (đặc tả planner, đợt 0). Ghi mới cho hôm nay một sản phẩm trong kho mà chọn giờ chưa tới thì đặt nhắc một
/// lần thay vì ghi (đợt 2).
///
/// Sản phẩm đọc từ `SupplementRepository`, ngày ghi (lần mới) từ `ViewedDayRepository`, ghi qua
/// `SupplementDoseRepository`, xóa và hoàn tác qua `JournalDayRepository`. Builder của route tạo.
///
/// Xem trước giới hạn an toàn (đặc tả alerts-improve-1, mục B): sau mỗi thay đổi (sản phẩm, lượng uống, giờ, chất
/// ghi một lần), chờ 300 ms rồi hỏi repository lần uống này có làm vượt giới hạn không; kết quả trong `ulPreview`.
library;

import '../../../domain/number_input.dart';

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/number_format.dart';
import '../../../domain/supplement_ingredient_helper.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';

export '../../../data/repositories/supplement_dose_repository.dart'
    show DoseLinkCandidate, DoseLogOutcome, DoseLogged, DoseNeedsExpiredChoice, DosePrefill;

/// Dạng vitamin E khi ghi một lần; [unknown] (nhãn không ghi) là mặc định, engine tính giới hạn theo cách thận trọng.
enum OneOffVitEForm { unknown, natural, synthetic }

/// Một chất khi ghi một lần: lượng theo nhãn, có thể ghi IU (vitamin D, A, E), dạng vitamin E, vitamin A có sẵn hay
/// beta-caroten.
class OneOffLine {
  OneOffLine(this.nutrientId);

  final String nutrientId;
  String amountText = '';
  bool iu = false;
  OneOffVitEForm eForm = OneOffVitEForm.unknown;
  bool vitAPreformed = true;

  /// Đơn vị của lượng khi không ghi theo IU: đơn vị trên nhãn của dòng đã lưu; null là đơn vị chuẩn của chất.
  LabelUnit? unit;

  // Dòng đã lưu khi mở để sửa, và các ô như lúc mở (rà soát logic 03/12/2026, mục 1): ô hiện số đã làm tròn, nên
  // dòng chưa đổi thì ghi lại đúng dòng cũ thay vì đọc ngược số trên ô.
  IntakeLine? _original;
  String _originalText = '';
  bool _originalIu = false;
  OneOffVitEForm _originalEForm = OneOffVitEForm.unknown;
  bool _originalVitAPreformed = true;

  bool get _unchanged => amountText == _originalText && _sameKind;

  /// Dòng đã lưu còn nguyên đơn vị và dạng (có thể đã đổi lượng).
  bool get _sameKind =>
      _original != null && iu == _originalIu && eForm == _originalEForm && vitAPreformed == _originalVitAPreformed;

  bool get _sameForm => _original != null && eForm == _originalEForm && vitAPreformed == _originalVitAPreformed;
}

/// Lỗi ô nhập của Ghi lần uống: lượng của sản phẩm sai; ghi một lần mà một dòng chất có lượng trống hay sai; ghi một
/// lần mà chưa có dòng chất nào.
enum DoseInputError { amountInvalid, lineAmountInvalid, noLines }

/// Ngày của lần theo lịch ứng viên so với ngày của lần uống: cùng ngày, hôm qua (tính theo hôm nay), hay hôm trước đó.
enum CandidateDay { same, yesterday, dayBefore }

class SupplementDoseViewModel extends ChangeNotifier {
  SupplementDoseViewModel({
    required SupplementRepository supplements,
    required SupplementDoseRepository doses,
    required JournalDayRepository journalDay,
    required ViewedDayRepository viewedDay,
    required ScheduleRepository schedules,
    required SettingsRepository settings,
    required this.pack,
    int? initialProductId,
    this.existing,
    this.prefill,
  }) : _supplements = supplements,
       _doses = doses,
       _journalDay = journalDay,
       _viewedDay = viewedDay,
       _schedules = schedules {
    final d = existing;
    final at = d?.at ?? clock.now();
    _initialMinutes = prefill?.timeOfDay ?? (at.hour * 60 + at.minute);
    _minutes = _initialMinutes;
    _oneOff = d != null && d.productId == null;
    if (d != null && d.productId == null) _lines.addAll(_linesFromDose(d));
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
    final pid = d != null ? d.productId : (prefill?.productId ?? initialProductId);
    save = Command1(_save);
    remind = Command1(_remind);
    quickLog = Command1(_quickLog);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.dose, id: existing!.id)));
    if (d == null) _viewedDay.addListener(_onViewedDay);
    if (pid != null) {
      _watchProduct(pid);
    } else {
      _schedulePreview();
    }
  }

  /// Thời gian chờ sau thay đổi cuối trước khi xem trước giới hạn an toàn.
  static const previewDelay = Duration(milliseconds: 300);

  final SupplementRepository _supplements;
  final SupplementDoseRepository _doses;
  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;
  final ScheduleRepository _schedules;
  final ReferencePack pack;

  /// Lần uống đang sửa; null khi ghi mới.
  final DoseEntry? existing;

  /// Ghi bù một lần theo lịch chưa đánh dấu: ngày, giờ, lượng điền sẵn.
  final DosePrefill? prefill;

  static const _iuCapable = {'vitD', 'vitA', 'vitE'};

  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  CacheHandle<ProductDetail?>? _product;
  late final int _initialMinutes;
  late int _minutes;

  /// Chữ trong ô lượng (theo đơn vị của sản phẩm) và giá trị điền sẵn; rỗng khi chưa đọc xong sản phẩm.
  String _amountText = '';
  String _initialAmountText = '';
  double _initialServings = 1;
  int? _amountProductId;

  DoseLinkCandidate? _candidate;
  int _candidateSeq = 0;

  /// Người dùng tự chọn theo lịch (true) hay uống thêm; null khi chưa chọn cho lần ứng viên hiện tại.
  bool? _linkChoice;

  /// Dòng chất của lần đang sửa mà màn không hiện (chất không còn trong gói, dòng không gắn chất): ghi lại nguyên.
  final _keptLines = <IntakeLine>[];

  /// Bản chụp lần uống ngay trước lần lưu gần nhất khi sửa (Hoàn tác sau khi sửa).
  DoseSnapshot? _editSnapshot;
  late bool _oneOff;
  final _lines = <OneOffLine>[];
  Timer? _previewTimer;
  int _previewSeq = 0;
  bool _disposed = false;
  List<UlFlag> _ulPreview = const [];

  /// Chất sẽ vượt giới hạn an toàn trong ngày nếu lưu lần uống này (rỗng khi không vượt, chưa đủ thông tin hoặc lỗi).
  /// Đang tính thì giữ kết quả cũ.
  List<UlFlag> get ulPreview => _ulPreview;

  /// Ghi hoặc sửa với lượng uống (chữ trong ô) và cách trừ kho khi chỉ còn hộp hết hạn.
  late final Command1<DoseLogOutcome, ({String amountText, String name, ExpiredBoxChoice expired})> save;

  /// Xóa lần uống đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  /// Đặt nhắc một lần với lượng uống (chữ trong ô) khi [remindsInstead]; kết quả là mã lịch vừa tạo.
  late final Command1<int, String> remind;

  /// Ghi nhanh từ bước chọn sản phẩm (đặc tả supplement-quick-log): 1 khẩu phần, giờ hiện tại của ngày đang xem, cùng
  /// đường ghi với nút Lưu; [ExpiredBoxChoice] khi chỉ còn hộp hết hạn.
  late final Command1<DoseLogOutcome, ({int productId, ExpiredBoxChoice expired})> quickLog;

  int? _quickProductId;
  DateTime? _quickAt;

  /// Sản phẩm đang ghi nhanh (vòng xoay trên nút); null khi không ghi.
  int? get quickLoggingProductId => quickLog.running ? _quickProductId : null;

  /// Dòng chất của [servings] khẩu phần sản phẩm [productId] theo thành phần đã lưu.
  List<IntakeLine> _quickLines(int productId, [double servings = 1]) =>
      doseLinesFromIngredients(pack, _catalog.value.ingredients[productId] ?? const [], servings);

  /// Sản phẩm ra ít nhất một dòng chất (có thành phần đủ chất, lượng, đơn vị): có nút ghi nhanh.
  bool canQuickLog(int productId) => _quickLines(productId).any((l) => l.nutrientId != null);

  Future<Result<DoseLogOutcome>> _quickLog(({int productId, ExpiredBoxChoice expired}) input) async {
    _quickProductId = input.productId;
    final summary = products.where((s) => s.product.id == input.productId).firstOrNull;
    if (summary == null || !canQuickLog(input.productId)) {
      return Result.error(FormatException('Không ghi nhanh được sản phẩm ${input.productId}'));
    }
    final now = clock.now();
    final day = _viewedDay.day;
    final at = DateTime(day.year, day.month, day.day, now.hour, now.minute);
    _quickAt = at;
    final name = summary.product.name;
    final servings = summary.product.servingsPrefill;
    return _doses.recordDose(
      productId: input.productId,
      name: name,
      servings: servings,
      at: at,
      lines: _quickLines(input.productId, servings),
      expiredBoxes: input.expired,
      summaryLabel: name,
    );
  }

  /// Đọc lại lần uống [doseId] vừa ghi nhanh (để mở màn Sửa); null khi không còn (đã hoàn tác). Dùng được sau khi màn
  /// đóng (không giữ ViewModel).
  Future<DoseEntry?> Function() quickLoggedDoseLoader(int doseId) {
    final journalDay = _journalDay;
    final day = _quickAt ?? _viewedDay.day;
    return () async => (await journalDay.readDay(day)).doses.where((d) => d.id == doseId).firstOrNull;
  }

  bool get isEditing => existing != null;
  bool get oneOff => _oneOff;

  /// Đã đọc xong danh sách và sản phẩm đang chọn (nếu có).
  bool get loaded => _catalog.loaded && (_product?.loaded ?? true);

  /// Không đọc được sản phẩm đang chọn (đọc lỗi, hoặc không còn): màn báo lỗi, không rơi sang biểu mẫu "Ghi một lần".
  bool get productMissing {
    final h = _product;
    return anyFirstLoadFailed([_catalog, h]) || (h != null && h.loaded && h.value == null);
  }

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    for (final h in <CacheHandle<Object?>?>[_catalog, _product]) {
      try {
        await h?.refresh();
      } on Exception {
        // Giữ lỗi trong handle, màn vẫn hiện "Thử lại".
      }
    }
    if (!_disposed) notifyListeners();
  }

  List<ProductSummary> get products => _catalog.value.products;
  ProductDetail? get product => _product?.value;
  int get minutes => _minutes;
  List<OneOffLine> get lines => List.unmodifiable(_lines);

  /// Đang ở bước chọn sản phẩm (mở từ nút Ghi, chưa chọn gì).
  bool get choosing => _product == null && !_oneOff && !isEditing;

  bool iuCapable(String nutrientId) => _iuCapable.contains(nutrientId);

  /// Chất chọn được khi ghi một lần (không gồm nhóm đa lượng trừ chất xơ, retinol, chất không có đơn vị nhãn
  /// tương ứng).
  List<NutrientDef> get oneOffOptions => [
    for (final d in pack.nutrients.values)
      if ((d.group != 'macro' || d.id == 'fiber') &&
          d.id != 'retinol' &&
          SupplementIngredientHelper.labelUnitForPackUnit(d.unit) != null)
        d,
  ];

  void _watchProduct(int id) {
    final old = _product;
    _product = _supplements.watchProduct(id, _onProduct);
    old?.cancel();
    _syncProduct();
  }

  void _onProduct() {
    _syncProduct();
    notifyListeners();
  }

  /// Đọc được sản phẩm thì điền sẵn lượng (một lần cho mỗi sản phẩm), tìm lại lần theo lịch và xem trước.
  void _syncProduct() {
    final p = product;
    if (p != null && _amountProductId != p.product.id) {
      _amountProductId = p.product.id;
      final ex = existing;
      final pre = prefill;
      _initialServings = ex != null && ex.productId == p.product.id
          ? ex.servings
          : (pre != null && pre.productId == p.product.id ? pre.servings : p.product.servingsPrefill);
      _initialAmountText = fmt(doseUnits(_initialServings, p.product.unitsPerServing));
      _amountText = _initialAmountText;
    }
    _refreshCandidate();
    _schedulePreview();
  }

  void _onViewedDay() {
    notifyListeners();
    _refreshCandidate();
    _schedulePreview();
  }

  /// Chữ trong ô lượng uống.
  String get amountText => _amountText;

  /// Chữ điền sẵn trong ô lượng (để biết người dùng đã sửa chưa).
  String get initialAmountText => _initialAmountText;

  /// Số khẩu phần ứng với chữ trong ô lượng; null khi ô trống hoặc sai.
  double? get typedServings {
    final p = product;
    return p == null ? null : _productDose(p, _amountText)?.servings;
  }

  /// Ngày sẽ ghi lần uống mới khi khác hôm nay (`YYYY-MM-DD`): ghi bù một lần theo lịch, hoặc đang xem ngày khác.
  /// null khi ghi cho hôm nay và khi sửa lần uống.
  String? get loggingDay {
    if (existing != null) return null;
    final day = prefill?.day ?? dayKey(_viewedDay.day);
    return day == dayKey(clock.now()) ? null : day;
  }

  /// Lần theo lịch mà lần uống đang nhập có thể tính cho; null thì không hiện nhóm chọn.
  DoseLinkCandidate? get linkCandidate => product == null ? null : _candidate;

  /// Đang chọn tính theo lịch (chỉ có nghĩa khi [linkCandidate] khác null).
  bool get countsAsScheduled {
    final c = linkCandidate;
    return c != null && _scheduledFor(c);
  }

  CandidateDay get candidateDay {
    final c = _candidate;
    if (c == null || c.day == dayKey(_at)) return CandidateDay.same;
    final now = clock.now();
    return c.day == dayKey(DateTime(now.year, now.month, now.day - 1, 12))
        ? CandidateDay.yesterday
        : CandidateDay.dayBefore;
  }

  /// Lần theo lịch ứng viên là của hôm nay và chưa tới giờ (còn được nhắc).
  bool get candidateWaiting {
    final c = _candidate;
    if (c == null) return false;
    final now = clock.now();
    return c.reminds && c.day == dayKey(now) && c.timeOfDay > now.hour * 60 + now.minute;
  }

  void chooseLink({required bool scheduled}) {
    _linkChoice = scheduled;
    notifyListeners();
  }

  /// Đã chọn thì theo lựa chọn; chưa chọn: lần đang tính sẵn cho lịch hoặc lần đang ghi bù thì theo lịch, đang sửa mà
  /// chưa đổi giờ thì giữ "uống thêm", còn lại theo lượng.
  bool _scheduledFor(DoseLinkCandidate c) {
    final chosen = _linkChoice;
    if (chosen != null) return chosen;
    if (c.linked) return true;
    if (isEditing && _minutes == _initialMinutes) return false;
    final pre = prefill;
    if (pre != null && pre.scheduleId == c.scheduleId && pre.day == c.day) return true;
    final servings = typedServings;
    return servings != null && defaultsToScheduled(servings, c.servings);
  }

  void _refreshCandidate() => unawaited(_loadCandidate());

  Future<void> _loadCandidate() async {
    final seq = ++_candidateSeq;
    final p = product;
    DoseLinkCandidate? next;
    if (p != null) {
      next = switch (await _fetchCandidate(p.product.id, _at)) {
        Ok(:final value) => value,
        Err() => null,
      };
    }
    if (_disposed || seq != _candidateSeq) return;
    if (next == _candidate) return;
    _adopt(next);
    notifyListeners();
  }

  /// Nhận lần ứng viên mới; sang lần theo lịch khác thì bỏ lựa chọn cũ để chọn sẵn lại.
  void _adopt(DoseLinkCandidate? next) {
    if (next?.scheduleId != _candidate?.scheduleId || next?.day != _candidate?.day) _linkChoice = null;
    _candidate = next;
  }

  Future<Result<DoseLinkCandidate?>> _fetchCandidate(int productId, DateTime at) {
    final pre = prefill;
    return _doses.linkCandidate(
      productId: productId,
      at: at,
      editingDoseId: existing?.id,
      target: pre != null && pre.productId == productId ? (scheduleId: pre.scheduleId, day: pre.day) : null,
    );
  }

  void pickProduct(int productId) {
    _oneOff = false;
    _watchProduct(productId);
    notifyListeners();
    _schedulePreview();
  }

  void startOneOff() {
    _oneOff = true;
    notifyListeners();
    _schedulePreview();
  }

  /// Đóng biểu mẫu mở từ bước chọn: bỏ những gì đã nhập, quay lại bước chọn sản phẩm.
  void backToChoosing() {
    _product?.cancel();
    _product = null;
    _oneOff = false;
    _lines.clear();
    _amountText = '';
    _initialAmountText = '';
    _amountProductId = null;
    _candidateSeq++;
    _adopt(null);
    _minutes = _initialMinutes;
    _ulPreview = const [];
    notifyListeners();
    _schedulePreview();
  }

  void setMinutes(int minutes) {
    _minutes = minutes;
    notifyListeners();
    _refreshCandidate();
    _schedulePreview();
  }

  /// Chữ trong ô lượng đổi: dòng quy ra khẩu phần, lựa chọn chọn sẵn và xem trước giới hạn an toàn đổi theo.
  void setAmountText(String text) {
    if (text == _amountText) return;
    _amountText = text;
    notifyListeners();
    _schedulePreview();
  }

  void addLine(String nutrientId) {
    _lines.add(OneOffLine(nutrientId));
    notifyListeners();
    _schedulePreview();
  }

  void updateLine(OneOffLine line, void Function(OneOffLine) change) {
    change(line);
    notifyListeners();
    _schedulePreview();
  }

  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(previewDelay, () => unawaited(_runPreview()));
  }

  /// Giờ của lần uống: ngày của lần đang sửa, của lần theo lịch đang ghi bù, hoặc ngày đang xem khi ghi mới.
  DateTime get _at {
    final pre = prefill;
    final day = existing?.at ?? (pre == null ? _viewedDay.day : DateTime.parse(pre.day));
    return DateTime(day.year, day.month, day.day, _minutes ~/ 60, _minutes % 60);
  }

  /// Giờ chọn chưa tới (sửa mà giữ nguyên giờ đã lưu thì không tính).
  bool get timeNotYet => !(isEditing && _minutes == _initialMinutes) && isFutureEntryTime(_at);

  /// Giờ chưa tới nhưng đặt được nhắc một lần thay vì ghi: ghi mới (không sửa, không ghi bù) cho hôm nay một sản phẩm
  /// trong kho (đặc tả planner, đợt 2). Các trường hợp khác giữ lỗi "Giờ này chưa tới.".
  bool get remindsInstead =>
      timeNotYet && existing == null && prefill == null && product != null && dayKey(_at) == dayKey(clock.now());

  /// Đã đồng ý nhắc giờ (có thông báo cho lịch vừa đặt).
  bool get notificationsEnabled => _settings.loaded && _settings.value.notificationConsent != null;

  /// Mời bật nhắc giờ sau khi lưu: chỉ một lần.
  bool get inviteReminders => _settings.value.inviteReminders;

  Future<Result<int>> _remind(String amountText) async {
    final p = product;
    if (!remindsInstead || p == null) return const Result.error(FormatException('Không đặt nhắc được'));
    final dose = _productDose(p, amountText);
    if (dose == null) return const Result.error(FormatException('amountInvalid'));
    _amountText = amountText;
    return _schedules.addOneTime(p.product.id, _minutes, dose.servings, day: dayKey(clock.now()));
  }

  /// Hoàn tác "Đặt nhắc": bỏ lịch [scheduleId] vừa tạo (chưa đánh dấu thì không còn ngày nào hiệu lực). Dùng được sau
  /// khi màn đóng (không giữ ViewModel).
  UndoAction undoReminder(int scheduleId) {
    final schedules = _schedules;
    final today = dayKey(clock.now());
    return () => schedules.endSchedule(scheduleId, today: today);
  }

  /// Dòng chất của lần uống theo ô nhập hiện tại; null khi chưa đủ thông tin (chưa chọn sản phẩm, lượng sai).
  List<IntakeLine>? _currentLines(String amountText) {
    final p = product;
    if (p != null) return _productDose(p, amountText)?.lines;
    if (!_oneOff) return null;
    final lines = _oneOffIntakeLines();
    return lines.isEmpty ? null : lines;
  }

  Future<void> _runPreview() async {
    final seq = ++_previewSeq;
    final lines = _currentLines(_amountText);
    List<UlFlag> next;
    if (lines == null) {
      next = const [];
    } else {
      final res = await _doses.previewUl(at: _at, lines: lines, replacingDoseId: existing?.id);
      next = switch (res) {
        Ok(:final value) => value,
        Err() => const [],
      };
    }
    if (_disposed || seq != _previewSeq) return;
    if (_sameFlags(next, _ulPreview)) return;
    _ulPreview = next;
    notifyListeners();
  }

  static bool _sameFlags(List<UlFlag> a, List<UlFlag> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].nutrientId != b[i].nutrientId || a[i].amount != b[i].amount || a[i].ul != b[i].ul) return false;
    }
    return true;
  }

  static double? _parse(String raw) {
    final v = parseNumberInput(raw);
    return v == null || !v.isFinite || v <= 0 ? null : v;
  }

  /// Khẩu phần và dòng chất của lần uống theo sản phẩm [p] từ lượng gõ theo đơn vị của sản phẩm. Ô chưa đổi thì giữ
  /// đúng số khẩu phần điền sẵn (ô hiện số làm tròn); sửa lần uống thì giữ cả dòng chất đã lưu (thành phần có thể đã
  /// sửa sau lần uống), rà soát logic mục 1.
  ({double servings, List<IntakeLine> lines})? _productDose(ProductDetail p, String amountText) {
    final double servings;
    if (amountText.trim() == _initialAmountText && _amountProductId == p.product.id) {
      final ex = existing;
      if (ex != null && ex.productId == p.product.id) return (servings: ex.servings, lines: ex.lines);
      servings = _initialServings;
    } else {
      final amount = _parse(amountText);
      if (amount == null) return null;
      servings = amount / p.product.unitsPerServing;
    }
    return (servings: servings, lines: doseLinesFromIngredients(pack, p.ingredients, servings));
  }

  List<OneOffLine> _linesFromDose(DoseEntry d) {
    final out = <OneOffLine>[];
    for (final line in d.lines) {
      final id = line.nutrientId;
      if (id == null || !pack.nutrients.containsKey(id)) {
        _keptLines.add(line);
        continue;
      }
      final (amount, unit) = _shownAmount(line, id);
      out.add(
        OneOffLine(id)
          ..amountText = amount == null ? '' : fmt(amount)
          ..iu = unit == LabelUnit.iu
          ..unit = unit == LabelUnit.iu ? null : unit
          ..eForm = switch (line.form) {
            NutrientForm.synthetic2r ||
            NutrientForm.syntheticMass ||
            NutrientForm.dlAlphaTocopherylAcetate ||
            NutrientForm.dlAlphaTocopherylSuccinate => OneOffVitEForm.synthetic,
            NutrientForm.natural2r ||
            NutrientForm.dAlphaTocopherylAcetate ||
            NutrientForm.dAlphaTocopherylSuccinate => OneOffVitEForm.natural,
            _ => OneOffVitEForm.unknown,
          }
          ..vitAPreformed = line.form != NutrientForm.betaCarotene && line.form != NutrientForm.betaCaroteneMass,
      );
      final l = out.last.._original = line;
      l
        .._originalText = l.amountText
        .._originalIu = l.iu
        .._originalEForm = l.eForm
        .._originalVitAPreformed = l.vitAPreformed;
    }
    return out;
  }

  /// Lượng và đơn vị hiện ở ô nhập của dòng đã lưu [line]: số và đơn vị trên nhãn; thiếu thì lượng đã đổi theo đơn vị
  /// chuẩn (đơn vị null).
  static (double?, LabelUnit?) _shownAmount(IntakeLine line, String nutrientId) {
    final unit = LabelUnit.values.where((u) => u.name == line.labelUnit).firstOrNull;
    final label = line.labelAmount;
    return label != null && unit != null ? (label, unit) : (line.amounts[nutrientId], null);
  }

  /// Dòng [l] như sẽ lưu; null khi lượng trống hay sai, hoặc chất không có đơn vị tương ứng.
  IntakeLine? _intakeLineOf(OneOffLine l) {
    final original = l._original;
    if (l._unchanged) return original;
    final amount = _parse(l.amountText);
    if (amount == null) return null;
    // Chỉ đổi lượng của dòng đã lưu: nhân theo tỷ lệ số mới trên số cũ, giữ đơn vị, dạng, phần đổi từ hợp chất và lượng
    // tính giới hạn (rà soát logic các luồng 17/12/2026, mục 2). Đổi lại từ đầu thì mất các thứ đó.
    if (original != null && l._sameKind) {
      final (shown, unit) = _shownAmount(original, l.nutrientId);
      if (shown != null && shown > 0) {
        final ratio = amount / shown;
        final scaled = original.scaled(ratio);
        return IntakeLine(
          nutrientId: scaled.nutrientId,
          freeName: scaled.freeName,
          source: scaled.source,
          form: scaled.form,
          uncertain: scaled.uncertain,
          labelAmount: unit == null ? original.labelAmount : amount,
          labelUnit: original.labelUnit,
          amounts: scaled.amounts,
          ulAmounts: scaled.ulAmounts,
          labelForm: original.labelForm,
        );
      }
    }
    final unit = l.iu
        ? LabelUnit.iu
        : l.unit ?? SupplementIngredientHelper.labelUnitForPackUnit(pack.nutrients[l.nutrientId]!.unit);
    // Danh sách chọn đã bỏ chất không có đơn vị tương ứng; không đoán đơn vị.
    if (unit == null) return null;
    final form = switch (l.nutrientId) {
      // Khối lượng beta-caroten đổi sang IU: IU là lượng vitamin A, không phải khối lượng.
      'vitA' when l._sameForm && l.iu && original?.form == NutrientForm.betaCaroteneMass => NutrientForm.betaCarotene,
      // Chỉ đổi đơn vị: giữ dạng đã lưu.
      _ when l._sameForm && original?.form != null => original!.form!,
      'vitE' => switch (l.eForm) {
        OneOffVitEForm.natural => NutrientForm.natural2r,
        OneOffVitEForm.synthetic => NutrientForm.synthetic2r,
        OneOffVitEForm.unknown => NutrientForm.unknown,
      },
      'vitA' => l.vitAPreformed ? NutrientForm.retinol : NutrientForm.betaCarotene,
      'folicAcid' => NutrientForm.folicAcid,
      _ => NutrientForm.unknown,
    };
    // Vitamin A chỉ nhận µg, µg RAE, IU; riêng khối lượng beta-caroten ghi được mg, g. Dòng đó đổi sang dạng có sẵn thì
    // số đang gõ tính sang µg.
    final toUg = l.nutrientId == 'vitA' && form != NutrientForm.betaCaroteneMass
        ? switch (unit) {
            LabelUnit.mg => 1e3,
            LabelUnit.g => 1e6,
            _ => null,
          }
        : null;
    return SupplementIngredientHelper.toOneOffIntakeLine(
      pack,
      nutrientId: l.nutrientId,
      form: form,
      amount: amount * (toUg ?? 1),
      unit: toUg == null ? unit : LabelUnit.ug,
    );
  }

  /// Lượng app tính (đơn vị chuẩn của chất) của dòng đã lưu đang sửa, khi khác số đang hiện theo nhãn (đổi đơn vị, đổi
  /// từ hợp chất); null khi trùng, khi ghi mới hay lượng sai.
  double? countedAmount(OneOffLine line) {
    if (line._original == null) return null;
    final built = _intakeLineOf(line);
    final counted = built?.amounts[line.nutrientId];
    if (built == null || counted == null) return null;
    final packUnit = SupplementIngredientHelper.labelUnitForPackUnit(pack.nutrients[line.nutrientId]!.unit);
    final sameUnit = !line.iu && (line.unit == null || line.unit == packUnit);
    final typed = _parse(line.amountText);
    return sameUnit && typed != null && fmt(typed) == fmt(counted) ? null : counted;
  }

  List<IntakeLine> _oneOffIntakeLines() {
    final out = [for (final l in _lines) ?_intakeLineOf(l)];
    if (out.isNotEmpty) out.addAll(_keptLines);
    return out;
  }

  /// Ghi một lần: dòng chất có gõ lượng mà lượng sai ("0", "abc"); trước đây dòng này bị bỏ khi lưu mà không báo. Ô
  /// trống là bỏ chất đó (màn không có nút bỏ dòng; dòng gợi ý nói rõ), dòng giữ nguyên như lúc mở thì không xét.
  bool lineAmountInvalid(OneOffLine line) =>
      !line._unchanged && line.amountText.trim().isNotEmpty && _parse(line.amountText) == null;

  /// Lỗi ô nhập; null khi lưu được.
  DoseInputError? validate(String amountText) {
    if (product != null) return _parse(amountText) == null ? DoseInputError.amountInvalid : null;
    if (_lines.any(lineAmountInvalid)) return DoseInputError.lineAmountInvalid;
    return _oneOffIntakeLines().isEmpty ? DoseInputError.noLines : null;
  }

  Future<Result<DoseLogOutcome>> _save(({String amountText, String name, ExpiredBoxChoice expired}) input) async {
    final error = validate(input.amountText);
    if (error != null) return Result.error(FormatException(error.name));
    if (timeNotYet) return const Result.error(FormatException('timeNotYet'));
    _amountText = input.amountText;
    final at = _at;
    final p = product;
    final dose = p == null ? null : _productDose(p, input.amountText)!;
    final servings = dose?.servings ?? 1.0;
    final name = p?.product.name ?? (input.name.trim().isEmpty ? 'Bổ sung' : input.name.trim());
    final lines = dose?.lines ?? _oneOffIntakeLines();
    // Tìm lại lần theo lịch đúng lúc lưu, để thứ được ghi là thứ đang chọn.
    var link = const DoseLinkAuto() as DoseLink;
    if (p != null) {
      final found = await _fetchCandidate(p.product.id, at);
      if (found case Ok(:final value)) {
        _candidateSeq++;
        _adopt(value);
        link = value != null && _scheduledFor(value)
            ? DoseLinkScheduled((scheduleId: value.scheduleId, day: value.day))
            : const DoseLinkExtra();
      }
    }
    final ex = existing;
    if (ex != null) _editSnapshot = await _journalDay.doseSnapshot(ex.id);
    return ex == null
        ? _doses.recordDose(
            productId: p?.product.id,
            name: name,
            servings: servings,
            at: at,
            lines: lines,
            expiredBoxes: input.expired,
            summaryLabel: name,
            link: link,
          )
        : _doses.updateDose(
            doseId: ex.id,
            productId: p?.product.id,
            name: name,
            servings: servings,
            at: at,
            lines: lines,
            expiredBoxes: input.expired,
            summaryLabel: name,
            link: link,
          );
  }

  /// Hoàn tác lần vừa ghi; dùng được cả sau khi màn đóng (không giữ ViewModel).
  UndoAction undoFor(int doseId) {
    final journalDay = _journalDay;
    return () => journalDay.deleteDose(doseId);
  }

  /// Hoàn tác lần sửa vừa lưu: trả lần uống về đúng như trước khi sửa (giờ, dòng chất, lần theo lịch, phần trừ từng
  /// hộp), không xóa (rà soát logic 03/12/2026, mục 2). null khi chưa chụp được: không có Hoàn tác.
  UndoAction? undoEdit() {
    final snapshot = _editSnapshot;
    if (snapshot == null) return null;
    final journalDay = _journalDay;
    return () => journalDay.restoreDose(snapshot);
  }

  @override
  void dispose() {
    _disposed = true;
    _previewTimer?.cancel();
    if (existing == null) _viewedDay.removeListener(_onViewedDay);
    _catalog.cancel();
    _settings.cancel();
    _product?.cancel();
    save.dispose();
    remind.dispose();
    quickLog.dispose();
    delete.dispose();
    super.dispose();
  }
}
