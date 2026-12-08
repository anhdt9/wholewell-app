// MeViewModel (PR 6.1): mẫu ViewModel + Command đầu tiên, test bằng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/notification_service.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';

import '../../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';

MeViewModel _vm(
  FakeSettingsRepository repo, {
  FakeScheduleRepository? schedules,
  FakeNotificationService? notifications,
}) => MeViewModel(
  settings: repo,
  schedules: schedules ?? FakeScheduleRepository(),
  notifications: notifications ?? FakeNotificationService(),
);

void main() {
  const profile = Profile(
    ageYears: 30,
    sex: Sex.female,
    heightCm: 160.4,
    weightKg: 54.6,
    activityLevel: ActivityLevel.active,
  );

  test('chỉ nghe cài đặt sau activate; đọc hồ sơ, nhắc giờ, calo, thẻ Bạn có biết, lần sao lưu', () {
    final at = DateTime.utc(2026, 11, 29, 7, 30);
    final repo = FakeSettingsRepository(
      SettingsData(
        profile: profile,
        hideCalories: true,
        dayTimes: const DayTimesSettings(showTipCard: false),
        notificationConsent: HealthConsentStatus('notif-1', at),
        uiState: {UiStateKeys.lastFileBackupAt: '${at.millisecondsSinceEpoch}'},
      ),
    );
    final vm = _vm(repo);
    addTearDown(vm.dispose);
    expect(repo.watchers, 0);
    expect(vm.profile, isNull);

    vm
      ..activate()
      ..activate();
    expect(repo.watchers, 1);
    expect(vm.profile, profile);
    expect(vm.hideCalories, isTrue);
    expect(vm.showTipCard, isFalse);
    expect(vm.notificationsEnabled, isTrue);
    expect(vm.backupStatus.lastAt, at.toLocal());
  });

  test('chưa có dữ liệu: hiện số calo, thẻ Bạn có biết bật, chưa bật nhắc giờ, chưa sao lưu', () {
    final vm = _vm(FakeSettingsRepository())..activate();
    addTearDown(vm.dispose);
    expect(vm.hideCalories, isFalse);
    expect(vm.showTipCard, isTrue);
    expect(vm.notificationsEnabled, isFalse);
    expect(vm.backupStatus.lastAt, isNull);
  });

  test('Command ghi: thành công thì dữ liệu mới báo về; lỗi thì trả StorageException, dữ liệu giữ nguyên', () async {
    final repo = FakeSettingsRepository();
    final vm = _vm(repo)..activate();
    addTearDown(vm.dispose);
    var notified = 0;
    vm.addListener(() => notified++);

    await vm.setHideCalories.execute(true);
    expect(vm.setHideCalories.completed, isTrue);
    expect(vm.hideCalories, isTrue);
    expect(notified, greaterThan(0));

    repo.nextWriteError = const StorageException('đầy', full: true);
    await vm.setShowTipCard.execute(false);
    expect(vm.setShowTipCard.error, isTrue);
    expect((vm.setShowTipCard.result! as Err<void>).error, isA<StorageException>());
    expect(vm.showTipCard, isTrue);
  });

  test('dispose thôi nghe repository', () {
    final repo = FakeSettingsRepository();
    _vm(repo)
      ..activate()
      ..dispose();
    expect(repo.watchers, 0);
  });

  test('nhắc giờ có thể trễ theo lịch của hôm nay; sang ngày mới thì đọc lịch của ngày mới', () async {
    final repo = FakeSettingsRepository(
      SettingsData(notificationConsent: HealthConsentStatus('notif-1', DateTime.utc(2026, 12))),
    );
    final schedules = FakeScheduleRepository()
      ..setDay('2026-12-06', (schedules: const [Schedule(1, 4, 420, 1, '2026-12-06', null)], occurrences: const []));
    final vm = _vm(repo, schedules: schedules, notifications: FakeNotificationService(exactAlarmsGranted: false));
    addTearDown(vm.dispose);

    // Hôm nay chưa có lịch.
    await withClock(Clock.fixed(DateTime(2026, 12, 5, 23, 59)), () async {
      vm.activate();
      await vm.refreshReminderAccess();
    });
    expect(vm.remindersMayBeLate, isFalse);

    await withClock(Clock.fixed(DateTime(2026, 12, 6, 0, 1)), vm.refreshReminderAccess);
    expect(vm.remindersMayBeLate, isTrue);
  });
}
