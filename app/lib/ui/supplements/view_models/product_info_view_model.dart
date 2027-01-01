/// ViewModel của màn Thông tin sản phẩm (PR 6.7a): kiểm ô nhập, thêm sản phẩm (kèm thành phần đã xác nhận và hộp đang
/// mở) hoặc sửa sản phẩm đang có, cả thông tin và thành phần trong một lần lưu (đặc tả dung-nhu-nhan, mục 3).
library;

import '../../../domain/number_input.dart';

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/dsld_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../domain/expiry_month.dart';
import '../../../domain/fold_text.dart';
import '../../../domain/label_serving.dart';
import 'confirm_ingredients_view_model.dart';

export '../../../domain/label_serving.dart' show isMeasuredUnit, isPillUnit;

enum ProductInfoError {
  nameRequired,
  servingsInvalid,

  /// Người dùng đã sửa thành phần mà còn dòng cần kiểm.
  linesNeedReview,
  usualInvalid,
  boxRemainingNegative,
  expiryInvalid,
  boxRemainingMissing,
}

/// Đổi đơn vị đếm của sản phẩm đang dùng: cùng nhóm (chỉ đổi tên), hay giữa nhóm đếm (viên, gói, giọt) và nhóm đo
/// (ml, g).
enum CountUnitChange { sameKind, otherKind }

/// Chữ trong các ô của màn. `usualUnits` (mỗi lần uống) trống là theo số trên nhãn `unitsPerServing`.
typedef ProductInfoInput = ({
  String name,
  String barcode,
  CountUnit countUnit,
  String unitsPerServing,
  String usualUnits,
  String boxRemaining,
  String boxExpiry,
});

/// Một hãng gợi ý dưới ô tên; phần khớp chữ đã gõ (`matchStart`, `matchLength`) in đậm.
typedef BrandSuggestion = ({String brand, int matchStart, int matchLength});

/// Chữ dùng để tìm hãng: từ đầu tên, tối đa [brandQueryMaxWords] từ, gộp khoảng trắng. `endsWithSpace`: người dùng đã
/// gõ xong một từ (có dấu cách cuối) hoặc đã gõ quá số từ tìm.
typedef BrandQuery = ({String query, bool endsWithSpace});

const brandQueryMaxWords = 3;

/// Chữ tìm hãng của tên [text]; null khi dưới 2 ký tự (đặc tả brand-suggest).
BrandQuery? brandQueryOf(String text) {
  final words = [
    for (final w in text.trim().split(RegExp(r'\s+')))
      if (w.isNotEmpty) w,
  ];
  final query = words.take(brandQueryMaxWords).join(' ');
  if (query.length < 2) return null;
  return (query: query, endsWithSpace: words.length > brandQueryMaxWords || RegExp(r'\s$').hasMatch(text));
}

class ProductInfoViewModel extends ChangeNotifier {
  ProductInfoViewModel({
    required SupplementRepository supplements,
    DsldRepository? dsld,
    this.editing,
    this.ingredients = const [],
    List<ProductIngredient> savedIngredients = const [],
    this.lines,
    this.pack,
    this.initialName,
    this.initialBarcode,
    this.initialBoxRemaining,
    this.initialUnitsPerServing,
    this.initialCountUnit,
  }) : _knownIngredients = editing == null ? ingredientsOfDrafts(ingredients) : savedIngredients,
       _supplements = supplements,
       _dsld = dsld {
    save = Command1(_save);
    lines?.addListener(notifyListeners);
    if (editing case final p?) unawaited(_loadInUse(p.id));
  }

  final SupplementRepository _supplements;

  /// Thư viện DSLD để gợi ý tên hãng; null thì ô tên dùng như thường.
  final DsldRepository? _dsld;

  /// Sản phẩm đang sửa; null khi thêm mới.
  final Product? editing;

  /// Thành phần đã xác nhận, lưu cùng sản phẩm mới.
  final List<IngredientDraft> ingredients;

  /// Các dòng thành phần đang sửa; null khi thêm mới. ViewModel này hủy nó.
  final ConfirmIngredientsViewModel? lines;

  final List<ProductIngredient> _knownIngredients;

  /// Thành phần để ghi lượng chất của mỗi lần uống: sắp lưu (thêm mới, hoặc đã sửa dòng) hoặc đang lưu.
  List<ProductIngredient> get doseIngredients {
    final lines = this.lines;
    return lines != null && lines.linesChanged ? ingredientsOfDrafts(lines.knownDrafts()) : _knownIngredients;
  }

  /// Gói dữ liệu để tính lượng chất; null thì không có dòng kết quả.
  final ReferencePack? pack;
  final String? initialName;
  final String? initialBarcode;
  final double? initialBoxRemaining;

  /// Số đơn vị mà lượng trên nhãn tính cho; null khi chưa biết (nhập tay, ảnh không có dòng Serving Size, nhãn ghi theo
  /// thìa): màn hỏi người dùng.
  final double? initialUnitsPerServing;
  final CountUnit? initialCountUnit;

