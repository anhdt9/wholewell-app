// Thanh ngày: nút » về hôm nay.
// (Tách từ `ui_fixes_batch2_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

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

/// Tên ngày "Hôm nay" ở lề trái thanh trên (rà mật độ 09/12/2026, D2): chỉ có khi đang xem hôm nay.
Finder get _todayTitle => find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay'));

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('mục 4: nút » chỉ hiện khi xem ngày khác, bên phải ›, chạm về hôm nay (thay nhấn giữ ›, 05/12/2026)', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final back = find.byTooltip('Về hôm nay');
    expect(back, findsNothing);

    await state.setDay(clock.now().subtract(const Duration(days: 5)));
    await tester.pumpAndSettle();
    expect(_todayTitle, findsNothing);
    expect(tester.getCenter(back).dx, greaterThan(tester.getCenter(find.byTooltip('Ngày sau')).dx));

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(_todayTitle, findsOneWidget);
    expect(back, findsNothing);
    expect(find.byTooltip('Ghi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
