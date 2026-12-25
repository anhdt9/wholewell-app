// Chất có trong nhiều sản phẩm, báo trước khi ghi món (đặc tả overlap-and-food-preview): màn Chất trùng, dòng ở Thời gian
// biểu, mục ở Chi tiết sản phẩm (repository thật trên nhật ký bộ nhớ), thẻ báo trước ở màn Chọn khẩu phần.
import 'dart:convert';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart' show FoodDetail, FoodKind, FoodPortion;
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart' show Size, ValueKey;
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/ul_preview.dart';
import 'package:wholewell/ui/food/view_models/food_portion_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/supplement_overlap_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/supplement_overlap_screen.dart';
import 'package:wholewell/ui/schedule/widgets/timetable_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

/// Thứ hai 14/12/2026 07:00.
final _now = DateTime(2026, 12, 14, 7);
const _today = '2026-12-14';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

IngredientDraft _mg(String nutrient, double amount) => IngredientDraft(
  nutrientId: nutrient,
  form: NutrientForm.unknown,
  amountPerServing: amount,
  unit: 'mg',
  labelAmount: amount,
  labelUnit: 'mg',
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

IngredientDraft _line(
  String nutrient,
  double amount,
  LabelUnit unit, {
  String form = NutrientForm.unknown,
  bool isCompound = false,
}) => IngredientDraft(
  nutrientId: nutrient,
  form: form,
  amountPerServing: amount,
  unit: unit.name,
  labelAmount: amount,
  labelUnit: unit.name,
  isCompound: isCompound,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

/// Hai sản phẩm có lịch hằng ngày, mỗi sản phẩm một khẩu phần: "Viên tổng hợp" và "B-complex".
Future<({AppBootstrap app, int multi, int bComplex})> _twoProducts(
  List<IngredientDraft> multi,
  List<IngredientDraft> bComplex,
) async {
  final app = testApp();
  await app.saveProfile(_profile);
  final ids = <int>[];
  for (final (name, ings) in [('Viên tổng hợp', multi), ('B-complex', bComplex)]) {
    final id = await app.createProductWithIngredientsAndBox(
      name: name,
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: ings,
      initialBoxRemaining: 30,
    );
    await app.addSchedule(id, 8 * 60, 1, validFrom: _today);
    ids.add(id);
  }
  return (app: app, multi: ids[0], bComplex: ids[1]);
}

typedef _Setup = ({AppBootstrap app, int zinc, int multi, int bComplex, int noSchedule});

/// Viên kẽm 25 mg, Viên tổng hợp (kẽm 15 mg, B6 2 mg), B-complex (kẽm 5 mg, B6 25 mg) đều có lịch; Kẽm dự phòng không
/// có lịch.
Future<_Setup> _setup({bool schedules = true}) async {
  final app = testApp();
  await app.saveProfile(_profile);
  Future<int> product(String name, List<IngredientDraft> ings) => app.createProductWithIngredientsAndBox(
    name: name,
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: ings,
    initialBoxRemaining: 30,
  );
  final zinc = await product('Viên kẽm', [_mg('zinc', 25)]);
  final multi = await product('Viên tổng hợp', [_mg('zinc', 15), _mg('vitB6', 2)]);
  final bComplex = await product('B-complex', [_mg('zinc', 5), _mg('vitB6', 25)]);
  final noSchedule = await product('Kẽm dự phòng', [_mg('zinc', 50)]);
  if (schedules) {
    for (final p in [zinc, multi, bComplex]) {
      await app.addSchedule(p, 8 * 60, 1, validFrom: _today);
    }
  }
  return (app: app, zinc: zinc, multi: multi, bComplex: bComplex, noSchedule: noSchedule);
}

SupplementOverlapViewModel _overlapVm(AppBootstrap app) {
  final vm = SupplementOverlapViewModel(
    schedules: app.scheduleRepository,
    supplements: app.supplementRepository,
    settings: app.settingsRepository,
    pack: app.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

ProductDetailViewModel _detailVm(AppBootstrap app, int productId) {
  final vm = ProductDetailViewModel(
    productId: productId,
    supplements: app.supplementRepository,
    schedules: app.scheduleRepository,
    settings: app.settingsRepository,
    dsld: FakeDsldRepository(),
    pack: app.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Liệt kê và cộng, không khuyên (đặc tả, tiêu chí "không có chữ khuyên ngừng, giảm hay đổi sản phẩm").
const _newKeys = [
  'overlapTitle',
  'overlapNote',
  'overlapPerDay',
  'overlapCounted',
  'overlapUnitFolicAcid',
  'overlapUnitRetinol',
  'overlapTotal',
  'overlapMaxDay',
  'overlapLimit',
  'overlapLimitOver',
  'overlapScopeSupplement',
  'overlapScopeSynthetic',
  'overlapScopeRetinol',
  'overlapScopeFolicAcid',
  'overlapEmpty',
  'overlapLoadFailed',
  'timetableOverlapRow',
  'productOverlapTitle',
  'productOverlapNote',
  'productOverlapOther',
  'foodPreviewTitle',
];

void main() {
  testWidgets(
    'màn Chất trùng: kẽm đủ ba sản phẩm có lịch, tổng, vượt giới hạn đứng đầu; không có sản phẩm không lịch',
    (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final s = await tester.runAsync(_setup);
        await pumpApp(tester, s!.app, SupplementOverlapScreen(viewModel: _overlapVm(s.app)));

        expect(find.text('Theo lịch đang chạy. Chưa tính thức ăn.'), findsOneWidget);
        Finder row(int productId, String text) =>
            find.descendant(of: find.byKey(ValueKey('overlap-zinc-$productId')), matching: find.text(text));
        expect(row(s.zinc, 'Viên kẽm'), findsOneWidget);
        expect(row(s.zinc, '25 mg/ngày'), findsOneWidget);
        expect(row(s.multi, '15 mg/ngày'), findsOneWidget);
        expect(row(s.bComplex, '5 mg/ngày'), findsOneWidget);
        expect(find.text('Tổng theo lịch 45 mg/ngày'), findsOneWidget);
        expect(find.textContaining('Vượt giới hạn an toàn 40 mg (vượt 13%)'), findsOneWidget);
        expect(find.text('Hỏi bác sĩ hoặc dược sĩ nếu cần.'), findsOneWidget);
        expect(find.text('Kẽm dự phòng'), findsNothing);
        // Kẽm (vượt) trước Vitamin B6 (có giới hạn, chưa vượt).
        expect(tester.getTopLeft(find.text('Kẽm')).dy, lessThan(tester.getTopLeft(find.text('Vitamin B6')).dy));
        expect(find.text('Tổng theo lịch 27 mg/ngày'), findsOneWidget);
        expect(find.textContaining('Giới hạn an toàn 100 mg'), findsOneWidget);
      });
    },
  );

  group('phần tính vào giới hạn (kiểm toán 24/12/2026, D06)', () {
    Finder row(String nutrient, int productId, String text) =>
        find.descendant(of: find.byKey(ValueKey('overlap-$nutrient-$productId')), matching: find.text(text));

    testWidgets('folate: tổng và giới hạn ghi theo axit folic, từng sản phẩm có phần axit folic', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final s = await tester.runAsync(
          () => _twoProducts(
            [_line('folicAcid', 600, LabelUnit.ug)],
            [_line('folate', 1020, LabelUnit.ugDfe, form: NutrientForm.folicAcid)],
          ),
        );
        await pumpApp(tester, s!.app, SupplementOverlapScreen(viewModel: _overlapVm(s.app)));
        for (final id in [s.multi, s.bComplex]) {
          expect(row('folate', id, '1020 µg DFE/ngày'), findsOneWidget);
          expect(row('folate', id, '600\u00a0µg axit folic'), findsOneWidget);
        }
        expect(find.text('Tổng theo lịch 1200 µg axit folic/ngày'), findsOneWidget);
        expect(
          find.textContaining('Vượt giới hạn an toàn 1000\u00a0µg (vượt 20%) · chỉ tính axit folic'),
          findsOneWidget,
        );
        expect(find.textContaining('DFE'), findsNWidgets(2), reason: 'chỉ lượng của từng sản phẩm theo µg DFE');
        await expectA11yGuidelines(tester);
      });
    });

    testWidgets('vitamin A: beta-caroten là 0 µg retinol; sắt chưa rõ dạng ghi phần tính vào giới hạn', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final s = await tester.runAsync(
          () => _twoProducts(
            [_line('vitA', 1800, LabelUnit.ugRae, form: NutrientForm.retinol), _line('iron', 14, LabelUnit.mg)],
            [
              _line('vitA', 1500, LabelUnit.ugRae, form: NutrientForm.betaCarotene),
              _line('iron', 60, LabelUnit.mg, isCompound: true),
            ],
          ),
        );
        await pumpApp(tester, s!.app, SupplementOverlapScreen(viewModel: _overlapVm(s.app)));
        expect(row('iron', s.multi, '14\u00a0mg tính vào giới hạn'), findsOneWidget);
        expect(row('iron', s.bComplex, '60\u00a0mg tính vào giới hạn'), findsOneWidget);
        expect(find.text('Tổng theo lịch 74 mg/ngày'), findsOneWidget);

        await tester.scrollUntilVisible(find.textContaining('chỉ tính retinol'), 200);
        expect(row('vitA', s.multi, '1800\u00a0µg retinol'), findsOneWidget);
        expect(row('vitA', s.bComplex, '1500 µg RAE/ngày'), findsOneWidget);
        expect(row('vitA', s.bComplex, '0\u00a0µg retinol'), findsOneWidget);
        expect(find.text('Tổng theo lịch 1800 µg retinol/ngày'), findsOneWidget);
        expect(find.textContaining('Giới hạn an toàn 3000\u00a0µg · chỉ tính retinol'), findsOneWidget);
      });
    });

    testWidgets('Chi tiết sản phẩm ghi "axit folic": mục "Cũng có trong sản phẩm khác" có folate', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 2400));
      await withClock(Clock.fixed(_now), () async {
        final s = await tester.runAsync(
          () => _twoProducts([_line('folicAcid', 600, LabelUnit.ug)], [_line('folicAcid', 400, LabelUnit.ug)]),
        );
        await pumpScreen(tester, ProductDetailScreen(viewModel: _detailVm(s!.app, s.bComplex)));
        await tester.scrollUntilVisible(find.text('Cũng có trong sản phẩm khác'), 200);
        expect(find.text('Viên tổng hợp · 1020 µg DFE/khẩu phần'), findsOneWidget);
      });
    });
  });

  testWidgets('màn Chất trùng trống khi không có lịch; Thời gian biểu chỉ có dòng khi có chất trùng', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await tester.runAsync(() => _setup(schedules: false));
      await pumpApp(tester, s!.app, SupplementOverlapScreen(viewModel: _overlapVm(s.app)));
      expect(find.text('Không có chất nào có trong nhiều sản phẩm đang có lịch.'), findsOneWidget);

      final timetable = TimetableViewModel(
        schedules: s.app.scheduleRepository,
        supplements: s.app.supplementRepository,
        settings: s.app.settingsRepository,
        pack: s.app.pack,
      );
      addTearDown(timetable.dispose);
      expect(timetable.overlapCount, 0);

      final withSchedules = await tester.runAsync(_setup);
      final vm = TimetableViewModel(
        schedules: withSchedules!.app.scheduleRepository,
        supplements: withSchedules.app.supplementRepository,
        settings: withSchedules.app.settingsRepository,
        pack: withSchedules.app.pack,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, withSchedules.app, TimetableScreen(viewModel: vm));
      await tester.scrollUntilVisible(find.text('Chất có trong nhiều sản phẩm (2)'), 200);
      expect(find.text('Chất có trong nhiều sản phẩm (2)'), findsOneWidget);
    });
  });

  testWidgets('Chi tiết B-complex: mục "Cũng có trong sản phẩm khác"; sản phẩm không có lịch thì không có mục', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    await withClock(Clock.fixed(_now), () async {
      final s = await tester.runAsync(_setup);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detailVm(s!.app, s.bComplex)));
      await tester.scrollUntilVisible(find.text('Cũng có trong sản phẩm khác'), 200);
      expect(find.text('Chỉ xét sản phẩm đang có lịch uống.'), findsOneWidget);
      expect(find.text('Viên tổng hợp · 2 mg/khẩu phần'), findsOneWidget);
      expect(find.text('Viên kẽm · 25 mg/khẩu phần'), findsOneWidget);
      expect(find.text('Kẽm dự phòng · 50 mg/khẩu phần'), findsNothing);

      await pumpScreen(tester, ProductDetailScreen(viewModel: _detailVm(s.app, s.noSchedule)));
      expect(find.text('Cũng có trong sản phẩm khác'), findsNothing);
    });
  });

  group('báo trước khi ghi món', () {
    const liver = FoodDetail(
      id: 'test:gan',
      kind: FoodKind.recipe,
      nameVi: 'Gan lợn',
      nameEn: '',
      isEstimate: true,
      addedSugarKnown: true,
      niacinFortifiedUnseparated: false,
      folateUnseparated: false,
      defaultPortionId: null,
      portions: [FoodPortion(id: 'p1', labelVi: 'Đĩa', grams: 100)],
      nutrientsPer100g: [],
    );

    List<IntakeLine> retinol(double ug) => [
      IntakeLine(nutrientId: 'vitA', source: IntakeSource.food, amounts: {'vitA': ug, 'retinol': ug}),
    ];

    FoodPortionViewModel vm(FakeFoodRepository food) {
      final v = FoodPortionViewModel.library(
        food: food,
        settings: FakeSettingsRepository(),
        pack: testPack,
        detail: liver,
        meal: Meal.lunch,
        at: DateTime(2026, 12, 14, 12),
      );
      addTearDown(v.dispose);
      return v;
    }

    testWidgets('món không có dòng tính giới hạn: không gọi hàm tính, không có thẻ', (tester) async {
      final food = FakeFoodRepository()..libraryLines = ((_, _) => const []);
      final v = vm(food);
      await tester.pump(const Duration(milliseconds: 400));
      expect(food.previewUlCalls, isEmpty);
      expect(v.ulPreview, isEmpty);
    });

    testWidgets('chờ 300 ms sau lần đổi cuối mới tính; kết quả của repository vào ulPreview', (tester) async {
      const flag = UlFlag('retinol', UlFlagKind.daily, 6200, 3000, UlScope.total);
      final food = FakeFoodRepository()
        ..libraryLines = ((_, grams) => retinol(grams * 62))
        ..previewUlResult = const Result.ok([flag]);
      final v = vm(food);
      await tester.pump(const Duration(milliseconds: 200));
      v.step(1);
      await tester.pump(const Duration(milliseconds: 200));
      expect(food.previewUlCalls, isEmpty, reason: 'còn trong 300 ms sau lần đổi');
      await tester.pump(const Duration(milliseconds: 150));
      expect(food.previewUlCalls, hasLength(1));
      expect(v.ulPreview.single.nutrientId, 'retinol');
      // Lỗi khi tính: bỏ thẻ, không chặn ghi.
      food.previewUlResult = Result.error(Exception('x'));
      v.step(1);
      await tester.pump(const Duration(milliseconds: 350));
      expect(v.ulPreview, isEmpty);
    });

    testWidgets('màn Chọn khẩu phần: thẻ báo trước khớp ulPreviewFlags', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final app = testApp();
        final custom = await tester.runAsync(() async {
          await app.saveProfile(_profile);
          // Đã uống 2.900 µg retinol trong ngày; món gan theo nhãn 3.200 µg retinol mỗi 100 g.
          await app.recordDose('Vitamin A', const [
            IntakeLine(
              nutrientId: 'vitA',
              source: IntakeSource.supplement,
              form: NutrientForm.retinol,
              amounts: {'vitA': 2900, 'retinol': 2900},
            ),
          ]);
          await app.foodRepository
              .recordLabelFood(
                LabelFoodDraft(
                  name: 'Gan đậm đặc',
                  meal: Meal.breakfast,
                  at: DateTime(2026, 12, 1, 7),
                  labelBasisQty: 100,
                  labelBasisUnit: 'g',
                  usedQty: 100,
                  addedSugarG: 0,
                  micros: const [
                    LabelMicroEntry(
                      nutrientId: 'vitA',
                      labelAmount: 3200,
                      unit: LabelUnit.ug,
                      form: NutrientForm.retinol,
                    ),
                  ],
                ),
                saveForReuse: true,
              )
              .ok;
          return (await app.foodRepository.searchCustomFoods('', limit: 5).ok).single;
        });
        final at = DateTime(2026, 12, 14, 12);
        final screen = testPortionScreen(app, custom: custom, initialMeal: Meal.lunch, initialAt: at);
        await pumpApp(tester, app, screen, settle: false);
        // Hết 300 ms chờ thì tính (đọc nhật ký bằng tác vụ thật).
        await tester.pump(const Duration(milliseconds: 350));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pumpAndSettle();

        expect(find.text('Sau món này sẽ vượt giới hạn an toàn:'), findsOneWidget);
        final expected = await tester.runAsync(() async {
          final data = await app.dayData();
          return ulPreviewFlags(
            app.pack,
            _profile,
            intakeItemsFor(data.foods, data.doses),
            at: at,
            lines: screen.viewModel.preview().lines,
          );
        });
        expect(screen.viewModel.ulPreview.map((f) => (f.nutrientId, f.amount)), [
          for (final f in expected!) (f.nutrientId, f.amount),
        ]);
        // Cách bày chung (đặc tả ul-card-unify, mục F): lượng ở đuôi, dưới là "Giới hạn …/ngày · vượt …".
        expect(find.textContaining(RegExp(r'^6\.?100\u00a0'), findRichText: true), findsOneWidget);
        expect(find.textContaining(RegExp(r'^Giới hạn 3\.?000\u00a0'), findRichText: true), findsOneWidget);
        await expectA11yGuidelines(tester);
      });
    });
  });

  test('chuỗi mới không khuyên ngừng, giảm hay đổi sản phẩm', () {
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, dynamic>;
    for (final key in _newKeys) {
      final text = (arb[key] as String).toLowerCase();
      for (final word in const ['ngừng', 'giảm', 'đổi', 'bỏ', 'nên']) {
        expect(text.contains(word), isFalse, reason: '$key: "$text" có "$word"');
      }
    }
  });
}
