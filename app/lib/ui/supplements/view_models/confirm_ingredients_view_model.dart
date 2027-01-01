/// ViewModel của màn Xác nhận thành phần (PR 6.7c): các dòng đang sửa, dòng nào cần kiểm (thiếu lượng, thiếu đơn vị,
/// đơn vị không hợp, số không có trong chữ đọc từ ảnh), số khá lớn so với thường gặp, xác nhận từng dòng hoặc tất cả,
/// chuyển các dòng đã xác nhận thành thành phần để lưu.
///
/// Cũng giữ các dòng của màn Sửa sản phẩm (đặc tả dung-nhu-nhan, mục 3).
///
/// Hồ sơ (để so số lớn) đọc từ cache cài đặt. Màn mở nó (Quét / chụp nhãn, Sửa sản phẩm) tạo và hủy.
library;

import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/models/editable_ingredient.dart';
import '../../../domain/models/uncounted_ingredient.dart';
import '../../../domain/added_sugar.dart';
import '../../../domain/form_highlight.dart' show formNamesOf, namesMethylfolate;
import '../../../domain/label_ocr/label_row_region.dart';
import '../../../domain/label_percent_check.dart';
import '../../../domain/supplement_ingredient_helper.dart';
import '../../../domain/supplement_label_parser.dart' show UnrecognizedRow;

export '../../../domain/added_sugar.dart';
export '../../../domain/label_ocr/label_row_region.dart';
export '../../../domain/models/editable_ingredient.dart';
export '../../../domain/models/uncounted_ingredient.dart';
export '../../../domain/supplement_label_parser.dart' show UnrecognizedRow;

/// Lý do một dòng phải kiểm qua bảng sửa dòng, theo thứ tự ưu tiên hiển thị.
enum IngredientReviewReason {
  noAmount,
  noUnit,
  unitIncompatible,
  ambiguousNumber,

  /// Số có thể thiếu dấu thập phân do OCR ("05", ".35").
  lostDecimal,

  /// Hàng trên nhãn có nhiều chất hay nhiều số: không chắc số nào của chất nào (đặc tả label-reading-accuracy).
  rowUnclear,

  /// Lượng đã đọc theo số % in cạnh nó: chọn một cách đọc khác của cùng chữ số (đặc tả label-reading-accuracy, mục 4).
  readByPercent,

  /// Lượng đọc được lệch hẳn lượng mà số % in cạnh nó ngụ ý (đặc tả label-reading-accuracy, mục 4).
  percentMismatch,
  groupsDiffer,

  /// Nhãn chỉ ghi tên hợp chất khoáng ("Magnesium oxide 400 mg"): số này có thể là của cả hợp chất (đặc tả
  /// label-scan-inventory, mục B1.8).
  compoundName,

  /// Danh sách có dòng khác cùng chất, cùng dạng hay có dòng chưa rõ dạng: cộng cả hai có thể gấp đôi lượng (đặc tả
  /// audit-logic-2026-12, mục 3).
  duplicateNutrient,
}

class ConfirmIngredientsViewModel extends ChangeNotifier {
  ConfirmIngredientsViewModel({
    required SettingsRepository settings,
    required this.pack,
    required List<EditableIngredient> initialLines,
    this.rawOcrLines = const [],
    List<UnrecognizedRow> unrecognized = const [],
    List<UncountedIngredient> uncounted = const [],
    this.rowRegions = const [],
    this.labelImages = const [],
    this.fromDsld = false,
  }) : _lines = [...initialLines],
       _unrecognized = [...unrecognized],
       _uncounted = [...uncounted] {
    _settings = settings.watch(notifyListeners);
    for (final l in _lines) {
      final r = LabelPercentCheck.pickReading(
        pack,
        nutrientId: l.nutrientId,
        form: l.form,
        amount: l.labelAmount,
        unit: l.labelUnit,
        percents: l.labelPercents,
        alternatives: l.altAmounts,
      );
      if (r != null) {
        l
          ..labelAmount = r.amount
          ..readByPercent = r.percent;
        continue;
      }
      // Lượng và một cách đọc khác của cùng chữ số đều khớp số % ("Iron 14 mg 70" với nhãn 1,4 mg 7%): không biết cách
      // nào đúng, dòng cần kiểm như số có thể thiếu dấu thập phân.
      if (LabelPercentCheck.readingsCompete(
        pack,
        nutrientId: l.nutrientId,
        form: l.form,
        amount: l.labelAmount,
        unit: l.labelUnit,
        percents: l.labelPercents,
        alternatives: l.altAmounts,
      )) {
        l.lostDecimal = true;
      }
    }
    _initial = _content();
  }

