// Chi tiết chất: đường giới hạn trên biểu đồ 7 ngày, tên chất trên thanh trên.
// (Tách từ `front_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
  final state = testApp(pack: pack, repo: repo);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(hideCalories);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('NutrientDetailScreen biểu đồ 7 ngày hiện đường Giới hạn an toàn khi đạt >= 70% UL', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);

    // UL magie bổ sung = 350 mg; 260 mg > 70% UL (245 mg).
    await state.recordDose('Magie 260', const [
      IntakeLine(
        nutrientId: 'magnesium',
        source: IntakeSource.supplement,
        form: 'magnesium_citrate',
        amounts: {'magnesium': 260},
      ),
    ]);

    await pumpApp(tester, state, testNutrientDetailScreen(state, 'magnesium'), brightness: Brightness.dark);

    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();

    expect(find.text('7 ngày qua'), findsOneWidget);
    expect(find.textContaining('Mức khuyến nghị ('), findsOneWidget);
    expect(find.textContaining('Giới hạn an toàn (350 mg)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chi tiết chất: cuộn khuất tên chất ở thân thì thanh trên ghi tên chất (rà soát UX 09/12/2026, U7)', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 400));
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testNutrientDetailScreen(state, 'magnesium'));

    final bar = find.byType(AppBar);
    expect(find.descendant(of: bar, matching: find.text('Chi tiết chất')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Magie')), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.descendant(of: bar, matching: find.text('Magie')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.descendant(of: bar, matching: find.text('Chi tiết chất')), findsOneWidget);
  });
}
