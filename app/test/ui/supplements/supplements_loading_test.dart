// Tab Bổ sung khi đang tải.
// (Tách từ `secondary_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeReadyState(ReferencePack pack, {bool hideCalories = false}) async {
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

  testWidgets('SupplementsScreen hiện LoadingSkeletonBox khi đang tải, sau đó hiện thanh kho & pill trạng thái', (
    tester,
  ) async {
    final state = await _makeReadyState(pack);
    addTearDown(state.dispose);

    final pid = await state.createProductWithIngredientsAndBox(
      name: 'Kẽm 15 mg',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [
        IngredientDraft(
          nutrientId: 'zinc',
          form: NutrientForm.unknown,
          amountPerServing: 15,
          unit: 'mg',
          labelAmount: 15,
          labelUnit: 'mg',
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ],
      initialBoxRemaining: 5,
      initialBoxExpiryMonth: '2027-06',
    );
    await state.addSchedule(pid, 480, 1, validFrom: dayKey(state.day));

    await pumpApp(
      tester,
      state,
      Scaffold(body: SupplementsScreen(viewModel: testSupplementsViewModel(state))),
      brightness: Brightness.dark,
      settle: false,
    );
    // Đang tải: vòng quay chỉ hiện sau 200 ms (đặc tả ui-dong-bo).
    expect(find.byType(DelayedProgress), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.byType(DelayedProgress), findsNothing);
    expect(find.text('Kẽm 15 mg'), findsOneWidget);
    expect(find.text('Sắp hết'), findsOneWidget);
    expect(find.text('HSD 06/2027'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