  /// Lưu; kết quả là mã sản phẩm mới, null khi sửa.
  late final Command1<int?, ProductInfoInput> save;

  bool get isEdit => editing != null;

  /// Sản phẩm đang sửa đã có hộp, lịch hoặc lần uống; đọc khi mở màn (đặc tả product-serving-edit).
  bool get inUse => _inUse;
  bool _inUse = false;

  Future<void> _loadInUse(int id) async {
    final r = await _supplements.productInUse(id);
    if (_disposed || r is! Ok<bool> || !r.value) return;
    _inUse = true;
    notifyListeners();
  }

  /// Số đơn vị mỗi khẩu phần mới khi cần chữ phụ giải thích dưới ô: sửa sản phẩm đang dùng, số hợp lệ và khác số cũ;
  /// null khi không hiện.
  double? servingChange(String unitsPerServing) {
    final ex = editing;
    if (ex == null || !_inUse) return null;
    final v = _parse(unitsPerServing);
    if (v == null || v <= 0 || v == ex.unitsPerServing) return null;
    return v;
  }

  /// Đổi đơn vị đếm của sản phẩm đang dùng sang [unit]; null khi không hiện chữ phụ.
  CountUnitChange? countUnitChange(CountUnit unit) {
    final ex = editing;
    if (ex == null || !_inUse || unit == ex.countUnit) return null;
    return isMeasuredUnit(unit) == isMeasuredUnit(ex.countUnit) ? CountUnitChange.sameKind : CountUnitChange.otherKind;
  }

  /// Mỗi lần uống theo chữ trong hai ô: số đơn vị và số khẩu phần của nhãn; null khi một ô chưa hợp lệ.
  ({double units, double servings})? typedDose({required String unitsPerServing, required String usualUnits}) {
    final label = _parse(unitsPerServing);
    final usual = usualUnits.trim().isEmpty ? label : _parse(usualUnits);
    if (label == null || label <= 0 || usual == null || usual <= 0) return null;
    return (units: usual, servings: usual / label);
  }

  static double? _parse(String raw) {
    final v = parseNumberInput(raw);
    return v == null || !v.isFinite ? null : v;
  }

  /// Lỗi đầu tiên của ô nhập; null khi hợp lệ.
  ProductInfoError? validate(ProductInfoInput input) {
    if (input.name.trim().isEmpty) return ProductInfoError.nameRequired;
    final ups = _parse(input.unitsPerServing);
    if (ups == null || ups <= 0) return ProductInfoError.servingsInvalid;
    // Dòng cần kiểm của sản phẩm cũ không chặn khi người dùng không sửa thành phần.
    if (lines case final l? when l.linesChanged && l.reviewCount > 0) return ProductInfoError.linesNeedReview;
    if (input.usualUnits.trim().isNotEmpty && (_parse(input.usualUnits) ?? 0) <= 0) {
      return ProductInfoError.usualInvalid;
    }
    if (!isEdit) {
      final hasRemaining = input.boxRemaining.trim().isNotEmpty;
      if (hasRemaining) {
        final rem = _parse(input.boxRemaining);
        if (rem == null || rem < 0) return ProductInfoError.boxRemainingNegative;
      }
      final expiry = parseExpiryMmYyyy(input.boxExpiry);
      if (!expiry.ok) return ProductInfoError.expiryInvalid;
      // Hạn dùng gắn với hộp: không có số còn lại thì không lưu được hạn (rà soát UX 04/12/2026, mục 6).
      if (!hasRemaining && expiry.yyyyMm != null) return ProductInfoError.boxRemainingMissing;
    }
    return null;
  }

  Future<Result<int?>> _save(ProductInfoInput input) async {
    final error = validate(input);
    if (error != null) return Result.error(FormatException(error.name));
    final name = input.name.trim();
    final ups = _parse(input.unitsPerServing)!;
    final usual = input.usualUnits.trim().isEmpty ? null : _parse(input.usualUnits);
    final barcode = input.barcode.trim().isEmpty ? null : input.barcode.trim();
    final ex = editing;
    if (ex != null) {
      final r = await _supplements.updateProduct(
        ex.id,
        name: name,
        countUnit: input.countUnit,
        unitsPerServing: ups,
        usualUnits: usual,
        barcode: barcode,
        ingredients: switch (lines) {
          final l? when l.linesChanged => l.drafts(),
          _ => null,
        },
      );
      return switch (r) {
        Ok() => const Result.ok(null),
        Err(:final error) => Result.error(error),
      };
    }
    final hasBox = input.boxRemaining.trim().isNotEmpty;
    final r = await _supplements.addProduct(
      name: name,
      countUnit: input.countUnit,
      unitsPerServing: ups,
      usualUnits: usual,
      barcode: barcode,
      ingredients: ingredients,
      initialBoxRemaining: hasBox ? _parse(input.boxRemaining) : null,
      initialBoxExpiryMonth: hasBox ? parseExpiryMmYyyy(input.boxExpiry).yyyyMm : null,
    );
    return switch (r) {
      Ok(:final value) => Result.ok(value),
      Err(:final error) => Result.error(error),
    };
  }

