/// ViewModel của màn Nhập theo nhãn (PR 6.5c). Màn Ghi món tạo khi mở màn và hủy khi màn đóng
/// (`AddFoodViewModel.createLabelFood`). Ô nhập và dòng vi chất là trạng thái của form, nằm ở widget.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/label_food_builder.dart';
import '../../../domain/meal_times.dart';

export '../../../domain/label_food_builder.dart'
    show LabelConflict, LabelConflictKind, LabelFolateMode, LabelFoodDraft, LabelMicroEntry, UnitPlausibilityWarning;
export '../../../data/repositories/food_repository.dart' show FoodLogFeedback, TextSummary;

class LabelFoodViewModel extends ChangeNotifier {
  LabelFoodViewModel({
    required FoodRepository food,
    required SettingsRepository settings,
    required ViewedDayRepository viewedDay,
    required this.pack,
    required Meal initialMeal,
    this.initialName,
  }) : _food = food,
       _viewedDay = viewedDay,
       _meal = initialMeal {
    _settings = settings.watch(notifyListeners);
    save = Command1((a) => _food.recordLabelFood(a.draft, saveForReuse: a.saveForReuse));
  }

  final FoodRepository _food;
  final ViewedDayRepository _viewedDay;
  late final CacheHandle<SettingsData> _settings;
  final ReferencePack pack;

  /// Tên gợi ý (chữ đang gõ ở ô tìm của màn Ghi món).
  final String? initialName;

  /// Ghi món theo nhãn; `saveForReuse` lưu vào Món bạn đã lưu.
  late final Command1<FoodLogFeedback, ({LabelFoodDraft draft, bool saveForReuse})> save;

  /// Đơn vị của số trên nhãn (giá trị lưu vào CSDL, không dịch).
  static const basisUnits = ['g', 'ml', 'khẩu phần', 'gói', 'hộp', 'viên', 'lọ'];

  Meal _meal;
  bool _saveForReuse = false;

  Meal get meal => _meal;
  bool get saveForReuse => _saveForReuse;
  DateTime get day => _viewedDay.day;
  bool get isToday => dayKey(day) == dayKey(clock.now());
  DayTimesSettings get dayTimes => _settings.value.dayTimes;

  void setMeal(Meal m) {
    _meal = m;
    notifyListeners();
  }

  void setSaveForReuse(bool v) {
    _saveForReuse = v;
    notifyListeners();
  }

  /// Giờ ghi mặc định cho bữa đang chọn của ngày đang xem.
  DateTime defaultAt() => defaultAtFor(day, _meal, settings: dayTimes);

  /// Chất còn thêm được (vi chất trong gói, trừ nhóm đa lượng, natri, retinol và chất đã có trên form).
  List<NutrientDef> availableMicros(Set<String> existing) => [
    for (final d in pack.nutrients.values)
      if (d.group != 'macro' && d.id != 'sodium' && d.id != 'retinol' && !existing.contains(d.id)) d,
  ];

  /// Đơn vị mặc định của dòng chất theo đơn vị chuẩn trong gói.
  LabelUnit defaultUnit(String nutrientId) => switch (pack.nutrients[nutrientId]?.unit) {
    'g' => LabelUnit.g,
    'mg' || 'mg_NE' => LabelUnit.mg,
    'ug_DFE' => LabelUnit.ugDfe,
    _ => LabelUnit.ug,
  };

  /// Trong [candidates], các đơn vị mà bộ đổi đơn vị của engine đổi được sang đơn vị chuẩn của [nutrientId] (cùng bộ
  /// đổi dùng lúc lưu), để ô chọn không có đơn vị làm lưu lỗi (vd. µg cho niacin `mg_NE`).
  List<LabelUnit> convertibleUnits(String nutrientId, List<LabelUnit> candidates) {
    final converter = UnitConverter(pack);
    return [
      for (final u in candidates)
        if (_converts(converter, nutrientId, u)) u,
    ];
  }

  static bool _converts(UnitConverter converter, String nutrientId, LabelUnit unit) {
    try {
      converter.convertIntakeLine(
        IntakeLineInput(nutrientId: nutrientId, source: IntakeSource.food, amount: 1, unit: unit),
      );
      return true;
    } on ArgumentError {
      return false;
    }
  }

  /// Số liệu cao bất thường so với giới hạn (kiểm lại mg và µg) trước khi lưu.
  List<UnitPlausibilityWarning> unitWarnings(LabelFoodDraft draft) =>
      LabelFoodBuilder.build(draft, pack: pack, profile: _settings.value.profile).warnings;

  /// Các số trên nhãn mâu thuẫn nhau (đường và carb, axit folic và tổng folate) trước khi lưu.
  List<LabelConflict> conflicts(LabelFoodDraft draft) => LabelFoodBuilder.conflicts(draft, pack: pack);

  /// Niacin, vitamin E: giới hạn chỉ tính phần thêm vào mà nhãn không tách, nên app tính cả lượng.
  static bool countsWholeAsFortified(String nutrientId) => nutrientId == 'niacin' || nutrientId == 'vitE';

  /// Dòng trên form cần tô đỏ cho [warnings] (retinol thuộc dòng vitamin A, axit folic thuộc dòng folate).
  static Set<String> flaggedRows(List<UnitPlausibilityWarning> warnings) => {
    for (final w in warnings) ...[
      w.nutrientId,
      if (w.nutrientId == 'retinol') 'vitA',
      if (w.nutrientId == 'folicAcid') 'folate',
    ],
  };

  @override
  void dispose() {
    _settings.cancel();
    save.dispose();
    super.dispose();
  }
}
