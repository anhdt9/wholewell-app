// Ghi nhiều lần uống một lúc.
// (Tách từ `audit_ux_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

IngredientDraft _ing(String nutrient, double mg) => IngredientDraft(
  nutrientId: nutrient,
  form: 'unknown',
  amountPerServing: mg,
  unit: 'mg',
  labelAmount: mg,
  labelUnit: 'mg',
  origin: IngredientOrigin.manual,
  confirmed: true,
);

/// Sản phẩm [name] có lịch 08:00.
Future<void> _scheduled(AppBootstrap state, String name, IngredientDraft ing, {String? expiry}) async {
  final pid = await state.createProductWithIngredientsAndBox(
    name: name,
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: [ing],
    initialBoxRemaining: 10,
    initialBoxExpiryMonth: expiry,
  );
  await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  final at0810 = DateTime(2026, 12, 3, 8, 10);

  group('A. Ghi nhiều lần uống một lúc', () {
    testWidgets('"Đã uống cả 2": một thông báo "Đã ghi 2 lần uống", Hoàn tác gỡ cả hai', (tester) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Kẽm 15', _ing('zinc', 15));
        await _scheduled(state, 'Vitamin C', _ing('vitC', 100));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(2));
        final snack = find.byType(SnackBar);
        expect(snack, findsOneWidget);
        expect(find.descendant(of: snack, matching: find.text('Đã ghi 2 lần uống')), findsOneWidget);

        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);
      });
    });

    testWidgets('có sản phẩm chỉ còn hộp hết hạn: hỏi một lần trước khi ghi; đóng hộp thoại thì không ghi lần nào', (
      tester,
    ) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Kẽm 15', _ing('zinc', 15));
        await _scheduled(state, 'Vitamin C', _ing('vitC', 100), expiry: '2020-01');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
        expect((await state.dayData()).doses, isEmpty, reason: 'chưa ghi lần nào trước khi trả lời');
        await tester.tapAt(tester.getTopLeft(find.byType(Scaffold).first) + const Offset(5, 5));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Không trừ'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(2));
        expect(find.text('Trừ vào hộp đã hết hạn?'), findsNothing, reason: 'chỉ hỏi một lần');
      });
    });

    testWidgets('cả nhóm làm vượt giới hạn: một bảng cảnh báo, không có thông báo nhỏ; Hoàn tác lần ghi gỡ cả nhóm', (
      tester,
    ) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Magie A', _ing('magnesium', 200));
        await _scheduled(state, 'Magie B', _ing('magnesium', 200));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect((await state.dayData()).doses, hasLength(2));

        await tester.tap(find.text('Hoàn tác lần ghi'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);
      });
    });
  });
}
