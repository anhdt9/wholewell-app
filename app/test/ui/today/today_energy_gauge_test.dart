// Vòng năng lượng và thanh tỷ lệ; ẩn calo.
// (Tách từ `front_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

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

  testWidgets('TodayScreen dùng EnergyArcGauge + thanh chồng tỷ lệ; ẩn calo chỉ ẩn vòng năng lượng', (tester) async {
    final state = await _makeState(pack, hideCalories: false);
    addTearDown(state.dispose);

    await state.addItem(
      const IntakeItem(
        label: 'Phở bò',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 450, 'protein': 25, 'fat': 12, 'carbohydrate': 55},
      ),
    );

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await scrollToTodayEnergy(tester);

    expect(find.byType(EnergyArcGauge), findsOneWidget);
    expect(find.byType(MacroShareBar), findsOneWidget);

    await state.setHideCalories(true);
    await tester.pumpAndSettle();

    expect(find.byType(EnergyArcGauge), findsNothing);
    expect(find.text('Năng lượng'), findsNothing);
    expect(find.byType(MacroShareBar), findsOneWidget);
  });
}
