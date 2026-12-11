// Nhật ký xếp theo giờ, và sửa chữ khẩu phần thừa số (docs/specs/diary-sort.md).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/portion_label.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/diary/widgets/diary_day_screen.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

DateTime _at(AppBootstrap s, int h, int m) => DateTime(s.day.year, s.day.month, s.day.day, h, m);

Future<void> _food(AppBootstrap s, String name, DateTime at, Meal meal, String unit) => s.journal.addFood(
  FoodEntryInput(
    at: at,
    meal: meal,
    name: name,
    portionUnit: unit,
    portionQty: 1,
    addedSugarKnown: true,
    packVersion: s.pack.version,
    lines: const [
      IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 100}),
    ],
  ),
);

/// Món 07:00 và 12:00, bổ sung 07:30, nước 08:05, buổi tập 17:00.
Future<void> _seed(AppBootstrap s) async {
  await _food(s, 'Rau luộc', _at(s, 7, 0), Meal.breakfast, '1 (cup)');
  await _food(s, 'Phở bò', _at(s, 12, 0), Meal.lunch, 'Tô');
  await s.journal.recordDose(
    DoseInput(
      at: _at(s, 7, 30),
      name: 'Viên kẽm',
      kind: DoseKind.oneOff,
      servings: 1,
      packVersion: s.pack.version,
      lines: const [
        IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 10}),
      ],
    ),
  );
  await s.journal.addWater(_at(s, 8, 5), 250);
  await s.journal.addWorkout(_at(s, 17, 0), const WorkoutEntry(activityCode: '17190', minutes: 30));
}

Finder get _sortButton => find.byIcon(AppIcons.sort);

Future<void> _openDiary(WidgetTester tester) async {
  await openDiaryDay(tester);
  await tester.pumpAndSettle();
}

/// Chạm nút xếp: đổi qua lại Theo bữa / Theo giờ, không menu.
Future<void> _toggleSort(WidgetTester tester) async {
  await tester.tap(_sortButton);
  await tester.pumpAndSettle();
}

