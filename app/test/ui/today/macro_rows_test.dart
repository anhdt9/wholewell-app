// Dòng đạm, béo, carb; khung cảnh báo đường bổ sung.
// (Tách từ `ui_fixes_batch2_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/today/widgets/sugar_over_row.dart';

import '../../helpers/pump_app.dart';

/// Đợt sửa lỗi 2 (docs/specs/ui-fixes-batch-2.md), mục 2–5.
Future<AppBootstrap> _makeState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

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
}
