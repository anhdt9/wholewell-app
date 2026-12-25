// Đóng góp hôm nay gộp các lần giống nhau.
// (Tách từ `later_batch_1_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/models/food_data_coverage.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

final _day = DateTime(2026, 11, 30);

DoseEntry _dose(
  int id,
  int hour, {
  int? productId = 1,
  String? name = 'Kẽm 15',
  double servings = 1,
  List<IntakeLine>? lines,
}) => DoseEntry(
  id: id,
  at: DateTime(2026, 11, 30, hour),
  day: '2026-11-30',
  productId: productId,
  name: name,
  kind: DoseKind.oneOff,
  servings: servings,
  packVersion: testPack.version,
  lines:
      lines ??
      [
        IntakeLine(
          nutrientId: 'zinc',
          source: IntakeSource.supplement,
          labelForm: 'zinc gluconate',
          labelAmount: 15 * servings,
          labelUnit: 'mg',
          amounts: {'zinc': 15 * servings},
        ),
      ],
  deductions: const [],
);

FoodEntry _food(int id, int hour, String name, List<IntakeLine> lines) => FoodEntry(
  id: id,
  at: DateTime(2026, 11, 30, hour),
  day: '2026-11-30',
  meal: Meal.lunch,
  name: name,
  foodRef: null,
  portionUnit: 'bát',
  portionQty: 1,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: testPack.version,
  lines: lines,
);

