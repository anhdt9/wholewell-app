// Đơn vị vitamin D.
// (Tách từ `ui_batch3_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/core/nutrient_units.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(tabItem(label));
  await tester.pumpAndSettle();
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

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
      await tester.scrollUntilVisible(find.text('Đơn vị vitamin D'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Đơn vị vitamin D'), findsOneWidget);
      await tester.ensureVisible(find.text('µg'));
      await tester.pumpAndSettle();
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
