// MeViewModel (PR 6.1): mẫu ViewModel + Command đầu tiên, test bằng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';

import '../../../../testing/fakes/fake_settings_repository.dart';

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
    final vm = MeViewModel(settings: repo);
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
    expect(vm.lastFileBackupAt, at.toLocal());
  });

  test('chưa có dữ liệu: hiện số calo, thẻ Bạn có biết bật, chưa bật nhắc giờ, chưa sao lưu', () {
    final vm = MeViewModel(settings: FakeSettingsRepository())..activate();
    addTearDown(vm.dispose);
    expect(vm.hideCalories, isFalse);
    expect(vm.showTipCard, isTrue);
    expect(vm.notificationsEnabled, isFalse);
    expect(vm.lastFileBackupAt, isNull);
  });

  test('Command ghi: thành công thì dữ liệu mới báo về; lỗi thì trả StorageException, dữ liệu giữ nguyên', () async {
    final repo = FakeSettingsRepository();
    final vm = MeViewModel(settings: repo)..activate();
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
    MeViewModel(settings: repo)
      ..activate()
      ..dispose();
    expect(repo.watchers, 0);
  });
}
