// Ngày cũ: thẻ Nước không chạm được, nút nổi Sửa.
// (Tách từ `ui_fixes_batch2_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';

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

Finder get _fab => find.byType(FloatingActionButton);

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('mục 2–3: ngày cũ thì thẻ Nước không chạm được, nút nổi "Sửa" ở Hôm nay và Nhật ký', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    // Hôm nay: "Ghi" + dấu cộng; thẻ Nước chạm được nên có mũi tên (bố cục mẫu của thiết kế dai-tu-giao-dien), có hai nút
    // ghi nhanh.
    expect(find.byTooltip('Ghi'), findsOneWidget);
    expect(find.descendant(of: _fab, matching: find.byIcon(AppIcons.add)), findsOneWidget);
    final waterCard = cardOf(find.text('Chưa ghi'));
    expect(find.descendant(of: waterCard, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(
      tester.widgetList<InkWell>(find.descendant(of: waterCard, matching: find.byType(InkWell))).map((w) => w.onTap),
      contains(isNotNull),
    );
    expect(find.descendant(of: waterCard, matching: find.text('Khác…')), findsOneWidget);

    // Ngày cũ.
    await state.setDay(clock.now().subtract(const Duration(days: 2)));
    await tester.pumpAndSettle();
    final oldCard = cardOf(find.text('Chưa ghi'));
    expect(find.descendant(of: oldCard, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
    expect(
      find.descendant(of: oldCard, matching: find.text('Khác…')),
      findsNothing,
      reason: 'ngày cũ không ghi nhanh',
    );
    expect(
      tester.widgetList<InkWell>(find.descendant(of: oldCard, matching: find.byType(InkWell))).map((w) => w.onTap),
      everyElement(isNull),
    );
    await tester.tap(find.text('Chưa ghi'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WaterLogScreen), findsNothing);

    // Ngày cũ: "Ghi bù" với dấu cộng (thiết kế ux-ra-soat-21-12, mục C).
    expect(find.byTooltip('Ghi bù'), findsOneWidget);
    expect(find.descendant(of: _fab, matching: find.byIcon(AppIcons.add)), findsOneWidget);
    expect(find.byTooltip('Ghi'), findsNothing);

    // Nhật ký: cũng "Ghi bù"; bấm mở bảng "Ghi bù cho {ngày}" của ngày đang xem.
    await openDiaryDay(tester);
    await tester.pumpAndSettle();
    expect(find.descendant(of: _fab, matching: find.text('Ghi bù')), findsOneWidget);
    expect(find.descendant(of: _fab, matching: find.byIcon(AppIcons.add)), findsOneWidget);
    await tester.tap(_fab);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ghi bù cho '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
