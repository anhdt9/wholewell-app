/// Đồng ý lần đầu, nâng cấp từ khung tạm, hồ sơ cơ thể lúc onboarding (PR 6.3).
///
/// Tới PR 6.9, bản thật là `AppStateOnboardingRepository` (lớp chuyển tiếp, refactor-plan mục 6): tạo CSDL và đổi
/// bước của phiên còn ở `AppState`.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';

abstract interface class OnboardingRepository {
  /// Tuổi tối thiểu tạo hồ sơ, đọc từ gói dữ liệu.
  int get minProfileAge;

  /// Lưu đồng ý lần đầu: tạo khóa và CSDL (chỉ sau khi người dùng đồng ý).
  Future<Result<void>> completeFirstConsent({required int ageYears, required bool caution});

  /// Nâng cấp CSDL `khung-tam-0`: ghi đồng ý mới cùng tuổi và câu trả lời thận trọng.
  Future<Result<void>> completeUpgradeConsent({required int ageYears, required bool caution});

  /// Lưu hồ sơ cơ thể ở bước 3/3; xong thì phiên sang màn chính.
  Future<Result<void>> saveBodyProfile(Profile profile);

  /// Rút đồng ý và xóa toàn bộ dữ liệu trên máy; [deleteDriveBackup] xóa cả bản trên Google Drive. Trả `false` khi
  /// bản trên Drive chưa xóa được (đã ghi cờ chờ xóa để thử lại).
  Future<Result<bool>> withdrawConsentAndReset({bool deleteDriveBackup = false});
}
