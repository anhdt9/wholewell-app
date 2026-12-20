/// Kiểm bố cục theo Material 3 (đặc tả ui-dong-bo): khung rộng 360 dp, chữ 100/130/200%, sáng và tối.
///
/// - Không màn nào tràn, không bẻ chữ giữa từ.
/// - Chữ 100%: không chữ nào trên thanh tiêu đề bị cắt hay xuống dòng; vùng chạm đạt 48 dp và có nhãn trợ năng
///   (tương phản kiểm theo cặp màu ở test theme: chữ khử răng cưa làm phép đo trên ảnh sai).
/// - Chữ 200%: nhãn nút, thẻ chọn, đoạn chọn và mục thanh điều hướng nằm một dòng.
/// - Mỗi màn tối đa một `FilledButton` (không tính tonal) và một nút "Lưu".
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/models/dose_link.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/pending_drive_delete_card.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppCard, AppSpacing;
import 'package:wholewell/ui/me/widgets/display_settings_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/body_profile_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/consent_view.dart';
import 'package:wholewell/ui/onboarding/widgets/eligibility_view.dart';
import 'package:wholewell/ui/onboarding/widgets/not_eligible_view.dart';
import 'package:wholewell/ui/onboarding/widgets/welcome_view.dart';
import 'package:wholewell/ui/privacy_policy_screen.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import 'helpers/a11y_exceptions.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

typedef _Seeded = ({
  AppBootstrap state,
  Product product,
  DosePrefill backfill,
  FoodEntry entry,
  CustomFood custom,
  WorkoutRecord workout,
});

