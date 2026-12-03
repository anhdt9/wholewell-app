/// ViewModel của tab Tôi và màn Hiển thị (refactor-plan GĐ6, PR 6.1: mẫu ViewModel và `Command` đầu tiên).
///
/// Đọc từ cache của `SettingsRepository`. Chỉ bắt đầu nghe khi màn gọi `activate` (tab Tôi được mở), để không
/// thêm truy vấn lúc khởi động.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/backup_status.dart';

export '../../../domain/backup_status.dart' show BackupPlace, BackupStatus;

class MeViewModel extends ChangeNotifier {
  /// [journalDay]: đếm ngày có nhật ký để biết có cần nhắc sao lưu (không có thì không nhắc).
  MeViewModel({required SettingsRepository settings, JournalDayRepository? journalDay})
    : _settings = settings,
      _journalDay = journalDay {
    setHideCalories = Command1<void, bool>(_settings.setHideCalories);
    setShowTipCard = Command1<void, bool>(_settings.setShowTipCard);
    setVitaminDIu = Command1<void, bool>((iu) => _settings.setVitaminDUnit(iu: iu));
  }

  final SettingsRepository _settings;
  CacheHandle<SettingsData>? _handle;

  /// Ẩn hay hiện số calo.
  late final Command1<void, bool> setHideCalories;

  /// Hiện hay ẩn thẻ "Bạn có biết".
  late final Command1<void, bool> setShowTipCard;

  /// Hiện vitamin D theo IU (true) hay mcg (false) (đặc tả ui-batch-3, mục C).
  late final Command1<void, bool> setVitaminDIu;

  /// Bắt đầu nghe cài đặt (gọi lại không sao).
  void activate() {
    if (_handle != null) return;
    _handle = _settings.watch(notifyListeners);
    unawaited(_loadJournalDays());
  }

  final JournalDayRepository? _journalDay;
  int _journalDays = 0;
  bool _disposed = false;

  Future<void> _loadJournalDays() async {
    final n = await _journalDay?.entryDayCount(atMost: backupRemindMinDays) ?? 0;
    if (_disposed || n == _journalDays) return;
    _journalDays = n;
    notifyListeners();
  }

  /// Lần sao lưu gần nhất của cả tệp và Drive, và có cần nhắc (đặc tả audit-decisions-2026-12, T1).
  BackupStatus get backupStatus => backupStatusFromUiState(_data.uiState, journalDays: _journalDays, now: clock.now());

  SettingsData get _data => _handle?.value ?? SettingsData.empty;

  /// null khi chưa xong Hồ sơ cơ thể.
  Profile? get profile => _data.profile;
  DayTimesSettings get dayTimes => _data.dayTimes;
  bool get notificationsEnabled => _data.notificationConsent != null;
  bool get hideCalories => _data.hideCalories ?? false;
  bool get showTipCard => _data.dayTimes.showTipCard;

  /// Mặc định IU; chỉ µg khi người dùng chọn.
  bool get vitaminDIu => _data.uiState[UiStateKeys.vitaminDUnit] != 'ug';

  /// Lần sao lưu tệp gần nhất (giờ máy); null khi chưa sao lưu.
  DateTime? get lastFileBackupAt {
    final ms = int.tryParse(_data.uiState[UiStateKeys.lastFileBackupAt] ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }

  @override
  void dispose() {
    _disposed = true;
    _handle?.cancel();
    setHideCalories.dispose();
    setShowTipCard.dispose();
    setVitaminDIu.dispose();
    super.dispose();
  }
}
