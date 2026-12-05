/// ViewModel của onboarding (PR 6.3): Chào mừng → Điều kiện → Đồng ý (lần đầu hoặc nâng cấp từ khung tạm) và Hồ sơ
/// cơ thể 3/3. Mỗi route (`/welcome`, `/upgrade-consent`, `/body-profile`) tạo một bản riêng.
///
/// Luật điều kiện (tuổi tối thiểu; nữ thì không mang thai, không cho con bú) nằm ở đây; màn chỉ giữ ô nhập và bước
/// đang hiện.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../domain/models/pending_delete_outcome.dart';
import '../../../data/repositories/onboarding_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';

class OnboardingViewModel extends ChangeNotifier {
  OnboardingViewModel({
    required OnboardingRepository onboarding,
    required BackupRepository backup,
    required SettingsRepository settings,
    required ReferencePack pack,
    this.upgrade = false,
  }) : _onboarding = onboarding,
       _backup = backup,
       _settingsRepo = settings,
       _pack = pack {
    _settings = settings.watch(notifyListeners);
    _backup.addListener(notifyListeners);
    submitConsent = Command1(_submitConsent);
    wipeAll = Command0(_onboarding.withdrawConsentAndReset);
    saveBodyProfile = Command1(_saveBodyProfile);
    resolvePendingDriveDelete = Command1(
      (interactive) => _backup.resolvePendingDriveDelete(interactiveSignIn: interactive),
    );
    confirmPendingDriveDelete = Command1((confirm) => _backup.confirmPendingDriveDelete(confirm: confirm));
  }

  final OnboardingRepository _onboarding;
  final BackupRepository _backup;
  final SettingsRepository _settingsRepo;
  final ReferencePack _pack;
  late final CacheHandle<SettingsData> _settings;

  /// Luồng nâng cấp CSDL `khung-tam-0` (không có Chào mừng; không đồng ý thì xóa dữ liệu cũ).
  final bool upgrade;

  /// Lưu đồng ý (lần đầu hoặc nâng cấp theo [upgrade]).
  late final Command1<void, ({int ageYears, Sex sex, bool caution})> submitConsent;

  /// Rút đồng ý và xóa toàn bộ dữ liệu (luồng nâng cấp).
  late final Command0<bool> wipeAll;

  /// Lưu hồ sơ cơ thể ở bước 3/3; tuổi lấy từ bước Điều kiện.
  late final Command1<void, ({Sex sex, double heightCm, double weightKg, ActivityLevel level})> saveBodyProfile;

  /// Thẻ chờ xóa Drive trên Chào mừng: `true` đăng nhập lại để xóa, `false` bỏ cờ. Kết quả `true` khi xong.
  late final Command1<PendingDeleteOutcome, bool> resolvePendingDriveDelete;

  /// Trả lời hộp xác nhận xóa bản trên Drive (sau `needsConfirm`).
  late final Command1<PendingDeleteOutcome, bool> confirmPendingDriveDelete;

  int get minProfileAge => _onboarding.minProfileAge;

  /// Ngưỡng phút vận động vừa mỗi ngày của từng mức, cho mô tả mức vận động ở bước 3/3.
  Map<String, double> get levelThresholds => _pack.palSuggestionThresholds;
  bool get canRestore => _backup.canRestoreFromFile;
  bool get pendingDriveDelete => _backup.pendingDriveDelete;
  bool get pendingDriveDeleteNeedsReauth => _backup.pendingDriveDeleteNeedsReauth;
  bool get pendingDriveDeleteWrongAccount => _backup.pendingDriveDeleteWrongAccount;

  /// Cache cài đặt đã đọc xong (để điền sẵn tuổi, hồ sơ một lần).
  bool get settingsLoaded => _settings.loaded;

  /// Tuổi đã khai ở bước Điều kiện (điền sẵn khi nâng cấp).
  int? get consentAgeYears => _settings.value.consentProfile?.ageYears;

  /// Giới tính đã khai (ở bước Điều kiện, hoặc trong hồ sơ đã có); null ở dữ liệu tạo khi chưa hỏi.
  Sex? get knownSex => _settings.value.consentProfile?.sex ?? _settings.value.profile?.sex;

  /// Hồ sơ đã có (tiếp tục bước 3/3 đang dở).
  Profile? get profile => _settings.value.profile;

  /// Tuổi hợp lệ (1–120) từ ô nhập; null khi trống hoặc sai.
  static int? parseAge(String raw) {
    final v = int.tryParse(raw.trim());
    return v == null || v < 1 || v > 120 ? null : v;
  }

  /// Ô tuổi đã nhập nhưng sai (trống thì chưa báo).
  static bool ageTextInvalid(String raw) => raw.trim().isNotEmpty && parseAge(raw) == null;

  /// Câu mang thai, cho con bú chỉ hỏi khi đã chọn Nữ.
  static bool asksPregnancy(Sex? sex) => sex == Sex.female;

  /// Dùng được app ở MVP: đủ tuổi tối thiểu; nữ phải trả lời không mang thai, không cho con bú. Với nam,
  /// [pregnantOrLactating] không được xét.
  bool isEligible({required int ageYears, required Sex sex, required bool? pregnantOrLactating}) =>
      ageYears >= minProfileAge && (!asksPregnancy(sex) || pregnantOrLactating == false);

  Future<Result<void>> _submitConsent(({int ageYears, Sex sex, bool caution}) a) => upgrade
      ? _onboarding.completeUpgradeConsent(ageYears: a.ageYears, sex: a.sex, caution: a.caution)
      : _onboarding.completeFirstConsent(ageYears: a.ageYears, sex: a.sex, caution: a.caution);

  Future<Result<void>> _saveBodyProfile(({Sex sex, double heightCm, double weightKg, ActivityLevel level}) a) async {
    // Đọc mới (không lấy cache) như trước: tuổi vừa ghi ở bước Đồng ý.
    final age = (await _settingsRepo.read()).consentProfile?.ageYears ?? minProfileAge;
    return _onboarding.saveBodyProfile(
      Profile(ageYears: age, sex: a.sex, heightCm: a.heightCm, weightKg: a.weightKg, activityLevel: a.level),
    );
  }

  @override
  void dispose() {
    _settings.cancel();
    _backup.removeListener(notifyListeners);
    submitConsent.dispose();
    wipeAll.dispose();
    saveBodyProfile.dispose();
    resolvePendingDriveDelete.dispose();
    confirmPendingDriveDelete.dispose();
    super.dispose();
  }
}
