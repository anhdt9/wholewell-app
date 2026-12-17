// Thanh ngày của Hôm nay.
// (Tách từ `front_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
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
    expect(find.descendant(of: appBar, matching: find.byIcon(AppIcons.dropDown)), findsOneWidget);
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

  testWidgets('tab Hôm nay: tên ngày ở lề trái, cụm ‹ ngày › bên phải ở cả hôm nay và ngày cũ; chữ ngày cũ màu mờ', (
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
    // Cụm ngày sát ô cuối 36 dp (chuông hoặc »), ô cuối cách mép phải 9 để biểu tượng 22 thẳng lề 16 (chủ dự án
    // 10/12/2026).
    final groupEnd = tester.getRect(find.byType(Scaffold).first).right - 9 - 36;
    Finder dateButton() => find.descendant(of: appBar, matching: find.byType(TextButton));
    double groupRight() => tester.getRect(find.byTooltip('Ngày sau')).right;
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

    await tester.tap(find.byTooltip('Về hôm nay'));
    await tester.pumpAndSettle();
    expect(dateText().style?.color, cs.onSurface);
    expect(tester.takeException(), isNull);
  });
}
