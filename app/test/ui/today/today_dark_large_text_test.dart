// Hôm nay ở chế độ tối và chữ 200%.
// (Tách từ `batch1_audit_fixes_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack, {JournalRepository? repo}) async {
  final state = testApp(pack: pack, repo: repo ?? memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.lowActive),
  );
  return state;
}

void main() {
  late ReferencePack pack;

  setUpAll(() {
    pack = ReferencePack.fromJsonString(
      File('../packages/health_engine/assets/reference_pack.json').readAsStringSync(),
    );
  });

  testWidgets('P2: TodayScreen dựng ổn định ở Dark Mode và cỡ chữ 200%', (tester) async {
    final state = await _readyState(pack);
    await state.addItem(
      const IntakeItem(
        label: 'Cơm test',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 500, 'protein_g': 30, 'fat_g': 15, 'carb_g': 60},
      ),
    );

    await pumpApp(tester, state, testTodayScreen(state), brightness: Brightness.dark, textScale: 2.0);

    // Thẻ Đường và muối ở trên (đặc tả nutrient-groups): chữ 200% thì thẻ Năng lượng nằm dưới màn đầu.
    await tester.scrollUntilVisible(find.text('Năng lượng đến từ'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Năng lượng'), findsOneWidget);
    expect(find.text('Năng lượng đến từ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
