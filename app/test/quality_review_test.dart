// Sửa theo rà soát chất lượng kỹ thuật 02/12/2026 (docs/quality-review-2026-12-02.md): các mục cần test màn.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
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

Finder _tab(String label) => find.descendant(of: find.byType(FloatingTabBar), matching: find.text(label));

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('P1-5: đổi tab rồi quay lại giữ vị trí cuộn của Hôm nay; về từ Tôi thì ngày vẫn về hôm nay', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    ScrollPosition todayScroll() => tester
        .state<ScrollableState>(find.descendant(of: find.byType(TodayScreen), matching: find.byType(Scrollable)).first)
        .position;

    await tester.drag(find.byType(TodayScreen), const Offset(0, -300));
    await tester.pumpAndSettle();
    final offset = todayScroll().pixels;
    expect(offset, greaterThan(0));

    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    await tester.tap(_tab('Tôi'));
    await tester.pumpAndSettle();
    expect(find.byType(TodayScreen), findsNothing, reason: 'tab ẩn không hiện');
    await tester.tap(_tab('Hôm nay'));
    await tester.pumpAndSettle();
    expect(state.isViewingToday, isTrue, reason: 'tab-return-today giữ nguyên');
    expect(todayScroll().pixels, offset, reason: 'giữ vị trí cuộn khi đổi tab');
    expect(tester.takeException(), isNull);
  });
}
