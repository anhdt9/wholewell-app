// Hôm nay: chất của sản phẩm trong kho có dòng riêng, dòng gập "Không có mức khuyến nghị" (đặc tả
// nutrient-groups-from-products, chủ dự án duyệt 10–11/12/2026). Dựng trạng thái bằng nhật ký trong bộ nhớ: thêm sản
// phẩm, uống, lưu trữ như người dùng. Từ 11/12/2026 (chủ dự án yêu cầu) chỉ bảy nhóm mặc định hiện thẳng; các dòng này
// nằm trong "Các chất khác".
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository, OnboardingStep;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

Future<AppBootstrap> _state() async {
  final repo = InMemoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(false);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  return state;
}

IngredientDraft _nutrient(String id, double amount, String unit) =>
    IngredientDraft(nutrientId: id, labelAmount: amount, labelUnit: unit, confirmed: true);

IngredientDraft _named(String name, double amount, String unit) =>
    IngredientDraft(freeName: name, labelAmount: amount, labelUnit: unit, confirmed: true);

Future<int> _product(AppBootstrap state, String name, List<IngredientDraft> ingredients) =>
    state.createProductWithIngredientsAndBox(
      name: name,
      countUnit: CountUnit.capsule,
      unitsPerServing: 1,
      ingredients: ingredients,
    );

/// Một lần uống sản phẩm [productId] với các dòng [lines] (như dòng engine ghi từ thành phần).
Future<void> _take(AppBootstrap state, int productId, String name, List<IntakeLine> lines) => state.journal.recordDose(
  DoseInput(
    at: state.atNow(),
    productId: productId,
    name: name,
    kind: DoseKind.oneOff,
    servings: 1,
    packVersion: state.pack.version,
    lines: lines,
    deductStock: false,
  ),
);

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

IntakeLine _free(String name, double amount, String unit) => IntakeLine(
  freeName: name,
  source: IntakeSource.supplement,
  labelAmount: amount,
  labelUnit: unit,
  amounts: const {},
);

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Mở dòng gập "Các chất khác" (chứa mọi dòng sau bảy nhóm mặc định).
Future<void> _openOthers(WidgetTester tester) => _tapVisible(tester, find.textContaining('Các chất khác'));

List<String> _groupIds(TodayViewModel vm, [NutrientListFilter filter = NutrientListFilter.all]) => [
  for (final g in vm.nutrientGroupsView(filter).groups) g.def.id,
];

