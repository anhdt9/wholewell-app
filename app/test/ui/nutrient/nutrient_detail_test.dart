// Chi tiết chất (PR 6.8c): ViewModel và màn, dùng bản giả repository. Luồng thật (chạm vi chất trên Hôm nay, mở Nguồn
// số liệu) nằm ở test/nutrient_detail_filter_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
// Test dựng dữ liệu nhật ký giả: cần `intakeItemsFor` (chỉ có trong journal_db.dart).
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _day = DateTime(2026, 11, 30);
const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

DoseEntry _dose() => DoseEntry(
  id: 1,
  at: DateTime(2026, 11, 30, 8),
  day: '2026-11-30',
  productId: 1,
  name: 'Magie Citrat',
  kind: DoseKind.oneOff,
  servings: 2,
  packVersion: testPack.version,
  lines: const [
    IntakeLine(
      nutrientId: 'magnesium',
      source: IntakeSource.supplement,
      form: 'magnesium_citrate',
      amounts: {'magnesium': 300},
    ),
    IntakeLine(nutrientId: 'magnesium', source: IntakeSource.supplement, uncertain: true, amounts: {'magnesium': 100}),
  ],
  deductions: const [],
);

FoodEntry _food() => FoodEntry(
  id: 2,
  at: DateTime(2026, 11, 30, 12),
  day: '2026-11-30',
  meal: Meal.lunch,
  name: 'Cơm trắng',
  foodRef: null,
  portionUnit: 'bát',
  portionQty: 1,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: testPack.version,
  lines: const [
    IntakeLine(nutrientId: 'magnesium', source: IntakeSource.food, amounts: {'magnesium': 30}),
  ],
);

DayJournalData _data() {
  final items = intakeItemsFor([_food()], [_dose()]);
  return DayJournalData(
    foods: [_food()],
    doses: [_dose()],
    workouts: const [],
    waters: const [],
    last7: [items],
    window7Days: [
      for (var i = 6; i >= 0; i--)
        (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
    ],
    workouts7: const [],
  );
}

NutrientDetailViewModel _vm(
  FakeJournalDayRepository journal,
  FakeSettingsRepository settings, {
  String id = 'magnesium',
}) {
  final vm = NutrientDetailViewModel(
    nutrientId: id,
    settings: settings,
    journalDay: journal,
    viewedDay: InMemoryViewedDayRepository(initialDay: _day),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('tổng trong ngày, giới hạn chỉ tính bổ sung, đóng góp nhiều nhất trước, cột 7 ngày', () {
    final journal = FakeJournalDayRepository()..setDay(_day, _data());
    final vm = _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile)));

    final st = vm.todayStatus!;
    expect((st.totalAmount, st.supplementAmount, st.ulAmount), (430.0, 400.0, 400.0));
    expect(vm.hasScopedUl, isTrue);
    expect(vm.loggedDaysCount, 1);

    final c = vm.contributions;
    expect([for (final x in c) x.amount], [300.0, 100.0, 30.0]);
    final citrate = c[0] as DoseContribution;
    expect(
      (citrate.name, citrate.servings, citrate.formName != null, citrate.countsTowardUl),
      ('Magie Citrat', 2.0, true, true),
    );
    expect((c[1] as DoseContribution).formUncertain, isTrue);
    expect((c[2] as FoodContribution).countsTowardUl, isFalse);

    expect([for (final d in vm.sevenDays) d.amount], [0, 0, 0, 0, 0, 0, 430.0]);
    expect(vm.sevenDays.last.day, _day);
  });

  test('chưa có hồ sơ hoặc chất lạ thì không có báo cáo; đổi nhật ký thì tính lại', () {
    final journal = FakeJournalDayRepository();
    final settings = FakeSettingsRepository();
    final vm = _vm(journal, settings);
    expect((vm.group, vm.todayStatus), (null, null));
    expect(_vm(journal, settings, id: 'khong-co').def, isNull);

    settings.data = const SettingsData(profile: _profile);
    expect(vm.todayStatus!.totalAmount, 0);
    journal.setDay(_day, _data());
    expect(vm.todayStatus!.totalAmount, 430);
  });

  testWidgets('màn: vượt giới hạn, đóng góp có dạng và phạm vi giới hạn, 7 ngày có đường giới hạn', (tester) async {
    final journal = FakeJournalDayRepository()..setDay(_day, _data());
    await pumpScreen(
      tester,
      NutrientDetailScreen(viewModel: _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile)))),
    );
    expect(find.text('Tổng mọi nguồn: 430 mg'), findsOneWidget);
    expect(find.text('400 / 350 mg'), findsOneWidget);
    expect(find.text('Vượt giới hạn an toàn'), findsOneWidget);
    expect(find.text('Chỉ tính bổ sung bạn ghi, không tính thức ăn.'), findsOneWidget);

    await tester.scrollUntilVisible(find.textContaining('Cơm trắng'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Magie Citrat · 2 lần'), findsNWidgets(2));
    expect(find.textContaining('bổ sung · dạng chưa rõ dạng · tính vào giới hạn'), findsOneWidget);
    expect(find.text('thực phẩm · không tính vào giới hạn'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Mức tham chiếu cho nữ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining(RegExp(r'^Mức tham chiếu cho nữ \d+–\d+ tuổi\.$')), findsOneWidget);

    await tester.scrollUntilVisible(find.text('7 ngày'), -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();
    expect(find.text('Trung bình 1 ngày có ghi: 430 mg/ngày'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Giới hạn an toàn (350 mg)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Giới hạn an toàn (350 mg)'), findsOneWidget);
  });

  testWidgets('màn: chưa có hồ sơ thì báo chưa có dữ liệu', (tester) async {
    await pumpScreen(
      tester,
      NutrientDetailScreen(viewModel: _vm(FakeJournalDayRepository(), FakeSettingsRepository())),
    );
    expect(find.text('Chưa có dữ liệu cho chất này.'), findsOneWidget);
  });
}
