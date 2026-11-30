import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _makeState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = InMemoryJournalRepository();
  final state = testApp(pack: pack, repo: repo);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(hideCalories);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('HomeScreen DaySwitcher pill chuyển ngày trước/sau và không tràn ở cỡ chữ 200%', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);

    await pumpWholeWellApp(tester, state, textScale: 2.0);
    await tester.pumpAndSettle();

    expect(find.textContaining('Hôm nay,'), findsOneWidget);
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hôm qua,'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Ngày sau'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hôm nay,'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chạm tiêu đề "Hôm nay" khi đang xem ngày khác thì về hôm nay; đang xem hôm nay thì không phải nút', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    final title = find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay'));
    expect(find.ancestor(of: title, matching: find.byType(InkWell)), findsNothing);

    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hôm nay,'), findsNothing);
    expect(find.ancestor(of: title, matching: find.byType(InkWell)), findsOneWidget);

    // Ngày khác hôm nay: chữ ngày trên thanh màu mờ (ui-fixes-batch-1, mục 7).
    final cs = Theme.of(tester.element(title)).colorScheme;
    final pillText = tester.widget<Text>(
      find.textContaining('Hôm qua,').evaluate().isEmpty ? find.textContaining('/') : find.textContaining('Hôm qua,'),
    );
    expect(pillText.style?.color, cs.onSurfaceVariant);
    expect(pillText.style?.fontWeight, FontWeight.w400);

    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.textContaining('Hôm nay,'), findsOneWidget);
    final todayText = tester.widget<Text>(find.textContaining('Hôm nay,'));
    expect(todayText.style?.color, cs.onSurface);
    expect(todayText.style?.fontWeight, FontWeight.w700, reason: 'hôm nay chữ đậm');
    expect(tester.takeException(), isNull);
  });

  testWidgets('TodayScreen dùng EnergyArcGauge + thanh chồng tỷ lệ; ẩn calo chỉ ẩn vòng năng lượng', (tester) async {
    final state = await _makeState(pack, hideCalories: false);
    addTearDown(state.dispose);

    await state.addItem(
      const IntakeItem(
        label: 'Phở bò',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 450, 'protein_g': 25, 'fat_g': 12, 'carb_g': 55},
      ),
    );

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(find.byType(EnergyArcGauge), findsOneWidget);
    expect(find.byType(MacroShareBar), findsOneWidget);

    await state.setHideCalories(true);
    await tester.pumpAndSettle();

    expect(find.byType(EnergyArcGauge), findsNothing);
    expect(find.text('Năng lượng'), findsNothing);
    expect(find.byType(MacroShareBar), findsOneWidget);
  });

  testWidgets('NutrientDetailScreen biểu đồ 7 ngày hiện đường Giới hạn an toàn khi đạt >= 70% UL', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);

    // UL magie bổ sung = 350 mg; 260 mg > 70% UL (245 mg).
    await state.recordDose('Magie 260', const [
      IntakeLine(
        nutrientId: 'magnesium',
        source: IntakeSource.supplement,
        form: 'magnesium_citrate',
        amounts: {'magnesium': 260},
      ),
    ]);

    await pumpApp(tester, state, testNutrientDetailScreen(state, 'magnesium'), brightness: Brightness.dark);

    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();

    expect(find.text('7 ngày qua'), findsOneWidget);
    expect(find.textContaining('Mức khuyến nghị ('), findsOneWidget);
    expect(find.textContaining('Giới hạn an toàn (350 mg)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
