// Hôm nay: dòng dạng ở mọi dòng chất có lượng từ viên bổ sung (đặc tả và thiết kế dang-chat-moi-nhom, chủ dự án duyệt
// 23/12/2026): nhóm một chất, dòng ALA của Omega-3, "Các chất khác".
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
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

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('nhóm một nguồn (Magie): dòng dạng dưới dòng chất, không nổi bật, cùng vùng chạm; trợ năng đọc dạng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('Magie', [_supp('magnesium', 200, 'Magnesium Glycinate')]);
    await pumpApp(tester, state, testTodayScreen(state));

    expect(_rich('Magnesium Glycinate'), findsOneWidget, reason: 'hiện sẵn, không cần mở nhóm');
    expect(find.text('200 mg'), findsOneWidget);
    final rowInk = find.ancestor(of: find.text('Magie'), matching: find.byType(InkWell)).first;
    expect(find.descendant(of: rowInk, matching: _rich('Magnesium Glycinate')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Magie, .*Dạng trên nhãn: Magnesium Glycinate, 200 mg$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('dạng được làm nổi bật|dạng hoạt động')), findsNothing);
    await expectA11yGuidelines(tester);
  });

  testWidgets('nhóm từ hai nguồn (Canxi): hai dòng dạng, lượng lớn trước; mở nhóm thì dòng dạng giữ nguyên', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('Viên canxi A', [_supp('calcium', 500, 'Calcium Carbonate')]);
    await state.recordDose('Viên canxi B', [_supp('calcium', 200, 'Calcium Citrate')]);
    await pumpApp(tester, state, testTodayScreen(state));

    double top(Finder f) => tester.getTopLeft(f).dy;
    expect(_rich('Calcium Carbonate'), findsOneWidget);
    expect(_rich('Calcium Citrate'), findsOneWidget);
    expect(top(_rich('Calcium Carbonate')), lessThan(top(_rich('Calcium Citrate'))));
    expect(find.text('Viên canxi A'), findsNothing);

    await _tapVisible(tester, find.text('Canxi'));
    expect(find.text('Viên canxi A'), findsOneWidget, reason: 'hàng nguồn như hiện nay');
    expect(_rich('Calcium Carbonate'), findsOneWidget, reason: 'dòng dạng không đổi khi mở');
    expect(top(_rich('Calcium Citrate')), lessThan(top(find.text('Viên canxi A'))));
    expect(find.bySemanticsLabel(RegExp(r'^Canxi, .*đang mở.*Dạng trên nhãn: Calcium Carbonate')), findsOneWidget);
    await expectA11yGuidelines(tester);
  });

  testWidgets('Vitamin D3: lượng của dòng dạng theo đơn vị đã chọn (IU mặc định, mcg)', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('D3', [_supp('vitD', 25, 'Cholecalciferol')]);
    await pumpApp(tester, state, testTodayScreen(state));
    expect(_rich('Cholecalciferol'), findsOneWidget);
    expect(find.text('1000 IU'), findsOneWidget);

    await state.journal.setUiState(UiStateKeys.vitaminDUnit, 'ug');
    await tester.pumpAndSettle();
    expect(find.text('25 µg'), findsOneWidget);
  });

  testWidgets('dòng ALA của Omega-3 và "Các chất khác" có dòng dạng; EPA + DHA không có', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _state();
    await state.recordDose('Dầu lanh', [
      _supp('ala', 1.2, 'Flaxseed Oil'),
      const IntakeLine(
        freeName: 'EPA',
        source: IntakeSource.supplement,
        amounts: {},
        labelAmount: 500,
        labelUnit: 'mg',
        labelForm: 'Fish Oil',
      ),
    ]);
    await state.recordDose('Sắt', [_supp('iron', 18, 'Ferrous Bisglycinate Chelate')]);
    await pumpApp(tester, state, testTodayScreen(state));

    await _tapVisible(tester, find.text('Omega-3'));
    expect(_rich('Flaxseed Oil'), findsOneWidget);
    expect(_rich('Fish Oil'), findsNothing);

    expect(_rich('Ferrous Bisglycinate Chelate'), findsNothing, reason: '"Các chất khác" đang đóng');
    await _tapVisible(tester, find.textContaining('Các chất khác'));
    expect(_rich('Ferrous Bisglycinate Chelate'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Sắt, .*Dạng trên nhãn: Ferrous Bisglycinate Chelate, 18 mg$')),
      findsOneWidget,
    );
  });

  testWidgets('nhãn không ghi dạng hay chỉ ghi tên khoáng chất: không có dòng dạng', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await state.recordDose('Magie', [_supp('magnesium', 200, 'Magnesium')]);
    await state.recordDose('Kẽm', [_supp('zinc', 10)]);
    await pumpApp(tester, state, testTodayScreen(state));
    expect(find.bySemanticsLabel(RegExp('Dạng trên nhãn')), findsNothing);
  });

  testWidgets('chữ 200%: dòng dạng của nhóm một chất không tràn, lượng xuống dòng dưới tên', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 5000));
    final state = await _state();
    await state.recordDose('Magie', [_supp('magnesium', 250, 'Magnesium Citrate, Magnesium Oxide')]);
    await pumpApp(tester, state, testTodayScreen(state), textScale: 2);
    final name = _rich('Magnesium Citrate · Magnesium Oxide');
    expect(name, findsOneWidget);
    expect(tester.getTopLeft(find.text('250 mg')).dy, greaterThan(tester.getTopLeft(name).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('chế độ 7 ngày và bộ lọc: dòng dạng của nhóm một chất đi theo dòng chất', (tester) async {
    final state = await _state();
    await state.recordDose('Magie', [_supp('magnesium', 200, 'Magnesium Glycinate')]);
    await pumpApp(tester, state, testTodayScreen(state));
    final vm = testTodayViewModel(state);
    SingleNutrientGroupView? magnesium(NutrientGroupsView v) =>
        v.groups.whereType<SingleNutrientGroupView>().where((g) => g.def.id == 'magnesium').firstOrNull;

    expect(magnesium(vm.nutrientGroupsView(NutrientListFilter.all, sevenDays: true))!.formLines.single.amount, 200);
    expect(magnesium(vm.nutrientGroupsView(NutrientListFilter.withSupplement))!.formLines, hasLength(1));
    expect(magnesium(vm.nutrientGroupsView(NutrientListFilter.overLimit)), isNull);
  });
}
