/// ViewModel của màn Sửa món đã ghi (PR 6.5b): khẩu phần, bữa, ngày giờ, xóa. Màn mở nó (Nhật ký, phản hồi sau khi
/// ghi món) tạo khi mở và hủy khi màn đóng.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/label_food_builder.dart';
import '../../../domain/portion_steps.dart';

export '../../../data/repositories/food_repository.dart' show FoodDetail, FoodLogFeedback, TextSummary;

class EditFoodViewModel extends ChangeNotifier {
  EditFoodViewModel({
    required FoodRepository food,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required this.entry,
  }) : _food = food,
       _journalDay = journalDay,
       _unitLabel = entry.portionUnit,
       _qty = entry.portionQty,
       _meal = entry.meal,
       _at = entry.at {
    _settings = settings.watch(notifyListeners);
    save = Command0(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.food, id: entry.id)));
    final ref = entry.foodRef;
    if (!isLabelFood && ref != null && !ref.startsWith('custom:')) unawaited(_loadLibrary(ref));
  }

  static const gramLabel = 'Gram';

  final FoodRepository _food;
  final FoodEntry entry;
  late final CacheHandle<SettingsData> _settings;

  /// Lưu thay đổi; kết quả là phản hồi như khi ghi món.
  late final Command0<FoodLogFeedback> save;

  /// Xóa món khỏi nhật ký (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  final JournalDayRepository _journalDay;

  FoodDetail? _libraryDetail;
  bool _missingFromLibrary = false;
  String _unitLabel;
  double _qty;
  Meal _meal;
  DateTime _at;
  int _qtyRevision = 0;
  bool _disposed = false;

  /// Món nhập theo nhãn (không đổi được khẩu phần thư viện).
  bool get isLabelFood => entry.labelBasisQty != null;
  FoodDetail? get libraryDetail => _libraryDetail;

  /// Món không còn trong thư viện hiện tại: đổi số lượng sẽ nhân theo tỷ lệ cũ.
  bool get missingFromLibrary => _missingFromLibrary;
  String get unitLabel => _unitLabel;
  double get qty => _qty;
  Meal get meal => _meal;
  DateTime get at => _at;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;

  /// Ngày giờ chọn chưa tới (giữ nguyên giờ đã lưu thì không tính).
  bool get timeNotYet => isFutureEntryTime(_at, kept: entry.at);

  /// Tăng mỗi khi số lượng đổi do nút − / + hoặc đổi khẩu phần.
  int get qtyRevision => _qtyRevision;

  /// Đang bật "Ẩn số calo".
  bool get hideCalories => _settings.value.hideCalories ?? false;

  /// null: món chưa có số năng lượng. `partial`: mới chỉ là phần đã biết (món nhà nấu có nguyên liệu thiếu số).
  ({double kcal, bool partial})? get currentKcal =>
      LabelFoodBuilder.previewEditEntryKcal(entry, qty: _qty, unitLabel: _unitLabel, libraryDetail: _libraryDetail);

  Future<void> _loadLibrary(String ref) async {
    final r = await _food.libraryFood(ref);
    if (_disposed) return;
    _libraryDetail = switch (r) {
      Ok(:final value) => value,
      Err() => null,
    };
    _missingFromLibrary = _libraryDetail == null;
    notifyListeners();
  }

  void selectUnit(String label, {required bool gram}) {
    _unitLabel = label;
    _qty = gram ? 100 : 1;
    _qtyRevision++;
    notifyListeners();
  }

  void step(int dir) {
    final u = _unitLabel.toLowerCase();
    _qty = (u == 'gram' || u == 'g' || u == 'ml') ? stepGramQty(_qty, dir) : stepServingQty(_qty, dir);
    _qtyRevision++;
    notifyListeners();
  }

  void setQtyText(String raw) {
    _qty = parseQty(raw);
    notifyListeners();
  }

  void setMeal(Meal m) {
    _meal = m;
    notifyListeners();
  }

  void setAt(DateTime at) {
    _at = at;
    notifyListeners();
  }

  Future<Result<FoodLogFeedback>> _save() {
    final detail = _libraryDetail;
    return _food.updateLoggedFood(
      entry,
      newQty: _qty,
      newPortionUnit: _unitLabel,
      newGramsIfLibrary: detail?.gramsForPortion(_unitLabel, _qty),
      newMeal: _meal,
      newAt: _at,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    save.dispose();
    delete.dispose();
    super.dispose();
  }
}
