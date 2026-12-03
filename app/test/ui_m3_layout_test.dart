/// Kiểm bố cục theo Material 3 (đặc tả ui-dong-bo): khung rộng 360 dp, chữ 100/130/200%, sáng và tối.
///
/// - Không màn nào tràn.
/// - Chữ 200%: nhãn nút, thẻ chọn, đoạn chọn và mục thanh điều hướng nằm một dòng.
/// - Mỗi màn tối đa một `FilledButton` (không tính tonal).
library;

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/pending_drive_delete_card.dart';
import 'package:wholewell/ui/me/widgets/display_settings_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/body_profile_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/consent_view.dart';
import 'package:wholewell/ui/onboarding/widgets/eligibility_view.dart';
import 'package:wholewell/ui/onboarding/widgets/not_eligible_view.dart';
import 'package:wholewell/ui/onboarding/widgets/welcome_view.dart';
import 'package:wholewell/ui/privacy_policy_screen.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

typedef _Seeded = ({AppBootstrap state, Product product, FoodEntry entry, CustomFood custom});

/// Hồ sơ xong onboarding, có món, vi chất vượt giới hạn, nước, buổi tập, sản phẩm còn ít kèm lịch.
Future<_Seeded> _seeded({bool drive = false}) async {
  final state = testApp(
    googleAuth: drive
        ? FakeGoogleAuth(
            initialUser: const GoogleAuthAccount(id: 'u1', email: 'nguoi.dung.dia.chi.rat.dai@example.com'),
          )
        : null,
  );
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: true);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(false);
  await state.addItem(
    const IntakeItem(
      label: 'Cơm gà xối mỡ, rau muống luộc và canh chua cá lóc',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      nutrients: {'energyKcal': 720, 'protein_g': 38, 'fat_g': 24, 'carb_g': 82, 'zinc': 4},
    ),
  );
  await state.recordDose('Kẽm gluconate 50 mg', [
    const IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 50}),
  ]);
  await state.addWater(state.atNow(), 250);
  await state.addWorkout(const WorkoutEntry(activityCode: '17190', minutes: 45));
  final productId = await state.createProductWithIngredientsAndBox(
    name: 'Kẽm gluconate 15 mg viên nén bao phim',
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
  await state.addSchedule(productId, 480, 1, validFrom: dayKey(state.day));
  if (drive) await state.journal.grantDriveConsent(mvpConsentVersion);
  await state.journal.saveCustomFood(
    const CustomFoodInput(
      name: 'Sữa chua uống ít đường hương dâu',
      portionUnit: 'ml',
      labelBasisQty: 100,
      labelBasisUnit: 'ml',
      lines: [CustomFoodLine(nutrientId: 'calcium', labelAmount: 120, labelUnit: 'mg', source: IntakeSource.food)],
    ),
  );
  return (
    state: state,
    product: await state.journal.productById(productId),
    entry: (await state.dayData()).foods.first,
    custom: (await state.journal.searchCustomFoods('')).first,
  );
}

DataStatusViewModel _statusViewModel(_Seeded s, DataStatus status) {
  final vm = DataStatusViewModel(
    status: status,
    onboarding: s.state.onboardingRepository,
    backup: s.state.backupRepository,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Các route của màn (tab nằm ở màn gốc).
List<String> _routes(int productId) => [
  AppRoutes.addFood,
  AppRoutes.todayDoses,
  AppRoutes.addProduct,
  AppRoutes.logWater,
  AppRoutes.logWorkout,
  AppRoutes.logSupplement,
  AppRoutes.product(productId),
  AppRoutes.productBoxes(productId),
  AppRoutes.nutrient('zinc'),
  AppRoutes.profile,
  AppRoutes.dayTimes,
  AppRoutes.reminders,
  AppRoutes.privacy,
  AppRoutes.sources(),
  AppRoutes.backup,
  AppRoutes.backupCreate,
  AppRoutes.backupDriveConsent,
  AppRoutes.restoreFile(AppRoutes.backup),
  AppRoutes.restoreDrive(AppRoutes.backup),
];

/// Màn mở bằng Navigator (không có route riêng).
Map<String, Widget Function(_Seeded s)> _pushed() => {
  'DisplaySettingsScreen': (s) => DisplaySettingsScreen(viewModel: testMeViewModel(s.state)),
  'PrivacyPolicyScreen': (_) => const PrivacyPolicyScreen(),
  'LabelFoodScreen': (s) => testLabelFoodScreen(s.state, initialMeal: Meal.dinner),
  'EditFoodScreen': (s) => testEditFoodScreen(s.state, s.entry),
  'FoodPortionScreen': (s) =>
      testPortionScreen(s.state, custom: s.custom, initialMeal: Meal.snack, initialAt: s.state.atNow()),
  'ProductInfoScreen': (s) => testProductInfoScreen(s.state, name: 'Magie B6'),
  'WelcomeView': (s) => WelcomeView(
    onStart: () {},
    onRestore: () {},
    pendingDeleteCard: PendingDriveDeleteCard(
      needsReauth: true,
      wrongAccount: true,
      onRetry: () async => PendingDeleteOutcome.failed,
      onConfirm: (_) async => PendingDeleteOutcome.failed,
      onDismiss: () async {},
    ),
  ),
  'EligibilityView': (s) => EligibilityView(
    stepLabel: '1/3',
    title: null,
    onBack: () {},
    ageCtl: TextEditingController(text: '130'),
    ageError: 'Nhập tuổi từ 1 đến 120.',
    onAgeChanged: (_) {},
    pregnantOrLactating: false,
    onPregnantChanged: (_) {},
    caution: null,
    onCautionChanged: (_) {},
    onContinue: null,
  ),
  'ConsentView': (s) => ConsentView(
    stepLabel: '2/3',
    title: null,
    onBack: () {},
    agreed: true,
    onAgreedChanged: (_) {},
    busy: false,
    errorText: 'Chưa lưu được. Thử lại',
    onAccept: () {},
    onDecline: () {},
  ),
  'NotEligibleView': (s) => NotEligibleView(isUpgrade: true, busy: false, onBack: () {}, onWipeAll: () {}),
  'OnboardingBodyProfileScreen': (s) => OnboardingBodyProfileScreen(viewModel: testOnboardingViewModel(s.state)),
  'DataStatusScreen (không mở được)': (s) => DataStatusScreen(viewModel: _statusViewModel(s, DataStatus.cannotOpen)),
  'DataStatusScreen (khóa kẹt)': (s) => DataStatusScreen(viewModel: _statusViewModel(s, DataStatus.keyStuck)),
  'EditScheduleScreen': (s) => testEditScheduleScreen(s.state, s.product),
  'ConfirmIngredientsScreen': (s) => testConfirmIngredientsScreen(s.state, [
    EditableIngredient(nutrientId: 'zinc', labelAmount: 15, labelUnit: LabelUnit.mg),
    EditableIngredient(freeName: 'Chiết xuất lá bạch quả chuẩn hóa', labelAmount: 60, labelUnit: LabelUnit.mg),
  ]),
};

const _tabs = ['Hôm nay', 'Nhật ký', 'Bổ sung', 'Tôi'];

/// Nhãn bị xuống dòng trong nút, thẻ chọn, mục thanh điều hướng.
List<String> _wrappedLabels(WidgetTester tester) {
  final hosts = find.byWidgetPredicate((w) => w is ButtonStyleButton || w is RawChip || w is NavigationDestination);
  final wrapped = <String>[];
  for (final e in find.descendant(of: hosts, matching: find.byType(RichText)).evaluate()) {
    final paragraph = e.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    // Một ký tự là hình của biểu tượng.
    if (text.runes.length <= 1) continue;
    final lines = {
      for (final box in paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length)))
        box.top.round(),
    };
    if (lines.length > 1) wrapped.add(text);
  }
  return wrapped;
}

