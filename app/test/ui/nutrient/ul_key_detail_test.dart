// Rà soát dinh dưỡng thể thao 11/12/2026, mục 2: cờ vượt giới hạn của retinol, axit folic mở màn của vitamin A, folate;
// phần giới hạn ghi bằng µg (đơn vị của retinol, axit folic), không phải µg RAE, µg DFE.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _state() async {
  final state = testApp(repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  for (final c in [
    (flag: 'folicAcid', line: 'folate', amounts: {'folate': 2040.0, 'folicAcid': 1200.0}, ul: '1200 / 1000 µg'),
    (flag: 'retinol', line: 'vitA', amounts: {'vitA': 3600.0, 'retinol': 3600.0}, ul: '3600 / 3000 µg'),
  ]) {
    testWidgets('chạm cờ vượt ${c.flag} trên Hôm nay: mở màn ${c.line}, giới hạn ghi µg', (tester) async {
      final state = await _state();
      addTearDown(state.dispose);
      await state.recordDose('Viên ${c.line}', [
        IntakeLine(nutrientId: c.line, source: IntakeSource.supplement, amounts: c.amounts),
      ]);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('ul-warning-${c.flag}')));
      await tester.pumpAndSettle();
      expect(find.byType(NutrientDetailScreen), findsOneWidget);
      expect(find.text('Chưa có dữ liệu cho chất này.'), findsNothing);
      expect(find.text(c.ul), findsOneWidget);
      expect(find.textContaining('µg RAE /'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
