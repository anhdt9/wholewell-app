// OnboardingViewModel (PR 6.3): luật tuổi và điều kiện, lưu đồng ý (lần đầu, nâng cấp), lưu hồ sơ cơ thể.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/onboarding/view_models/onboarding_view_model.dart';

import '../../../../testing/fakes/fake_backup_repository.dart';
import '../../../../testing/fakes/fake_onboarding_repository.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

const _consent30 = (
  ageYears: 30,
  ageEnteredOn: '2026-11-29',
  sex: Sex.female,
  caution: true,
  cautionAnsweredOn: '2026-11-29',
);

({OnboardingViewModel vm, FakeOnboardingRepository repo}) _make({
  bool upgrade = false,
  SettingsData settings = SettingsData.empty,
}) {
  final repo = FakeOnboardingRepository();
  final vm = OnboardingViewModel(
    onboarding: repo,
    backup: FakeBackupRepository(),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    upgrade: upgrade,
  );
  addTearDown(vm.dispose);
  return (vm: vm, repo: repo);
}

void main() {
  test('tuổi hợp lệ 1–120; ô trống chưa báo lỗi', () {
    expect(OnboardingViewModel.parseAge(' 30 '), 30);
    expect(OnboardingViewModel.parseAge('0'), isNull);
    expect(OnboardingViewModel.parseAge('121'), isNull);
    expect(OnboardingViewModel.parseAge('abc'), isNull);
    expect(OnboardingViewModel.ageTextInvalid(''), isFalse);
    expect(OnboardingViewModel.ageTextInvalid('121'), isTrue);
    expect(OnboardingViewModel.ageTextInvalid('120'), isFalse);
  });

  test('điều kiện: đủ tuổi tối thiểu của gói; nữ không mang thai, không cho con bú; nam không xét câu này', () {
    final (:vm, repo: _) = _make();
    bool eligible(int age, Sex sex, bool? pregnant) =>
        vm.isEligible(ageYears: age, sex: sex, pregnantOrLactating: pregnant);

    expect(eligible(18, Sex.female, false), isTrue);
    expect(eligible(17, Sex.female, false), isFalse);
    expect(eligible(30, Sex.female, true), isFalse);
    expect(eligible(30, Sex.female, null), isFalse);
    expect(eligible(18, Sex.male, null), isTrue);
    // Trả lời "Có" khi còn chọn Nữ rồi đổi sang Nam: câu trả lời đó bị bỏ qua.
    expect(eligible(30, Sex.male, true), isTrue);
    expect(eligible(17, Sex.male, null), isFalse);

    expect(OnboardingViewModel.asksPregnancy(null), isFalse);
    expect(OnboardingViewModel.asksPregnancy(Sex.male), isFalse);
    expect(OnboardingViewModel.asksPregnancy(Sex.female), isTrue);
  });

  test('lưu đồng ý: lần đầu và nâng cấp gọi đúng thao tác; lỗi lưu trả lỗi', () async {
    final first = _make();
    await first.vm.submitConsent.execute((ageYears: 30, sex: Sex.female, caution: false));
    expect(first.repo.calls, ['first:30:female:false']);
    expect(first.vm.submitConsent.completed, isTrue);

    final upgrade = _make(upgrade: true);
    upgrade.repo.saveResult = const Result.error(StorageException('đầy', full: true));
    await upgrade.vm.submitConsent.execute((ageYears: 40, sex: Sex.male, caution: true));
    expect(upgrade.repo.calls, ['upgrade:40:male:true']);
    expect(upgrade.vm.submitConsent.error, isTrue);
  });

  test('hồ sơ cơ thể: tuổi lấy từ bước Điều kiện, chưa có thì tuổi tối thiểu', () async {
    final withAge = _make(settings: const SettingsData(consentProfile: _consent30));
    expect(withAge.vm.consentAgeYears, 30);
    expect(withAge.vm.knownSex, Sex.female);
    await withAge.vm.saveBodyProfile.execute((
      sex: Sex.female,
      heightCm: 160,
      weightKg: 55,
      level: ActivityLevel.active,
    ));
    expect(withAge.repo.savedProfile?.ageYears, 30);
    expect(withAge.repo.savedProfile?.activityLevel, ActivityLevel.active);

    final noAge = _make();
    expect(noAge.vm.knownSex, isNull);
    await noAge.vm.saveBodyProfile.execute((
      sex: Sex.male,
      heightCm: 170,
      weightKg: 65,
      level: ActivityLevel.lowActive,
    ));
    expect(noAge.repo.savedProfile?.ageYears, 18);
  });
}