/// Nhãn của các `FilledButton` không phải tonal đang hiện.
List<String> _filledButtons(WidgetTester tester) => [
  for (final e in find.byWidgetPredicate((w) => w is FilledButton).evaluate())
    if ((e.widget as FilledButton).defaultStyleOf(e).backgroundColor?.resolve(const <WidgetState>{}) ==
        Theme.of(e).colorScheme.primary)
      [
        for (final t
            in find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(Text)).evaluate())
          (t.widget as Text).data ?? '',
      ].join(' '),
];

/// Kiểm màn đang hiện; trả danh sách lỗi.
List<String> _check(WidgetTester tester, String screen, {required double textScale}) {
  final problems = <String>[];
  final error = tester.takeException();
  if (error != null) problems.add('$screen: $error');
  if (textScale >= 2) {
    final wrapped = _wrappedLabels(tester);
    if (wrapped.isNotEmpty) problems.add('$screen: nhãn xuống dòng ${wrapped.join(' | ')}');
  }
  final filled = _filledButtons(tester);
  if (filled.length > 1) problems.add('$screen: ${filled.length} nút Filled (${filled.join(' | ')})');
  return problems;
}

void main() {
  setUpAll(loadAppFonts);

  for (final textScale in const [1.0, 1.3, 2.0]) {
    for (final brightness in Brightness.values) {
      // Cao 800 dp bắt tràn ở khung thật; cao 2400 dp dựng cả phần dưới của danh sách.
      for (final height in const [800.0, 2400.0]) {
        testWidgets('360×${height.toInt()}, chữ ${(textScale * 100).round()}%, ${brightness.name}: các màn', (
          tester,
        ) async {
          usePhoneViewport(tester, size: Size(360, height));
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
          final problems = <String>[];

          for (final drive in const [false, true]) {
            final seeded = await _seeded(drive: drive);
            await pumpWholeWellApp(tester, seeded.state, textScale: textScale);
            await tester.pumpAndSettle();
            final router = GoRouter.of(tester.element(find.byType(NavigationBar)));

            if (!drive) {
              for (final tab in _tabs) {
                await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
                await tester.pumpAndSettle();
                problems.addAll(_check(tester, 'tab $tab', textScale: textScale));
              }
            }
            final routes = drive ? [AppRoutes.backup, AppRoutes.backupDriveCreate] : _routes(seeded.product.id);
            for (final route in routes) {
              router.go(AppRoutes.home);
              await tester.pumpAndSettle();
              unawaited(router.push(route));
              await tester.pumpAndSettle();
              problems.addAll(_check(tester, drive ? '$route (Drive)' : route, textScale: textScale));
            }
            if (!drive) {
              for (final MapEntry(:key, :value) in _pushed().entries) {
                await tester.pumpWidget(
                  wrapApp(seeded.state, value(seeded), brightness: brightness, textScale: textScale),
                );
                await tester.pumpAndSettle();
                problems.addAll(_check(tester, key, textScale: textScale));
              }
            }
            await tester.pumpWidget(const SizedBox.shrink());
          }

          expect(problems, isEmpty, reason: problems.join('\n'));
        });
      }
    }
  }
}