  /// Các dòng của sản phẩm đã lưu, để sửa.
  ConfirmIngredientsViewModel.saved({
    required SettingsRepository settings,
    required ReferencePack pack,
    required List<ProductIngredient> ingredients,
  }) : this(
         settings: settings,
         pack: pack,
         initialLines: [for (final i in ingredients) EditableIngredient.fromSaved(i)],
       );

  late final List<Object?> _initial;

  List<Object?> _content() => [
    for (final l in _lines)
      (l.nutrientId, l.freeName, l.form, l.labelAmount, l.labelUnit, l.isCompound, l.folicAcidUg, l.labelForm),
  ];

  /// Các dòng khác lúc mở màn. Mở một dòng rồi xác nhận mà không đổi gì thì không tính.
  bool get linesChanged => !listEquals(_content(), _initial);

  final ReferencePack pack;

  /// Chữ đọc được từ ảnh, hiện để người dùng so.
  final List<String> rawOcrLines;

  /// Vùng trên ảnh của từng hàng OCR (`OcrLabelResult.regions`), để cắt dải ảnh hàng của mục "Chưa nhận ra".
  final List<LabelRowRegion?> rowRegions;

  /// Ảnh nhãn đã chụp (bytes), theo `LabelRowRegion.image`. Chỉ trong bộ nhớ tới khi rời màn, không lưu.
  final List<Uint8List> labelImages;

  /// Vùng trên ảnh của hàng [row] ở mục "Chưa nhận ra"; null khi không biết.
  LabelRowRegion? regionOf(UnrecognizedRow row) => LabelRowRegion.of(row.rawRows, rowRegions);

  /// Điền sẵn từ thư viện nhãn DSLD.
  final bool fromDsld;

  final List<EditableIngredient> _lines;
  final List<UnrecognizedRow> _unrecognized;
  final List<UncountedIngredient> _uncounted;

  /// Hàng có lượng mà bộ đọc không biết của chất nào: mục "Chưa nhận ra" (đặc tả label-reading-accuracy, mục 5). Không
  /// tính vào số đã xác nhận, không chặn Lưu.
  List<UnrecognizedRow> get unrecognized => List.unmodifiable(_unrecognized);

  /// Dòng điền sẵn cho bảng Thêm dòng từ hàng [row]: tên đọc được thì là "Chất khác" với tên đó; lượng, đơn vị từ hàng.
  EditableIngredient lineFromUnrecognized(UnrecognizedRow row) => EditableIngredient(
    freeName: row.name.isEmpty ? null : row.name,
    labelAmount: row.amount,
    labelUnit: row.unit,
    origin: IngredientOrigin.ocr,
    labelRegion: regionOf(row),
    labelRowText: row.text,
  );

  /// Thêm dòng người dùng vừa bấm "Xác nhận" ở bảng Thêm dòng từ hàng [row]: dòng vào danh sách và đã đánh dấu (không
  /// bắt tích lại; sửa 17/12/2026); hàng rời mục "Chưa nhận ra".
  void addFromUnrecognized(UnrecognizedRow row, EditableIngredient line) {
    if (!_unrecognized.remove(row)) return;
    _edited = true;
    _lines.add(line);
    notifyListeners();
  }

  /// Chất có trên nhãn mà nhãn không ghi lượng (sản phẩm từ thư viện nhãn): mục "Nhãn không ghi lượng" (đặc tả
  /// dong-nhan-khong-ghi-luong). Không tính vào tổng, vào số đã xác nhận, không chặn Lưu.
  List<UncountedIngredient> get uncounted => List.unmodifiable(_uncounted);

