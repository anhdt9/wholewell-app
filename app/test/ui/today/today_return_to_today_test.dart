// Chạm lại tab Hôm nay, trở lại sau 5 phút thì về hôm nay.
// (Tách từ `batch1_audit_fixes_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack, {JournalRepository? repo}) async {
  final state = testApp(pack: pack, repo: repo ?? memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.lowActive),
  );
  return state;
}

/// Giờ cố định cho test phụ thuộc ngày (đổi ở đây để thử gần nửa đêm).
final _testNow = DateTime(2026, 11, 27, 12);

void main() {
  late ReferencePack pack;

  setUpAll(() {
    pack = ReferencePack.fromJsonString(
      File('../packages/health_engine/assets/reference_pack.json').readAsStringSync(),
    );
  });

  testWidgets('P1: chạm lại tab Hôm nay và onResume nền > 5 phút đưa ngày đang xem về hôm nay', (tester) async {
    // Cố định đồng hồ (clock.now()) giữa trưa: nếu dùng giờ thật, chạy trong khoảng 23:54–23:59 thì +6 phút
    // sang ngày mới và test hỏng (CI 28/11/2026 lúc 23:57 UTC).
    var now = _testNow;
    await withClock(Clock(() => now), () async {
      final state = await _readyState(pack);
      final yesterday = clock.now().subtract(const Duration(days: 1));
      await state.setDay(yesterday);
      expect(state.isViewingToday, isFalse);

      await pumpApp(tester, state, testHomeScreen(state));

      // Chạm lại tab Hôm nay -> tự về hôm nay.
      await tester.tap(find.text('Hôm nay').last);
      await tester.pumpAndSettle();
      expect(state.isViewingToday, isTrue);

      // Chuyển lại hôm qua và giả lập ở nền 6 phút ở màn ghi (không ở màn gốc) -> giữ nguyên.
      var atRoot = false;
      final coordinator = startTestCoordinator(state, atRootScreen: () => atRoot);
      await state.setDay(yesterday);
      final baseTime = clock.now();
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.isViewingToday, isFalse);

      // Quay lại sau nền > 5 phút khi ở màn gốc -> tự về hôm nay.
      atRoot = true;
      now = baseTime;
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.isViewingToday, isTrue);
      coordinator.dispose(); // hủy hẹn giờ 0 giờ trước khi testWidgets kiểm Timer còn chờ
    });
  });
}