  // ---- Gợi ý tên hãng (đặc tả brand-suggest) ----

  /// Chờ sau lần gõ cuối rồi mới tìm.
  static const brandSuggestDelay = Duration(milliseconds: 250);

  /// Số hãng tối đa trong danh sách.
  static const brandSuggestLimit = 6;

  List<BrandSuggestion> _brandSuggestions = const [];
  String? _nameText;
  String? _dismissedText;
  String? _chosenBrand;
  Timer? _brandTimer;
  int _brandSeq = 0;
  bool _disposed = false;

  /// Hãng gợi ý cho chữ đang có trong ô tên; rỗng thì không hiện danh sách.
  List<BrandSuggestion> get brandSuggestions => _brandSuggestions;

  /// Người dùng sửa ô tên: tìm hãng sau [brandSuggestDelay]. Chữ khác lúc đóng danh sách thì lại gợi ý.
  void nameChanged(String text) {
    if (_dsld == null || text == _nameText) return;
    _nameText = text;
    if (_dismissedText != null && text != _dismissedText) _dismissedText = null;
    _scheduleBrandSearch(text);
  }

  /// Người dùng chạm vào ô tên: tên điền sẵn (từ ảnh nhãn, sản phẩm đang sửa) cũng được gợi ý, trừ khi danh sách vừa bị
  /// đóng với đúng chữ này.
  void nameFocused(String text) {
    if (_dsld == null) return;
    _nameText = null;
    nameChanged(text);
  }

  /// Đóng danh sách (chạm ra ngoài, Back, ô mất tiêu điểm): không xổ lại tới khi chữ trong ô đổi.
  void dismissBrandSuggestions() {
    _cancelBrandSearch();
    _dismissedText = _nameText;
    _setBrandSuggestions(const []);
  }

  /// Chọn [brand]: thay phần đầu tên đang gõ dở của hãng, giữ phần tên sản phẩm phía sau ("now f Magie" thành "NOW Foods
  /// Magie"); không có phần sau thì để sẵn dấu cách để gõ tiếp. Không xổ lại khi đầu tên vẫn là hãng này.
  String chooseBrand(String brand) {
    final brandWords = foldVietnamese(brand).split(RegExp(r'\s+'));
    final rest = [
      for (final w in (_nameText ?? '').trim().split(RegExp(r'\s+')))
        if (w.isNotEmpty) w,
    ];
    while (rest.isNotEmpty && brandWords.any((b) => b.startsWith(foldVietnamese(rest.first)))) {
      rest.removeAt(0);
    }
    _cancelBrandSearch();
    _chosenBrand = brand;
    final text = '$brand ${rest.join(' ')}';
    _nameText = text;
    _setBrandSuggestions(const []);
    return text;
  }

  void _cancelBrandSearch() {
    _brandTimer?.cancel();
    _brandTimer = null;
    _brandSeq++;
  }

  void _scheduleBrandSearch(String text) {
    _cancelBrandSearch();
    final query = brandQueryOf(text);
    if (query == null || text == _dismissedText || _keepsChosenBrand(text)) {
      _setBrandSuggestions(const []);
      return;
    }
    final seq = _brandSeq;
    _brandTimer = Timer(brandSuggestDelay, () => unawaited(_searchBrands(seq, query)));
  }

  /// Đầu tên vẫn là hãng vừa chọn (kèm dấu cách): không gợi ý. Người dùng sửa vào phần hãng thì bỏ ghi nhớ.
  bool _keepsChosenBrand(String text) {
    final chosen = _chosenBrand;
    if (chosen == null) return false;
    if (text.toLowerCase().startsWith('${chosen.toLowerCase()} ')) return true;
    _chosenBrand = null;
    return false;
  }

  Future<void> _searchBrands(int seq, BrandQuery query) async {
    List<DsldBrandMatch> found;
    try {
      found = await _dsld!.searchBrands(query.query, limit: brandSuggestLimit);
    } on Exception {
      // Thư viện lỗi: không gợi ý, không báo; ô dùng như thường.
      found = const [];
    }
    if (_disposed || seq != _brandSeq) return;
    // Đầu tên đã trùng hẳn một hãng: người dùng đã gõ tiếp (dấu cách) hoặc không còn hãng dài hơn để gợi ý.
    final typedBrand = found.any((m) => m.exact) && (query.endsWithSpace || found.every((m) => m.exact));
    _setBrandSuggestions(
      typedBrand
          ? const []
          : [for (final m in found) (brand: m.brand, matchStart: m.matchStart, matchLength: m.matchLength)],
    );
  }

  void _setBrandSuggestions(List<BrandSuggestion> value) {
    if (_disposed || listEquals(value, _brandSuggestions)) return;
    _brandSuggestions = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _brandTimer?.cancel();
    lines?.dispose();
    save.dispose();
    super.dispose();
  }
}