void main() {
  testWidgets('thêm sản phẩm sắt, selen: dòng riêng đầu Các chất khác; lưu trữ thì về thứ tự của gói', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _state();
    await _product(state, 'Canxi D3', [_nutrient('calcium', 500, 'mg'), _nutrient('vitD', 25, 'ug')]);
    await pumpApp(tester, state, testTodayScreen(state));
    final vm = testTodayViewModel(state);
    expect(_groupIds(vm), ['magnesium', 'calcium', 'vitD', 'multivitamin', 'vitC', 'zinc', 'omega3']);
    expect(find.textContaining('Không có mức khuyến nghị'), findsNothing);

    // Sản phẩm chưa đặt lịch, kho trống vẫn tính.
    final pid = await _product(state, 'Sắt selen', [_nutrient('selenium', 55, 'ug'), _nutrient('iron', 18, 'mg')]);
    await tester.pumpAndSettle();
    expect(_groupIds(vm).skip(7), ['iron', 'selenium']);
    expect(find.text('Sắt'), findsNothing, reason: 'chỉ bảy nhóm mặc định hiện thẳng');
    await _openOthers(tester);
    expect(find.text('Sắt'), findsOneWidget);
    expect(find.text('Selen'), findsOneWidget);
    double top(Finder f) => tester.getTopLeft(f).dy;
    expect(top(find.text('Omega-3')), lessThan(top(find.textContaining('Các chất khác'))));
    expect(top(find.textContaining('Các chất khác')), lessThan(top(find.text('Sắt'))));
    expect(top(find.text('Sắt')), lessThan(top(find.text('Selen'))));
    final others = vm.nutrientGroupsView(NutrientListFilter.all).others.map((e) => e.nutrientId);
    expect(others, isNot(contains('iron')));
    expect(others, isNot(contains('selenium')));

    await state.journal.archiveProduct(pid);
    await tester.pumpAndSettle();
    expect(_groupIds(vm), hasLength(7));
    expect(find.text('Sắt'), findsOneWidget);
    expect(find.text('Selen'), findsOneWidget);
  });

  testWidgets('creatine: "Creatine 0 g" lúc chưa uống, "Creatine 5 g" sau khi ghi; không thanh, không phần trăm', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _state();
    final pid = await _product(state, 'Creatine', [_named('Creatine Monohydrate', 5, 'g')]);
    await pumpApp(tester, state, testTodayScreen(state));
    expect(find.text('Không có mức khuyến nghị (1)'), findsNothing, reason: 'nằm trong Các chất khác');
    await _openOthers(tester);

    expect(find.text('Không có mức khuyến nghị (1)'), findsOneWidget);
    expect(find.text('Creatine Monohydrate 0 g'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Không có mức khuyến nghị \(1\), Creatine Monohydrate 0 g, đang đóng$')),
      findsOneWidget,
    );

    await _take(state, pid, 'Creatine', [_free('Creatine Monohydrate', 5, 'g')]);
    await tester.pumpAndSettle();
    expect(find.text('Creatine Monohydrate 5 g'), findsOneWidget);

    await _tapVisible(tester, find.text('Không có mức khuyến nghị (1)'));
    // Mở ra: tên một dòng, lượng bên phải; không có phần trăm.
    expect(find.text('Creatine Monohydrate'), findsOneWidget);
    expect(find.text('5 g'), findsOneWidget);
    expect(find.textContaining(RegExp(r'Creatine.*%')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'Creatine.*%')), findsNothing);
    await expectA11yGuidelines(tester);
  });

  testWidgets('bo trong kho: dòng phụ ghi giới hạn; vượt thì nhãn Vượt, có trong lọc Vượt giới hạn an toàn', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _state();
    final pid = await _product(state, 'Bo', [_nutrient('boron', 3, 'mg')]);
    await pumpApp(tester, state, testTodayScreen(state));
    await _openOthers(tester);
    expect(find.text('Bo 0 mg'), findsOneWidget);
    expect(find.text('Vượt'), findsNothing);

    await _take(state, pid, 'Bo', [_supp('boron', 25)]);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Không có mức khuyến nghị (1)'));
    expect(find.text('Giới hạn 20 mg/ngày'), findsOneWidget);
    expect(find.text('25 mg'), findsOneWidget);
    // Nhãn Vượt trên dòng gập và trên dòng của bo.
    expect(find.text('Vượt'), findsNWidgets(2));

    await _tapVisible(tester, find.text('Vượt giới hạn an toàn'));
    expect(find.text('Không có mức khuyến nghị (1)'), findsOneWidget);
    expect(find.text('Giới hạn 20 mg/ngày'), findsOneWidget, reason: 'lọc thì dòng tự mở');
  });

  testWidgets('7 ngày: chất ghi theo tên không hiện, bo hiện trung bình', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _state();
    final pid = await _product(state, 'Creatine bo', [_named('Creatine', 5, 'g'), _nutrient('boron', 3, 'mg')]);
    await _take(state, pid, 'Creatine bo', [_free('Creatine', 5, 'g'), _supp('boron', 3)]);
    await pumpApp(tester, state, testTodayScreen(state));
    await _openOthers(tester);
    expect(find.text('Không có mức khuyến nghị (2)'), findsOneWidget);

    await _tapVisible(tester, find.text('7 ngày'));
    expect(find.text('Không có mức khuyến nghị (1)'), findsOneWidget);
    expect(find.textContaining('Creatine'), findsNothing);
    expect(find.text('Bo 3 mg'), findsOneWidget);
  });

  for (final (label, size, scale) in [
    ('320 dp', const Size(320, 5000), 1.0),
    ('chữ 200%', const Size(360, 8000), 2.0),
  ]) {
    testWidgets('$label: dòng gập mới và các dòng con không tràn; đạt chuẩn trợ năng', (tester) async {
      usePhoneViewport(tester, size: size);
      final state = await _state();
      final pid = await _product(state, 'Tổng hợp dài', [
        _nutrient('chromium', 35, 'ug'),
        _nutrient('iodine', 150, 'ug'),
        _nutrient('boron', 3, 'mg'),
        _named('Creatine Monohydrate Micronized', 5, 'g'),
        _named('Inositol', 50, 'mg'),
        _named('Coenzyme Q10 Ubiquinol', 100, 'mg'),
      ]);
      await _take(state, pid, 'Tổng hợp dài', [_free('Creatine Monohydrate Micronized', 5, 'g'), _supp('boron', 25)]);
      await pumpApp(tester, state, testTodayScreen(state), textScale: scale);
      await _openOthers(tester);
      await _tapVisible(tester, find.text('Không có mức khuyến nghị (4)'));
      expect(tester.takeException(), isNull);
      expect(find.text('Giới hạn 20 mg/ngày'), findsOneWidget);
      await expectA11yGuidelines(tester);
    });
  }
}
