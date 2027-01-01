// Tổng các chất theo lịch của người nhà (đặc tả tong-chat-theo-lich): mở từ thời gian biểu của họ, tách khỏi số của chủ
// máy, giới hạn theo người đó, người chưa so giới hạn, đóng màn khi người nhà bị xóa. Màn của chủ máy:
// `test/ui/common/schedule_totals_screen_test.dart`.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/schedule_totals_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 12, 20, 21);
const _today = '2026-12-20';

/// Chủ máy uống Canxi D3 (100 µg vitamin D mỗi viên) một viên mỗi ngày.
Future<({AppBootstrap app, int product})> _state() async {
  final app = testApp(repo: memoryJournalRepository());
  await app.start();
  await app.completeFirstConsent(ageYears: 30, caution: false);
  await app.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  final product = await app.createProductWithIngredientsAndBox(
    name: 'Canxi D3',
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: const [
      IngredientDraft(
        nutrientId: 'vitD',
        form: 'unknown',
        amountPerServing: 100,
        unit: 'ug',
        labelAmount: 100,
        labelUnit: 'ug',
        isCompound: false,
        origin: IngredientOrigin.manual,
        confirmed: true,
      ),
    ],
    initialBoxRemaining: 40,
  );
  await app.addSchedule(product, 480, 1, validFrom: _today);
  await app.journal.setHouseholdEnabled(true);
  return (app: app, product: product);
}

const _mom = HouseholdMemberInput(
  name: 'Mẹ',
  color: 1,
  profile: HouseholdMemberProfile(
    ageYears: 62,
    ageEnteredOn: _today,
    sex: Sex.female,
    caution: false,
    cautionAnsweredOn: _today,
  ),
);

GoRouter _router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(FloatingTabBar)));

void main() {
  testWidgets('mở từ thời gian biểu của Mẹ: số và giới hạn của Mẹ, không có Xem chi tiết; số của chủ máy riêng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final s = await _state();
      addTearDown(s.app.dispose);
      final mom = await s.app.journal.addHouseholdMember(_mom);
      await pumpWholeWellApp(tester, s.app);
      await tester.pumpAndSettle();
      final router = _router(tester);

      // Chưa có lịch: không có dòng.
      unawaited(router.push(AppRoutes.householdTimetableOf(mom)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tổng các chất theo lịch'), findsNothing);
      await s.app.journal.forMember(mom).addSchedule(s.product, 480, 1, validFrom: _today);
      await s.app.journal.forMember(mom).addSchedule(s.product, 1230, 2, validFrom: _today);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tổng các chất theo lịch (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Tổng các chất của Mẹ'), findsOneWidget);
      expect(find.text('12000 IU/ngày'), findsOneWidget, reason: 'hai giờ, 3 viên; không gồm viên của chủ máy');
      expect(find.text('Vượt'), findsOneWidget);
      expect(find.text('12000\u00a0IU'), findsNothing, reason: 'chưa mở chất');
      await tester.tap(find.text('Vitamin D'));
      await tester.pumpAndSettle();
      expect(find.text('12000\u00a0IU'), findsOneWidget);
      expect(find.text('Xem chi tiết'), findsNothing);
      await expectA11yGuidelines(tester);

      router.pop();
      router.pop();
      await tester.pumpAndSettle();
      unawaited(router.push(AppRoutes.scheduleTotals));
      await tester.pumpAndSettle();
      expect(find.text('4000 IU/ngày'), findsOneWidget, reason: 'lịch của Mẹ không vào số của chủ máy');
      expect(find.text('Vượt'), findsNothing);
    });
  });

  testWidgets('người nhà chưa so giới hạn: có tổng, có câu nói rõ, không có giới hạn; bị xóa thì màn đóng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final s = await _state();
      addTearDown(s.app.dispose);
      final na = await s.app.journal.addHouseholdMember(const HouseholdMemberInput(name: 'Bé Na', color: 2));
      await s.app.journal.forMember(na).addSchedule(s.product, 480, 3, validFrom: _today);
      await pumpWholeWellApp(tester, s.app);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.householdTotalsOf(na)));
      await tester.pumpAndSettle();

      expect(find.text('Tổng các chất của Bé Na'), findsOneWidget);
      expect(find.textContaining('Lịch này không so với giới hạn an toàn.'), findsOneWidget);
      expect(find.text('12000 IU/ngày'), findsOneWidget);
      await tester.tap(find.text('Vitamin D'));
      await tester.pumpAndSettle();
      expect(find.text('Canxi D3'), findsOneWidget);
      expect(find.textContaining(RegExp(r'Giới hạn \d'), findRichText: true), findsNothing);
      expect(find.text('Vượt'), findsNothing);

      await s.app.journal.deleteHouseholdMember(na);
      await tester.pumpAndSettle();
      expect(find.byType(ScheduleTotalsScreen), findsNothing);
    });
  });

  testWidgets('đường dẫn thiếu mã người nhà: về Kho dùng chung', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await _state();
      addTearDown(s.app.dispose);
      await pumpWholeWellApp(tester, s.app);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.householdTotals));
      await tester.pumpAndSettle();
      expect(find.byType(ScheduleTotalsScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
