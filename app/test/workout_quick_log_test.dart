// Ghi nhanh buổi tập từ "Gần đây" (docs/specs/workout-quick-log.md, docs/design/workout-quick-log.md).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/activity_choice.dart';
import 'package:wholewell/ui/core/activity_icon.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';

import '../testing/fakes/fake_activity_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

/// Thứ hai 14/12/2026, 17:30.
final _now = DateTime(2026, 12, 14, 17, 30);
const _today = '2026-12-14';

Activity get _walk => testPack.activities.values.first;
Activity get _other => testPack.activities.values.elementAt(1);
String get _walkName => activityLabel(_walk.nameVi);

WorkoutLogViewModel _vm(
  FakeJournalDayRepository repo, {
  SettingsData settings = const SettingsData(profile: _profile),
  WorkoutRecord? editing,
  bool pickOnly = false,
}) {
  final vm = WorkoutLogViewModel(
    journalDay: repo,
    activities: FakeActivityRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: _now),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    editing: editing,
    pickOnly: pickOnly,
  );
  addTearDown(vm.dispose);
  return vm;
}

FakeJournalDayRepository _repo() => FakeJournalDayRepository()
  ..recentActivities = [_walk.code, _other.code]
  ..lastMinutes = {_walk.code: 45};

/// Màn chủ có Scaffold (để thấy thông báo sau khi màn Thêm buổi tập đóng), mở sẵn [vm].
Future<void> _open(WidgetTester tester, WorkoutLogViewModel vm) async {
  await pumpScreen(
    tester,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WorkoutLogScreen(viewModel: vm))),
            child: const Text('mở'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('mở'));
  await tester.pumpAndSettle();
}

Finder get _quickButton => find.widgetWithText(FilledButton, 'Ghi');

void main() {
  testWidgets('dòng Gần đây có số phút lần trước thì có nút Ghi; ghi đúng phút và giờ, đóng màn, Hoàn tác xóa', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final repo = _repo();
      await _open(tester, _vm(repo));
      // Chỉ Đi bộ có số phút lần trước.
      expect(_quickButton, findsOneWidget);
      final kcal = workoutKcal(testPack, _profile, WorkoutEntry(activityCode: _walk.code, minutes: 45)).round();
      expect(find.text('45 phút · $kcal kcal'), findsOneWidget);
      expect(find.bySemanticsLabel('Ghi $_walkName 45 phút'), findsOneWidget);

      await tester.tap(_quickButton);
      await tester.pumpAndSettle();
      expect(repo.writes, ['workout:add:${_walk.code}:45.0@17:30']);
      expect(find.byType(WorkoutLogScreen), findsNothing);
      expect(find.text('Đã ghi $_walkName · 45 phút'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['workout:1']);
    });
  });

  testWidgets('đang ẩn calo: dòng phụ chỉ có số phút', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      await _open(tester, _vm(_repo(), settings: const SettingsData(profile: _profile, hideCalories: true)));
      expect(find.text('45 phút'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });
  });

  testWidgets('giờ chưa tới: không có nút Ghi; đổi lại giờ đã qua thì có', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final vm = _vm(_repo());
      await _open(tester, vm);
      vm.setTime(19, 0);
      await tester.pumpAndSettle();
      expect(_quickButton, findsNothing);
      vm.setTime(7, 0);
      await tester.pumpAndSettle();
      expect(_quickButton, findsOneWidget);
    });
  });

  testWidgets('ghi lỗi: ở lại màn, báo chưa lưu được', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final repo = _repo();
      await _open(tester, _vm(repo));
      repo.nextWriteError = Exception('disk');
      await tester.tap(_quickButton);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutLogScreen), findsOneWidget);
      expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    });
  });

  test('màn Sửa và màn chọn hoạt động cho lịch tập: không ghi nhanh', () async {
    await withClock(Clock.fixed(_now), () async {
      final record = WorkoutRecord(3, _now, _today, WorkoutEntry(activityCode: _walk.code, minutes: 30));
      final edit = _vm(_repo(), editing: record);
      final pick = _vm(_repo(), pickOnly: true);
      await Future<void>.delayed(Duration.zero);
      expect(edit.quickMinutes(_walk.code), isNull);
      expect(pick.quickMinutes(_walk.code), isNull);
    });
  });

  test('bấm hai lần khi đang ghi: chỉ ghi một lần', () async {
    await withClock(Clock.fixed(_now), () async {
      final repo = _repo();
      final vm = _vm(repo);
      await Future<void>.delayed(Duration.zero);
      final walk = ActivityChoice.library(_walk);
      await Future.wait([vm.quickLog.execute(walk), vm.quickLog.execute(walk)]);
      expect(repo.writes, hasLength(1));
    });
  });

  test('có buổi theo lịch chưa đánh dấu cùng hoạt động: ghi nhanh đánh dấu buổi đó (CSDL thật)', () async {
    await withClock(Clock.fixed(_now), () async {
      final state = testApp(repo: memoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(_profile);
      const bike = WorkoutPlanItem('01010', 20);
      // Lần trước đạp xe 25 phút (hôm qua).
      await state.journal.addWorkout(
        DateTime(2026, 12, 13, 18),
        const WorkoutEntry(activityCode: '01010', minutes: 25, day: '2026-12-13'),
      );
      final planId = await state.journal.addWorkoutPlan(
        const WorkoutPlanInput(timeOfDay: 18 * 60, validFrom: '2026-12-01', items: [bike]),
      );
      final vm = WorkoutLogViewModel(
        journalDay: state.journalDayRepository,
        activities: state.activityRepository,
        viewedDay: state.viewedDay,
        settings: state.settingsRepository,
        pack: state.pack,
        plans: state.workoutPlanRepository,
      );
      addTearDown(vm.dispose);
      await state.workoutPlanRepository.watch(_today, () {}).refresh();
      for (var i = 0; i < 20 && vm.quickMinutes('01010') == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(vm.quickMinutes('01010'), 25);
      await vm.quickLog.execute(ActivityChoice.library(state.pack.activities['01010']!));
      final w = (await state.journal.workoutsOn(_today)).single;
      expect((w.workout.minutes, w.plan), (25.0, (planId: planId, day: _today)));
    });
  });
}
