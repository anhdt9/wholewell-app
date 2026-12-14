// Biểu tượng buổi tập.
// (Tách từ `ui_batch3_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/activity_icon.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('B. icon buổi tập', () {
    test('theo mã và nhóm mã; mã lạ dùng icon chung', () {
      expect(activityIcon('17190'), AppDuotone.walk);
      expect(activityIcon('17080'), AppDuotone.hike);
      expect(activityIcon('01020'), AppDuotone.bike);
      expect(activityIcon('12050'), AppDuotone.run);
      expect(activityIcon('18265'), AppDuotone.swim);
      expect(activityIcon('02050'), AppDuotone.workout);
      expect(activityIcon('15720'), AppDuotone.volleyball);
      // Trước PR 3 của đợt đại tu: cầu lông dùng quả bóng đá, bóng đá dùng cờ đích.
      for (final racquet in ['15020', '15030', '15675', '15660']) {
        expect(activityIcon(racquet), AppDuotone.racquet, reason: racquet);
      }
      expect(activityIcon('15610'), AppDuotone.football);
      expect(activityIcon('15055'), AppDuotone.basketball);
      expect(activityIcon('99999'), AppDuotone.otherActivity);
      for (final code in pack.activities.keys) {
        expect(
          activityIcon(code),
          isNot(AppDuotone.otherActivity),
          reason: 'mọi hoạt động trong gói có icon riêng: $code',
        );
      }
    });

    testWidgets('Nhật ký: buổi đạp xe có icon xe đạp, bơi ếch có icon sóng nước', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await state.addWorkout(const WorkoutEntry(activityCode: '01020', minutes: 30));
      await state.addWorkout(const WorkoutEntry(activityCode: '18265', minutes: 20));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await openDiaryDay(tester);
      await tester.scrollUntilVisible(
        find.byIcon(AppDuotone.swim.secondary),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byIcon(AppDuotone.bike.secondary), findsOneWidget);
      expect(find.byIcon(AppDuotone.swim.secondary), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
