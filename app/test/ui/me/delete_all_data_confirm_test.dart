// Xóa dữ liệu ở Hồ sơ cần gõ XÓA.
// (Tách từ `batch1_audit_fixes_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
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

void main() {
  late ReferencePack pack;

  setUpAll(() {
    pack = ReferencePack.fromJsonString(
      File('../packages/health_engine/assets/reference_pack.json').readAsStringSync(),
    );
  });

  testWidgets('P1: xóa dữ liệu ở Hồ sơ dùng hộp thoại xác nhận gõ XÓA', (tester) async {
    final state = await _readyState(pack);
    await pumpApp(tester, state, testProfileScreen(state));

    await tester.scrollUntilVisible(find.text('Xóa toàn bộ dữ liệu'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Xóa toàn bộ dữ liệu'));
    await tester.pumpAndSettle();

    expect(find.text('Gõ XÓA để xác nhận.'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
  });
}
