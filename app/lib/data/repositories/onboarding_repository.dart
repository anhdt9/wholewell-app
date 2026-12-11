/// Đồng ý lần đầu, nâng cấp từ khung tạm, hồ sơ cơ thể lúc onboarding (PR 6.3); mở lại hoặc xóa dữ liệu khi CSDL
/// chưa mở được (PR 6.9c).
///
/// Bản thật `JournalOnboardingRepository` (PR 6.9b): tạo CSDL và đổi bước của phiên qua `SessionLifecycle`.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../services/drive_service.dart';
import '../services/journal_db_service.dart';
import '../services/session_lifecycle.dart';
import 'journal_write.dart';
import 'ui_state_keys.dart';

abstract interface class OnboardingRepository {
  /// Tuổi tối thiểu tạo hồ sơ, đọc từ gói dữ liệu.
  int get minProfileAge;

  /// Lưu đồng ý lần đầu: tạo khóa và CSDL (chỉ sau khi người dùng đồng ý).
  Future<Result<void>> completeFirstConsent({required int ageYears, required Sex sex, required bool caution});

  /// Nâng cấp CSDL `khung-tam-0`: ghi đồng ý mới cùng tuổi, giới tính và câu trả lời thận trọng.
  Future<Result<void>> completeUpgradeConsent({required int ageYears, required Sex sex, required bool caution});

  /// Lưu hồ sơ cơ thể ở bước 3/3; xong thì phiên sang màn chính.
  Future<Result<void>> saveBodyProfile(Profile profile);

  /// Rút đồng ý và xóa toàn bộ dữ liệu trên máy; [deleteDriveBackup] xóa cả bản trên Google Drive. Trả `false` khi
  /// bản trên Drive chưa xóa được (đã ghi cờ chờ xóa để thử lại).
  Future<Result<bool>> withdrawConsentAndReset({bool deleteDriveBackup = false});

  /// Mở lại dữ liệu trên máy (màn lỗi khóa, thiếu dung lượng: "Thử lại").
  Future<Result<void>> retryOpen();
}

class JournalOnboardingRepository implements OnboardingRepository {
  JournalOnboardingRepository({
    required JournalDbService db,
    required DriveService drive,
    required SessionLifecycle lifecycle,
    required this.minProfileAge,
  }) : _db = db,
       _drive = drive,
       _lifecycle = lifecycle;

  final JournalDbService _db;
  final DriveService _drive;
  final SessionLifecycle _lifecycle;

  @override
  final int minProfileAge;

  static const _notSaved = Result<void>.error(StorageException('Chưa lưu được dữ liệu onboarding.'));

  @override
  Future<Result<void>> completeFirstConsent({required int ageYears, required Sex sex, required bool caution}) async =>
      await _lifecycle.createForConsent(
        ConsentInput(contentVersion: mvpConsentVersion, ageYears: ageYears, sex: sex, caution: caution),
      )
      ? const Result.ok(null)
      : _notSaved;

  @override
  Future<Result<void>> completeUpgradeConsent({required int ageYears, required Sex sex, required bool caution}) async =>
      await _lifecycle.upgradeConsent(ageYears: ageYears, sex: sex, caution: caution)
      ? const Result.ok(null)
      : _notSaved;

  @override
  Future<Result<void>> saveBodyProfile(Profile profile) async {
    final res = await writeJournal(
      _db,
      (j) => j.transaction(() async {
        await j.saveProfile(profile);
        if (await j.loadHideCalories() == null) await j.saveHideCalories(false);
        // Người cài mới: thẻ Vận động tuần này bật sẵn (đặc tả activity-weekly, câu hỏi 2).
        await j.setUiState(UiStateKeys.todayActivityCard, '1');
        await j.saveOnboardingStep(OnboardingStep.done);
      }),
    );
    if (res is Err) return _notSaved;
    await _lifecycle.completeOnboarding();
    return const Result.ok(null);
  }

  @override
  Future<Result<bool>> withdrawConsentAndReset({bool deleteDriveBackup = false}) async {
    try {
      final remoteCleared = !deleteDriveBackup || await _drive.deleteAllRemote();
      await _lifecycle.clear();
      return Result.ok(remoteCleared);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<void>> retryOpen() async {
    try {
      await _lifecycle.start();
      return const Result.ok(null);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }
}
