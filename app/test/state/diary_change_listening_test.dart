// DiaryController nghe JournalDbService.changes và dùng ViewedDayRepository (refactor-plan mục 6, PR 5a-3a).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/state/app_state.dart';

import '../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 24, 9);

Future<(AppState, InMemoryJournalRepository)> _ready() async {
  final repo = InMemoryJournalRepository();
  final state = testAppState(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  await pumpEventQueue();
  state.diary.changeReloads = 0;
  return (state, repo);
}

void main() {
  test('lần ghi của chính controller không gây thêm lần tải lại', () {
    return withClock(Clock.fixed(_now), () async {
      final (state, _) = await _ready();
      await state.diary.addWater(_now, 250);
      await state.addWorkout(const WorkoutEntry(activityCode: '12030', minutes: 20));
      await pumpEventQueue();
      expect(state.diary.changeReloads, 0);
      expect(state.todayWaters, hasLength(1));
    });
  });

  test('lần ghi ở chỗ khác: tải lại một lần, gộp các sự kiện tới cùng lúc', () {
    return withClock(Clock.fixed(_now), () async {
      final (state, repo) = await _ready();
      await Future.wait([repo.addWater(_now, 100), repo.addWater(_now, 200)]);
      await pumpEventQueue();
      expect(state.diary.changeReloads, 1);
      expect(state.diary.todayWaterTotalMl, 300);
    });
  });

  test('ghi trạng thái giao diện (ẩn câu "Bạn có biết" hôm nay) không tải lại', () {
    return withClock(Clock.fixed(_now), () async {
      final (state, _) = await _ready();
      await state.diary.hideTipCardForToday();
      await pumpEventQueue();
      expect(state.diary.changeReloads, 0);
      expect(state.diary.tipHiddenToday, isTrue);
    });
  });

  test('ngày đang xem đọc, ghi qua ViewedDayRepository; đổi từ chỗ khác thì tải lại ngày đó', () {
    return withClock(Clock.fixed(_now), () async {
      final (state, repo) = await _ready();
      final yesterday = _now.subtract(const Duration(days: 1));
      await repo.addWater(yesterday, 400);
      await pumpEventQueue();

      await state.setDay(yesterday);
      expect(state.viewedDay.day, DateTime(2026, 11, 23));
      expect(state.diary.todayWaterTotalMl, 400);

      state.viewedDay.setDay(_now);
      await pumpEventQueue();
      expect(state.day, DateTime(2026, 11, 24));
      expect(state.diary.todayWaterTotalMl, 0);
    });
  });

  test('khởi động với CSDL thật đã có dữ liệu: không có lần tải lại thừa do nghe changes', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_diary_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final keys = FakeSecureKeyStore();
    DbOpener opener() =>
        DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);
    final created = await opener().createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
    ) as Opened;
    await created.repository.saveProfile(
      const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
    );
    await created.repository.saveOnboardingStep(OnboardingStep.done);
    await created.repository.saveHideCalories(false);
    await created.repository.addWater(clock.now(), 300);
    await created.repository.close();

    final state = AppState(pack: testPack, opener: opener());
    addTearDown(state.dispose);
    await state.start();
    addTearDown(() async => state.session.repo?.close());
    await pumpEventQueue();
    expect((state.status, state.stage), (DataStatus.ready, SessionStage.ready));
    expect(state.diary.todayWaterTotalMl, 300);
    expect(state.diary.changeReloads, 0);
  });

  test('xóa toàn bộ: không tải lại trên kết nối đã đóng, không báo lỗi đọc', () {
    return withClock(Clock.fixed(_now), () async {
      final (state, _) = await _ready();
      await state.startOver();
      await pumpEventQueue();
      expect(state.diary.changeReloads, 0);
      expect(state.readFailed, isFalse);
    });
  });
}
