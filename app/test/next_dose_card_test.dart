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

/// Lịch vitamin C lúc giờ hiện tại (đang trong khung uống).
Future<void> _scheduleNow(AppBootstrap state) async {
  final id = await state.createProductWithIngredientsAndBox(
    name: 'Vitamin C 500',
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
  final now = clock.now();
  await state.addSchedule(id, now.hour * 60 + now.minute, 1, validFrom: dayKey(state.day));
}

Finder _avatarOf(IconData icon) => find.ancestor(of: find.byIcon(icon), matching: find.byType(CircleAvatar));

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('icon 40 dp như thẻ Nước; tiêu đề, tên sản phẩm thẳng lề; nút rộng cả thẻ; không còn "Xem tất cả"; chạm '
      'hàng đầu mở Lần uống hôm nay', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _scheduleNow(state);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(tester.getSize(_avatarOf(Symbols.pill)), tester.getSize(_avatarOf(Symbols.water_drop)));
    expect(tester.getSize(_avatarOf(Symbols.pill)).width, 40);
    final title = find.textContaining('Lần uống ');
    final name = find.text('Vitamin C 500');
    final button = find.widgetWithText(FilledButton, 'Đã uống');
    expect(tester.getTopLeft(name).dx, tester.getTopLeft(title).dx);
    final card = find.ancestor(of: button, matching: find.byType(Card)).first;
    expect(tester.getTopLeft(button).dx, tester.getTopLeft(card).dx + 16, reason: 'nút rộng cả thẻ, lề 16');
    expect(tester.getTopRight(button).dx, tester.getTopRight(card).dx - 16);
    expect(tester.getTopLeft(title).dx, tester.getTopLeft(find.text('Nước uống')).dx, reason: 'cùng lề với thẻ Nước');
    expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
    expect(find.textContaining('Xem tất cả'), findsNothing);

    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byType(TodayDosesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    expect(tester.getSize(_avatarOf(Symbols.check_circle)).width, 40);
    expect(tester.getTopLeft(find.text('Lần uống hôm nay')).dx, tester.getTopLeft(find.text('Nước uống')).dx);
    expect(tester.takeException(), isNull);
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
}
