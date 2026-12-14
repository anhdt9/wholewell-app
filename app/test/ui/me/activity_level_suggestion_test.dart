// Gợi ý mức vận động.
// (Tách từ `audit_ux_2026_12_04_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/me/view_models/profile_view_model.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_onboarding_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

Future<AppBootstrap> _state() async {
  final state = testApp();
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

ProfileViewModel _profileVm(FakeJournalDayRepository repo, FakeSettingsRepository settings) {
  final vm = ProfileViewModel(
    settings: settings,
    journalDay: repo,
    onboarding: FakeOnboardingRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

List<WorkoutEntry> _walk(double minutes) => [WorkoutEntry(activityCode: '17200', minutes: minutes, day: '2026-11-28')];

Finder get _suggestion => find.textContaining('Gợi ý từ 7 ngày qua');

void main() {
  group('mục 17: mức vận động', () {
    testWidgets('Hồ sơ: bốn mức kèm mô tả từ ngưỡng trong gói và câu chung', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final vm = _profileVm(FakeJournalDayRepository(), FakeSettingsRepository(const SettingsData(profile: _profile)));
      await pumpScreen(tester, ProfileScreen(viewModel: vm));
      expect(find.byType(RadioRow<ActivityLevel>), findsNWidgets(4));
      for (final text in [
        'Dưới 30 phút vận động vừa mỗi ngày',
        '30–59 phút vận động vừa mỗi ngày',
        '60–119 phút vận động vừa mỗi ngày',
        'Từ 120 phút vận động vừa mỗi ngày',
        'Phút vận động mạnh tính gấp đôi. Đây là cách ước lượng của WholeWell.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    for (final (name, workouts, days, text) in [
      ('3/7 ngày có ghi: không gợi ý', _walk(210), 3, null),
      (
        '4/7 ngày có ghi và một buổi tập: gợi ý kèm số buổi và phút',
        _walk(210),
        4,
        'Gợi ý từ 7 ngày qua (1 buổi, trung bình 30 phút vận động vừa mỗi ngày): Vận động nhẹ.',
      ),
      ('7 ngày có ghi, không buổi tập: không gợi ý', <WorkoutEntry>[], 7, null),
    ]) {
      testWidgets('Hồ sơ, $name', (tester) async {
        usePhoneViewport(tester, size: const Size(400, 1800));
        final repo = FakeJournalDayRepository()..activityWeek = (workouts: workouts, loggedDays: days);
        final vm = _profileVm(repo, FakeSettingsRepository(const SettingsData(profile: _profile)));
        await pumpScreen(tester, ProfileScreen(viewModel: vm));
        expect(_suggestion, text == null ? findsNothing : findsOneWidget);
        if (text != null) expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('Hồ sơ đang xem ngày cũ: gợi ý vẫn tính 7 ngày tới hôm nay', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final state = await _state();
      final today = clock.now();
      DateTime ago(int days) => DateTime(today.year, today.month, today.day - days, 0, 1);
      await state.journal.addWorkout(ago(1), const WorkoutEntry(activityCode: '17200', minutes: 210));
      for (var i = 2; i <= 4; i++) {
        await state.journal.addWater(ago(i), 200);
      }
      // Ngoài 7 ngày: không tính.
      await state.journal.addWorkout(ago(9), const WorkoutEntry(activityCode: '17200', minutes: 600));
      await state.setDay(ago(20));
      await pumpApp(tester, state, testProfileScreen(state));
      expect(
        find.text('Gợi ý từ 7 ngày qua (1 buổi, trung bình 30 phút vận động vừa mỗi ngày): Vận động nhẹ.'),
        findsOneWidget,
      );
    });

    testWidgets('Hồ sơ: chọn mức rồi Lưu thì lưu đúng mức', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final state = await _state();
      await pumpApp(tester, state, testProfileScreen(state));
      await tester.tap(find.text('Vận động nhiều'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect((await state.profile())!.activityLevel, ActivityLevel.veryActive);
    });
  });
}
