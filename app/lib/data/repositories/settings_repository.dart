/// Hồ sơ, đồng ý, cài đặt, trạng thái giao diện (ADR 0015, PR 5a-3b).
///
/// Không nhận `day` và chỉ có một mục cache: việc so `hidden_tip_day` với ngày đang xem do ViewModel làm.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'table_cache.dart';

/// Khóa `ui_state` mà app đọc.
abstract final class UiStateKeys {
  static const dismissedScheduleNoticeSig = 'dismissed_schedule_notice_sig';
  static const hiddenTipDay = 'hidden_tip_day';
  static const lastFileBackupAt = 'last_file_backup_at';
  static const lastDriveBackupAt = 'last_drive_backup_at';
}

class SettingsData {
  const SettingsData({
    this.profile,
    this.hideCalories,
    this.consentProfile,
    this.dayTimes = const DayTimesSettings(),
    this.healthConsent,
    this.notificationConsent,
    this.driveConsent,
    this.ageBumpedNotice,
    this.uiState = const {},
  });

  /// null khi chưa xong Hồ sơ cơ thể.
  final Profile? profile;

  /// null: chưa chọn.
  final bool? hideCalories;
  final ConsentProfileState? consentProfile;
  final DayTimesSettings dayTimes;
  final HealthConsentStatus? healthConsent;
  final HealthConsentStatus? notificationConsent;
  final HealthConsentStatus? driveConsent;
  final int? ageBumpedNotice;

  /// Giá trị của các khóa trong [UiStateKeys] (khóa chưa có thì không có trong map).
  final Map<String, String> uiState;

  bool get caution => consentProfile?.caution ?? false;

  static const empty = SettingsData();
}

Future<SettingsData> loadSettings(JournalRepository journal, void _) async {
  const keys = [
    UiStateKeys.dismissedScheduleNoticeSig,
    UiStateKeys.hiddenTipDay,
    UiStateKeys.lastFileBackupAt,
    UiStateKeys.lastDriveBackupAt,
  ];
  final (profile, hide, consentProfile, dayTimes, health, notifications, drive, ageBumped, ui) = await (
    journal.loadProfile(),
    journal.loadHideCalories(),
    journal.loadConsentProfile(),
    journal.loadDayTimesSettings(),
    journal.latestHealthConsent(),
    journal.latestNotificationConsent(),
    journal.latestDriveConsent(),
    journal.loadAgeBumpedNotice(),
    Future.wait([for (final k in keys) journal.getUiState(k)]),
  ).wait;
  return SettingsData(
    profile: profile,
    hideCalories: hide,
    consentProfile: consentProfile,
    dayTimes: dayTimes,
    healthConsent: health,
    notificationConsent: notifications,
    driveConsent: drive,
    ageBumpedNotice: ageBumped,
    uiState: {
      for (var i = 0; i < keys.length; i++)
        if (ui[i] != null) keys[i]: ui[i]!,
    },
  );
}

abstract interface class SettingsRepository {
  static const reads = {JournalTables.profile, JournalTables.consents, JournalTables.settings, JournalTables.uiState};

  CacheHandle<SettingsData> watch(VoidCallback onChange);

  Future<SettingsData> read();

  /// Ẩn hay hiện số calo.
  Future<Result<void>> setHideCalories(bool hide);

  /// Hiện hay ẩn thẻ "Bạn có biết" trên Hôm nay.
  Future<Result<void>> setShowTipCard(bool show);

  Future<void> dispose();
}

class CachedSettingsRepository implements SettingsRepository {
  CachedSettingsRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(db: db, reads: SettingsRepository.reads, load: loadSettings, empty: SettingsData.empty);

  final JournalDbService _db;
  final TableCache<void, SettingsData> _cache;

  @override
  CacheHandle<SettingsData> watch(VoidCallback onChange) => _cache.listen(null, onChange);

  @override
  Future<SettingsData> read() => _cache.read(null);

  @override
  Future<Result<void>> setHideCalories(bool hide) => _write((j) => j.saveHideCalories(hide));

  @override
  Future<Result<void>> setShowTipCard(bool show) => _write((j) => j.saveShowTipCard(show));

  /// Ghi qua kết nối hiện tại; lỗi ghi trả [StorageException] (ADR 0006). Cache tự làm mới theo bảng (ADR 0015).
  Future<Result<void>> _write(Future<void> Function(JournalRepository journal) write) async {
    final j = _db.journal;
    if (j == null) return const Result.error(StorageException('Chưa mở dữ liệu trên máy.'));
    try {
      await write(j);
      return const Result.ok(null);
    } on StorageFullException catch (e) {
      return Result.error(StorageException('Bộ nhớ máy đầy.', full: true, cause: e));
    } on JournalStorageException catch (e) {
      return Result.error(StorageException('Không ghi được dữ liệu.', cause: e));
    }
  }

  @override
  Future<void> dispose() => _cache.dispose();
}
