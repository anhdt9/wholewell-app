// Thẻ lần uống tới tính lại giờ khi app trở lại.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55);

void main() {
  testWidgets('9.2: thẻ lần uống tới: máy ngủ rồi app trở lại thì bộ hẹn giờ tính lại theo giờ thật', (tester) async {
    var now = DateTime(2026, 12, 9, 7, 30);
    await withClock(Clock(() => now), () async {
      final state = testApp(repo: memoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(_profile);
      final pid = await state.createProductWithIngredientsAndBox(
        name: 'Kẽm 15',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [
          IngredientDraft(
            nutrientId: 'zinc',
            form: 'unknown',
            amountPerServing: 15,
            unit: 'mg',
            labelAmount: 15,
            labelUnit: 'mg',
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
        initialBoxRemaining: 30,
      );
      await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-12-01');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      // 07:30: chưa tới giờ uống 08:00, thẻ mời "Uống sớm?".
      expect(find.widgetWithText(OutlinedButton, 'Uống sớm?'), findsOneWidget);

      // Máy ngủ: giờ thật đã 07:55 nhưng bộ hẹn giờ chưa đếm thêm. App trở lại thì hẹn lại, còn 5 phút.
      now = DateTime(2026, 12, 9, 7, 55);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.widgetWithText(OutlinedButton, 'Uống sớm?'), findsOneWidget);

      now = DateTime(2026, 12, 9, 8);
      await tester.pump(const Duration(minutes: 5));
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
    });
  });
}
