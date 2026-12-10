// Icon buổi tập, đơn vị vitamin D (docs/specs/ui-batch-3.md, mục B và C). Mục A ở test/ui/supplements/scan_and_confirm_test.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/activity_icon.dart';
import 'package:wholewell/ui/core/nutrient_units.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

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

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('B. icon buổi tập', () {
    test('theo mã và nhóm mã; mã lạ dùng icon chung', () {
      expect(activityIcon('17190'), AppDuotone.walk);
      expect(activityIcon('17080'), AppDuotone.hike);
      expect(activityIcon('01020'), AppDuotone.bike);
      expect(activityIcon('12050'), AppDuotone.run);
      expect(activityIcon('18265'), AppDuotone.swim);
      expect(activityIcon('02050'), AppDuotone.workout);
      expect(activityIcon('15720'), AppDuotone.volleyball);
      // Trước PR 3 của đợt đại tu: cầu lông dùng quả bóng đá, bóng đá dùng cờ đích.
      for (final racquet in ['15020', '15030', '15675', '15660']) {
        expect(activityIcon(racquet), AppDuotone.racquet, reason: racquet);
      }
      expect(activityIcon('15610'), AppDuotone.football);
      expect(activityIcon('15055'), AppDuotone.basketball);
      expect(activityIcon('99999'), AppDuotone.otherActivity);
      for (final code in pack.activities.keys) {
        expect(
          activityIcon(code),
          isNot(AppDuotone.otherActivity),
          reason: 'mọi hoạt động trong gói có icon riêng: $code',
        );
      }
    });

    testWidgets('Nhật ký: buổi đạp xe có icon xe đạp, bơi ếch có icon sóng nước', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await state.addWorkout(const WorkoutEntry(activityCode: '01020', minutes: 30));
      await state.addWorkout(const WorkoutEntry(activityCode: '18265', minutes: 20));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await openDiaryDay(tester);
      await tester.scrollUntilVisible(
        find.byIcon(AppDuotone.swim.secondary),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byIcon(AppDuotone.bike.secondary), findsOneWidget);
      expect(find.byIcon(AppDuotone.swim.secondary), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('C. đơn vị vitamin D', () {
    test('chỉ vitamin D đổi sang IU theo hệ số của gói', () {
      final units = NutrientUnits(vitaminDIu: true, vitDIuToUg: pack.unitConversions['vitD_IU_to_ug']!);
      expect(units.text('vitD', 15), '600');
      expect(units.text('vitD', 100), '4000');
      expect(units.unit(pack.nutrients['vitD']!), 'IU');
      expect(units.text('vitC', 75), '75');
      expect(units.unit(pack.nutrients['vitC']!), 'mg');
      expect(NutrientUnits.standard.text('vitD', 15), '15');
    });

    testWidgets('mặc định IU: Hôm nay, Chi tiết chất theo IU; chọn µg ở Tôi → Hiển thị thì về µg', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await state.recordDose('Vitamin D', const [
        IntakeLine(nutrientId: 'vitD', source: IntakeSource.supplement, amounts: {'vitD': 15}),
      ]);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      // Chưa chọn gì: mặc định IU (chủ dự án chốt 02/12/2026).
      final vitD = find.textContaining('600/600 IU');
      await tester.scrollUntilVisible(vitD, 300, scrollable: find.byType(Scrollable).first);
      expect(vitD, findsOneWidget);
      expect(await state.journal.getUiState('unit_vitD'), isNull);

      // Chi tiết chất cũng theo IU: tổng, mức khuyến nghị, giới hạn an toàn.
      // Đưa dòng vào giữa màn (không nằm dưới nút nổi Ghi) rồi chạm tên.
      final name = find.text('Vitamin D').first;
      await Scrollable.ensureVisible(tester.element(name), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(name);
      await tester.pumpAndSettle();
      expect(find.textContaining('600 IU'), findsWidgets);
      expect(find.textContaining('4000 IU'), findsWidgets, reason: 'giới hạn an toàn 100 µg = 4000 IU');
      expect(find.textContaining('µg'), findsNothing);
      await pageBack(tester);
      await tester.pumpAndSettle();

      await _openTab(tester, 'Tôi');
      await tester.scrollUntilVisible(find.text('Hiển thị'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Hiển thị'));
      await tester.pumpAndSettle();
      expect(find.text('Đơn vị vitamin D'), findsOneWidget);
      await tester.tap(find.text('µg'));
      await tester.pumpAndSettle();
      expect(await state.journal.getUiState('unit_vitD'), 'ug');
      await pageBack(tester);
      await tester.pumpAndSettle();
      await _openTab(tester, 'Hôm nay');
      final ug = find.textContaining('15/15 µg');
      await tester.scrollUntilVisible(ug, 300, scrollable: find.byType(Scrollable).first);
      expect(ug, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
