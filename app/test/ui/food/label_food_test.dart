// Nhập theo nhãn (PR 6.5c): LabelFoodViewModel và màn, dùng bản giả repository.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/ui/food/view_models/label_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/label_food_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _noon = DateTime(2026, 11, 29, 12);

LabelFoodViewModel _vm(FakeFoodRepository food, {DateTime? day, String? name}) {
  final vm = LabelFoodViewModel(
    food: food,
    settings: FakeSettingsRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _noon),
    pack: testPack,
    initialMeal: Meal.lunch,
    initialName: name,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('chất còn thêm được: bỏ nhóm đa lượng, natri, retinol và chất đã có; đơn vị mặc định theo gói', () {
    final vm = _vm(FakeFoodRepository());
    final ids = {
      for (final d in vm.availableMicros({'vitC'})) d.id,
    };
    expect(ids, isNot(contains('vitC')));
    expect(ids, isNot(contains('sodium')));
    expect(ids, isNot(contains('retinol')));
    expect(ids, contains('vitD'));
    expect(vm.defaultUnit('vitC'), LabelUnit.mg);
    expect(vm.defaultUnit('vitD'), LabelUnit.ug);
  });

  test('dòng tô đỏ: retinol thuộc vitamin A, axit folic thuộc folate', () {
    const w1 = UnitPlausibilityWarning(
      nutrientId: 'retinol',
      nutrientNameVi: 'Retinol',
      displayAmount: 9000,
      displayUnit: 'ug',
    );
    expect(LabelFoodViewModel.flaggedRows([w1]), {'retinol', 'vitA'});
  });

  test('nhắc nhầm đơn vị: bằng đúng giới hạn thì chưa nhắc, hơn mới nhắc (kiểm toán dinh dưỡng D16)', () {
    const adult = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
    List<String> flagged(List<double> niacin) => [
      for (final w in LabelFoodBuilder.checkPlausibility(
        [
          for (final a in niacin)
            IntakeLine(nutrientId: 'niacin', source: IntakeSource.fortified, amounts: {'niacin': a}),
        ],
        pack: testPack,
        profile: adult,
      ))
        w.nutrientId,
    ];
    expect(flagged([0.1, 32.2, 2.7]), isEmpty);
    expect(flagged([0.1, 32.2, 2.8]), ['niacin']);
  });

  test('ngày cũ: tiêu đề có ngày, giờ ghi là giờ của bữa; lưu chuyển nháp và "lưu để dùng lại"', () async {
    final yesterday = _noon.subtract(const Duration(days: 1));
    await withClock(Clock.fixed(_noon), () async {
      final food = FakeFoodRepository();
      final vm = _vm(food, day: yesterday);
      expect(vm.isToday, isFalse);
      expect(vm.defaultAt(), DateTime(yesterday.year, yesterday.month, yesterday.day, 12));
      vm.setSaveForReuse(true);
      final draft = LabelFoodDraft(
        name: 'Bánh',
        meal: vm.meal,
        at: vm.defaultAt(),
        labelBasisQty: 100,
        labelBasisUnit: 'g',
        usedQty: 50,
      );
      await vm.save.execute((draft: draft, saveForReuse: vm.saveForReuse));
      expect(food.calls.last, 'recordLabel:Bánh:50.0:0:true');
    });
  });

  testWidgets('màn: ô còn trống vẫn thấy đơn vị ở đuôi ô (rà soát UX 04/12, mục 21)', (tester) async {
    usePhoneViewport(tester, size: const Size(400, 2400));
    await pumpScreen(tester, LabelFoodScreen(viewModel: _vm(FakeFoodRepository())));
    final sodiumUnit = find.text('mg'); // ô Natri
    expect(sodiumUnit, findsOneWidget);
    expect(
      tester
          .widget<AnimatedOpacity>(find.ancestor(of: sodiumUnit, matching: find.byType(AnimatedOpacity)).first)
          .opacity,
      1,
    );
  });

  testWidgets('màn: tên gợi ý từ ô tìm; thiếu tên thì báo; đủ thì lưu', (tester) async {
    final food = FakeFoodRepository();
    await pumpScreen(tester, LabelFoodScreen(viewModel: _vm(food, name: 'Bánh quy')));
    expect(find.widgetWithText(TextFormField, 'Bánh quy'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Bánh quy'), '');
    await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên món'), findsOneWidget);
    expect(food.calls, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'Tên món'), 'Bánh');
    await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
    await tester.pumpAndSettle();
    expect(food.calls.single, startsWith('recordLabel:Bánh:100.0:0:false'));
  });
}
