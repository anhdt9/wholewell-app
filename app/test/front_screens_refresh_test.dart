import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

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

/// Tên ngày trên thanh trên ở chữ lớn: vừa trọn thì hiện, không vừa thì ẩn hẳn, không co "…" (sửa 10/12/2026, D2).
void _expectTitleWholeOrHidden(WidgetTester tester, String label) {
  final title = find.descendant(of: find.byType(AppBar), matching: find.text(label));
  if (title.evaluate().isEmpty) return;
  final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: title, matching: find.byType(RichText)));
  expect(paragraph.didExceedMaxLines, isFalse, reason: label);
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('HomeScreen thanh ngày chuyển ngày trước/sau và không tràn ở 360 dp, cỡ chữ 200%', (tester) async {
    usePhoneViewport(tester);
    final state = await _makeState(pack);
    addTearDown(state.dispose);

    await pumpWholeWellApp(tester, state, textScale: 2.0);
    await tester.pumpAndSettle();

    // Chữ 200%: tên ngày hiện trọn hoặc ẩn hẳn (D2, sửa 10/12/2026); trình đọc màn hình vẫn đọc ngày đầy đủ
    // (kiểm giao diện 03/12/2026).
    final appBar = find.byType(AppBar);
    _expectTitleWholeOrHidden(tester, 'Hôm nay');
    expect(find.bySemanticsLabel(RegExp('^Hôm nay, ')), findsOneWidget);
    expect(find.descendant(of: appBar, matching: find.byIcon(Symbols.arrow_drop_down)), findsOneWidget);
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
    _expectTitleWholeOrHidden(tester, 'Hôm qua');
    expect(find.bySemanticsLabel(RegExp('^Hôm qua, ')), findsOneWidget);

    await tester.tap(find.byTooltip('Ngày sau'));
    await tester.pumpAndSettle();
    _expectTitleWholeOrHidden(tester, 'Hôm nay');
    expect(find.bySemanticsLabel(RegExp('^Hôm nay, ')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab Hôm nay: tên ngày ở lề trái, cụm ‹ ngày › bên phải ở cả hôm nay và ngày cũ; chữ ngày đậm/mờ', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    // Rà mật độ 09/12/2026, D2, phương án A: tên ngày ở lề trái như tiêu đề tab Bổ sung, Tôi.
    final appBar = find.byType(AppBar);
    expect(
      find.descendant(of: appBar, matching: find.text('Hôm nay')),
      findsOneWidget,
      reason: 'tên ngày bên trái',
    );
    // Cụm ngày sát ô cuối 48 dp (chuông hoặc »), ô cuối cách lề phải 4 dp (chủ dự án 10/12/2026); ô chạm của › rộng
    // hơn phần nhìn thấy 4 dp mỗi bên và chồng 8 dp lên ô cuối.
    final groupEnd = tester.getSize(find.byType(Scaffold).first).width - 4 - 48 + 8;
    Finder dateButton() => find.descendant(of: appBar, matching: find.byType(TextButton));
    double groupRight() => tester.getRect(find.byTooltip('Ngày sau')).right + 4;
    expect(groupRight(), closeTo(groupEnd, 1));

    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: appBar, matching: find.text('Hôm nay')), findsNothing);
    expect(groupRight(), closeTo(groupEnd, 1), reason: 'ngày cũ: cụm ngày không xê dịch');

    // Ngày khác hôm nay: chữ ngày trên thanh màu mờ (ui-fixes-batch-1, mục 7).
    final cs = Theme.of(tester.element(appBar)).colorScheme;
    Text dateText() => tester.widget<Text>(find.descendant(of: dateButton(), matching: find.byType(Text)));
    expect(dateText().style?.color, cs.onSurfaceVariant);
    expect(dateText().style?.fontWeight, FontWeight.w400);

    await tester.tap(find.byTooltip('Về hôm nay'));
    await tester.pumpAndSettle();
    expect(dateText().style?.color, cs.onSurface);
    expect(dateText().style?.fontWeight, FontWeight.w500, reason: 'hôm nay chữ đậm vừa (titleMedium)');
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
        nutrients: {'energyKcal': 450, 'protein': 25, 'fat': 12, 'carbohydrate': 55},
      ),
    );

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await scrollToTodayEnergy(tester);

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

  testWidgets('Chi tiết chất: cuộn khuất tên chất ở thân thì thanh trên ghi tên chất (rà soát UX 09/12/2026, U7)', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 400));
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testNutrientDetailScreen(state, 'magnesium'));

    final bar = find.byType(AppBar);
    expect(find.descendant(of: bar, matching: find.text('Chi tiết chất')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Magie')), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.descendant(of: bar, matching: find.text('Magie')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.descendant(of: bar, matching: find.text('Chi tiết chất')), findsOneWidget);
  });
}
