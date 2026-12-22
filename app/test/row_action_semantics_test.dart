// Đặc tả ui-fixes-batch-3, mục C: nút trên dòng lần uống, giờ uống nước được trình đọc màn hình đọc kèm tên dòng và
// giờ ("Bỏ qua, Vitamin D3, 08:00"); chữ nhìn thấy giữ nguyên.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _ready() async {
  final state = testApp(repo: memoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Future<int> _product(AppBootstrap state, String name) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [],
  initialBoxRemaining: 30,
);

void main() {
  testWidgets('Lần uống hôm nay: nút đọc kèm tên sản phẩm và giờ; lần không giờ cố định chỉ kèm tên', (tester) async {
    final semantics = tester.ensureSemantics();
    final now = DateTime(2026, 12, 22, 8, 30);
    final state = await _ready();
    final d3 = await _product(state, 'Vitamin D3');
    await state.addSchedule(d3, 8 * 60, 1, validFrom: dayKey(now));
    final mg = await _product(state, 'Magie');
    await state.journal.addSchedule(mg, 20 * 60, 1, validFrom: dayKey(now), anytime: true, remind: false);

    await pumpApp(tester, state, testTodayDosesScreen(state, now: now));

    expect(find.widgetWithText(FilledButton, 'Đã uống'), findsWidgets);
    expect(find.bySemanticsLabel('Đã uống, Vitamin D3, 08:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Bỏ qua, Vitamin D3, 08:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Bỏ qua, Magie'), findsOneWidget);
    expect(find.bySemanticsLabel('Bỏ qua'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Giờ uống nước: nút đọc kèm lượng nước và giờ', (tester) async {
    final semantics = tester.ensureSemantics();
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 11, 5)), () async {
      final state = await _ready();
      await state.journal.createWaterSchedule([
        for (var t = 7 * 60; t <= 21 * 60; t += 120) (timeOfDay: t, ml: 250),
      ], now: DateTime(2026, 12, 10, 6));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nước uống'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Đã uống, 250 ml, 11:00'), findsOneWidget);
      expect(find.bySemanticsLabel('Bỏ qua, 250 ml, 11:00'), findsOneWidget);
      expect(find.bySemanticsLabel('Bỏ qua, 250 ml, 13:00'), findsOneWidget);
    });
    semantics.dispose();
  });
}
