// Bảng chuông ở ngày có món mà thư viện chưa tách phần axit folic thêm vào: không khẳng định "không có chất nào vượt",
// đếm số món (đặc tả và thiết kế kiem-toan-dinh-duong-quyet-dinh, mục 3).
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import '../../helpers/pump_app.dart';

const _none = 'Không có chất nào vượt giới hạn an toàn.';
const _notSeen = 'Chưa thấy chất nào vượt giới hạn an toàn.';

FoodDetail _detail(String id, {required bool unseparated}) => FoodDetail(
  id: id,
  kind: FoodKind.usdaSr,
  nameVi: id,
  isEstimate: false,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: unseparated,
  defaultPortionId: 'g',
  portions: const [FoodPortion(id: 'g', labelVi: 'g', grams: 1)],
  nutrientsPer100g: const [],
);

Future<AppBootstrap> _state({bool library = true}) async {
  final foods = FakeFoodLibraryRepository([
    _detail('usda:com', unseparated: false),
    _detail('usda:banh-mi', unseparated: true),
    _detail('usda:mi', unseparated: true),
  ]);
  final state = testApp(
    foodLibrary: library ? foods : null,
    openFoodLibrary: library ? null : () async => throw StateError('giả lập thư viện hỏng'),
  );
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65));
  return state;
}

Future<void> _eat(AppBootstrap state, String foodRef) => state.journal.addFood(
  FoodEntryInput(
    at: state.atNow(),
    meal: Meal.lunch,
    name: foodRef,
    foodRef: foodRef,
    portionUnit: 'g',
    portionQty: 100,
    addedSugarKnown: true,
    packVersion: state.pack.version,
    lines: const [
      IntakeLine(nutrientId: 'folate', source: IntakeSource.food, amounts: {'folate': 50}),
    ],
  ),
);

/// Chuông chỉ hiện khi có gì để xem: bữa quá giới hạn đường bổ sung, món nhập theo nhãn (không phải món thư viện).
Future<void> _tooMuchSugar(AppBootstrap state) => state.journal.addFood(
  FoodEntryInput(
    at: state.atNow(),
    meal: Meal.snack,
    name: 'Trà sữa',
    portionUnit: 'g',
    portionQty: 100,
    addedSugarKnown: true,
    packVersion: state.pack.version,
    lines: const [
      IntakeLine(nutrientId: 'addedSugar', source: IntakeSource.food, amounts: {'addedSugar': 25}),
    ],
  ),
);

Future<void> _openBell(WidgetTester tester, AppBootstrap state) async {
  usePhoneViewport(tester, size: const Size(412, 1600));
  await pumpWholeWellApp(tester, state);
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(AppIcons.reminder));
  await tester.pumpAndSettle();
}

Finder _inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);
Finder _count(int n) => _inSheet(find.text('Chưa tính được axit folic thêm vào $n\u00a0món.'));

void main() {
  testWidgets('hai món chưa tách, một món ghi hai lần: đếm 2, câu đầu là "Chưa thấy…"', (tester) async {
    final state = await _state();
    for (final ref in ['usda:com', 'usda:banh-mi', 'usda:banh-mi', 'usda:mi']) {
      await _eat(state, ref);
    }
    await _tooMuchSugar(state);
    await _openBell(tester, state);
    expect(_inSheet(find.text(_notSeen)), findsOneWidget);
    expect(_inSheet(find.text(_none)), findsNothing);
    expect(_count(2), findsOneWidget);
    await expectA11yGuidelines(tester);
  });

  testWidgets('không có món chưa tách, chỉ có món theo nhãn: giữ câu "Không có chất nào…"', (tester) async {
    final state = await _state();
    await _eat(state, 'usda:com');
    await _tooMuchSugar(state);
    await _openBell(tester, state);
    expect(_inSheet(find.text(_none)), findsOneWidget);
    expect(_inSheet(find.textContaining('axit folic thêm vào')), findsNothing);
  });

  testWidgets('đang có chất vượt: dòng đếm món đứng dưới thẻ', (tester) async {
    final state = await _state();
    await _eat(state, 'usda:banh-mi');
    await state.recordDose('Kẽm', const [
      IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 80}),
    ]);
    await _openBell(tester, state);
    expect(_inSheet(find.text(_notSeen)), findsNothing);
    expect(_count(1), findsOneWidget);
    expect(
      tester.getTopLeft(_count(1)).dy,
      greaterThan(tester.getTopLeft(_inSheet(find.textContaining('Kẽm')).first).dy),
    );
  });

  testWidgets('không mở được thư viện món: không có dòng đếm, không khẳng định', (tester) async {
    final state = await _state(library: false);
    await _eat(state, 'usda:banh-mi');
    await _tooMuchSugar(state);
    await _openBell(tester, state);
    expect(_inSheet(find.text(_notSeen)), findsOneWidget);
    expect(_inSheet(find.textContaining('axit folic thêm vào')), findsNothing);
  });
}
