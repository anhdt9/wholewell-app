/// Lớp chuyển tiếp (refactor-plan mục 6, PR 6.3): `OnboardingRepository` chuyển lời gọi sang `AppState`. Xóa ở PR 6.9.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';

import '../data/repositories/onboarding_repository.dart';
import 'app_state.dart';

class AppStateOnboardingRepository implements OnboardingRepository {
  AppStateOnboardingRepository(this._app);

  final AppState _app;

  @override
  int get minProfileAge => _app.pack.minProfileAge;

  @override
  Future<Result<void>> completeFirstConsent({required int ageYears, required bool caution}) =>
      _saved(() => _app.completeFirstConsent(ageYears: ageYears, caution: caution));

  @override
  Future<Result<void>> completeUpgradeConsent({required int ageYears, required bool caution}) =>
      _saved(() => _app.completeUpgradeConsent(ageYears: ageYears, caution: caution));

  @override
  Future<Result<void>> saveBodyProfile(Profile profile) => _saved(() => _app.saveOnboardingBodyProfile(profile));

  @override
  Future<Result<bool>> withdrawConsentAndReset({bool deleteDriveBackup = false}) async {
    try {
      return Result.ok(await _app.withdrawConsentAndReset(deleteDriveBackup: deleteDriveBackup));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  /// `AppState` trả `false` khi chưa lưu được (đầy bộ nhớ, lỗi ghi).
  static Future<Result<void>> _saved(Future<bool> Function() save) async =>
      await save() ? const Result.ok(null) : const Result.error(StorageException('Chưa lưu được dữ liệu onboarding.'));
}
