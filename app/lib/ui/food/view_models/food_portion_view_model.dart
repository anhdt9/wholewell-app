/// ViewModel của màn Chọn khẩu phần (PR 6.5b) cho món thư viện hoặc món đã lưu. Màn Ghi món tạo nó khi mở màn và
/// hủy khi màn đóng (`AddFoodViewModel.createPortionViewModel`).
///
/// Báo trước vượt giới hạn an toàn (đặc tả overlap-and-food-preview): mỗi lần đổi khẩu phần, chờ 300 ms rồi hỏi
/// repository món này có làm tổng ngày vượt giới hạn không; kết quả trong [FoodPortionViewModel.ulPreview]. Món không
/// có dòng nào tính vào giới hạn thì không hỏi.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart' show FoodPortion;
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/label_food_builder.dart';
import '../../../domain/portion_steps.dart';
import '../../../domain/ul_preview.dart';
import '../../../domain/meal_times.dart';

export '../../../data/repositories/food_repository.dart'
    show FoodDetail, FoodLogFeedback, FoodPortionPreview, TextSummary;

class FoodPortionViewModel extends ChangeNotifier {
  /// Món thư viện: mặc định khẩu phần đầu của món (1), chưa có thì 100 g.
  FoodPortionViewModel.library({
    required FoodRepository food,
    required SettingsRepository settings,
    required this.pack,
    required FoodDetail detail,
    required Meal meal,
    required DateTime at,
  }) : _food = food,
       _meal = meal,
       _at = at,
       libraryFood = detail,
       customFood = null {
    final def = detail.defaultPortion;
    _unitId = def?.id ?? gramId;
    _qty = def == null ? 100 : 1;
    _init(settings);
  }

  /// Món đã lưu: mặc định đúng lượng trên nhãn.
  FoodPortionViewModel.custom({
    required FoodRepository food,
    required SettingsRepository settings,
    required this.pack,
    required CustomFood custom,
    required Meal meal,
    required DateTime at,
  }) : _food = food,
       _meal = meal,
       _at = at,
       customFood = custom,
       libraryFood = null {
    _unitId = custom.labelBasisUnit;
    _qty = custom.labelBasisQty;
    _init(settings);
  }

  static const gramId = '__gram__';

  final FoodRepository _food;
  final ReferencePack pack;
  final FoodDetail? libraryFood;
  final CustomFood? customFood;
  Meal _meal;
  DateTime _at;

  /// Bữa và giờ sẽ ghi; đổi bữa thì giờ theo giờ của bữa đó trong cùng ngày.
  Meal get meal => _meal;
  DateTime get at => _at;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;

  void setMeal(Meal meal) {
    if (meal == _meal) return;
    _meal = meal;
    _at = defaultAtFor(_at, meal, settings: dayTimes);
    _schedulePreview();
    notifyListeners();
  }

  late final CacheHandle<SettingsData> _settings;

  /// Ghi món với khẩu phần đang chọn.
  late final Command0<FoodLogFeedback> save;

  late String _unitId;
  late double _qty;
  int _qtyRevision = 0;

  void _init(SettingsRepository settings) {
    _settings = settings.watch(notifyListeners);
    save = Command0(_save);
    _schedulePreview();
  }

  /// Thời gian chờ sau lần đổi khẩu phần cuối trước khi tính báo trước.
  static const previewDelay = Duration(milliseconds: 300);

  Timer? _previewTimer;
  int _previewSeq = 0;
  bool _disposed = false;
  List<UlFlag> _ulPreview = const [];

  /// Các chất sẽ vượt giới hạn an toàn trong ngày nếu ghi món với khẩu phần đang chọn; rỗng khi không vượt. Trong lúc
  /// chờ giữ kết quả cũ (không nháy).
  List<UlFlag> get ulPreview => _ulPreview;

  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(previewDelay, () => unawaited(_runPreview()));
  }

  Future<void> _runPreview() async {
    final seq = ++_previewSeq;
    List<IntakeLine> lines;
    try {
      lines = _qty > 0 ? preview().lines : const [];
    } on FormatException {
      lines = const [];
    }
    var next = const <UlFlag>[];
    if (linesCountTowardUl(pack, lines)) {
      // Lỗi khi tính: không hiện thẻ, không chặn ghi.
      if (await _food.previewUl(at: at, lines: lines) case Ok(:final value)) next = value;
      if (_disposed || seq != _previewSeq) return;
    }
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

  bool get isCustom => customFood != null;
  bool get hideCalories => _settings.value.hideCalories ?? false;
  String get unitId => _unitId;
  double get qty => _qty;

  /// Tăng mỗi khi số lượng đổi do nút − / + hoặc đổi khẩu phần (màn cập nhật ô nhập; gõ tay thì không đổi).
  int get qtyRevision => _qtyRevision;

  FoodPortion? get _portion {
    final lib = libraryFood;
    if (lib == null || _unitId == gramId) return null;
    for (final p in lib.portions) {
      if (p.id == _unitId) return p;
    }
    return null;
  }

  String get unitLabel => isCustom ? customFood!.labelBasisUnit : (_portion?.labelVi ?? 'Gram');

  double get grams {
    final p = _portion;
    return p == null ? _qty : _qty * p.grams;
  }

  /// Dinh dưỡng xem trước; món đã lưu có đơn vị hỏng thì ném `FormatException` (màn báo lỗi, không đoán đơn vị).
  FoodPortionPreview preview() => isCustom
      ? LabelFoodBuilder.previewCustomFood(customFood!, qty: _qty, meal: meal, at: at, pack: pack)
      : _food.previewLibraryFood(libraryFood!, grams: grams);

  void selectUnit(String id) {
    _unitId = id;
    _qty = id == gramId ? 100 : 1;
    _qtyRevision++;
    _schedulePreview();
    notifyListeners();
  }

  void step(int dir) {
    final cus = customFood;
    _qty = cus != null
        ? stepLabelQty(_qty, dir, unit: cus.labelBasisUnit, labelBasisQty: cus.labelBasisQty)
        : _unitId == gramId
        ? stepGramQty(_qty, dir)
        : stepServingQty(_qty, dir);
    _qtyRevision++;
    _schedulePreview();
    notifyListeners();
  }

  void setQtyText(String raw) {
    _qty = parseQty(raw);
    _schedulePreview();
    notifyListeners();
  }

  Future<Result<FoodLogFeedback>> _save() {
    final cus = customFood;
    if (cus != null) return _food.recordCustomFood(cus, usedQty: _qty, meal: meal, at: at);
    return _food.recordLibraryFood(
      food: libraryFood!,
      portionUnit: unitLabel,
      portionQty: _qty,
      grams: grams,
      meal: meal,
      at: at,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _previewTimer?.cancel();
    _settings.cancel();
    save.dispose();
    super.dispose();
  }
}
