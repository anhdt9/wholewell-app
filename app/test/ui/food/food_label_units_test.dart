// Nhãn món: đơn vị chọn được cho từng chất.
// (Tách từ `audit_fixes_a_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/ui/food/view_models/label_food_view_model.dart';

import '../../helpers/pump_app.dart';

void main() {
  test('A7 nhãn món: niacin chỉ chọn mg; mọi đơn vị còn lại đổi được (không lỗi khi lưu)', () async {
    final state = testApp();
    final vm = LabelFoodViewModel(
      food: state.foodRepository,
      settings: state.settingsRepository,
      viewedDay: state.viewedDay,
      pack: testPack,
      initialMeal: Meal.lunch,
    );
    addTearDown(vm.dispose);
    expect(vm.convertibleUnits('niacin', const [LabelUnit.mg, LabelUnit.ug]), [LabelUnit.mg]);
    for (final id in testPack.nutrients.keys) {
      final ok = vm.convertibleUnits(id, LabelUnit.values);
      final converter = UnitConverter(testPack);
      for (final u in ok) {
        converter.convertIntakeLine(IntakeLineInput(nutrientId: id, source: IntakeSource.food, amount: 1, unit: u));
      }
    }
  });
}