List<String> _rowTitles(WidgetTester tester, List<String> titles) {
  final found = [for (final t in titles) (t, tester.getTopLeft(find.text(t)).dy)]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final f in found) f.$1];
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('B. chữ khẩu phần', () {
    test('tên khẩu phần bắt đầu bằng số thì có dấu ×; một phần thì chỉ ghi tên', () {
      expect(portionLabel('1', '1 cỡ lớn (50 g)'), '1 cỡ lớn (50 g)');
      expect(portionLabel('1', ' 5 tomatoes'), '5 tomatoes');
      expect(portionLabel('2', '1 cốc (240 g)'), '2 × 1 cốc (240 g)');
      expect(portionLabel('0,5', '2 tablespoon'), '0,5 × 2 tablespoon');
      expect(portionLabel('1', 'Tô'), '1 Tô');
      expect(portionLabel('150', 'Gram'), '150 Gram');
    });

    testWidgets('Nhật ký: theo bữa ghi "1 (cup)", không "1 × 1 (cup)"; theo giờ thêm bữa (rà soát UX 04/12, mục 24)', (
      tester,
    ) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      expect(find.text('1 (cup)'), findsOneWidget);
      expect(find.text('1 Tô'), findsOneWidget);
      expect(find.textContaining('· bữa'), findsNothing, reason: 'đã có tiêu đề bữa');
      await _toggleSort(tester);
      expect(find.text('1 (cup) · bữa sáng'), findsOneWidget);
      expect(find.text('1 Tô · bữa trưa'), findsOneWidget);
      expect(find.text('Nước uống'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('A. xếp theo giờ', () {
    testWidgets('chip một hàng, nút sắp xếp 36 dp; Theo giờ xếp đúng thứ tự, không tiêu đề nhóm; nhớ lựa chọn', (
      tester,
    ) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);

      // Mọi chip cùng một hàng.
      final chipYs = {for (final e in find.byType(PillChip).evaluate()) tester.getCenter(find.byWidget(e.widget)).dy};
      expect(chipYs, hasLength(1));
      final btn = tester.getSize(find.ancestor(of: _sortButton, matching: find.byType(IconButton)));
      expect(btn.width, AppSize.iconButton);
      expect(find.text('Bữa sáng'), findsOneWidget, reason: 'mặc định theo bữa');

      expect(find.byTooltip('Đang xếp theo bữa. Chạm để xếp theo giờ'), findsOneWidget);
      await _toggleSort(tester);
      expect(find.byType(BottomSheet), findsNothing, reason: 'không bảng, không menu');
      expect(find.byType(PopupMenuItem<bool>), findsNothing);
      expect(find.byTooltip('Đang xếp theo giờ. Chạm để xếp theo bữa'), findsOneWidget);
      expect(find.text('Bữa sáng'), findsNothing);
      expect(find.text('Buổi tập'), findsOneWidget, reason: 'chỉ còn chip Buổi tập, không tiêu đề nhóm');
      // Mới nhất ở trên (chủ dự án yêu cầu 10/12/2026).
      expect(_rowTitles(tester, ['Rau luộc', 'Viên kẽm', '250 ml', 'Phở bò']), [
        'Phở bò',
        '250 ml',
        'Viên kẽm',
        'Rau luộc',
      ]);
      final toggle = tester.widget<IconButton>(find.ancestor(of: _sortButton, matching: find.byType(IconButton)));
      expect(toggle.isSelected, isTrue);
      expect(await state.journal.getUiState('diary_sort'), 'time');

      // Lọc Món ăn + Theo giờ: chỉ món, không chia bữa.
      await tester.tap(find.widgetWithText(PillChip, 'Món ăn'));
      await tester.pumpAndSettle();
      expect(find.text('Rau luộc'), findsOneWidget);
      expect(find.text('Phở bò'), findsOneWidget);
      expect(find.text('Viên kẽm'), findsNothing);
      expect(find.text('Bữa trưa'), findsNothing);

      // Dựng lại app (đóng hẳn rồi mở, như mở lại app): vẫn theo giờ.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      expect(find.text('Bữa sáng'), findsNothing);

      await _toggleSort(tester);
      expect(find.text('Bữa sáng'), findsOneWidget);
      expect(await state.journal.getUiState('diary_sort'), 'meal');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Theo bữa: trong từng nhóm, mục mới nhất ở trên (chủ dự án yêu cầu 10/12/2026)', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await _food(state, 'Bánh mì', _at(state, 7, 40), Meal.breakfast, 'ổ');
      await state.journal.addWater(_at(state, 10, 0), 150);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      expect(find.text('Bữa sáng'), findsOneWidget, reason: 'mặc định theo bữa');
      expect(_rowTitles(tester, ['Rau luộc', 'Bánh mì']), ['Bánh mì', 'Rau luộc']);
      await tester.scrollUntilVisible(
        find.text('250 ml'),
        100,
        scrollable: find.descendant(of: find.byType(DiaryScreen), matching: find.byType(Scrollable)).first,
      );
      expect(_rowTitles(tester, ['250 ml', '150 ml']), ['150 ml', '250 ml']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Theo bữa: bữa có món ghi gần nhất ở trên, kể cả bữa phụ (chủ dự án chọn 11/12/2026)', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 3000));
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await _food(state, 'Sữa chua', _at(state, 15, 30), Meal.snack, 'hộp');
      // Món của bữa sáng ghi muộn hơn bữa trưa: bữa sáng lên trên bữa trưa.
      await _food(state, 'Bánh bao', _at(state, 13, 0), Meal.breakfast, 'cái');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      expect(_rowTitles(tester, ['Bữa sáng', 'Bữa trưa', 'Bữa phụ']), ['Bữa phụ', 'Bữa sáng', 'Bữa trưa']);
      expect(_rowTitles(tester, ['Bánh bao', 'Rau luộc']), ['Bánh bao', 'Rau luộc']);
      // Các nhóm khác vẫn dưới phần món ăn.
      expect(_rowTitles(tester, ['Bữa trưa', 'Viên kẽm']), ['Bữa trưa', 'Viên kẽm']);
      expect(tester.takeException(), isNull);
    });

    test('tiêu đề Nhật ký: hôm nay, hôm qua, thứ trong tuần, năm khác (chủ dự án yêu cầu 10/12/2026)', () {
      final l10n = lookupAppLocalizations(const Locale('vi'));
      // 10/12/2026 là thứ năm.
      final now = DateTime(2026, 12, 10, 9);
      expect(diaryDayTitle(l10n, DateTime(2026, 12, 10), now), 'Nhật ký, hôm nay 10/12');
      expect(diaryDayTitle(l10n, DateTime(2026, 12, 9), now), 'Nhật ký, hôm qua 9/12');
      expect(diaryDayTitle(l10n, DateTime(2026, 12, 8), now), 'Nhật ký, thứ ba 8/12');
      expect(diaryDayTitle(l10n, DateTime(2026, 12, 6), now), 'Nhật ký, chủ nhật 6/12');
      expect(diaryDayTitle(l10n, DateTime(2026, 12, 31), DateTime(2027, 1, 1, 7)), 'Nhật ký, hôm qua 31/12');
      expect(diaryDayTitle(l10n, DateTime(2025, 12, 8), now), 'Nhật ký, 8/12/2025');
    });

    testWidgets('Theo giờ: chạm dòng mở màn sửa; vuốt xóa lần uống vẫn được', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      await _toggleSort(tester);

      await tester.drag(find.text('Viên kẽm'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Viên kẽm'), findsNothing);
      await tester.pump(const Duration(seconds: 4)); // thông báo Hoàn tác tự đóng; mục đã xóa từ lúc vuốt
      await tester.pumpAndSettle();
      expect((await state.dayData()).doses, isEmpty);

      await tester.tap(find.text('250 ml'));
      await tester.pumpAndSettle();
      expect(find.text('Phở bò'), findsNothing, reason: 'đã mở màn sửa nước');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Theo giờ, không có mục: câu trống', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      await _toggleSort(tester);
      expect(find.text('Chưa ghi gì trong ngày này.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rộng 360 dp, cỡ chữ 200%: không tràn', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _seed(state);
      await pumpWholeWellApp(tester, state, textScale: 2);
      await tester.pumpAndSettle();
      await _openDiary(tester);
      expect(tester.takeException(), isNull);
      await _toggleSort(tester);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('C. Hôm nay: chip lọc vi chất một hàng cuộn ngang (rộng 360 dp); chọn chip cuối vẫn được', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _seed(state);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final all = find.widgetWithText(PillChip, 'Tất cả');
    await tester.scrollUntilVisible(all, 300, scrollable: find.byType(Scrollable).first);
    final chips = find.ancestor(of: all, matching: find.byType(Row)).first;
    final ys = {
      for (final e in find.descendant(of: chips, matching: find.byType(PillChip)).evaluate())
        tester.getCenter(find.byWidget(e.widget)).dy,
    };
    expect(ys, hasLength(1));
    final last = find.widgetWithText(PillChip, 'Vượt giới hạn an toàn');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(tester.widget<PillChip>(last).selected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'D. Bổ sung, thẻ lịch uống: số lần đã uống và hai dòng xem trước giờ đã uống, giờ chưa uống kế tiếp (07/12/2026)',
    (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      for (final (name, mins) in [
        ('Vitamin C 500 viên sủi hương cam rất dài để thử cắt chữ', 420),
        ('Kẽm 15', 435),
        ('Magie 200', 450),
      ]) {
        final id = await state.createProductWithIngredientsAndBox(
          name: name,
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [
            IngredientDraft(
              nutrientId: 'vitC',
              form: 'unknown',
              amountPerServing: 100,
              unit: 'mg',
              labelAmount: 100,
              labelUnit: 'mg',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
          ],
          initialBoxRemaining: 30,
        );
        await state.addSchedule(id, mins, 1, validFrom: dayKey(state.day));
      }
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
      await tester.pumpAndSettle();

      // Thẻ lịch uống: một dòng "Hôm nay (đã uống 0/3)", rồi chỉ giờ chưa uống kế tiếp kèm tên (chưa uống gì nên không có
      // dòng đã uống); các giờ sau không liệt kê.
      expect(find.text('Hôm nay (đã uống 0/3)'), findsOneWidget);
      expect(find.textContaining('07:00 Vitamin C 500'), findsOneWidget);
      expect(find.textContaining('07:15'), findsNothing, reason: 'chỉ giờ kế tiếp');
      expect(find.textContaining('07:30'), findsNothing, reason: 'chỉ giờ kế tiếp');
      expect(tester.takeException(), isNull);
    },
  );
}
