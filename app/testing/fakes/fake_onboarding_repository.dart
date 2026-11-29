/// Bản giả của `OnboardingRepository` (refactor-plan 3.6): ghi lại lời gọi, kết quả do test đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/data/repositories/onboarding_repository.dart';

class FakeOnboardingRepository implements OnboardingRepository {
  FakeOnboardingRepository({this.minProfileAge = 18});

  @override
  final int minProfileAge;

  /// Kết quả của lần lưu kế tiếp (mặc định: lưu được).
  Result<void> saveResult = const Result.ok(null);

  final calls = <String>[];
  Profile? savedProfile;

  @override
  Future<Result<void>> completeFirstConsent({required int ageYears, required bool caution}) async {
    calls.add('first:$ageYears:$caution');
    return saveResult;
  }

  @override
  Future<Result<void>> completeUpgradeConsent({required int ageYears, required bool caution}) async {
    calls.add('upgrade:$ageYears:$caution');
    return saveResult;
  }

  @override
  Future<Result<void>> saveBodyProfile(Profile profile) async {
    calls.add('profile');
    savedProfile = profile;
    return saveResult;
  }

  @override
  Future<Result<void>> withdrawConsentAndReset() async {
    calls.add('wipe');
    return const Result.ok(null);
  }
}
