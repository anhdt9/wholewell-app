/// ViewModel của màn Ghi bổ sung và Sửa lần uống (PR 6.7d): chọn sản phẩm trong Kho hoặc ghi một lần (nhập từng chất),
/// giờ uống, số khẩu phần; ghi, sửa, xóa lần uống.
///
/// Sản phẩm đọc từ `SupplementRepository`, ngày ghi (lần mới) từ `ViewedDayRepository`, ghi qua
/// `SupplementDoseRepository`, xóa và hoàn tác qua `JournalDayRepository`. Builder của route tạo.
///
/// Xem trước giới hạn an toàn (đặc tả alerts-improve-1, mục B): sau mỗi thay đổi (sản phẩm, số khẩu phần, giờ, chất
/// ghi một lần), chờ 300 ms rồi hỏi repository lần uống này có làm vượt giới hạn không; kết quả trong `ulPreview`.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/number_format.dart';
import '../../../domain/supplement_ingredient_helper.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';

export '../../../data/repositories/supplement_dose_repository.dart'
    show DoseLogOutcome, DoseLogged, DoseNeedsExpiredChoice;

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

  // Dòng đã lưu khi mở để sửa, và các ô như lúc mở (rà soát logic 03/12/2026, mục 1): ô hiện số đã làm tròn, nên
  // dòng chưa đổi thì ghi lại đúng dòng cũ thay vì đọc ngược số trên ô.
  IntakeLine? _original;
  String _originalText = '';
  bool _originalIu = false;
  OneOffVitEForm _originalEForm = OneOffVitEForm.unknown;
  bool _originalVitAPreformed = true;

  bool get _unchanged =>
      _original != null &&
      amountText == _originalText &&
      iu == _originalIu &&
      eForm == _originalEForm &&
      vitAPreformed == _originalVitAPreformed;
}

enum DoseInputError { servingsInvalid, noLines }

