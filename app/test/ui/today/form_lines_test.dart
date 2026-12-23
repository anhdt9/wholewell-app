// Hôm nay, nhóm "Vitamin tổng hợp": dòng dạng thụt vào dưới tên chất, tên được làm nổi bật (đặc tả và thiết kế
// dang-chat-hap-thu, chủ dự án duyệt 23/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

Future<AppBootstrap> _state() async {
  final repo = memoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(false);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  return state;
}

IntakeLine _supp(String id, double amount, [String? labelForm]) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount}, labelForm: labelForm);

Finder _rich(String text) => find.text(text, findRichText: true);

Future<void> _openMulti(WidgetTester tester) async {
  final f = find.text('Vitamin tổng hợp');
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Kiểu chữ của đoạn [text] trong dòng chữ nhiều đoạn chứa nó.
TextStyle? _spanStyle(WidgetTester tester, String text) {
  for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
    TextStyle? found;
    rt.text.visitChildren((s) {
      if (s is TextSpan && s.text == text) {
        found = s.style;
        return false;
      }
      return true;
    });
    if (found != null) return found;
  }
  return null;
}

void main() {
  testWidgets('dòng dạng dưới từng chất: tên nổi bật đúng danh sách, lượng, nhiều dạng chung lượng một dòng, '
      'gộp hai sản phẩm, trợ năng đọc "dạng hoạt động"', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('B-Complex', [
      _supp('thiamin', 75, 'thiamine HCl'),
      _supp('niacin', 20, 'Niacinamide'),
      _supp('vitB6', 75, 'Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride'),
      _supp('vitB12', 300, 'Methylcobalamin'),
    ]);
    await state.recordDose('Multi', [_supp('vitB12', 24, 'Cyanocobalamin'), _supp('vitB12', 100, 'methylcobalamin')]);
    await pumpApp(tester, state, testTodayScreen(state));
    expect(_rich('Methylcobalamin'), findsNothing, reason: 'nhóm đóng thì không có dòng dạng');

    await _openMulti(tester);
    expect(_rich('Methylcobalamin'), findsOneWidget);
    expect(find.text('400 µg'), findsOneWidget, reason: 'gộp methylcobalamin của hai sản phẩm');
    expect(_rich('Cyanocobalamin'), findsOneWidget);
    expect(find.text('24 µg'), findsOneWidget);
    expect(_rich('Thiamine HCl'), findsOneWidget);
    expect(_rich('Pyridoxal 5-Phosphate · Pyridoxine Hydrochloride'), findsOneWidget);
    expect(_rich('Niacinamide'), findsOneWidget);

    final ds = Theme.of(tester.element(find.byType(Scaffold).first)).extension<DsColors>()!;
    expect(_spanStyle(tester, 'Methylcobalamin')?.color, ds.brand.text);
    expect(_spanStyle(tester, 'Pyridoxal 5-Phosphate')?.color, ds.brand.text);
    expect(
      _spanStyle(tester, 'Niacinamide')?.color,
      ds.brand.text,
      reason: 'trong danh sách, dù không phải dạng hoạt động',
    );
    expect(_spanStyle(tester, 'Pyridoxine Hydrochloride'), isNull);
    expect(_spanStyle(tester, 'Cyanocobalamin'), isNull);
    expect(_spanStyle(tester, 'Thiamine HCl'), isNull);

    // Lượng lớn trước.
    double top(Finder f) => tester.getTopLeft(f).dy;
    expect(top(_rich('Methylcobalamin')), lessThan(top(_rich('Cyanocobalamin'))));

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Vitamin B12, .*Dạng trên nhãn: Methylcobalamin, dạng hoạt động, 400 µg; Cyanocobalamin, 24 µg$'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'Niacinamide, dạng được làm nổi bật, 20 mg')), findsOneWidget);
    await expectA11yGuidelines(tester);
  });

  testWidgets('bốn dạng: ba dòng lượng lớn nhất và "+1 dạng khác"; dòng dạng thuộc vùng chạm của dòng chất', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('A', [_supp('vitB12', 1000, 'Methylcobalamin'), _supp('vitB12', 500, 'Adenosylcobalamin')]);
    await state.recordDose('B', [_supp('vitB12', 20, 'Cyanocobalamin'), _supp('vitB12', 4, 'Hydroxocobalamin')]);
    await pumpApp(tester, state, testTodayScreen(state));
    await _openMulti(tester);

    expect(_rich('Hydroxocobalamin'), findsNothing);
    expect(find.text('+1 dạng khác'), findsOneWidget);
    // Dòng dạng nằm trong vùng chạm của dòng chất (chạm mở Chi tiết chất), không có vùng chạm riêng.
    final rowInk = find.ancestor(of: find.text('Vitamin B12'), matching: find.byType(InkWell)).first;
    expect(find.descendant(of: rowInk, matching: _rich('Adenosylcobalamin')), findsOneWidget);
    expect(find.descendant(of: rowInk, matching: find.text('+1 dạng khác')), findsOneWidget);
  });

  testWidgets('chỉ thực phẩm, nhãn không ghi dạng: không có dòng dạng', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('Không ghi dạng', [_supp('vitB12', 300)]);
    await state.addItem(
      const IntakeItem(label: 'Cá hồi', source: IntakeSource.food, meal: MealSlot.lunch, nutrients: {'vitB6': 1}),
    );
    await pumpApp(tester, state, testTodayScreen(state));
    await _openMulti(tester);
    expect(find.bySemanticsLabel(RegExp('Dạng trên nhãn')), findsNothing);
    expect(find.text('+1 dạng khác'), findsNothing);
  });

  testWidgets('cỡ chữ 200%: lượng xuống dòng dưới tên, không tràn', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 5000));
    final state = await _state();
    await state.recordDose('Folate', [_supp('folate', 680, 'L-5-methyltetrahydrofolic acid, calcium salt')]);
    await pumpApp(tester, state, testTodayScreen(state), textScale: 2);
    await _openMulti(tester);
    final name = _rich('L-5-methyltetrahydrofolic acid, calcium salt');
    expect(name, findsOneWidget);
    expect(tester.getTopLeft(find.text('680 µg DFE')).dy, greaterThan(tester.getTopLeft(name).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('chế độ 7 ngày: lượng là trung bình mỗi ngày có ghi', (tester) async {
    final state = await _state();
    await state.recordDose('B12', [_supp('vitB12', 300, 'Methylcobalamin')]);
    await pumpApp(tester, state, testTodayScreen(state));
    final vm = testTodayViewModel(state);
    final multi = vm
        .nutrientGroupsView(NutrientListFilter.all, sevenDays: true)
        .groups
        .whereType<MultiNutrientGroupView>()
        .first;
    expect(multi.formLines['vitB12']!.single.amount, 300);
  });
}
