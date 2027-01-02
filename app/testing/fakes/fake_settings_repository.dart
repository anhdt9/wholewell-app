/// Bản giả của `SettingsRepository` (refactor-plan 3.6): giữ cài đặt trong bộ nhớ, ghi lỗi theo ý test.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/domain/acknowledged_notices.dart';
import 'package:wholewell/domain/models/app_theme_mode.dart';
import 'package:wholewell/domain/ul_seen.dart';

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([SettingsData initial = SettingsData.empty]) : _data = initial;

  SettingsData _data;

  /// Lỗi trả cho lần ghi kế tiếp (null: ghi được).
  Exception? nextWriteError;

  /// Có thì mọi lần ghi chờ tới khi xong, để test trạng thái "đang lưu".
  Future<void>? writeGate;

  /// Số người đang nghe.
  int get watchers => _handles.length;

  final _handles = <_FakeHandle>[];

  SettingsData get data => _data;

  /// Đổi dữ liệu như khi bảng bị ghi; báo mọi người nghe.
  set data(SettingsData v) {
    _data = v;
    for (final h in _handles.toList()) {
      h.onChange();
    }
  }

  @override
  CacheHandle<SettingsData> watch(VoidCallback onChange) {
    final h = _FakeHandle(this, onChange);
    _handles.add(h);
    return h;
  }

  @override
  Future<SettingsData> read() async => _data;

  @override
  Future<Result<void>> setHideCalories(bool hide) async => _write(() => data = _copy(hideCalories: hide));

  @override
  Future<Result<void>> setShowTipCard(bool show) async => _write(() => data = _copy(showTipCard: show));

  @override
  Future<Result<void>> setShowUpcomingDose(bool show) async => _write(() {
    writes.add('upcomingDose:${show ? 'show' : 'hide'}');
    _setUi(UiStateKeys.upcomingDoseCard, show ? null : '0');
  });

  @override
  Future<Result<void>> setShowWaterCard(bool show) async => _write(() {
    writes.add('waterCard:${show ? 'show' : 'hide'}');
    _setUi(UiStateKeys.todayWaterCard, show ? null : '0');
  });

  @override
  Future<Result<void>> setShowPlanCard(bool show) async => _write(() {
    writes.add('planCard:${show ? 'show' : 'hide'}');
    _setUi(UiStateKeys.todayPlanCard, show ? null : '0');
  });

  @override
  Future<Result<void>> setShowActivityCard(bool show) async => _write(() {
    writes.add('activityCard:${show ? 'show' : 'hide'}');
    _setUi(UiStateKeys.todayActivityCard, show ? '1' : null);
  });

  @override
  Future<Result<void>> setShowEnergyCard(bool show) async => _write(() {
    writes.add('energyCard:${show ? 'show' : 'hide'}');
    _setUi(UiStateKeys.todayEnergyCard, show ? null : '0');
  });

  @override
  Future<Result<void>> setTextScale(double scale) async => _write(() {
    writes.add('textScale:$scale');
    _setUi(UiStateKeys.textScale, '$scale');
  });

  @override
  Future<Result<void>> setThemeMode(AppThemeMode mode) async => _write(() {
    writes.add('theme:${mode.name}');
    _setUi(UiStateKeys.themeMode, mode.stored);
  });

  @override
  Future<Result<void>> setLowStockNotice(bool on) async => _write(() {
    writes.add('lowStock:${on ? 'on' : 'off'}');
    _setUi(UiStateKeys.lowStockNotice, on ? null : '0');
  });

  @override
  Future<Result<void>> setReminderSpeech(bool on) async => _write(() {
    writes.add('reminderSpeech:${on ? 'on' : 'off'}');
    _setUi(UiStateKeys.reminderSpeech, on ? '1' : null);
  });

  @override
  Future<Result<void>> setHiddenDoseSlot(String? slot) async => _write(() {
    writes.add('hiddenDose:${slot ?? ''}');
    _setUi(UiStateKeys.hiddenDoseSlot, slot);
  });

  /// Ghi một khóa trạng thái giao diện; [value] null thì xóa khóa.
  void _setUi(String key, String? value) {
    final ui = {..._data.uiState}..remove(key);
    data = _copy(uiState: {...ui, key: ?value});
  }

  /// Lần ghi đã nhận, theo thứ tự (vd. `profile:30:caution=false`, `dayTimes`, `notifications:grant:notif-1`).
  final writes = <String>[];

  @override
  Future<Result<void>> saveProfile(Profile profile, {required bool caution}) async => _write(() {
    writes.add('profile:${profile.ageYears}:caution=$caution');
    data = _copy(profile: profile, caution: caution, clearAgeBumped: true);
  });

  @override
  Future<Result<void>> saveDayTimes(DayTimesSettings dayTimes) async => _write(() {
    writes.add('dayTimes');
    data = _copy(dayTimes: dayTimes);
  });

  @override
  Future<Result<void>> grantNotificationConsent(String contentVersion) async => _write(() {
    writes.add('notifications:grant:$contentVersion');
    data = _copy(notificationConsent: HealthConsentStatus(contentVersion, clock.now()));
  });

  @override
  Future<Result<void>> withdrawNotificationConsent() async => _write(() {
    writes.add('notifications:withdraw');
    data = _copy(withdrawNotifications: true);
  });

  @override
  Future<Result<void>> markRemindersInvited() async => _write(() {
    writes.add('remindersInvited');
    data = _copy(uiState: {..._data.uiState, UiStateKeys.remindersInvited: '1'});
  });

  @override
  Future<Result<void>> acknowledgeScheduleNotices(Iterable<String> ruleIds) async => _write(() {
    writes.add('noticesOk:${ruleIds.join(',')}');
    const key = UiStateKeys.acknowledgedScheduleNotices;
    _setUi(key, acknowledgeNoticeRules(_data.uiState[key], ruleIds));
  });

  @override
  Future<Result<void>> hideTipForDay(String day) async => _write(() {
    writes.add('hideTip:$day');
    data = _copy(uiState: {..._data.uiState, UiStateKeys.hiddenTipDay: day});
  });

  @override
  Future<Result<void>> snoozeBackupReminder(DateTime until) async => _write(() {
    writes.add('snoozeBackup');
    data = _copy(
      uiState: {..._data.uiState, UiStateKeys.backupReminderSnoozedUntil: '${until.toUtc().millisecondsSinceEpoch}'},
    );
  });

  @override
  Future<Result<void>> setLateReminderNoticeHidden({required bool hidden}) async {
    if (hidden == _data.uiState.containsKey(UiStateKeys.lateReminderNoticeHidden)) return const Result.ok(null);
    return _write(() {
      writes.add('lateReminderNotice:${hidden ? 'hide' : 'show'}');
      final ui = {..._data.uiState};
      if (hidden) {
        ui[UiStateKeys.lateReminderNoticeHidden] = '1';
      } else {
        ui.remove(UiStateKeys.lateReminderNoticeHidden);
      }
      data = _copy(uiState: ui);
    });
  }

  @override
  Future<Result<void>> markUlSeen(DateTime at, Iterable<String> nutrientIds) async => _write(() {
    final day = dayKey(at);
    if (day != dayKey(clock.now())) return;
    final ids = {...seenUlIdsFor(_data.uiState[UiStateKeys.seenUlNutrients], day), ...nutrientIds};
    writes.add('ulSeen:${(ids.toList()..sort()).join(',')}');
    data = _copy(uiState: {..._data.uiState, UiStateKeys.seenUlNutrients: encodeSeenUl(day, ids)});
  });

  @override
  Future<Result<void>> markAlertsRead(
    DateTime at,
    Iterable<String> nutrientIds, {
    Iterable<String> noticeRules = const [],
  }) async => _write(() {
    final day = dayKey(at);
    final ui = {..._data.uiState};
    if (day == dayKey(clock.now()) && nutrientIds.isNotEmpty) {
      ui[UiStateKeys.seenUlNutrients] = encodeSeenUl(day, {
        ...seenUlIdsFor(ui[UiStateKeys.seenUlNutrients], day),
        ...nutrientIds,
      });
    }
    const key = UiStateKeys.acknowledgedScheduleNotices;
    if (noticeRules.isNotEmpty) ui[key] = acknowledgeNoticeRules(ui[key], noticeRules);
    writes.add('alertsRead:${nutrientIds.join(',')}:${noticeRules.join(',')}');
    data = _copy(uiState: ui);
  });

  @override
  Future<Result<void>> setVitaminDUnit({required bool iu}) async => _write(() {
    writes.add('vitDUnit:${iu ? 'iu' : 'ug'}');
    data = _copy(uiState: {..._data.uiState, UiStateKeys.vitaminDUnit: iu ? 'iu' : 'ug'});
  });

  @override
  Future<Result<void>> setFabLeft({required bool left}) async => _write(() {
    writes.add('fab:${left ? 'left' : 'right'}');
    _setUi(UiStateKeys.fabSide, left ? 'left' : null);
  });

  @override
  Future<Result<void>> setDiarySort({required bool byTime}) async => _write(() {
    writes.add('diarySort:${byTime ? 'time' : 'meal'}');
    data = _copy(uiState: {..._data.uiState, UiStateKeys.diarySort: byTime ? 'time' : 'meal'});
  });

  @override
  Future<Result<void>> dismissAgeBumpedNotice() async => _write(() {
    writes.add('ageBumped:dismiss');
    data = _copy(clearAgeBumped: true);
  });

  Future<Result<void>> _write(void Function() apply) async {
    if (writeGate case final gate?) await gate;
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    apply();
    return const Result.ok(null);
  }

  SettingsData _copy({
    bool? hideCalories,
    bool? showTipCard,
    Profile? profile,
    bool? caution,
    bool clearAgeBumped = false,
    DayTimesSettings? dayTimes,
    HealthConsentStatus? notificationConsent,
    bool withdrawNotifications = false,
    Map<String, String>? uiState,
  }) {
    var times = dayTimes ?? _data.dayTimes;
    if (showTipCard != null) times = times.copyWith(showTipCard: showTipCard);
    final cp = _data.consentProfile;
    return SettingsData(
      profile: profile ?? _data.profile,
      hideCalories: hideCalories ?? _data.hideCalories,
      consentProfile: caution == null
          ? cp
          : (
              ageYears: profile?.ageYears ?? cp?.ageYears ?? 0,
              ageEnteredOn: cp?.ageEnteredOn ?? '',
              sex: profile?.sex ?? cp?.sex,
              caution: caution,
              cautionAnsweredOn: cp?.cautionAnsweredOn ?? '',
            ),
      dayTimes: times,
      healthConsent: _data.healthConsent,
      notificationConsent: withdrawNotifications ? null : notificationConsent ?? _data.notificationConsent,
      driveConsent: _data.driveConsent,
      ageBumpedNotice: clearAgeBumped ? null : _data.ageBumpedNotice,
      uiState: uiState ?? _data.uiState,
    );
  }

  @override
  Future<void> dispose() async => _handles.clear();
}

class _FakeHandle implements CacheHandle<SettingsData> {
  _FakeHandle(this._repo, this.onChange);

  final FakeSettingsRepository _repo;
  final VoidCallback onChange;

  @override
  SettingsData get value => _repo._data;

  @override
  bool get loaded => true;

  @override
  Object? get error => null;

  @override
  Future<SettingsData> refresh() async => _repo._data;

  @override
  void cancel() => _repo._handles.remove(this);
}
