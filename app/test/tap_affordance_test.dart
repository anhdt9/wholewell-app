// Chỗ bấm được trong thân màn, bảng đáy, thẻ không trông như chữ thường (docs/design/ui-dong-bo.md, "Nhận ra chỗ bấm
// được", chủ dự án duyệt 05/12/2026). Chỗ có test riêng: thanh ngày (date_bar_title_test), thẻ lần uống kế tiếp
// (next_dose_card_test), Nhắc giờ và Quyền riêng tư (ui/me/me_subscreens_test), thẻ kết quả quét
// (ui/supplements/scan_and_confirm_test), Chi tiết chất (nutrient_detail_filter_test), Khôi phục từ Drive
// (ui/backup/widgets/backup_screens_test), bảng chuông (alerts_mark_all_read_test).
import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppCard, AppDuotone, AppIcons, AppSize, AppSpacing;
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import 'helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

Future<AppBootstrap> _state({FoodLibraryRepository? foodLibrary}) async {
  final state = testApp(repo: InMemoryJournalRepository(), foodLibrary: foodLibrary);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

Future<int> _product(AppBootstrap state, String name) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [
    IngredientDraft(
      nutrientId: 'vitC',
      form: 'unknown',
      amountPerServing: 500,
      unit: 'mg',
      labelAmount: 500,
      labelUnit: 'mg',
      origin: IngredientOrigin.manual,
      confirmed: true,
    ),
  ],
  initialBoxRemaining: 30,
);

Finder _tileOf(Finder text) => find.ancestor(of: text, matching: find.byType(ListTile)).first;

Finder _iconIn(Finder of, IconData icon) => find.descendant(of: of, matching: find.byIcon(icon));

