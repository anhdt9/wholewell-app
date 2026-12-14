// Dòng vi chất ở Hôm nay đọc một lần cho trình đọc màn hình.
// (Tách từ `an_toan_tro_nang_2026_12_11_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

void main() {
  testWidgets('dòng vi chất ở Hôm nay: tên và số đọc một lần, có chữ "Vượt" khi vượt giới hạn', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final repo = memoryJournalRepository();
    await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final state = testApp(repo: repo);
    addTearDown(state.dispose);
    await state.start();
    await state.recordDose('Kẽm 50', [_supp('zinc', 50)]);
    await state.recordDose('Vitamin C', [_supp('vitC', 45)]);
    await pumpApp(tester, state, testTodayScreen(state));

    // Trước đây nhãn ghép chữ trên dòng và nhãn của thanh: "Vitamin C / 45/90 mg · 50% / Vitamin C, 45/90 mg · 50%".
    expect(find.bySemanticsLabel('Vitamin C, 45/90 mg · 50%'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Vitamin C.*Vitamin C')), findsNothing);
    expect(find.bySemanticsLabel('Kẽm, 50/11 mg · 455%, Vượt'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Kẽm.*Kẽm')), findsNothing);
  });
}
