// Chi tiết chất (PR 6.8c): ViewModel và màn, dùng bản giả repository. Luồng thật (chạm vi chất trên Hôm nay, mở Nguồn
// số liệu) nằm ở test/nutrient_detail_filter_test.dart.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
// Test dựng dữ liệu nhật ký giả: cần `intakeItemsFor` (chỉ có trong journal_db.dart).
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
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
    last7: [items],
    window7Days: [
      for (var i = 6; i >= 0; i--)
        (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
    ],
    workouts7: const [],
  );
}

/// Canxi vượt giới hạn an toàn chỉ từ một món.
DayJournalData _calciumFromFood() {
  final food = FoodEntry(
    id: 3,
    at: DateTime(2026, 11, 30, 12),
    day: '2026-11-30',
    meal: Meal.lunch,
    name: 'Sữa bột',
    foodRef: null,
    portionUnit: 'ly',
    portionQty: 1,
    labelBasisQty: null,
    labelBasisUnit: null,
    addedSugarKnown: true,
    packVersion: testPack.version,
    lines: const [
      IntakeLine(nutrientId: 'calcium', source: IntakeSource.food, amounts: {'calcium': 3000}),
    ],
  );
  final items = intakeItemsFor([food], const []);
  return DayJournalData(
    foods: [food],
    doses: const [],
    workouts: const [],
    last7: [items],
    window7Days: [
      for (var i = 6; i >= 0; i--)
        (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
    ],
    workouts7: const [],
  );
}

/// Mỗi lượng là một lần uống niacin trong ngày.
DayJournalData _niacinDoses(List<double> amounts) {
  final doses = [
    for (final (i, a) in amounts.indexed)
      DoseEntry(
        id: 10 + i,
        at: DateTime(2026, 11, 30, 8 + i),
        day: '2026-11-30',
        productId: null,
        name: 'Viên ${i + 1}',
        kind: DoseKind.oneOff,
        servings: 1,
        packVersion: testPack.version,
        lines: [
          IntakeLine(nutrientId: 'niacin', source: IntakeSource.supplement, amounts: {'niacin': a}),
        ],
        deductions: const [],
      ),
  ];
  final items = intakeItemsFor(const [], doses);
  return DayJournalData(
    foods: const [],
    doses: doses,
    workouts: const [],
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
    // Mã dạng không có tên trong gói dữ liệu: giữ mã riêng, không đưa ra làm tên.
    expect(
      (citrate.name, citrate.servings, citrate.formName, citrate.formCode, citrate.countsTowardUl),
      ('Magie Citrat', 2.0, null, 'magnesium_citrate', true),
    );
    expect((c[1] as DoseContribution).formUncertain, isTrue);
    expect((c[2] as FoodContribution).countsTowardUl, isFalse);

    expect([for (final d in vm.sevenDays) d.amount], [0, 0, 0, 0, 0, 0, 430.0]);
    expect(vm.sevenDays.last.day, _day);
  });

  test('dạng trên nhãn của lần uống thế chỗ tên dạng của app; lần uống không có thì như cũ', () {
    final dose = DoseEntry(
      id: 1,
      at: DateTime(2026, 11, 30, 8),
      day: '2026-11-30',
      productId: 1,
      name: 'Magie',
      kind: DoseKind.oneOff,
      servings: 1,
      packVersion: testPack.version,
      lines: const [
        IntakeLine(
          nutrientId: 'magnesium',
          source: IntakeSource.supplement,
          form: 'magnesium_citrate',
          amounts: {'magnesium': 300},
          labelForm: 'magnesium citrate',
        ),
        IntakeLine(
          nutrientId: 'magnesium',
          source: IntakeSource.supplement,
          uncertain: true,
          amounts: {'magnesium': 100},
          labelForm: 'magnesium bisglycinate chelate',
        ),
      ],
      deductions: const [],
    );
    final items = intakeItemsFor(const [], [dose]);
    final journal = FakeJournalDayRepository()
      ..setDay(
        _day,
        DayJournalData(
          foods: const [],
          doses: [dose],
          workouts: const [],
          last7: [items],
          window7Days: [
            for (var i = 6; i >= 0; i--)
              (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
          ],
          workouts7: const [],
        ),
      );
    final c = _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile))).contributions;
    expect(
      [for (final x in c) (x as DoseContribution).formName],
      ['magnesium citrate', 'magnesium bisglycinate chelate'],
    );
    // Dạng trên nhãn chỉ để xem: dòng chưa rõ dạng vẫn tính giới hạn theo cách thận trọng.
    expect((c[1] as DoseContribution).formUncertain, isTrue);
  });

  // Lần uống không có chữ nêu dạng trên nhãn: trước đây hiện mã nội bộ "dạng beta_carotene".
  testWidgets('màn: dạng do app xếp hiện bằng tên thường, không hiện mã nội bộ', (tester) async {
    DoseEntry dose(int id, String name, String form, double amount) => DoseEntry(
      id: id,
      at: DateTime(2026, 11, 30, 8 + id),
      day: '2026-11-30',
      productId: id,
      name: name,
      kind: DoseKind.oneOff,
      servings: 1,
      packVersion: testPack.version,
      lines: [
        IntakeLine(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: form,
          labelAmount: amount,
          labelUnit: 'iu',
          amounts: {'vitA': amount * 0.3, if (form == 'retinol') 'retinol': amount * 0.3},
        ),
      ],
      deductions: const [],
    );

    final doses = [
      dose(1, 'Viên A', 'beta_carotene', 5000),
      dose(2, 'Viên B', 'retinol', 1000),
      dose(3, 'Viên C', 'ma_la', 100),
    ];
    // Cùng sản phẩm uống hai lần: nhóm cũng hiện tên thường.
    final again = DoseEntry(
      id: 9,
      at: DateTime(2026, 11, 30, 20),
      day: '2026-11-30',
      productId: 1,
      name: 'Viên A',
      kind: DoseKind.oneOff,
      servings: 1,
      packVersion: testPack.version,
      lines: doses.first.lines,
      deductions: const [],
    );
    for (final (list, texts) in [
      (
        doses,
        [
          'bổ sung · dạng Beta-caroten · nhãn 5000 IU · không tính giới hạn',
          'bổ sung · dạng Retinol · nhãn 1000 IU · tính giới hạn',
          'bổ sung · nhãn 100 IU · không tính giới hạn',
        ],
      ),
      ([doses.first, again], ['2 lần uống · bổ sung · dạng Beta-caroten · nhãn 5000 IU · không tính giới hạn']),
    ]) {
      final items = intakeItemsFor(const [], list);
      final journal = FakeJournalDayRepository()
        ..setDay(
          _day,
          DayJournalData(
            foods: const [],
            doses: list,
            workouts: const [],
            last7: [items],
            window7Days: [
              for (var i = 6; i >= 0; i--)
                (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
            ],
            workouts7: const [],
          ),
        );
      usePhoneViewport(tester, size: const Size(400, 2400));
      await pumpScreen(
        tester,
        NutrientDetailScreen(
          key: ValueKey(list.length),
          viewModel: _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile)), id: 'vitA'),
        ),
      );
      for (final t in texts) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.textContaining('beta_carotene'), findsNothing);
      expect(find.textContaining('ma_la'), findsNothing);
    }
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
    expect(find.text('Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.'), findsOneWidget);
    expect(find.text('Chỉ tính bổ sung bạn ghi, không tính thức ăn.'), findsOneWidget);

    await tester.scrollUntilVisible(find.textContaining('Cơm trắng'), 200, scrollable: find.byType(Scrollable).first);
    // Sản phẩm không còn trong kho: lượng theo khẩu phần.
    expect(find.text('Magie Citrat · 2 khẩu phần'), findsNWidgets(2));
    expect(find.textContaining('bổ sung · dạng chưa rõ dạng · tính giới hạn'), findsOneWidget);
    expect(find.text('thực phẩm · không tính giới hạn'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Mức tham chiếu cho nữ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining(RegExp(r'^Mức tham chiếu cho nữ \d+–\d+ tuổi\.$')), findsOneWidget);

    await tester.scrollUntilVisible(find.text('7 ngày'), -200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();
    expect(find.text('Trung bình 1 ngày có ghi: 430 mg/ngày'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Giới hạn an toàn (350 mg)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Giới hạn an toàn (350 mg)'), findsOneWidget);
    // Cột là tổng mọi nguồn; phần tính vào giới hạn vẽ riêng và được đọc lên (rà soát UX 04/12, mục 2).
    expect(find.text('Phần tính vào giới hạn'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('30/11: 430 mg, tính vào giới hạn 400 mg')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('màn: vượt giới hạn chỉ từ thức ăn thì lời khuyên nói về món ăn (rà soát UX 04/12, mục 13)', (
    tester,
  ) async {
    final journal = FakeJournalDayRepository()..setDay(_day, _calciumFromFood());
    usePhoneViewport(tester, size: const Size(400, 2000));
    await pumpScreen(
      tester,
      NutrientDetailScreen(
        viewModel: _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile)), id: 'calcium'),
      ),
    );
    expect(find.text('Vượt giới hạn an toàn'), findsOneWidget);
    expect(find.textContaining('Lượng này đến từ món ăn trong ngày.'), findsOneWidget);
    expect(find.textContaining('Xem lại liều bổ sung'), findsNothing);

    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();
    // Giới hạn canxi tính mọi nguồn: không có phần vẽ riêng.
    expect(find.text('Phần tính vào giới hạn'), findsNothing);
  });

  // Kiểm toán dinh dưỡng 24/12/2026 (D16): cộng số thực ra 35,00000000000001, trước đây báo "vượt 0 mg, 0%".
  for (final (amounts, over) in [
    ([0.1, 32.2, 2.7], false),
    ([0.1, 32.2, 2.8], true),
  ]) {
    testWidgets('màn: ba lần niacin ${amounts.join(' + ')} mg ${over ? 'báo vượt' : 'bằng đúng giới hạn, không báo'}', (
      tester,
    ) async {
      final journal = FakeJournalDayRepository()..setDay(_day, _niacinDoses(amounts));
      usePhoneViewport(tester, size: const Size(400, 2000));
      await pumpScreen(
        tester,
        NutrientDetailScreen(
          viewModel: _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile)), id: 'niacin'),
        ),
      );
      final tag = over ? findsOneWidget : findsNothing;
      expect(find.text('${over ? '35,1' : '35'} / 35 mg NE'), findsOneWidget);
      expect(find.text('Vượt giới hạn an toàn'), tag);
      expect(find.textContaining('Xem lại liều bổ sung'), tag);

      await tester.tap(find.text('7 ngày'));
      await tester.pumpAndSettle();
      expect(find.text('Vượt giới hạn an toàn'), tag);
    });
  }

  // Mở từ một ngày cũ thì gọi đúng ngày, không ghi "hôm nay" (đặc tả ui-dong-bo).
  for (final (now, segment, contributions, week) in [
    (DateTime(2026, 11, 30, 20), 'Hôm nay', 'Đóng góp hôm nay', '7 ngày qua'),
    (DateTime(2026, 12, 1, 9), 'Hôm qua', 'Đóng góp hôm qua, 30/11', '7 ngày đến hôm qua, 30/11'),
    (DateTime(2026, 12, 4, 9), '30/11', 'Đóng góp 30/11', '7 ngày đến 30/11'),
    (DateTime(2027, 1, 2, 9), '30/11', 'Đóng góp 30/11/2026', '7 ngày đến 30/11/2026'),
  ]) {
    testWidgets('màn: ngày đang xem 30/11 hiện "$contributions" và "$week"', (tester) async {
      final journal = FakeJournalDayRepository()..setDay(_day, _data());
      final vm = withClock(
        Clock.fixed(now),
        () => _vm(journal, FakeSettingsRepository(const SettingsData(profile: _profile))),
      );
      usePhoneViewport(tester, size: const Size(400, 2000));
      await pumpScreen(tester, NutrientDetailScreen(viewModel: vm));
      final today = find.textContaining(RegExp('[Hh]ôm nay'));
      expect(
        find.descendant(of: find.byType(PillSegmented<NutrientDetailMode>), matching: find.text(segment)),
        findsOneWidget,
      );
      expect(find.text(contributions), findsOneWidget);
      if (!vm.isToday) expect(today, findsNothing);

      await tester.tap(find.text('7 ngày'));
      await tester.pumpAndSettle();
      expect(find.text(week), findsOneWidget);
      if (!vm.isToday) expect(today, findsNothing);
    });
  }

  testWidgets('màn: chưa có hồ sơ thì báo chưa có dữ liệu', (tester) async {
    await pumpScreen(
      tester,
      NutrientDetailScreen(viewModel: _vm(FakeJournalDayRepository(), FakeSettingsRepository())),
    );
    expect(find.text('Chưa có dữ liệu cho chất này.'), findsOneWidget);
  });
}
