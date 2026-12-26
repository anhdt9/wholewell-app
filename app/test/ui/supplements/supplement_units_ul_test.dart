// Đơn vị IU của vitamin E, D và câu vượt giới hạn theo đơn vị đã chọn.
// (Tách từ `audit_fixes_a_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../helpers/pump_app.dart';

/// Lưu các dòng (như bấm Xác nhận) vào một sản phẩm rồi lấy dòng nhật ký của một khẩu phần.
Future<List<IntakeLine>> _savedDoseLines(List<EditableIngredient> lines) async {
  final journal = memoryJournalRepository();
  final pid = await journal.addProduct('Thử', CountUnit.tablet, 1);
  await journal.saveProductIngredients(pid, [
    for (final l in lines)
      SupplementIngredientHelper.toDraft(
        testPack,
        nutrientId: l.nutrientId,
        freeName: l.freeName,
        form: l.form,
        labelAmount: l.labelAmount,
        labelUnit: l.labelUnit!,
        isCompound: l.isCompound,
        origin: l.origin,
        confirmed: true,
        folicAcidUg: l.folicAcidUg,
      ),
  ]);
  final detail = await journal.productDetail(pid);
  return doseLinesFromIngredients(testPack, detail.ingredients, 1);
}

void main() {
  test('A4 Ghi một lần vitamin E 1.200 IU giữ mặc định: tính như nhãn không ghi (1.090,91 mg vào giới hạn)', () async {
    await withClock(Clock.fixed(DateTime(2026, 12, 2, 9)), () async {
      final doses = FakeSupplementDoseRepository();
      final vm = SupplementDoseViewModel(
        supplements: FakeSupplementRepository(),
        doses: doses,
        journalDay: FakeJournalDayRepository(),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 2)),
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      vm
        ..startOneOff()
        ..addLine('vitE');
      expect(vm.lines.single.eForm, OneOffVitEForm.unknown);
      vm.updateLine(vm.lines.single, (l) {
        l
          ..amountText = '1200'
          ..iu = true;
      });
      await vm.save.execute((amountText: '', name: '', expired: ExpiredBoxChoice.ask));
      final line = doses.manual.single.lines.single;
      expect(line.form, NutrientForm.unknown);
      expect(line.ulAmounts!['vitE'], closeTo(1090.909, 1e-3));

      // Cùng nhãn qua kho (dạng chưa rõ) cho cùng lượng tính giới hạn.
      final viaProduct = await _savedDoseLines([
        EditableIngredient(nutrientId: 'vitE', labelAmount: 1200, labelUnit: LabelUnit.iu, confirmed: true),
      ]);
      expect(viaProduct.single.ulAmounts!['vitE'], closeTo(line.ulAmounts!['vitE']!, 1e-9));
    });
  });

  // Kiểm toán dinh dưỡng 24/12/2026 (D05): 1 mg trên nhãn = 2 mg dạng tổng hợp. Trước đây 500 mg tính thành 1.010 mg.
  for (final (form, amount, over) in [
    (NutrientForm.synthetic2r, 500.0, false),
    (NutrientForm.synthetic2r, 501.0, true),
    (NutrientForm.unknown, 500.0, false),
    (NutrientForm.unknown, 501.0, true),
  ]) {
    test('Vitamin E $amount mg dạng $form: ${over ? 'vượt' : 'bằng đúng giới hạn, không báo vượt'}', () async {
      final lines = await _savedDoseLines([
        EditableIngredient(
          nutrientId: 'vitE',
          labelAmount: amount,
          labelUnit: LabelUnit.mg,
          form: form,
          confirmed: true,
        ),
      ]);
      expect(lines.single.ulAmounts!['vitE'], closeTo(amount * 2, 1e-9));
      final day = [itemFromLines(label: 'Viên E', source: IntakeSource.supplement, lines: lines)];
      const adult = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
      expect([for (final f in checkUlDay(testPack, adult, day)) f.nutrientId], over ? ['vitE'] : isEmpty);
    });
  }

  group('A8 câu vẫn vượt giới hạn theo đơn vị đã chọn', () {
    Future<void> show(WidgetTester tester, {required bool iu}) async {
      final state = testApp();
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      if (!iu) await state.journal.setUiState(UiStateKeys.vitaminDUnit, 'ug');
      await pumpApp(
        tester,
        state,
        Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => presentFoodFeedback(
                ctx,
                feedback: const FoodLogFeedback(
                  summary: TextSummary('Đã ghi'),
                  stillOverUl: [StillOverUl('vitD', 125)],
                ),
                pack: testPack,
              ),
              child: const Text('Hiện'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Hiện'));
      await tester.pump();
    }

    testWidgets('bật IU: 5000 IU', (tester) async {
      await show(tester, iu: true);
      expect(find.textContaining('vẫn vượt giới hạn: 5000 IU'), findsOneWidget);
    });

    testWidgets('tắt IU: 125 µg', (tester) async {
      await show(tester, iu: false);
      expect(find.textContaining('vẫn vượt giới hạn: 125 µg'), findsOneWidget);
    });
  });
}
