import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/today/widgets/warnings_box.dart';

import 'helpers/pump_app.dart';

/// Đợt sửa lỗi 2 (docs/specs/ui-fixes-batch-2.md), mục 2–5.
Future<AppBootstrap> _makeState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Finder get _fab => find.byType(FloatingActionButton);

/// Tên ngày "Hôm nay" ở lề trái thanh trên (rà mật độ 09/12/2026, D2): chỉ có khi đang xem hôm nay.
Finder get _todayTitle => find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay'));

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('mục 2–3: ngày cũ thì thẻ Nước không chạm được, nút nổi "Sửa" ở Hôm nay và Nhật ký', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    // Hôm nay: "Ghi" + dấu cộng; thẻ Nước chạm được nên có mũi tên (bố cục mẫu của thiết kế dai-tu-giao-dien), có hai nút
    // ghi nhanh.
    expect(find.byTooltip('Ghi'), findsOneWidget);
    expect(find.descendant(of: _fab, matching: find.byIcon(AppIcons.add)), findsOneWidget);
    final waterCard = cardOf(find.text('Chưa ghi'));
    expect(find.descendant(of: waterCard, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(
      tester.widgetList<InkWell>(find.descendant(of: waterCard, matching: find.byType(InkWell))).map((w) => w.onTap),
      contains(isNotNull),
    );
    expect(find.descendant(of: waterCard, matching: find.text('Khác…')), findsOneWidget);

    // Ngày cũ.
    await state.setDay(clock.now().subtract(const Duration(days: 2)));
    await tester.pumpAndSettle();
    final oldCard = cardOf(find.text('Chưa ghi'));
    expect(find.descendant(of: oldCard, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
    expect(
      find.descendant(of: oldCard, matching: find.text('Khác…')),
      findsNothing,
      reason: 'ngày cũ không ghi nhanh',
    );
    expect(
      tester.widgetList<InkWell>(find.descendant(of: oldCard, matching: find.byType(InkWell))).map((w) => w.onTap),
      everyElement(isNull),
    );
    await tester.tap(find.text('Chưa ghi'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WaterLogScreen), findsNothing);

    expect(find.byTooltip('Sửa'), findsOneWidget);
    expect(find.descendant(of: _fab, matching: find.byIcon(AppIcons.edit)), findsOneWidget);
    expect(find.byTooltip('Ghi'), findsNothing);

    // Nhật ký: cũng "Sửa"; bấm mở bảng Ghi của ngày đang xem.
    await openDiaryDay(tester);
    await tester.pumpAndSettle();
    expect(find.descendant(of: _fab, matching: find.text('Sửa')), findsOneWidget);
    await tester.tap(_fab);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ghi cho '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mục 4: nút » chỉ hiện khi xem ngày khác, bên phải ›, chạm về hôm nay (thay nhấn giữ ›, 05/12/2026)', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final back = find.byTooltip('Về hôm nay');
    expect(back, findsNothing);

    await state.setDay(clock.now().subtract(const Duration(days: 5)));
    await tester.pumpAndSettle();
    expect(_todayTitle, findsNothing);
    expect(tester.getCenter(back).dx, greaterThan(tester.getCenter(find.byTooltip('Ngày sau')).dx));

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(_todayTitle, findsOneWidget);
    expect(back, findsNothing);
    expect(find.byTooltip('Ghi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('mục 5: dòng đạm, béo, carb', () {
    Future<AppBootstrap> withFattyMeal() async {
      final state = await _makeState(pack);
      // Béo 40 g (360 kcal), đạm 10 g (40 kcal), carb 30 g (120 kcal): béo cao hơn, đạm và carb thấp hơn.
      await state.addItem(
        const IntakeItem(
          label: 'Món béo',
          source: IntakeSource.food,
          meal: MealSlot.lunch,
          nutrients: {'energyKcal': 520, 'protein': 10, 'fat': 40, 'carbohydrate': 30},
        ),
      );
      return state;
    }

    testWidgets('chia cột: khoảng, trạng thái có icon; không còn chú giải, ⓘ', (tester) async {
      final state = await withFattyMeal();
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await scrollToTodayEnergy(tester);

      expect(find.text('Khuyến nghị'), findsOneWidget);
      expect(find.text('10–35%'), findsOneWidget);
      expect(find.text('20–35%'), findsOneWidget);
      expect(find.text('45–65%'), findsOneWidget);
      // Trạng thái chỉ còn biểu tượng (chủ dự án 10/12/2026): ↑ béo; ↓ đạm, carb và chất xơ (chưa ăn xơ).
      expect(find.text('Cao hơn'), findsNothing);
      expect(find.text('Thấp hơn'), findsNothing);
      expect(find.byIcon(AppIcons.arrowUp), findsOneWidget);
      expect(find.byIcon(AppIcons.arrowDown), findsNWidgets(3), reason: 'đạm, carb và chất xơ (dòng cuối bảng)');
      expect(find.textContaining('khoảng 10'), findsNothing, reason: 'bỏ chữ cũ');
      expect(find.byIcon(AppIcons.info), findsNothing, reason: 'bỏ icon ⓘ');
      expect(find.byType(ShareSwatch), findsNWidgets(3), reason: 'mỗi dòng một ô màu; không còn hàng chú giải');

      // Ngoài khoảng không phải cảnh báo: mũi tên màu chữ phụ (quyết định 5 của thiết kế dai-tu-giao-dien).
      final secondary = tester.element(find.byType(MacroShareBar)).dsColors.textSecondary;
      expect(tester.widget<Icon>(find.byIcon(AppIcons.arrowUp)).color, secondary);
      expect(tester.widget<Icon>(find.byIcon(AppIcons.arrowDown).first).color, secondary);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chữ 200%: mỗi nhóm hai dòng, không tràn', (tester) async {
      final state = await withFattyMeal();
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state, textScale: 2.0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byType(MacroShareBar), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      expect(find.text('Khuyến nghị'), findsNothing, reason: 'chữ lớn không có hàng tiêu đề cột');
      expect(find.textContaining('Khuyến nghị 20–35%'), findsOneWidget);
      expect(find.byType(Table), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('khung cảnh báo có đường bổ sung: biểu tượng nằm giữa dòng tiêu đề (chữ x$scale)', (tester) async {
      final state = await _makeState(pack);
      addTearDown(state.dispose);
      await state.addItem(
        const IntakeItem(
          label: 'Trà sữa',
          source: IntakeSource.food,
          meal: MealSlot.lunch,
          nutrients: {'energyKcal': 300, 'protein': 5, 'fat': 8, 'carbohydrate': 50, 'addedSugar': 12.1},
        ),
      );
      await pumpWholeWellApp(tester, state, textScale: scale);
      await tester.pumpAndSettle();
      expect(find.byType(SugarOverRow), findsOneWidget);
      final text = find.text('Cảnh báo hôm nay (1)');
      await tester.scrollUntilVisible(text, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      final icon = find.byIcon(AppDuotone.warning.secondary);
      final iconCenter = tester.getRect(icon).center.dy;
      final style = tester.widget<Text>(text).style!;
      final scaler = MediaQuery.textScalerOf(tester.element(text));
      final lineHeight = scaler.scale(style.fontSize!) * style.height!;
      final lineTop = tester.getTopLeft(text).dy;
      expect((iconCenter - (lineTop + lineHeight / 2)).abs(), lessThan(0.75));
      expect(tester.takeException(), isNull);
    });
  }

  group('tab-return-today: rời Hôm nay rồi quay lại thì về hôm nay', () {
    Finder tab(String label) => find.descendant(of: find.byType(FloatingTabBar), matching: find.text(label));

    for (final other in ['Bổ sung', 'Tôi']) {
      testWidgets('qua $other rồi về Hôm nay', (tester) async {
        final state = await _makeState(pack);
        addTearDown(state.dispose);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await state.setDay(clock.now().subtract(const Duration(days: 2)));
        await tester.pumpAndSettle();

        // Hôm nay và Nhật ký ngày (màn con, today-diary-merge): giữ ngày.
        await openDiaryDay(tester);
        expect(state.isViewingToday, isFalse);
        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isFalse);

        // Sang Bổ sung hoặc Tôi: về hôm nay ngay, để màn mở từ đó không ghi vào ngày cũ.
        await tester.tap(tab(other));
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isTrue);
        await tester.tap(tab('Hôm nay'));
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isTrue);
        expect(_todayTitle, findsOneWidget);
        expect(find.byTooltip('Ghi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('ở tab Tôi, mở tab Hôm nay từ thông báo thì cũng về hôm nay', (tester) async {
      final state = await _makeState(pack);
      addTearDown(state.dispose);
      final requests = ValueNotifier(0);
      addTearDown(requests.dispose);
      await pumpApp(tester, state, testHomeScreen(state, ulAlertRequests: requests));
      await state.setDay(clock.now().subtract(const Duration(days: 2)));
      await tester.pumpAndSettle();
      await tester.tap(tab('Tôi'));
      await tester.pumpAndSettle();

      requests.value++;
      await tester.pumpAndSettle();
      expect(state.isViewingToday, isTrue);
      expect(_todayTitle, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