  /// Dòng cho bảng Thêm dòng từ chất [item]: chọn sẵn chất và dạng; lượng, đơn vị để trống cho người dùng nhập.
  EditableIngredient lineFromUncounted(UncountedIngredient item) =>
      EditableIngredient(nutrientId: item.nutrientId, form: item.form, labelForm: item.labelForm);

  /// Thêm dòng người dùng vừa xác nhận ở bảng Thêm dòng từ chất [item]; chất rời mục "Nhãn không ghi lượng".
  void addFromUncounted(UncountedIngredient item, EditableIngredient line) {
    if (!_uncounted.remove(item)) return;
    _edited = true;
    _lines.add(line);
    notifyListeners();
  }

  late final CacheHandle<SettingsData> _settings;

  List<EditableIngredient> get lines => List.unmodifiable(_lines);

  IngredientReviewReason? reviewReason(EditableIngredient l) {
    final amount = l.labelAmount;
    if (amount == null || !amount.isFinite || amount <= 0) return IngredientReviewReason.noAmount;
    final unit = l.labelUnit;
    if (unit == null) return IngredientReviewReason.noUnit;
    if (!unitCompatible(nutrientId: l.nutrientId, form: l.form, amount: amount, unit: unit, isCompound: l.isCompound)) {
      return IngredientReviewReason.unitIncompatible;
    }
    if (l.readByPercent != null) return IngredientReviewReason.readByPercent;
    // Lượng khớp với số % in cạnh nó thì đã đọc đúng số và đúng chất: bỏ dấu "hàng không chắc", "số mơ hồ".
    final agrees = percentAgrees(l);
    if (l.rowUncertain && !agrees) return IngredientReviewReason.rowUnclear;
    if (percentMismatch(l) != null) return IngredientReviewReason.percentMismatch;
    if (l.groupsDiffer) return IngredientReviewReason.groupsDiffer;
    if (l.ambiguousAmount && !agrees) return IngredientReviewReason.ambiguousNumber;
    if (l.lostDecimal && !agrees) return IngredientReviewReason.lostDecimal;
    if (compoundNameUnclear(l)) return IngredientReviewReason.compoundName;
    if (!l.duplicateReviewed && hasDuplicate(l)) return IngredientReviewReason.duplicateNutrient;
    return null;
  }

  /// Số % in trên nhãn và lượng mà nó ngụ ý, làm tròn hai chữ số có nghĩa (số % đã làm tròn nên chỉ là khoảng), khi
  /// lượng đọc được lệch hẳn; null khi khớp hay không kiểm được.
  ({double percent, double implied})? percentMismatch(EditableIngredient l) {
    final r = LabelPercentCheck.check(
      pack,
      nutrientId: l.nutrientId,
      form: l.form,
      amount: l.labelAmount,
      unit: l.labelUnit,
      percents: l.labelPercents,
    );
    if (r == null || r.implied <= 0) return null;
    return (percent: r.percent, implied: double.parse(r.implied.toStringAsPrecision(2)));
  }

  bool percentAgrees(EditableIngredient l) => LabelPercentCheck.agrees(
    pack,
    nutrientId: l.nutrientId,
    form: l.form,
    amount: l.labelAmount,
    unit: l.labelUnit,
    percents: l.labelPercents,
    alternatives: l.altAmounts,
  );

  /// Dòng khoáng chỉ ghi tên hợp chất mà không biết số là của hợp chất hay của chất. Số % in cạnh lượng khớp với chính
  /// lượng đó thì nó là của chất.
  bool compoundNameUnclear(EditableIngredient l) => l.compoundNameOnly && !percentAgrees(l);

  /// Danh sách có dòng khác (không phải [l]) cùng chất với [l], mà dạng không cho biết là hai lượng riêng
  /// ([EditableIngredient.formsMayMatch]).
  bool hasDuplicate(EditableIngredient l) => hasDuplicateOf(l.nutrientId, l.form, except: l);

  /// Như [hasDuplicate] cho chất [nutrientId], dạng [form] đang chọn ở màn sửa, không tính dòng [except].
  bool hasDuplicateOf(String? nutrientId, String form, {EditableIngredient? except}) =>
      nutrientId != null &&
      _lines.any(
        (o) => !identical(o, except) && o.nutrientId == nutrientId && EditableIngredient.formsMayMatch(o.form, form),
      );