DayJournalData _data({List<FoodEntry> foods = const [], List<DoseEntry> doses = const []}) {
  final items = intakeItemsFor(foods, doses);
  return DayJournalData(
    foods: foods,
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
  DayJournalData data, {
  String id = 'zinc',
  FakeSupplementRepository? supplements,
  FoodDataCoverage coverage = FoodDataCoverage.none,
}) {
  final journal = FakeJournalDayRepository()..setDay(_day, data);
  // Mở màn trong chính ngày đang xem: phần đóng góp là "Đóng góp hôm nay".
  final vm = withClock(
    Clock.fixed(_day.add(const Duration(hours: 22))),
    () => NutrientDetailViewModel(
      nutrientId: id,
      settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
      journalDay: journal,
      viewedDay: InMemoryViewedDayRepository(initialDay: _day),
      pack: testPack,
      supplements: supplements,
      foodDataCoverage: coverage,
    ),
  );
  addTearDown(vm.dispose);
  return vm;
}

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

void main() {
  group('mục 2: đóng góp hôm nay gộp các lần giống nhau', () {
    test('6 lần uống cùng sản phẩm thành một nhóm 6 lần, tổng đúng, sớm trước', () {
      final vm = _vm(
        _data(
          doses: [
            for (final (i, h) in [21, 7, 12, 9, 18, 15].indexed) _dose(i + 1, h),
          ],
        ),
      );
      final groups = vm.contributionGroups;
      expect(groups, hasLength(1));
      expect(groups.single.name, 'Kẽm 15');
      expect(groups.single.count, 6);
      expect(groups.single.amount, 90);
      expect([for (final o in groups.single.occurrences) o.first.at.hour], [7, 9, 12, 15, 18, 21]);
      // Danh sách phẳng giữ nguyên (6 dòng).
      expect(vm.contributions, hasLength(6));
    });

    test('món cùng tên gộp lại; nhóm xếp theo tổng, nhiều nhất trước', () {
      final rice = [
        const IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 1.2}),
      ];
      final beef = [
        const IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 4.8}),
      ];
      final vm = _vm(
        _data(foods: [_food(1, 7, 'Cơm trắng', rice), _food(2, 12, 'Thịt bò', beef), _food(3, 19, 'Cơm trắng', rice)]),
      );
      final groups = vm.contributionGroups;
      expect([for (final g in groups) (g.name, g.count, g.amount)], [('Thịt bò', 1, 4.8), ('Cơm trắng', 2, 2.4)]);
    });

    test('dòng tính và không tính vào giới hạn không chung nhóm', () {
      // Niacin: giới hạn chỉ tính bổ sung và thực phẩm tăng cường.
      final vm = _vm(
        _data(
          foods: [
            _food(1, 7, 'Ngũ cốc', [
              const IntakeLine(nutrientId: 'niacin', source: IntakeSource.fortified, amounts: {'niacin': 5}),
            ]),
            _food(2, 8, 'Ngũ cốc', [
              const IntakeLine(nutrientId: 'niacin', source: IntakeSource.food, amounts: {'niacin': 3}),
            ]),
          ],
        ),
        id: 'niacin',
      );
      final groups = vm.contributionGroups;
      expect(groups, hasLength(2));
      expect({for (final g in groups) g.countsTowardUl}, {true, false});
    });

    test('một lần uống có hai dòng cùng chất được đếm 1 lần', () {
      List<IntakeLine> twoForms() => const [
        IntakeLine(
          nutrientId: 'magnesium',
          source: IntakeSource.supplement,
          form: 'magnesium_citrate',
          amounts: {'magnesium': 100},
        ),
        IntakeLine(
          nutrientId: 'magnesium',
          source: IntakeSource.supplement,
          uncertain: true,
          amounts: {'magnesium': 50},
        ),
      ];
      final vm = _vm(
        _data(
          doses: [
            _dose(1, 8, name: 'Magie', lines: twoForms()),
            _dose(2, 20, name: 'Magie', lines: twoForms()),
          ],
        ),
        id: 'magnesium',
      );
      final group = vm.contributionGroups.single;
      expect(group.count, 2);
      expect(group.amount, 300);
      expect([for (final o in group.occurrences) o.amount], [150, 150]);
    });

    test('lần uống tên rỗng lấy tên sản phẩm; không có sản phẩm thì không tên ("Bổ sung")', () {
      final supplements = FakeSupplementRepository((
        products: [_summary(const Product(1, 'Kẽm Gluconat 15', CountUnit.tablet, 1))],
        ingredients: const <int, List<ProductIngredient>>{},
      ));
      final vm = _vm(
        _data(
          doses: [
            _dose(1, 8, name: ''),
            _dose(2, 9, name: null),
            _dose(3, 10, productId: null, name: null),
          ],
        ),
        supplements: supplements,
      );
      final names = {for (final g in vm.contributionGroups) g.name: g.count};
      expect(names, {'Kẽm Gluconat 15': 2, null: 1});
    });

    testWidgets('màn: nhóm hiện số lần và tổng, chạm mở từng lần, chạm lại thu gọn; nhóm một lần như cũ; một thẻ', (
      tester,
    ) async {
      final beef = [
        const IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 4.8}),
      ];
      final vm = _vm(
        _data(
          doses: [
            for (final (i, h) in [7, 9, 12, 15, 18, 21].indexed) _dose(i + 1, h),
          ],
          foods: [_food(10, 12, 'Thịt bò', beef)],
        ),
        // Mỗi khẩu phần 2 viên: từng lần hiện lượng theo viên.
        supplements: FakeSupplementRepository((
          products: [_summary(const Product(1, 'Kẽm 15', CountUnit.tablet, 2))],
          ingredients: const <int, List<ProductIngredient>>{},
        )),
      );
      usePhoneViewport(tester, size: const Size(400, 2000));
      await pumpScreen(tester, NutrientDetailScreen(viewModel: vm));

      expect(find.text('Kẽm 15'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^6 lần uống · bổ sung · dạng .+ · nhãn 15 mg$')), findsOneWidget);
      expect(find.text('90 mg'), findsOneWidget);
      expect(find.text('Thịt bò · 1 bát'), findsOneWidget);
      expect(find.text('thực phẩm'), findsOneWidget);
      // Các nhóm đóng góp trong một thẻ, vạch chia giữa hai nhóm; từng lần mở ra là dòng con, không có vạch.
      final card = find.ancestor(of: find.text('Kẽm 15'), matching: find.byType(GroupCard));
      expect(find.descendant(of: card, matching: find.text('Thịt bò · 1 bát')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byType(Divider)), findsOneWidget);
      expect(find.text('07:00 · 2 viên'), findsNothing);

      await tester.tap(find.text('Kẽm 15'));
      await tester.pumpAndSettle();
      final times = [
        for (final h in ['07', '09', '12', '15', '18', '21']) find.text('$h:00 · 2 viên'),
      ];
      for (final f in times) {
        expect(f, findsOneWidget);
      }
      expect(tester.getTopLeft(times.first).dy, lessThan(tester.getTopLeft(times.last).dy));
      expect(find.text('15 mg'), findsNWidgets(6));
      expect(find.descendant(of: card, matching: find.byType(Divider)), findsOneWidget);

      await tester.tap(find.text('Kẽm 15'));
      await tester.pumpAndSettle();
      expect(find.text('07:00 · 2 viên'), findsNothing);
    });

    testWidgets('màn: khác lượng trên nhãn thì bỏ phần nhãn', (tester) async {
      final vm = _vm(_data(doses: [_dose(1, 7), _dose(2, 20, servings: 2)]));
      await pumpScreen(tester, NutrientDetailScreen(viewModel: vm));
      expect(find.textContaining('2 lần uống · bổ sung · dạng '), findsOneWidget);
      expect(find.textContaining('nhãn'), findsNothing);
    });
  });
}
