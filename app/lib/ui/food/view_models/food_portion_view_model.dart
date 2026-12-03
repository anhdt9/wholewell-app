/// ViewModel của màn Chọn khẩu phần (PR 6.5b) cho món thư viện hoặc món đã lưu. Màn Ghi món tạo nó khi mở màn và
/// hủy khi màn đóng (`AddFoodViewModel.createPortionViewModel`).
library;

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

export '../../../data/repositories/food_repository.dart'
    show FoodDetail, FoodLogFeedback, FoodPortionPreview, TextSummary;

class FoodPortionViewModel extends ChangeNotifier {
  /// Món thư viện: mặc định khẩu phần đầu của món (1), chưa có thì 100 g.
  FoodPortionViewModel.library({
    required FoodRepository food,
    required SettingsRepository settings,
    required this.pack,
    required FoodDetail detail,
    required this.meal,
    required this.at,
  }) : _food = food,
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
    required this.meal,
    required this.at,
  }) : _food = food,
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
  final Meal meal;
  final DateTime at;
  late final CacheHandle<SettingsData> _settings;

  /// Ghi món với khẩu phần đang chọn.
  late final Command0<FoodLogFeedback> save;

  late String _unitId;
  late double _qty;
  int _qtyRevision = 0;

  void _init(SettingsRepository settings) {
    _settings = settings.watch(notifyListeners);
    save = Command0(_save);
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
    notifyListeners();
  }

  void setQtyText(String raw) {
    _qty = parseQty(raw);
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
    _settings.cancel();
    save.dispose();
    super.dispose();
  }
}