class SupplementDoseViewModel extends ChangeNotifier {
  SupplementDoseViewModel({
    required SupplementRepository supplements,
    required SupplementDoseRepository doses,
    required JournalDayRepository journalDay,
    required ViewedDayRepository viewedDay,
    required this.pack,
    int? initialProductId,
    this.existing,
  }) : _supplements = supplements,
       _doses = doses,
       _journalDay = journalDay,
       _viewedDay = viewedDay {
    final d = existing;
    final at = d?.at ?? clock.now();
    _initialMinutes = at.hour * 60 + at.minute;
    _minutes = _initialMinutes;
    _servingsText = d == null ? '1' : fmt(d.servings);
    _initialServingsText = _servingsText;
    _oneOff = d != null && d.productId == null;
    if (d != null && d.productId == null) _lines.addAll(_linesFromDose(d));
    _catalog = supplements.watchCatalog(notifyListeners);
    final pid = d?.productId ?? initialProductId;
    if (pid != null) _watchProduct(pid);
    save = Command1(_save);
    quickLog = Command1(_quickLog);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.dose, id: existing!.id)));
    if (d == null) _viewedDay.addListener(_schedulePreview);
    _schedulePreview();
  }

  /// Thời gian chờ sau thay đổi cuối trước khi xem trước giới hạn an toàn.
  static const previewDelay = Duration(milliseconds: 300);

  final SupplementRepository _supplements;
  final SupplementDoseRepository _doses;
  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;
  final ReferencePack pack;

  /// Lần uống đang sửa; null khi ghi mới.
  final DoseEntry? existing;

  static const _iuCapable = {'vitD', 'vitA', 'vitE'};

  late final CacheHandle<SupplementCatalog> _catalog;
  CacheHandle<ProductDetail?>? _product;
  late final int _initialMinutes;
  late int _minutes;
  late String _servingsText;
  late final String _initialServingsText;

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

  /// Ghi hoặc sửa với số khẩu phần (chữ trong ô) và cách trừ kho khi chỉ còn hộp hết hạn.
  late final Command1<DoseLogOutcome, ({String servingsText, String name, ExpiredBoxChoice expired})> save;

  /// Xóa lần uống đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  /// Ghi nhanh từ bước chọn sản phẩm (đặc tả supplement-quick-log): 1 khẩu phần, giờ hiện tại của ngày đang xem, cùng
  /// đường ghi với nút Lưu; [ExpiredBoxChoice] khi chỉ còn hộp hết hạn.
  late final Command1<DoseLogOutcome, ({int productId, ExpiredBoxChoice expired})> quickLog;

  int? _quickProductId;
  DateTime? _quickAt;

  /// Sản phẩm đang ghi nhanh (vòng xoay trên nút); null khi không ghi.
  int? get quickLoggingProductId => quickLog.running ? _quickProductId : null;

  /// Dòng chất của 1 khẩu phần sản phẩm [productId] theo thành phần đã lưu.
  List<IntakeLine> _quickLines(int productId) =>
      doseLinesFromIngredients(pack, _catalog.value.ingredients[productId] ?? const [], 1);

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
    return _doses.recordDose(
      productId: input.productId,
      name: name,
      servings: 1,
      at: at,
      lines: _quickLines(input.productId),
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
  }

  void _onProduct() {
    notifyListeners();
    _schedulePreview();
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
    _servingsText = _initialServingsText;
    _minutes = _initialMinutes;
    _ulPreview = const [];
    notifyListeners();
    _schedulePreview();
  }

  void setMinutes(int minutes) {
    _minutes = minutes;
    notifyListeners();
    _schedulePreview();
  }

  /// Chữ trong ô số khẩu phần đổi (để xem trước giới hạn an toàn).
  void setServingsText(String text) {
    if (text == _servingsText) return;
    _servingsText = text;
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

  /// Giờ của lần uống: ngày của lần đang sửa, hoặc ngày đang xem khi ghi mới.
  DateTime get _at {
    final day = existing?.at ?? _viewedDay.day;
    return DateTime(day.year, day.month, day.day, _minutes ~/ 60, _minutes % 60);
  }

  /// Giờ chọn chưa tới (sửa mà giữ nguyên giờ đã lưu thì không tính).
  bool get timeNotYet => !(isEditing && _minutes == _initialMinutes) && isFutureEntryTime(_at);

  /// Dòng chất của lần uống theo ô nhập hiện tại; null khi chưa đủ thông tin (chưa chọn sản phẩm, số khẩu phần sai).
  List<IntakeLine>? _currentLines(String servingsText) {
    final p = product;
    if (p != null) return _productDose(p, servingsText)?.lines;
    if (!_oneOff) return null;
    final lines = _oneOffIntakeLines();
    return lines.isEmpty ? null : lines;
  }

  Future<void> _runPreview() async {
    final seq = ++_previewSeq;
    final lines = _currentLines(_servingsText);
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
    final v = double.tryParse(raw.trim().replaceAll(',', '.'));
    return v == null || !v.isFinite || v <= 0 ? null : v;
  }

  /// Khẩu phần và dòng chất của lần uống theo sản phẩm [p]. Sửa mà không đổi sản phẩm và số khẩu phần thì giữ đúng
  /// khẩu phần và dòng chất đã lưu (ô hiện số làm tròn; thành phần có thể đã sửa sau lần uống), rà soát logic mục 1.
  ({double servings, List<IntakeLine> lines})? _productDose(ProductDetail p, String servingsText) {
    final ex = existing;
    if (ex != null && ex.productId == p.product.id && servingsText.trim() == _initialServingsText) {
      return (servings: ex.servings, lines: ex.lines);
    }
    final servings = _parse(servingsText);
    return servings == null
        ? null
        : (servings: servings, lines: doseLinesFromIngredients(pack, p.ingredients, servings));
  }

  List<OneOffLine> _linesFromDose(DoseEntry d) {
    final out = <OneOffLine>[];
    for (final line in d.lines) {
      final id = line.nutrientId;
      if (id == null || !pack.nutrients.containsKey(id)) {
        _keptLines.add(line);
        continue;
      }
      final amount = line.labelAmount ?? line.amounts[id];
      out.add(
        OneOffLine(id)
          ..amountText = amount == null ? '' : fmt(amount)
          ..iu = line.labelUnit == LabelUnit.iu.name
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
          ..vitAPreformed = line.form != NutrientForm.betaCarotene,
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

  List<IntakeLine> _oneOffIntakeLines() {
    final out = <IntakeLine>[];
    for (final l in _lines) {
      if (l._unchanged) {
        out.add(l._original!);
        continue;
      }
      final amount = _parse(l.amountText);
      if (amount == null) continue;
      final unit = l.iu
          ? LabelUnit.iu
          : SupplementIngredientHelper.labelUnitForPackUnit(pack.nutrients[l.nutrientId]!.unit);
      // Danh sách chọn đã bỏ chất không có đơn vị tương ứng; không đoán đơn vị.
      if (unit == null) continue;
      final form = switch (l.nutrientId) {
        'vitE' => switch (l.eForm) {
          OneOffVitEForm.natural => NutrientForm.natural2r,
          OneOffVitEForm.synthetic => NutrientForm.synthetic2r,
          OneOffVitEForm.unknown => NutrientForm.unknown,
        },
        'vitA' => l.vitAPreformed ? NutrientForm.retinol : NutrientForm.betaCarotene,
        'folicAcid' => NutrientForm.folicAcid,
        _ => NutrientForm.unknown,
      };
      final line = SupplementIngredientHelper.toOneOffIntakeLine(
        pack,
        nutrientId: l.nutrientId,
        form: form,
        amount: amount,
        unit: unit,
      );
      if (line != null) out.add(line);
    }
    if (out.isNotEmpty) out.addAll(_keptLines);
    return out;
  }

  /// Lỗi ô nhập; null khi lưu được.
  DoseInputError? validate(String servingsText) {
    if (product != null) return _parse(servingsText) == null ? DoseInputError.servingsInvalid : null;
    return _oneOffIntakeLines().isEmpty ? DoseInputError.noLines : null;
  }

  Future<Result<DoseLogOutcome>> _save(({String servingsText, String name, ExpiredBoxChoice expired}) input) async {
    final error = validate(input.servingsText);
    if (error != null) return Result.error(FormatException(error.name));
    if (timeNotYet) return const Result.error(FormatException('timeNotYet'));
    final at = _at;
    final p = product;
    final dose = p == null ? null : _productDose(p, input.servingsText)!;
    final servings = dose?.servings ?? 1.0;
    final name = p?.product.name ?? (input.name.trim().isEmpty ? 'Bổ sung' : input.name.trim());
    final lines = dose?.lines ?? _oneOffIntakeLines();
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
          );
  }

  /// Hoàn tác lần vừa ghi; dùng được cả sau khi màn đóng (không giữ ViewModel).
  VoidCallback undoFor(int doseId) {
    final journalDay = _journalDay;
    return () => journalDay.deleteDose(doseId);
  }

  /// Hoàn tác lần sửa vừa lưu: trả lần uống về đúng như trước khi sửa (giờ, dòng chất, lần theo lịch, phần trừ từng
  /// hộp), không xóa (rà soát logic 03/12/2026, mục 2). null khi chưa chụp được: không có Hoàn tác.
  VoidCallback? undoEdit() {
    final snapshot = _editSnapshot;
    if (snapshot == null) return null;
    final journalDay = _journalDay;
    return () => unawaited(journalDay.restoreDose(snapshot));
  }

  @override
  void dispose() {
    _disposed = true;
    _previewTimer?.cancel();
    if (existing == null) _viewedDay.removeListener(_schedulePreview);
    _catalog.cancel();
    _product?.cancel();
    save.dispose();
    quickLog.dispose();
    delete.dispose();
    super.dispose();
  }
}