  int get reviewCount => _lines.where((l) => reviewReason(l) != null).length;
  int get confirmedCount => _lines.where((l) => l.confirmed && reviewReason(l) == null).length;

  /// Mọi dòng đã xác nhận và không còn dòng cần kiểm (danh sách rỗng thì chưa xong).
  bool get allConfirmed => _lines.isNotEmpty && _lines.every((l) => l.confirmed && reviewReason(l) == null);

  /// Lượng axit folic (µg) nhãn ghi kèm dòng folate µg DFE, để hiện cạnh dòng; null khi không có.
  double? folicAcidOf(EditableIngredient l) =>
      SupplementIngredientHelper.folicAcidFor(l.nutrientId, l.labelUnit, l.folicAcidUg);

  /// Lượng vitamin A (µg RAE) app tính cho dòng beta-caroten ghi theo khối lượng, để hiện cạnh dòng; null với dòng khác.
  double? countedVitaminA(EditableIngredient l) {
    final (amount, unit) = (l.labelAmount, l.labelUnit);
    if (l.form != NutrientForm.betaCaroteneMass || amount == null || unit == null) return null;
    if (!unitCompatible(nutrientId: l.nutrientId, form: l.form, amount: amount, unit: unit, isCompound: false)) {
      return null;
    }
    return SupplementIngredientHelper.convertLine(
      pack,
      nutrientId: l.nutrientId,
      form: l.form,
      amount: amount,
      unit: unit,
      isCompound: false,
    ).amounts['vitA'];
  }

  /// Lượng nguyên tố (đơn vị của chất) app tính cho dòng ghi khối lượng hợp chất [l]; null khi không đổi được.
  double? elementalOf(EditableIngredient l) {
    final (id, amount, unit) = (l.nutrientId, l.labelAmount, l.labelUnit);
    if (id == null || amount == null || unit == null || !l.isCompound) return null;
    if (!unitCompatible(nutrientId: id, form: l.form, amount: amount, unit: unit, isCompound: true)) return null;
    return SupplementIngredientHelper.convertLine(
      pack,
      nutrientId: id,
      form: l.form,
      amount: amount,
      unit: unit,
      isCompound: true,
    ).amounts[id];
  }

  /// Số khá lớn so với mức thường gặp (gợi ý kiểm lại mg/µg).
  bool largeAmountWarning(EditableIngredient l) => SupplementIngredientHelper.checkSanity(
    pack,
    profile: _settings.value.profile,
    nutrientId: l.nutrientId,
    form: l.form,
    amount: l.labelAmount,
    unit: l.labelUnit,
    isCompound: l.isCompound,
    folicAcidUg: l.folicAcidUg,
  ).sanity.hasWarning;

  /// Nút "Xác nhận tất cả" (nguồn DSLD) chỉ hiện khi mọi dòng có số khá lớn đã được xác nhận riêng (thiết kế
  /// dsld-library: không duyệt nhanh khi còn dòng vượt ngưỡng chưa kiểm).
  bool get quickConfirmAllowed => !_lines.any((l) => !l.confirmed && largeAmountWarning(l));

  bool unitCompatible({
    required String? nutrientId,
    required String form,
    required double amount,
    required LabelUnit unit,
    required bool isCompound,
  }) => SupplementIngredientHelper.isUnitCompatible(
    pack,
    nutrientId: nutrientId,
    form: form,
    amount: amount,
    unit: unit,
    isCompound: isCompound,
  );

  /// Folate ghi 5-MTHF theo khối lượng (µg, mg, không phải µg DFE) và chưa chọn dạng: giới hạn tính như axit folic, nên
  /// màn sửa nói vì sao (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 7).
  bool methylfolateByMass({required String labelForm, required String form, required LabelUnit? unit}) =>
      form != NutrientForm.naturalFolate &&
      form != NutrientForm.folicAcid &&
      (unit == LabelUnit.ug || unit == LabelUnit.mg) &&
      namesMethylfolate(formNamesOf(pack, 'folate', labelForm));

