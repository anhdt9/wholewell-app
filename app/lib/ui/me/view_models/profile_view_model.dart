/// ViewModel của màn Hồ sơ (`Tôi -> Hồ sơ`, nút `Sửa` ở dòng nhắc tuổi trên Hôm nay), PR 6.8b.
///
/// Điền sẵn hồ sơ và câu trả lời thận trọng từ cache cài đặt; gợi ý mức vận động từ buổi tập 7 ngày tới hôm nay (không
/// theo ngày đang xem, đặc tả audit-ux-2026-12-04, mục 17). Xóa toàn bộ dữ liệu dùng chung với Quyền riêng tư qua
/// `wipeAll`.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/onboarding_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/body_measure_validation.dart';

/// Lỗi của ô tuổi.
enum ProfileAgeIssue {
  /// Trống, không phải số hoặc lớn hơn 120.
  invalid,

  /// Nhỏ hơn tuổi tối thiểu của gói dữ liệu.
  tooYoung,
}

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required OnboardingRepository onboarding,
    required ReferencePack pack,
  }) : _settingsRepo = settings,
       _pack = pack {
    _settings = settings.watch(notifyListeners);
    _week = journalDay.watchActivityWeek(clock.now(), notifyListeners);
    save = Command1(_save);
    wipeAll = Command1((deleteDrive) => onboarding.withdrawConsentAndReset(deleteDriveBackup: deleteDrive));
  }

  final SettingsRepository _settingsRepo;
  final ReferencePack _pack;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<ActivityWeek> _week;

  /// Lưu hồ sơ và câu trả lời thận trọng.
  late final Command1<void, ({Profile profile, bool caution})> save;

  /// Xóa toàn bộ dữ liệu; tham số: xóa cả bản trên Google Drive. Kết quả `false` khi bản trên Drive chưa xóa được.
  late final Command1<bool, bool> wipeAll;

  /// Cache cài đặt đã đọc xong (để điền sẵn một lần).
  bool get loaded => _settings.loaded;

  bool _disposed = false;

  List<CacheHandle<Object?>?> get _loadHandles => [_settings];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads(_loadHandles);
    if (_disposed) return;
    notifyListeners();
  }

  /// null khi chưa có hồ sơ.
  Profile? get profile => _settings.value.profile;
  bool get caution => _settings.value.caution;
  int get minProfileAge => _pack.minProfileAge;

  /// Đang bật sao lưu Google Drive (hộp thoại xóa dữ liệu hỏi thêm có xóa bản trên Drive không).
  bool get driveEnabled => _settings.value.driveConsent != null;

  /// Gợi ý mức vận động từ 7 ngày tới hôm nay; null khi chưa đủ dữ liệu.
  ActivitySuggestion? get suggestion {
    final week = _week.value;
    return suggestActivityLevel(_pack, week.workouts, loggedDays: week.loggedDays);
  }

  /// Ngưỡng phút vận động vừa mỗi ngày của từng mức (quy tắc của app, từ gói dữ liệu).
  Map<String, double> get levelThresholds => _pack.palSuggestionThresholds;

  bool get busy => save.running || wipeAll.running;

  /// Lỗi của ô tuổi [raw]; null khi hợp lệ.
  ProfileAgeIssue? ageIssue(String raw) {
    final v = int.tryParse(raw.trim());
    if (v == null || v > 120) return ProfileAgeIssue.invalid;
    if (v < minProfileAge) return ProfileAgeIssue.tooYoung;
    return null;
  }

  /// Kiểm ba ô số và dựng hồ sơ để lưu; [profile] null khi có ô sai (màn hiện lỗi của từng ô). Rà soát sâu 09/12/2026,
  /// P2-10: quy tắc nằm ở ViewModel, không ở màn.
  ({ProfileAgeIssue? age, BodyMeasureValidation height, BodyMeasureValidation weight, Profile? profile}) checkProfile({
    required String age,
    required String height,
    required String weight,
    required Sex sex,
    required ActivityLevel level,
  }) {
    final a = ageIssue(age);
    final h = BodyMeasureValidation.validateHeight(height);
    final w = BodyMeasureValidation.validateWeight(weight);
    final ok = a == null && h.isValid && w.isValid;
    return (
      age: a,
      height: h,
      weight: w,
      profile: ok
          ? Profile(
              ageYears: int.parse(age.trim()),
              sex: sex,
              heightCm: h.value!,
              weightKg: w.value!,
              activityLevel: level,
            )
          : null,
    );
  }

  Future<Result<void>> _save(({Profile profile, bool caution}) p) =>
      _settingsRepo.saveProfile(p.profile, caution: p.caution);

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    _week.cancel();
    save.dispose();
    wipeAll.dispose();
    super.dispose();
  }
}
