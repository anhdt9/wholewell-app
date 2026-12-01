// Mức tham chiếu tổng nước trên thẻ Nước uống (docs/specs/water-reference.md).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack, {required int age, required Sex sex}) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: age, caution: false);
  await state.saveOnboardingBodyProfile(
    Profile(ageYears: age, sex: sex, heightCm: 165, weightKg: 60, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  const suffix = ' L/ngày, gồm cả nước trong thức ăn';

  for (final (age, sex, liters) in [(30, Sex.female, '2,7'), (30, Sex.male, '3,7'), (18, Sex.male, '3,3')]) {
    testWidgets('${sex.name} $age tuổi: tham chiếu $liters L', (tester) async {
      final state = await _state(pack, age: age, sex: sex);
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Tham chiếu tổng nước: $liters$suffix'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('chỉ là chữ: uống 3.000 ml không có thanh, phần trăm hay màu cảnh báo; ngày cũ vẫn hiện', (tester) async {
    final state = await _state(pack, age: 30, sex: Sex.female);
    addTearDown(state.dispose);
    await state.addWater(clock.now(), 3000);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    final card = find.ancestor(of: find.text('Đã uống 3.000 ml'), matching: find.byType(SurfaceCard));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.byType(LinearProgressIndicator)), findsNothing);
    expect(find.descendant(of: card, matching: find.byType(TwoSegmentProgressBar)), findsNothing);
    expect(find.descendant(of: card, matching: find.textContaining('%')), findsNothing);
    expect(tester.widget<SurfaceCard>(card).color, isNull, reason: 'không đổi nền thẻ');
    expect(find.descendant(of: card, matching: find.textContaining('Tham chiếu tổng nước: 2,7')), findsOneWidget);

    await state.setDay(clock.now().subtract(const Duration(days: 3)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tham chiếu tổng nước: 2,7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
