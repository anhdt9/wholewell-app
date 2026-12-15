// Rời Hôm nay rồi quay lại thì về hôm nay.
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

  group('tab-return-today: rời Hôm nay rồi quay lại thì về hôm nay', () {
    Finder tab(String label) => tabItem(label);

    for (final other in ['Bổ sung', 'Tôi']) {
      testWidgets('qua $other rồi về Hôm nay', (tester) async {
        final state = await _makeState(pack);
        addTearDown(state.dispose);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await state.setDay(clock.now().subtract(const Duration(days: 2)));
        await tester.pumpAndSettle();

        // Hôm nay và Nhật ký ngày (màn con, today-diary-merge): giữ ngày.
        await openDiaryDay(tester);
        expect(state.isViewingToday, isFalse);
        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isFalse);

        // Sang Bổ sung hoặc Tôi: về hôm nay ngay, để màn mở từ đó không ghi vào ngày cũ.
        await tester.tap(tab(other));
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isTrue);
        await tester.tap(tab('Hôm nay'));
        await tester.pumpAndSettle();
        expect(state.isViewingToday, isTrue);
        expect(_todayTitle, findsOneWidget);
        expect(find.byTooltip('Ghi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('ở tab Tôi, mở tab Hôm nay từ thông báo thì cũng về hôm nay', (tester) async {
      final state = await _makeState(pack);
      addTearDown(state.dispose);
      final requests = ValueNotifier(0);
      addTearDown(requests.dispose);
      await pumpApp(tester, state, testHomeScreen(state, ulAlertRequests: requests));
      await state.setDay(clock.now().subtract(const Duration(days: 2)));
      await tester.pumpAndSettle();
      await tester.tap(tab('Tôi'));
      await tester.pumpAndSettle();

      requests.value++;
      await tester.pumpAndSettle();
      expect(state.isViewingToday, isTrue);
      expect(_todayTitle, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
