// Chuông cảnh báo hôm nay (docs/specs/today-alerts-bell.md).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

const _caNotice = 'Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Lịch canxi carbonat 600 mg lúc 07:00: một lưu ý lịch ("không quá 500 mg mỗi lần").
Future<void> _addCalciumSchedule(AppBootstrap state) async {
  final caId = await state.createProductWithIngredientsAndBox(
    name: 'Canxi Carbonat 600',
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: const [
      IngredientDraft(
        nutrientId: 'calcium',
        form: 'calcium_carbonate',
        amountPerServing: 600,
        unit: 'mg',
        labelAmount: 1500,
        labelUnit: 'mg',
        isCompound: true,
        origin: IngredientOrigin.manual,
        confirmed: true,
      ),
    ],
    initialBoxRemaining: 20,
  );
  await state.addSchedule(caId, 420, 1, validFrom: dayKey(state.day));
}

Future<void> _dose(AppBootstrap state, String nutrient, double amount) => state.recordDose('Viên $nutrient', [
  IntakeLine(nutrientId: nutrient, source: IntakeSource.supplement, amounts: {nutrient: amount}),
]);

Finder get _bell => find.byIcon(AppIcons.reminder);
Finder get _badge => find.descendant(of: find.byType(AppBar), matching: find.byType(Badge));

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  // Bố cục bảng chọn theo bề rộng chữ: đo bằng phông thật của app.
  setUpAll(loadAppFonts);

  testWidgets('không có chất vượt và lưu ý: không có chuông; cụm ngày vẫn sát ô cuối chừa sẵn', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect(_bell, findsNothing);
    // Ô cuối 36 dp luôn chừa (chủ dự án 10/12/2026: cụm ngày sát ô cuối), cách mép phải 9 để biểu tượng 22 thẳng lề 16.
    final groupEnd = tester.getSize(find.byType(Scaffold).first).width - 9 - 36;
    expect(tester.getRect(find.byTooltip('Ngày sau')).right, closeTo(groupEnd, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('có 2 chất vượt và 1 lưu ý: huy hiệu 3 đỏ; bảng đủ hai phần, % vượt giảm dần; ngày cũ không chuông', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _addCalciumSchedule(state);
    await _dose(state, 'zinc', 80); // giới hạn 40 mg: vượt 100%
    await _dose(state, 'iron', 60); // giới hạn 45 mg: vượt 33%
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(_bell, findsOneWidget);
    final ww = tester.element(_bell).wwColors;
    final badge = tester.widget<Badge>(_badge);
    expect((badge.label! as Text).data, '3');
    expect(badge.backgroundColor, ww.scheme.error);

    await tester.tap(_bell);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Cảnh báo hôm nay')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Vượt giới hạn an toàn (2)')), findsOneWidget);
    final zinc = tester.getTopLeft(find.descendant(of: sheet, matching: find.text('Kẽm'))).dy;
    final iron = tester.getTopLeft(find.descendant(of: sheet, matching: find.text('Sắt'))).dy;
    expect(zinc, lessThan(iron), reason: '% vượt giảm dần');
    expect(find.descendant(of: sheet, matching: find.text('80\u00a0mg')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.textContaining('Giới hạn 40\u00a0mg')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Lưu ý lịch hôm nay (1)')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text(_caNotice)), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Canxi Carbonat 600 lúc 07:00')), findsOneWidget);

    // Chạm một chất: đóng bảng, mở Chi tiết chất.
    await tester.tap(find.descendant(of: sheet, matching: find.text('Sắt')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(NutrientDetailScreen), findsOneWidget);
    await pageBack(tester);
    await tester.pumpAndSettle();

    final bellCenter = tester.getCenter(find.ancestor(of: _bell, matching: find.byType(IconButton)));
    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expect(_bell, findsNothing, reason: 'ngày cũ');
    final back = find.byTooltip('Về hôm nay');
    expect(
      tester.getCenter(back),
      offsetMoreOrLessEquals(bellCenter, epsilon: 0.5),
      reason: 'nút » dùng đúng ô chuông',
    );
    final jump = tester.getSize(find.widgetWithIcon(IconButton, AppIcons.chevronDoubleRight));
    expect(jump, const Size.square(AppSize.iconButton), reason: 'vùng chạm bằng phần nhìn thấy');
    // › và » sát nhau theo phần nhìn thấy (chủ dự án 10/12/2026); » ở đúng ô chuông khi xem hôm nay.
    expect(tester.getRect(find.byTooltip('Ngày sau')).right, closeTo(tester.getRect(back).left, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('chỉ có lưu ý: huy hiệu hổ phách; "Đã hiểu" thì chuông còn, mất huy hiệu; thêm chất vượt thì đếm 1', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _addCalciumSchedule(state);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    final ww = tester.element(_bell).wwColors;
    expect(tester.widget<Badge>(_badge).backgroundColor, ww.warning);

    await tester.tap(find.text('Đã hiểu'));
    await tester.pumpAndSettle();
    expect(_bell, findsOneWidget, reason: 'chuông hiện cả khi đã hiểu (alerts-improve-1, mục D)');
    expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse, reason: 'lưu ý đã hiểu không tính vào huy hiệu');

    await _dose(state, 'zinc', 80);
    await tester.pumpAndSettle();
    expect(_bell, findsOneWidget);
    expect((tester.widget<Badge>(_badge).label! as Text).data, '1');

    await tester.tap(_bell);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text(_caNotice)),
      findsOneWidget,
      reason: 'bảng vẫn có lưu ý',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('bảng đang mở: ghi thêm lần uống làm chất mới vượt thì bảng có ngay; hết cảnh báo thì ghi câu trống', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _dose(state, 'zinc', 80);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.tap(_bell);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Vượt giới hạn an toàn (1)')), findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.textContaining('Lưu ý lịch hôm nay')),
      findsNothing,
      reason: 'không có lưu ý thì ẩn cả mục (rà soát UX 04/12, mục 25)',
    );

    await _dose(state, 'iron', 60);
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet, matching: find.text('Vượt giới hạn an toàn (2)')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Sắt')), findsOneWidget);

    // Xóa mọi lần uống: bảng ghi câu trống.
    await state.removeItem(0);
    await state.removeItem(0);
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet, matching: find.text('Không có chất nào vượt giới hạn an toàn.')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final textScale in const [1.0, 2.0]) {
    testWidgets(
      'bảng cảnh báo 360 dp, chữ ${(textScale * 100).round()}%: mỗi chất một thẻ lưu ý, mũi tên ở hàng tên, câu '
      'món ăn thẳng lề chữ',
      (tester) async {
        usePhoneViewport(tester);
        final state = await _state(pack);
        addTearDown(state.dispose);
        await _dose(state, 'iron', 108);
        await state.addItem(
          const IntakeItem(label: 'Sữa và phô mai', source: IntakeSource.food, nutrients: {'calcium': 2900}),
        );
        await pumpWholeWellApp(tester, state, textScale: textScale);
        await tester.pumpAndSettle();
        await tester.tap(_bell);
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));

        // Chất từ món ăn: biểu tượng mức và mũi tên ở hàng tên; câu về món ăn ở cuối thẻ, thẳng lề tên chất.
        await tester.ensureVisible(inSheet('Canxi'));
        await tester.pumpAndSettle();
        final card = find.ancestor(of: inSheet('Canxi'), matching: find.byType(NoticeCard));
        expect(tester.widget<NoticeCard>(card).tone, NoticeTone.error);
        final nameLine = tester.getCenter(inSheet('Canxi')).dy;
        for (final icon in [AppDuotone.warning.secondary, AppIcons.chevronRight]) {
          final at = tester.getCenter(find.descendant(of: card, matching: find.byIcon(icon))).dy;
          expect(at, moreOrLessEquals(nameLine, epsilon: 1), reason: '$icon');
        }
        final advice = find.descendant(of: sheet, matching: find.textContaining('Lượng này đến từ món ăn'));
        expect(tester.getTopLeft(advice).dx, tester.getTopLeft(inSheet('Canxi')).dx);
        // Một dòng giới hạn như mọi chỗ (đặc tả ul-card-unify).
        expect(inSheet('Giới hạn 2500\u00a0mg/ngày · vượt 400\u00a0mg (16%)'), findsOneWidget);

        // Tiêu đề mục thẳng lề chữ trong thẻ như ở các màn. Chữ 100%: tên và lượng cùng hàng, tiêu đề bảng không bị nút
        // "Đánh dấu đã đọc" ép thành hai dòng.
        expect(
          tester.getTopLeft(inSheet('Vượt giới hạn an toàn (2)')).dx,
          tester.getTopLeft(find.descendant(of: card, matching: find.byIcon(AppDuotone.warning.secondary))).dx,
        );
        if (textScale <= 1) {
          expect(
            tester.getCenter(inSheet('2900\u00a0mg')).dy,
            moreOrLessEquals(tester.getCenter(inSheet('Canxi')).dy, epsilon: 1),
          );
          expect(tester.getSize(inSheet('Cảnh báo hôm nay')).height, lessThan(36));
        }
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(advice);
        await tester.pumpAndSettle();
        await tester.tap(advice);
        await tester.pumpAndSettle();
        expect(find.byType(NutrientDetailScreen), findsOneWidget, reason: 'cả thẻ chạm được, kể cả phần chân');
      },
    );
  }

  testWidgets('cỡ chữ 200%: thanh trên cùng không tràn, chuông giữ nguyên cỡ', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _dose(state, 'zinc', 80);
    await pumpWholeWellApp(tester, state, textScale: 2);
    await tester.pumpAndSettle();
    final size = tester.getSize(find.ancestor(of: _bell, matching: find.byType(IconButton)));
    expect(size, const Size.square(AppSize.iconButton));
    expect(tester.takeException(), isNull);
  });
}
