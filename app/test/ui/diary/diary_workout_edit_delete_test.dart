// Nhật ký: sửa và vuốt xóa buổi tập có xác nhận.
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

  testWidgets('P1: chạm để sửa buổi tập và vuốt xóa có hộp thoại xác nhận trong Nhật ký', (tester) async {
    final state = await _readyState(pack);
    await state.addWorkout(WorkoutEntry(activityCode: pack.activities.keys.first, minutes: 30));

    // Cả app (go_router): chạm buổi tập mở route Sửa buổi tập.
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await openDiaryDay(tester);
    await tester.pumpAndSettle();

    expect(find.text('30 phút'), findsOneWidget);

    // Chạm buổi tập -> mở màn Sửa buổi tập và cập nhật phút.
    await tester.tap(find.text('30 phút'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa buổi tập'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '45');
    await tester.pump();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect((await state.todayWorkouts()).single.minutes, 45);
    expect(find.text('45 phút'), findsOneWidget);

    // Vuốt xóa: xóa ngay, có Hoàn tác 3 giây (đặc tả audit-decisions-2026-12, T2; trước đây hỏi xác nhận).
    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('45 phút'), findsNothing);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('45 phút'), findsOneWidget);
    expect((await state.todayWorkouts()).length, 1);

    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(await state.todayWorkouts(), isEmpty);
  });
}
