// Bố cục thẻ lần uống kế tiếp (docs/specs/next-dose-card.md).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Lịch vitamin C lúc giờ hiện tại (đang trong khung uống).
Future<void> _scheduleNow(AppBootstrap state) {
  final now = clock.now();
  return _scheduleAt(state, now.hour * 60 + now.minute);
}

/// Lịch của sản phẩm [name] (vitamin C) lúc [timeOfDay] (phút trong ngày).
Future<void> _scheduleAt(AppBootstrap state, int timeOfDay, {String name = 'Vitamin C 500'}) async {
  final id = await state.createProductWithIngredientsAndBox(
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
  await state.addSchedule(id, timeOfDay, 1, validFrom: dayKey(state.day));
}

Finder _badgeOf(DuotoneIconData icon) => find.byWidgetPredicate((w) => w is IconBadge && w.icon == icon);

/// Nút ✕ "Ẩn tới giờ uống" của thẻ khi chưa tới giờ.
Finder get _hide => find.widgetWithIcon(IconButton, AppIcons.close);

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  // Bố cục chọn theo bề rộng chữ: đo bằng phông thật của app.
  setUpAll(loadAppFonts);

  testWidgets(
    'ô biểu tượng như thẻ Nước; tiêu đề, tên sản phẩm thẳng lề; nút rộng cả thẻ; không còn "Xem tất cả"; chạm '
    'hàng đầu mở Lần uống hôm nay',
    (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleNow(state);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(tester.getSize(_badgeOf(AppDuotone.supplement)), tester.getSize(_badgeOf(AppDuotone.water)));
      expect(tester.getTopLeft(_badgeOf(AppDuotone.supplement)).dx, tester.getTopLeft(_badgeOf(AppDuotone.water)).dx);
      final title = find.textContaining('Lần uống ');
      final name = find.text('Vitamin C 500');
      final button = find.widgetWithText(FilledButton, 'Đã uống');
      expect(tester.getTopLeft(name).dx, tester.getTopLeft(title).dx);
      final card = cardOf(button);
      expect(tester.getTopLeft(button).dx, tester.getTopLeft(card).dx + 12, reason: 'nút rộng cả thẻ, đệm thẻ 12');
      expect(tester.getTopRight(button).dx, tester.getTopRight(card).dx - 12);
      expect(tester.getTopLeft(title).dx, tester.getTopLeft(find.text('Nước uống')).dx, reason: 'cùng lề với thẻ Nước');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(AppSize.button));
      expect(find.textContaining('Xem tất cả'), findsNothing);

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('chỉ còn lịch không giờ chưa uống: thẻ "Lần uống trong ngày", chạm mở Lần uống hôm nay (đợt 3)', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    final id = await state.createProductWithIngredientsAndBox(
      name: 'Creatine',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: 30,
    );
    await state.journal.addSchedule(id, 0, 1, validFrom: dayKey(state.day), anytime: true, remind: false);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(find.text('Lần uống trong ngày'), findsOneWidget);
    expect(find.text('1 sản phẩm chưa uống'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đã uống'), findsNothing);
    expect(find.text('Uống sớm?'), findsNothing);

    await tester.tap(find.text('Lần uống trong ngày'));
    await tester.pumpAndSettle();
    expect(find.byType(TodayDosesScreen), findsOneWidget);
    // Nhóm "Trong ngày" ở đầu danh sách, lúc nào cũng đánh dấu được.
    expect(find.text('Trong ngày'), findsOneWidget);
    expect(find.text('Creatine · 1 viên'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, hasLength(1));
  });

  testWidgets('Đã uống ghi lần uống; hết lần uống thì thẻ "Lần uống hôm nay" cùng bố cục', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _scheduleNow(state);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, hasLength(1));

    expect(find.text('Đã hoàn tất các lần uống theo lịch hôm nay.'), findsOneWidget);
    expect(tester.getSize(_badgeOf(AppDuotone.checkCircle)), tester.getSize(_badgeOf(AppDuotone.water)));
    expect(tester.getTopLeft(find.text('Lần uống hôm nay')).dx, tester.getTopLeft(find.text('Nước uống')).dx);
    expect(tester.takeException(), isNull);
  });

  // Đặc tả ux-thao-tac-2026-12-18, mục 7.
  testWidgets('quá giờ: "Đánh dấu" hỏi giờ ngay trên thẻ rồi ghi, không mở Lần uống hôm nay; Huỷ thì không ghi', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 5, 15)), () async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 11 * 60);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final mark = find.widgetWithText(OutlinedButton, 'Đánh dấu');
      expect(mark, findsOneWidget);

      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsNothing);
      await tester.tap(find.text('Huỷ'));
      await tester.pumpAndSettle();
      expect((await state.dayData()).doses, isEmpty);

      await tester.tap(mark);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final doses = (await state.dayData()).doses;
      expect(doses, hasLength(1));
      expect((doses.single.at.hour, doses.single.at.minute), (15, 0));
      expect(find.byType(TodayDosesScreen), findsNothing);
      expect(find.text('Đã hoàn tất các lần uống theo lịch hôm nay.'), findsOneWidget);
    });
  });

  testWidgets('2 sản phẩm quá giờ cùng giờ: nút ghi "Đánh dấu cả 2"; chọn giờ thì ghi cả 2', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 5, 15)), () async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 11 * 60);
      await _scheduleAt(state, 11 * 60, name: 'Kẽm 15');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final markAll = find.widgetWithText(OutlinedButton, 'Đánh dấu cả 2');
      expect(markAll, findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Đánh dấu'), findsNothing);

      await tester.tap(markAll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final doses = (await state.dayData()).doses;
      expect(doses, hasLength(2));
      for (final d in doses) {
        expect((d.at.hour, d.at.minute), (15, 0));
      }
      expect(find.text('Đã hoàn tất các lần uống theo lịch hôm nay.'), findsOneWidget);
    });
  });

  // Rà soát code và luồng 18/12/2026, mục 7.
  testWidgets(
    '"Đánh dấu cả 2": trong lúc chọn giờ, một lần được ghi ở nơi khác; OK thì chỉ ghi lần còn lại, không báo lỗi',
    (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 12, 5, 15)), () async {
        final state = await _state(pack);
        addTearDown(state.dispose);
        await _scheduleAt(state, 11 * 60);
        await _scheduleAt(state, 11 * 60, name: 'Kẽm 15');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Đánh dấu cả 2'));
        await tester.pumpAndSettle();

        // Ghi một lần từ nơi khác (như nút trên thông báo) trong lúc bộ chọn giờ còn mở.
        final first = (await state.journal.schedulesOn('2026-12-05')).first;
        await state.supplementDoseRepository.recordScheduledDose(
          schedule: first,
          scheduleDay: '2026-12-05',
          at: DateTime(2026, 12, 5, 14, 50),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(2), reason: 'lần đã ghi giữ một bản, lần còn lại được ghi');
        expect(find.text('Chưa lưu được'), findsNothing);
        expect(find.text('Đã hoàn tất các lần uống theo lịch hôm nay.'), findsOneWidget);
      });
    },
  );

  testWidgets('quá giờ, 2 sản phẩm, rộng 360 dp, cỡ chữ 200%: nút "Đánh dấu cả 2" không bị cắt', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 5, 15)), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 11 * 60);
      await _scheduleAt(state, 11 * 60, name: 'Kẽm 15');
      await pumpWholeWellApp(tester, state, textScale: 2);
      await tester.pumpAndSettle();
      final button = find.widgetWithText(OutlinedButton, 'Đánh dấu cả 2');
      expect(button, findsOneWidget);
      final text = find.descendant(of: button, matching: find.text('Đánh dấu cả 2'));
      expect(tester.getRect(text).height, lessThan(48), reason: 'chữ nằm gọn một dòng, không xuống dòng hay cắt');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('rộng 360 dp, cỡ chữ 200%: không tràn', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _scheduleNow(state);
    await pumpWholeWellApp(tester, state, textScale: 2);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sớm hơn 1 giờ thì chưa có thẻ; từ 1 giờ trước thẻ tự hiện với "Uống sớm?"; đúng giờ tự hiện "Đã uống"', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 29, 10, 21);
    await withClock(Clock(() => now), () async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 12 * 60);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      // Chủ dự án yêu cầu 07/12/2026: thẻ chỉ hiện từ 1 giờ trước giờ uống, không chừa chỗ.
      expect(find.text('Lần uống 12:00'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsNothing);
      expect(find.text('Uống sớm?'), findsNothing);
      expect(_hide, findsNothing);

      now = DateTime(2026, 11, 29, 11);
      await tester.pump(const Duration(minutes: 39));
      await tester.pumpAndSettle();
      final card = cardOf(find.text('Lần uống 12:00'));
      expect(find.descendant(of: card, matching: find.widgetWithText(OutlinedButton, 'Uống sớm?')), findsOneWidget);
      expect(find.descendant(of: card, matching: _hide), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsNothing);

      now = DateTime(2026, 11, 29, 12);
      await tester.pump(const Duration(minutes: 60));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
      expect(find.text('Uống sớm?'), findsNothing);
      expect(_hide, findsNothing, reason: 'tới giờ thì không ẩn được nữa');
      expect((await state.dayData()).doses, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('chưa tới giờ, đủ rộng: thẻ một dòng, "Uống sớm?" rồi ✕ ở đuôi', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 18, 30)), () async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 19 * 60 + 15);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final button = find.widgetWithText(OutlinedButton, 'Uống sớm?');
      final card = cardOf(button);
      expect(tester.getSize(card).height, 56, reason: 'một dòng danh sách hai hàng, không chừa hàng riêng cho nút');
      expect(tester.getCenter(button).dy, moreOrLessEquals(tester.getCenter(card).dy, epsilon: 1));
      expect(tester.getRect(button).right, lessThanOrEqualTo(tester.getRect(_hide).left));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('chưa tới giờ, 360 dp: "Uống sớm?" rồi ✕ cùng hàng với tên; cả hàng mở Lần uống hôm nay, nút ghi ngay', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 18, 30)), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 19 * 60 + 15);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final title = find.text('Lần uống 19:15');
      // Nút viền: nút chữ trên thẻ tô trông như chữ thường (ui-dong-bo, "Nhận ra chỗ bấm được").
      final button = find.widgetWithText(OutlinedButton, 'Uống sớm?');
      final card = cardOf(title);
      expect(find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
      expect(tester.getCenter(button).dy, moreOrLessEquals(tester.getCenter(card).dy, epsilon: 1));
      expect(tester.getRect(button).left, greaterThan(tester.getRect(title).right));
      expect(tester.getRect(button).right, lessThanOrEqualTo(tester.getRect(_hide).left));
      expect(tester.getSize(_hide), const Size.square(AppSize.iconButton));
      expect(
        tester.getRect(find.byIcon(AppIcons.close)).center.dx,
        moreOrLessEquals(tester.getRect(card).right - 12 - AppSize.chevron / 2, epsilon: 0.5),
        reason: 'biểu tượng ✕ thẳng cột mũi tên của thẻ khác',
      );

      final handle = tester.ensureSemantics();
      await tester.pump();
      final spoken = [for (final n in tester.semantics.simulatedAccessibilityTraversal()) n.label];
      expect(spoken.where((l) => l.contains('Xem tất cả lần uống hôm nay')), [
        startsWith('Lần uống 19:15, Vitamin C 500.'),
      ], reason: '$spoken');
      expect(spoken.where((l) => l == 'Uống sớm?'), hasLength(1), reason: '$spoken');
      handle.dispose();

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      // "Uống sớm?" ghi ngay lần theo lịch, không mở màn (chủ dự án chọn 08/12/2026).
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsNothing);
      expect((await state.dayData()).doses, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('chưa tới giờ, tên dài không vừa hai dòng cạnh nút: nút xuống dưới, thẳng lề chữ; ✕ vẫn ở góc', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 18, 30)), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      const name = 'Kẽm gluconate 15 mg viên nén bao phim hương cam';
      await _scheduleAt(state, 19 * 60 + 15, name: name);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final button = find.widgetWithText(OutlinedButton, 'Uống sớm?');
      expect(tester.getTopLeft(button).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.text(name)).dy));
      expect(
        tester.getTopLeft(button).dx,
        moreOrLessEquals(tester.getTopLeft(find.text('Lần uống 19:15')).dx, epsilon: 1),
      );
      final card = cardOf(find.text(name));
      expect(find.descendant(of: card, matching: _hide), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('✕ ẩn thẻ của lần đó, không chừa chỗ; "Hoàn tác" đưa lại; tới giờ thẻ tự hiện với "Đã uống"', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 29, 18, 30);
    await withClock(Clock(() => now), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 19 * 60 + 15);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final title = find.text('Lần uống 19:15');
      final water = cardOf(find.text('Nước uống'));
      final waterTop = tester.getTopLeft(water).dy;
      final cardHeight = tester.getSize(cardOf(title)).height;

      expect(find.byTooltip('Ẩn tới giờ uống'), findsOneWidget);
      await tester.tap(_hide);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(
        tester.getTopLeft(water).dy,
        waterTop - cardHeight - AppSpacing.md,
        reason: 'các thẻ dưới lên đúng chỗ, không chừa lề',
      );
      expect(find.text('Đã ẩn thẻ tới 19:15'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(tester.getTopLeft(water).dy, waterTop);

      await tester.tap(_hide);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      now = DateTime(2026, 11, 29, 19, 15);
      await tester.pump(const Duration(minutes: 45));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
      expect(_hide, findsNothing);
      expect((await state.dayData()).doses, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('tắt "Lần uống sắp tới" ở Tôi → Hiển thị: thẻ chỉ hiện từ đúng giờ uống', (tester) async {
    var now = DateTime(2026, 11, 29, 18, 30);
    await withClock(Clock(() => now), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 19 * 60 + 15);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final title = find.text('Lần uống 19:15');
      expect(title, findsOneWidget);

      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hiển thị'));
      await tester.pumpAndSettle();
      expect(find.text('Thẻ ở màn Hôm nay'), findsOneWidget);
      await tester.tap(find.text('Lần uống sắp tới'));
      await tester.pumpAndSettle();
      await pageBack(tester);
      await tester.pumpAndSettle();
      await tester.tap(tabItem('Hôm nay'));
      await tester.pumpAndSettle();
      expect(title, findsNothing);

      now = DateTime(2026, 11, 29, 19, 15);
      await tester.pump(const Duration(minutes: 45));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('chưa tới giờ, chữ 200%: nút xuống dưới, thẳng lề chữ', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 18, 30)), () async {
      usePhoneViewport(tester);
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _scheduleAt(state, 19 * 60 + 15);
      await pumpWholeWellApp(tester, state, textScale: 2);
      await tester.pumpAndSettle();

      final title = find.text('Lần uống 19:15');
      final button = find.widgetWithText(OutlinedButton, 'Uống sớm?');
      expect(tester.getTopLeft(button).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.text('Vitamin C 500')).dy));
      expect(tester.getTopLeft(button).dx, moreOrLessEquals(tester.getTopLeft(title).dx, epsilon: 1));
      expect(tester.takeException(), isNull);
    });
  });
}
