/// Hồ sơ, đồng ý, cài đặt, trạng thái giao diện (ADR 0015, PR 5a-3b).
///
/// Không nhận `day` và chỉ có một mục cache: việc so `hidden_tip_day` với ngày đang xem do ViewModel làm.
library;

export 'ui_state_keys.dart';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/acknowledged_notices.dart';
import '../../domain/models/app_theme_mode.dart';
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'ui_state_keys.dart';
import 'ul_seen_store.dart';
import 'table_cache.dart';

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

  /// Đặt lịch xong thì mời bật nhắc giờ: đang tắt và chưa mời lần nào.
  bool get inviteReminders => notificationConsent == null && !uiState.containsKey(UiStateKeys.remindersInvited);

  /// Đọc to lời nhắc khi đến giờ uống (mặc định tắt).
  bool get reminderSpeech => uiState[UiStateKeys.reminderSpeech] == '1';

  static const empty = SettingsData();
}

Future<SettingsData> loadSettings(SettingsJournal journal, void _) async {
  const keys = [
    UiStateKeys.acknowledgedScheduleNotices,
    UiStateKeys.hiddenTipDay,
    UiStateKeys.seenUlNutrients,
    UiStateKeys.diarySort,
    UiStateKeys.vitaminDUnit,
    UiStateKeys.lastFileBackupAt,
    UiStateKeys.lastDriveBackupAt,
    UiStateKeys.backupReminderSnoozedUntil,
    UiStateKeys.lateReminderNoticeHidden,
    UiStateKeys.remindersInvited,
    UiStateKeys.upcomingDoseCard,
    UiStateKeys.todayWaterCard,
    UiStateKeys.todayEnergyCard,
    UiStateKeys.todayActivityCard,
    UiStateKeys.todayPlanCard,
    UiStateKeys.hiddenDoseSlot,
    UiStateKeys.lowStockNotice,
    UiStateKeys.reminderSpeech,
    UiStateKeys.themeMode,
    UiStateKeys.textScale,
    UiStateKeys.fabSide,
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
    // Một truy vấn cho mọi khóa trạng thái giao diện (rà soát P2-7).
    journal.getUiStates(keys),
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
    uiState: ui,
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

  /// Hiện hay ẩn thẻ lần uống trên Hôm nay khi chưa tới giờ uống.
  Future<Result<void>> setShowUpcomingDose(bool show);

  /// Hiện hay ẩn thẻ Nước uống trên Hôm nay (đặc tả today-compact, phần 4).
  Future<Result<void>> setShowWaterCard(bool show);

  /// Hiện hay ẩn thẻ Năng lượng trên Hôm nay (đặc tả today-compact, phần 4).
  Future<Result<void>> setShowEnergyCard(bool show);

  /// Hiện hay ẩn thẻ Vận động tuần này trên Hôm nay (đặc tả activity-weekly).
  Future<Result<void>> setShowActivityCard(bool show);

  /// Hiện hay ẩn thẻ "Buổi tập theo lịch" trên Hôm nay (thiết kế planner, đợt 4).
  Future<Result<void>> setShowPlanCard(bool show);

  /// Ghi là đã mời bật nhắc giờ, để lần đặt lịch sau không mời lại.
  Future<Result<void>> markRemindersInvited();

  /// Bật hay tắt thông báo chung "Có sản phẩm sắp hết" (đặc tả planner, đợt 2).
  Future<Result<void>> setLowStockNotice(bool on);

  /// Bật hay tắt đọc to lời nhắc khi đến giờ uống (đặc tả doc-to-nhac-uong).
  Future<Result<void>> setReminderSpeech(bool on);

  /// Giao diện sáng, tối hay theo máy.
  Future<Result<void>> setThemeMode(AppThemeMode mode);

  /// Cỡ chữ riêng của app (hệ số, 1 là 100%).
  Future<Result<void>> setTextScale(double scale);

  /// Ẩn thẻ của lần uống [slot] ("{ngày}|{phút trong ngày}") tới giờ uống; null thì bỏ ẩn.
  Future<Result<void>> setHiddenDoseSlot(String? slot);

  /// Lưu hồ sơ và câu trả lời chế độ thận trọng từ màn Hồ sơ; bỏ dòng nhắc "tuổi đã được cập nhật".
  Future<Result<void>> saveProfile(Profile profile, {required bool caution});

  /// Lưu Giờ trong ngày (giờ thức, ngủ, bữa chính, hiện tên sản phẩm trên thông báo).
  Future<Result<void>> saveDayTimes(DayTimesSettings dayTimes);

  /// Lưu đồng ý nhận thông báo nhắc giờ (bản nội dung [contentVersion]).
  Future<Result<void>> grantNotificationConsent(String contentVersion);

  /// Rút đồng ý nhận thông báo nhắc giờ.
  Future<Result<void>> withdrawNotificationConsent();

  /// "Đã hiểu" các loại lưu ý lịch [ruleIds]: không lên Hôm nay nữa, chỉ còn trong chuông.
  Future<Result<void>> acknowledgeScheduleNotices(Iterable<String> ruleIds);

  /// Ẩn thẻ "Bạn có biết" trong ngày [day] (`YYYY-MM-DD`).
  Future<Result<void>> hideTipForDay(String day);

  /// "Để sau" ở thẻ nhắc sao lưu: ẩn nhắc tới [until].
  Future<Result<void>> snoozeBackupReminder(DateTime until);

  /// Ẩn thẻ "Nhắc giờ có thể trễ" ([hidden] true, nút "Để sau") hay bỏ ghi nhớ đó. Đang đúng như yêu cầu thì không
  /// ghi.
  Future<Result<void>> setLateReminderNoticeHidden({required bool hidden});

  /// Ghi đã đọc các chất vượt giới hạn [nutrientIds] (id theo cờ) trong ngày của [at]; bỏ qua khi không phải hôm
  /// nay (đặc tả alerts-improve-1, mục D).
  Future<Result<void>> markUlSeen(DateTime at, Iterable<String> nutrientIds);

  /// Nút "Đánh dấu đã đọc" của bảng chuông (đặc tả alerts-mark-all-read): ghi đã đọc [nutrientIds] trong ngày của
  /// [at] và các loại lưu ý lịch [noticeRules], trong **một** giao dịch (rà soát chất lượng, P2-2).
  Future<Result<void>> markAlertsRead(
    DateTime at,
    Iterable<String> nutrientIds, {
    Iterable<String> noticeRules = const [],
  });

  /// Lưu cách xếp Nhật ký ngày: [byTime] true là theo giờ, false là theo bữa (đặc tả diary-sort).
  Future<Result<void>> setDiarySort({required bool byTime});

  /// Lưu đơn vị hiện vitamin D: [iu] true là IU, false là mcg (đặc tả ui-batch-3, mục C).
  Future<Result<void>> setVitaminDUnit({required bool iu});

  /// Lưu bên đặt nút tròn ghi món, thêm sản phẩm: [left] true là bên trái, false là bên phải (mặc định).
  Future<Result<void>> setFabLeft({required bool left});

  /// Bỏ dòng nhắc "tuổi trong hồ sơ đã được cập nhật".
  Future<Result<void>> dismissAgeBumpedNotice();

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
  Future<Result<void>> setHideCalories(bool hide) => writeJournal(_db, (j) => j.saveHideCalories(hide));

  @override
  Future<Result<void>> setShowTipCard(bool show) => writeJournal(_db, (j) => j.saveShowTipCard(show));

  @override
  Future<Result<void>> setShowUpcomingDose(bool show) => writeJournal(
    _db,
    (j) => show ? j.deleteUiState(UiStateKeys.upcomingDoseCard) : j.setUiState(UiStateKeys.upcomingDoseCard, '0'),
  );

  @override
  Future<Result<void>> setShowWaterCard(bool show) => _setCardShown(UiStateKeys.todayWaterCard, show);

  @override
  Future<Result<void>> setShowEnergyCard(bool show) => _setCardShown(UiStateKeys.todayEnergyCard, show);

  @override
  Future<Result<void>> setShowPlanCard(bool show) => _setCardShown(UiStateKeys.todayPlanCard, show);

  /// Thẻ mặc định tắt: bật ghi `1`, tắt xóa khóa.
  @override
  Future<Result<void>> setShowActivityCard(bool show) => writeJournal(
    _db,
    (j) => show ? j.setUiState(UiStateKeys.todayActivityCard, '1') : j.deleteUiState(UiStateKeys.todayActivityCard),
  );

  /// Bật: xóa khóa (mặc định là hiện); tắt: ghi `0`.
  Future<Result<void>> _setCardShown(String key, bool show) =>
      writeJournal(_db, (j) => show ? j.deleteUiState(key) : j.setUiState(key, '0'));

  @override
  Future<Result<void>> setThemeMode(AppThemeMode mode) => writeJournal(
    _db,
    (j) => mode == AppThemeMode.system
        ? j.deleteUiState(UiStateKeys.themeMode)
        : j.setUiState(UiStateKeys.themeMode, mode.stored!),
  );

  @override
  Future<Result<void>> setTextScale(double scale) =>
      writeJournal(_db, (j) => j.setUiState(UiStateKeys.textScale, '$scale'));

  @override
  Future<Result<void>> setLowStockNotice(bool on) => writeJournal(
    _db,
    (j) => on ? j.deleteUiState(UiStateKeys.lowStockNotice) : j.setUiState(UiStateKeys.lowStockNotice, '0'),
  );

  @override
  Future<Result<void>> setReminderSpeech(bool on) => writeJournal(
    _db,
    (j) => on ? j.setUiState(UiStateKeys.reminderSpeech, '1') : j.deleteUiState(UiStateKeys.reminderSpeech),
  );

  @override
  Future<Result<void>> setHiddenDoseSlot(String? slot) => writeJournal(
    _db,
    (j) => slot == null ? j.deleteUiState(UiStateKeys.hiddenDoseSlot) : j.setUiState(UiStateKeys.hiddenDoseSlot, slot),
  );

  @override
  Future<Result<void>> saveProfile(Profile profile, {required bool caution}) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      await j.saveProfileWithCaution(profile, caution: caution);
      await j.clearAgeBumpedNotice();
    }),
  );

  @override
  Future<Result<void>> saveDayTimes(DayTimesSettings dayTimes) =>
      writeJournal(_db, (j) => j.saveDayTimesSettings(dayTimes));

  @override
  Future<Result<void>> grantNotificationConsent(String contentVersion) =>
      writeJournal(_db, (j) => j.grantNotificationConsent(contentVersion));

  @override
  Future<Result<void>> withdrawNotificationConsent() => writeJournal(_db, (j) => j.withdrawNotificationConsent());

  @override
  Future<Result<void>> markRemindersInvited() =>
      writeJournal(_db, (j) => j.setUiState(UiStateKeys.remindersInvited, '1'));

  @override
  Future<Result<void>> acknowledgeScheduleNotices(Iterable<String> ruleIds) =>
      writeJournal(_db, (j) => j.transaction(() => _acknowledgeNotices(j, ruleIds)));

  static Future<void> _acknowledgeNotices(SettingsJournal j, Iterable<String> ruleIds) async {
    if (ruleIds.isEmpty) return;
    const key = UiStateKeys.acknowledgedScheduleNotices;
    await j.setUiState(key, acknowledgeNoticeRules(await j.getUiState(key), ruleIds));
  }

  @override
  Future<Result<void>> hideTipForDay(String day) =>
      writeJournal(_db, (j) => j.setUiState(UiStateKeys.hiddenTipDay, day));

  @override
  Future<Result<void>> snoozeBackupReminder(DateTime until) => writeJournal(
    _db,
    (j) => j.setUiState(UiStateKeys.backupReminderSnoozedUntil, '${until.toUtc().millisecondsSinceEpoch}'),
  );

  @override
  Future<Result<void>> setLateReminderNoticeHidden({required bool hidden}) => writeJournal(_db, (j) async {
    // Được gọi mỗi lần đọc quyền: chỉ ghi khi đổi, để không làm mới cache vô ích.
    final current = await j.getUiState(UiStateKeys.lateReminderNoticeHidden);
    if (hidden == (current != null)) return;
    await (hidden
        ? j.setUiState(UiStateKeys.lateReminderNoticeHidden, '1')
        : j.deleteUiState(UiStateKeys.lateReminderNoticeHidden));
  });

  @override
  Future<Result<void>> markUlSeen(DateTime at, Iterable<String> nutrientIds) =>
      writeJournal(_db, (j) => markUlSeenInJournal(j, at, nutrientIds));

  @override
  Future<Result<void>> markAlertsRead(
    DateTime at,
    Iterable<String> nutrientIds, {
    Iterable<String> noticeRules = const [],
  }) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      await markUlSeenInJournal(j, at, nutrientIds);
      await _acknowledgeNotices(j, noticeRules);
    }),
  );

  @override
  Future<Result<void>> setVitaminDUnit({required bool iu}) =>
      writeJournal(_db, (j) => j.setUiState(UiStateKeys.vitaminDUnit, iu ? 'iu' : 'ug'));

  @override
  Future<Result<void>> setFabLeft({required bool left}) =>
      writeJournal(_db, (j) => left ? j.setUiState(UiStateKeys.fabSide, 'left') : j.deleteUiState(UiStateKeys.fabSide));

  @override
  Future<Result<void>> setDiarySort({required bool byTime}) =>
      writeJournal(_db, (j) => j.setUiState(UiStateKeys.diarySort, byTime ? 'time' : 'meal'));

  @override
  Future<Result<void>> dismissAgeBumpedNotice() => writeJournal(_db, (j) => j.clearAgeBumpedNotice());

  @override
  Future<void> dispose() => _cache.dispose();
}
