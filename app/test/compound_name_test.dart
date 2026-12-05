// Bo, vanadi chỉ ghi tên hợp chất trên nhãn (chủ dự án duyệt 05/12/2026): dòng "chưa rõ dạng", đổi được thành
// nguyên tố ở màn sửa; Chi tiết chất ghi rõ con số có thể cao hơn lượng thật.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';

import 'helpers/pump_app.dart';

const _note = 'Có thành phần chỉ ghi tên hợp chất';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

void main() {
  testWidgets('Xác nhận thành phần: dòng bo ghi tên hợp chất là chưa rõ dạng, đổi được thành nguyên tố', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    final screen = testConfirmIngredientsScreen(state, [
      EditableIngredient(nutrientId: 'boron', labelAmount: 200, labelUnit: LabelUnit.mg, isCompound: true),
    ]);
    await pumpApp(tester, state, screen);
    expect(find.textContaining('Chưa rõ dạng · 200 mg'), findsOneWidget);

    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa rõ dạng (tính thận trọng)'), findsWidgets);
    await tester.tap(find.text('Chưa rõ dạng (tính thận trọng)').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nguyên tố (elemental)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();

    expect(screen.viewModel.lines.single.isCompound, isFalse);
    expect(find.textContaining('Chưa rõ dạng'), findsNothing);
  });

  testWidgets('Chi tiết chất bo: dòng chưa rõ dạng tính cả con số và có câu ghi chú; dòng nguyên tố thì không', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 2000));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: false);
    await state.saveOnboardingBodyProfile(_profile);

    await state.recordDose('Bo nguyên tố (giả lập)', const [
      IntakeLine(nutrientId: 'boron', source: IntakeSource.supplement, amounts: {'boron': 3}),
    ]);
    await pumpApp(tester, state, testNutrientDetailScreen(state, 'boron'));
    expect(find.textContaining(_note), findsNothing);

    await state.recordDose('Boron Citrate (giả lập)', const [
      IntakeLine(
        nutrientId: 'boron',
        source: IntakeSource.supplement,
        form: NutrientForm.unknown,
        uncertain: true,
        amounts: {'boron': 200},
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.textContaining(_note), findsOneWidget);
    expect(find.textContaining('203'), findsWidgets);
  });
}