  /// Đơn vị chọn được cho chất [nutrientId], dạng [form] (chất khác: mg, µg, IU, g).
  List<LabelUnit> allowedUnitsFor(String? nutrientId, {required bool isFree, String form = NutrientForm.unknown}) {
    if (isFree || nutrientId == null) return const [LabelUnit.mg, LabelUnit.ug, LabelUnit.iu, LabelUnit.g];
    return switch (nutrientId) {
      addedSugarId => const [LabelUnit.g],
      'folate' => const [LabelUnit.ugDfe, LabelUnit.ug],
      'folicAcid' => const [LabelUnit.ug, LabelUnit.mg],
      'vitA' when form == NutrientForm.betaCaroteneMass => const [LabelUnit.mg, LabelUnit.ug, LabelUnit.g],
      'vitA' => const [LabelUnit.ugRae, LabelUnit.ug, LabelUnit.iu],
      'niacin' => const [LabelUnit.mgNe, LabelUnit.mg],
      'vitD' => const [LabelUnit.ug, LabelUnit.iu, LabelUnit.mg],
      'vitE' => const [LabelUnit.mg, LabelUnit.iu],
      _ => switch (pack.nutrients[nutrientId]?.unit) {
        'g' => const [LabelUnit.g, LabelUnit.mg],
        'ug' => const [LabelUnit.ug, LabelUnit.mg],
        _ => const [LabelUnit.mg, LabelUnit.ug, LabelUnit.g],
      },
    };
  }

  /// Chọn hoặc bỏ chọn mọi dòng; dòng còn cần kiểm hay có số khá lớn thì không chọn theo loạt.
  bool _edited = false;

  /// Người dùng đã sửa, thêm, xóa hay xác nhận dòng nào (hỏi "Bỏ thay đổi?" khi Quay lại, đặc tả audit-ux-2026-12,
  /// mục B).
  bool get hasUnsavedChanges => _edited;

  void setAllConfirmed(bool value) {
    _edited = true;
    for (final l in _lines) {
      if (!value) {
        l.confirmed = false;
      } else if (reviewReason(l) == null && (l.confirmed || !largeAmountWarning(l))) {
        // Số khá lớn so với mức thường gặp: người dùng tự tích từng dòng, không duyệt theo loạt.
        l.confirmed = true;
      }
    }
    notifyListeners();
  }

  void setConfirmed(int index, bool value) {
    _edited = true;
    final l = _lines[index];
    if (reviewReason(l) != null) return;
    l.confirmed = value;
    notifyListeners();
  }

  /// Thêm dòng ([index] null) hoặc thay dòng [index].
  void saveLine(int? index, EditableIngredient line) {
    _edited = true;
    if (index == null) {
      _lines.add(line);
    } else {
      _lines[index] = line;
    }
    notifyListeners();
  }

  void removeLine(int index) {
    _edited = true;
    _lines.removeAt(index);
    notifyListeners();
  }

  /// Thành phần để lưu; chỉ gọi khi [allConfirmed] hoặc không còn dòng cần kiểm (mọi dòng đã có đơn vị).
  List<IngredientDraft> drafts() => _drafts(_lines);

  /// Các dòng đổi được ra lượng, để xem trước trong lúc đang sửa.
  List<IngredientDraft> knownDrafts() => _drafts([
    for (final l in _lines)
      if (!const {
        IngredientReviewReason.noAmount,
        IngredientReviewReason.noUnit,
        IngredientReviewReason.unitIncompatible,
      }.contains(reviewReason(l)))
        l,
  ]);

  List<IngredientDraft> _drafts(List<EditableIngredient> lines) => [
    for (final l in lines)
      SupplementIngredientHelper.toDraft(
        pack,
        nutrientId: l.nutrientId,
        freeName: l.freeName,
        form: l.form,
        labelAmount: l.labelAmount,
        labelUnit: l.labelUnit!,
        isCompound: l.isCompound,
        origin: l.origin,
        confirmed: l.confirmed,
        folicAcidUg: l.folicAcidUg,
        labelForm: l.labelForm,
      ),
  ];

  @override
  void dispose() {
    _settings.cancel();
    super.dispose();
  }
}