void main() {
  testWidgets('Hôm nay: dòng vitamin, khoáng chất có mũi tên', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 3000));
    final state = await _state();
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    // Dòng chất một nguồn (hoặc chưa có) mở Chi tiết chất: mũi tên sang phải. Dòng nhóm gập mở: mũi tên xuống
    // (đặc tả nutrient-groups).
    final row = find.ancestor(of: find.text('Vitamin C'), matching: find.byType(InkWell)).first;
    expect(_iconIn(row, AppIcons.chevronRight), findsOneWidget);
    final group = find.ancestor(of: find.text('Vitamin tổng hợp'), matching: find.byType(InkWell)).first;
    expect(_iconIn(group, AppIcons.chevronDown), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bổ sung: dòng sản phẩm trong Kho có mũi tên', (tester) async {
    usePhoneViewport(tester);
    final state = await _state();
    addTearDown(state.dispose);
    await _product(state, 'Vitamin C 500');
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
    await tester.pumpAndSettle();

    final card = find.ancestor(of: find.text('Vitamin C 500'), matching: find.byType(AppCard));
    expect(_iconIn(card, AppIcons.chevronRight), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ghi món: món gần đây có ⊕ (chạm là ghi); món đã lưu, kết quả tìm có mũi tên', (tester) async {
    usePhoneViewport(tester);
    final state = await _state(
      foodLibrary: FakeFoodLibraryRepository(const [
        FoodDetail(
          id: 'recipe:pho-bo',
          kind: FoodKind.recipe,
          nameVi: 'Phở bò',
          nameEn: 'Pho bo',
          isEstimate: true,
          addedSugarKnown: true,
          niacinFortifiedUnseparated: false,
          folateUnseparated: false,
          defaultPortionId: 'p1',
          portions: [FoodPortion(id: 'p1', labelVi: 'Bát vừa', grams: 500)],
          nutrientsPer100g: [
            FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 90, unit: 'kcal'),
          ],
        ),
      ]),
    );
    addTearDown(state.dispose);
    await state.foodRepository
        .recordLabelFood(
          LabelFoodDraft(
            name: 'Sữa chua',
            meal: Meal.snack,
            at: clock.now(),
            labelBasisQty: 100,
            labelBasisUnit: 'ml',
            usedQty: 180,
            energyKcal: 100,
          ),
          saveForReuse: true,
        )
        .ok;
    await pumpApp(tester, state, AddFoodScreen(viewModel: testAddFoodViewModel(state)));

    final recent = _tileOf(find.text('Sữa chua · 180 ml'));
    expect(_iconIn(recent, AppDuotone.addCircle.secondary), findsOneWidget);
    expect(_iconIn(recent, AppIcons.chevronRight), findsNothing);
    final saved = _tileOf(find.text('Sữa chua (100 ml)'));
    expect(_iconIn(saved, AppIcons.more), findsOneWidget);
    expect(_iconIn(saved, AppIcons.chevronRight), findsOneWidget);

    await searchFor(tester, 'pho');
    final hit = _tileOf(find.text('Phở bò'));
    expect(_iconIn(hit, AppIcons.chevronRight), findsOneWidget);
    expect(find.descendant(of: hit, matching: find.textContaining('450 kcal')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nguồn số liệu: đường dẫn chỉ để đọc, không dùng màu chính', (tester) async {
    await pumpScreen(tester, SourcesScreen(pack: testPack));
    final rule = testPack.scheduleRules.first;
    final url = tester.widget<SelectableText>(
      find.byWidgetPredicate((w) => w is SelectableText && w.data == rule.url).first,
    );
    final cs = Theme.of(tester.element(find.byType(SourcesScreen))).colorScheme;
    expect(url.style?.color, cs.onSurface);
  });

  testWidgets('Lần uống hôm nay: "Uống sớm?", "Bỏ qua", "Hủy bỏ qua" là nút viền', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 8)), () async {
      usePhoneViewport(tester);
      final state = await _state();
      addTearDown(state.dispose);
      final id = await _product(state, 'Vitamin C 500');
      // 08:30, còn 30 phút: trong 1 giờ trước giờ uống mới có "Uống sớm?".
      await state.addSchedule(id, 8 * 60 + 30, 1, validFrom: dayKey(state.day));
      await pumpApp(tester, state, testTodayDosesScreen(state));

      for (final label in ['Uống sớm?', 'Bỏ qua']) {
        expect(find.widgetWithText(OutlinedButton, label), findsOneWidget, reason: label);
      }
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, 'Hủy bỏ qua'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('bảng cảnh báo sau khi ghi: "Sửa", "Thêm hộp" là nút viền nhỏ ở đuôi dòng', (tester) async {
    usePhoneViewport(tester);
    final state = await _state();
    addTearDown(state.dispose);
    await pumpApp(
      tester,
      state,
      Scaffold(
        body: Builder(
          builder: (ctx) => FilledButton(
            onPressed: () => presentFoodFeedback(
              ctx,
              feedback: const FoodLogFeedback(
                summary: TextSummary('Đã ghi Magie'),
                newUlFlags: [UlFlag('magnesium', UlFlagKind.daily, 600, 350, UlScope.supplement)],
                stockShortfall: 1,
              ),
              pack: testPack,
              onEdit: () {},
              onAddBox: () {},
            ),
            child: const Text('Hiện'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Hiện'));
    await tester.pumpAndSettle();

    for (final label in ['Sửa', 'Thêm hộp']) {
      final button = find.widgetWithText(OutlinedButton, label);
      expect(tester.getSize(button).height, AppSize.smallButton, reason: label);
      expect(tester.getRect(button).right, 360 - AppSpacing.lg, reason: 'thẳng lề bảng: $label');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('xóa ở cuối trang (Sửa món): dòng màu lỗi có biểu tượng thùng rác', (tester) async {
    usePhoneViewport(tester);
    final state = await _state();
    addTearDown(state.dispose);
    final feedback = await state.foodRepository
        .recordLabelFood(
          LabelFoodDraft(
            name: 'Sữa chua',
            meal: Meal.snack,
            at: clock.now(),
            labelBasisQty: 100,
            labelBasisUnit: 'ml',
            usedQty: 180,
            energyKcal: 100,
          ),
          saveForReuse: false,
        )
        .ok;
    final entry = (await state.journal.foodById(feedback.savedFoodId!))!;
    await pumpApp(tester, state, testEditFoodScreen(state, entry));
    await tester.scrollUntilVisible(find.text('Xóa khỏi nhật ký'), 200, scrollable: find.byType(Scrollable).first);

    final tile = find.widgetWithText(ListTile, 'Xóa khỏi nhật ký');
    expect(_iconIn(tile, AppDuotone.delete.secondary), findsOneWidget);
    final error = Theme.of(tester.element(tile)).colorScheme.error;
    final title = tester.renderObject<RenderParagraph>(find.text('Xóa khỏi nhật ký'));
    expect(title.text.style!.color, error);
    expect(
      tester.widget<Icon>(_iconIn(tile, AppDuotone.delete.secondary)).color,
      error,
      reason: 'ô biểu tượng màu lỗi',
    );
    expect(tester.takeException(), isNull);
  });
}