/// Hồ sơ xong onboarding, có món, vi chất vượt giới hạn, nước, buổi tập, sản phẩm còn ít kèm lịch.
Future<_Seeded> _seeded({bool drive = false}) async {
  final state = testApp(
    googleAuth: drive
        ? FakeGoogleAuth(
            initialUser: const GoogleAuthAccount(id: 'u1', email: 'nguoi.dung.thu@example.com'),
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
      // Đạm trong khoảng, béo cao hơn, carb thấp hơn: đủ ba nhãn trạng thái.
      nutrients: {'energyKcal': 720, 'protein': 40, 'fat': 36, 'carbohydrate': 60, 'zinc': 4},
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
  // Lịch bắt đầu từ hôm qua: có một lần chưa đánh dấu (thẻ ở Bổ sung, dòng ở Chi tiết, màn Chưa đánh dấu, ghi bù).
  final yesterday = dayKey(state.day.subtract(const Duration(days: 1)));
  final scheduleId = await state.addSchedule(productId, 480, 1, validFrom: yesterday);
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
    backfill: (productId: productId, scheduleId: scheduleId, day: yesterday, timeOfDay: 480, servings: 1.0),
    entry: (await state.dayData()).foods.first,
    workout: (await state.dayData()).workouts.first,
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
  // Nhật ký ngày: màn con thay cho tab Nhật ký cũ (đặc tả today-diary-merge).
  AppRoutes.diary,
  AppRoutes.addFood,
  AppRoutes.todayDoses,
  AppRoutes.unmarkedDoses,
  AppRoutes.addProduct,
  AppRoutes.logWater,
  AppRoutes.logWorkout,
  AppRoutes.logSupplement,
  AppRoutes.product(productId),
  AppRoutes.productBoxes(productId),
  AppRoutes.nutrient('zinc'),
  AppRoutes.profile,
  AppRoutes.dayTimes,
  AppRoutes.household,
  AppRoutes.householdAdd,
  AppRoutes.householdTimetable,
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
  'WorkoutLogScreen (sửa)': (s) => testWorkoutLogScreen(s.state, editing: s.workout),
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
    sex: Sex.female,
    onSexChanged: (_) {},
    askPregnancy: true,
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
  'NotEligibleView': (s) =>
      NotEligibleView(isUpgrade: true, busy: false, mentionPregnancy: true, onBack: () {}, onWipeAll: () {}),
  'OnboardingBodyProfileScreen': (s) => OnboardingBodyProfileScreen(viewModel: testOnboardingViewModel(s.state)),
  'DataStatusScreen (không mở được)': (s) => DataStatusScreen(viewModel: _statusViewModel(s, DataStatus.cannotOpen)),
  'DataStatusScreen (khóa kẹt)': (s) => DataStatusScreen(viewModel: _statusViewModel(s, DataStatus.keyStuck)),
  'EditScheduleScreen': (s) => testEditScheduleScreen(s.state, s.product),
  'ConfirmIngredientsScreen': (s) => testConfirmIngredientsScreen(s.state, [
    EditableIngredient(nutrientId: 'zinc', labelAmount: 15, labelUnit: LabelUnit.mg),
    EditableIngredient(freeName: 'Chiết xuất lá bạch quả chuẩn hóa', labelAmount: 60, labelUnit: LabelUnit.mg),
  ]),
};

const _tabs = ['Hôm nay', 'Bổ sung', 'Tôi'];

/// Nhãn bị xuống dòng trong nút, thẻ chọn, mục thanh điều hướng.
List<String> _wrappedLabels(WidgetTester tester) {
  final hosts = find.byWidgetPredicate((w) => w is ButtonStyleButton || w is RawChip || w is FloatingTabBar);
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

/// Từ bị bẻ làm hai dòng (vd. "Car / b"). Chỗ được ngắt: khoảng trắng, gạch nối, gạch chéo, dấu chấm, ký tự ngắt
/// không thấy được \u200B (đường dẫn dài ở Nguồn số liệu); riêng
/// đơn vị "km/h" không được ngắt.
List<String> _brokenWords(WidgetTester tester) {
  final broken = <String>[];
  for (final e in find.byType(RichText).evaluate()) {
    final paragraph = e.renderObject! as RenderParagraph;
    // Địa chỉ thư không có chỗ ngắt tự nhiên, được phép ngắt bất kỳ đâu.
    final text = paragraph.text.toPlainText().replaceAllMapped(RegExp(r'\S+@\S+'), (m) => ' ' * m[0]!.length);
    for (final word in RegExp(r'km⁠?/⁠?h|[^\s\-–—/.\u200B]{2,}').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
      if (boxes.length < 2) continue;
      final centers = [for (final b in boxes) (b.top + b.bottom) / 2];
      if (centers.reduce(math.max) - centers.reduce(math.min) > (boxes.first.bottom - boxes.first.top) / 2) {
        broken.add(word.group(0)!);
      }
    }
  }
  return broken;
}

/// Chữ trên thanh tiêu đề không đủ chỗ (bị cắt "…" hay xuống dòng).
List<String> _cutTitles(WidgetTester tester) => [
  for (final e in find.descendant(of: find.byType(AppBar), matching: find.byType(RichText)).evaluate())
    if (e.renderObject case final RenderParagraph p
        when p.text.toPlainText().runes.length > 1 && p.getMaxIntrinsicWidth(double.infinity) > p.size.width + 0.5)
      p.text.toPlainText(),
];

/// Kiểm màn đang hiện; thêm lỗi vào [problems].
Future<void> _check(
  WidgetTester tester,
  String screen,
  List<String> problems, {
  required double textScale,
  required bool a11y,
}) async {
  final error = tester.takeException();
  if (error != null) problems.add('$screen: $error');
  final broken = _brokenWords(tester);
  if (broken.isNotEmpty) problems.add('$screen: bẻ giữa từ ${broken.join(' | ')}');
  if (textScale <= 1) {
    final cut = _cutTitles(tester);
    if (cut.isNotEmpty) problems.add('$screen: tiêu đề bị cắt ${cut.join(' | ')}');
  }
  if (textScale >= 2) {
    final wrapped = _wrappedLabels(tester);
    if (wrapped.isNotEmpty) problems.add('$screen: nhãn xuống dòng ${wrapped.join(' | ')}');
  }
  final filled = _filledButtons(tester);
  if (filled.length > 1) problems.add('$screen: ${filled.length} nút Filled (${filled.join(' | ')})');
  final saves = find.descendant(of: find.byWidgetPredicate((w) => w is ButtonStyleButton), matching: find.text('Lưu'));
  if (saves.evaluate().length > 1) problems.add('$screen: ${saves.evaluate().length} nút "Lưu"');
  if (a11y) {
    final handle = tester.ensureSemantics();
    for (final g in [A11yGuideline.tapTarget, A11yGuideline.labeledTapTarget]) {
      final result = await g.guideline.evaluate(tester);
      if (!result.passed) problems.add('$screen: ${g.name}: ${result.reason}');
    }
    handle.dispose();
  }
}

/// Vùng chữ thật (không tính phần ô trống của đoạn căn phải) theo tọa độ màn.
Rect _inkRect(RenderParagraph p) {
  final boxes = p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length));
  return boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b)).shift(p.localToGlobal(Offset.zero));
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('máy thấp 360 × 640 dp, chữ 100%: bảng Ghi mở nửa màn vẫn thấy đủ bốn thẻ', (tester) async {
    // Trên máy: cửa sổ cao 592 dp (640 trừ thanh điều hướng), thanh trạng thái 24 dp.
    usePhoneViewport(tester, size: const Size(360, 592));
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPadding);
    final seeded = await _seeded();
    await pumpWholeWellApp(tester, seeded.state);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    final workout = find.text('Buổi tập');
    final scrollable = find.ancestor(of: workout, matching: find.byType(Scrollable)).first;
    expect(tester.state<ScrollableState>(scrollable).position.maxScrollExtent, 0, reason: 'không phải cuộn');
    for (final label in ['Món ăn', 'Bổ sung', 'Nước', 'Buổi tập']) {
      final card = find.ancestor(of: find.text(label), matching: find.byType(AppCard)).first;
      expect(tester.getRect(card).bottom, lessThanOrEqualTo(592), reason: label);
      // Ô biểu tượng 32 và đệm 12 trên dưới, tên cùng hàng (thiết kế dai-tu-giao-dien, K4).
      expect(tester.getSize(card).height, 56, reason: label);
    }
  });

  testWidgets('360 dp, chữ 100%: bảng đạm, béo, carb mỗi nhóm một dòng, các cột cách nhau', (tester) async {
    usePhoneViewport(tester);
    final seeded = await _seeded();
    await pumpWholeWellApp(tester, seeded.state);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(Table), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();

    final cells = [
      for (final e in find.descendant(of: find.byType(Table), matching: find.byType(RichText)).evaluate())
        if ((e.renderObject! as RenderParagraph).text.toPlainText() case final text when text.runes.length > 1)
          (text: text, paragraph: e.renderObject! as RenderParagraph),
    ];
    // Trạng thái chỉ còn biểu tượng (chủ dự án 10/12/2026), không còn ô chữ "Trong khoảng", "Cao hơn", "Thấp hơn".
    expect(cells.map((c) => c.text), containsAll(['Đạm', 'Béo', 'Carb', 'Khuyến nghị']));
    expect(cells.map((c) => c.text), isNot(anyOf(contains('Trong khoảng'), contains('Cao hơn'), contains('Thấp hơn'))));
    final problems = <String>[];
    for (final c in cells.where((c) => c.text != 'Khuyến nghị')) {
      final length = c.text.length;
      final tops = c.paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: length));
      if ({for (final b in tops) b.top.round()}.length > 1) problems.add('xuống dòng: ${c.text}');
    }
    for (final a in cells) {
      for (final b in cells) {
        final ra = _inkRect(a.paragraph);
        final rb = _inkRect(b.paragraph);
        final sameRow = (ra.center.dy - rb.center.dy).abs() < 4;
        if (sameRow && ra.left < rb.left && rb.left - ra.right < AppSpacing.xs) {
          problems.add('dính: ${a.text} | ${b.text}');
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  for (final textScale in const [1.0, 1.3, 2.0]) {
    for (final brightness in Brightness.values) {
      // Cao 592 dp (máy thấp 360 × 640 trừ thanh điều hướng) và 800 dp bắt tràn ở khung thật; 2400 dp dựng cả phần
      // dưới của danh sách.
      for (final height in const [592.0, 800.0, 2400.0]) {
        testWidgets('360×${height.toInt()}, chữ ${(textScale * 100).round()}%, ${brightness.name}: các màn', (
          tester,
        ) async {
          usePhoneViewport(tester, size: Size(360, height));
          tester.view.padding = const FakeViewPadding(top: 24);
          addTearDown(tester.view.resetPadding);
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
          final problems = <String>[];
          // Hướng dẫn trợ năng kiểm ở khung thật, chữ 100%.
          final a11y = textScale <= 1 && height <= 800;
          Future<void> check(String screen) => _check(tester, screen, problems, textScale: textScale, a11y: a11y);

          for (final drive in const [false, true]) {
            final seeded = await _seeded(drive: drive);
            await pumpWholeWellApp(tester, seeded.state, textScale: textScale);
            await tester.pumpAndSettle();
            final router = GoRouter.of(tester.element(find.byType(FloatingTabBar)));

            if (!drive) {
              for (final tab in _tabs) {
                await tester.tap(tabItem(tab));
                await tester.pumpAndSettle();
                await check('tab $tab');
              }
            }
            final routes = drive ? [AppRoutes.backup, AppRoutes.backupDriveCreate] : _routes(seeded.product.id);
            for (final route in routes) {
              router.go(AppRoutes.home);
              await tester.pumpAndSettle();
              unawaited(router.push(route));
              await tester.pumpAndSettle();
              if (route == AppRoutes.unmarkedDoses) {
                // Kiểm màn có dòng chứ không phải trạng thái trống.
                expect(find.text('Đã uống', skipOffstage: false), findsWidgets);
              }
              await check(drive ? '$route (Drive)' : route);
            }
            if (!drive) {
              router.go(AppRoutes.home);
              await tester.pumpAndSettle();
              unawaited(router.push(AppRoutes.logSupplement, extra: seeded.backfill));
              await tester.pumpAndSettle();
              expect(find.text('Tính lần này là', skipOffstage: false), findsOneWidget);
              await check('${AppRoutes.logSupplement} (ghi bù theo lịch)');
              for (final MapEntry(:key, :value) in _pushed().entries) {
                await tester.pumpWidget(
                  wrapApp(seeded.state, value(seeded), brightness: brightness, textScale: textScale),
                );
                await tester.pumpAndSettle();
                await check(key);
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
