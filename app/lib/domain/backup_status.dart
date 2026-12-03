/// Trạng thái sao lưu chung cho tệp và Drive, và việc có nên nhắc sao lưu (đặc tả audit-decisions-2026-12, T1). Hàm
/// thuần. Mốc 14 ngày và 3 ngày nhật ký là quy tắc của app, không phải chuẩn.
library;

enum BackupPlace { file, drive }

/// Quá chừng này chưa sao lưu thì nhắc; "Để sau" cũng ẩn nhắc chừng này.
const backupRemindAfter = Duration(days: 14);

/// Nhật ký có mục ở ít nhất chừng này ngày mới nhắc (không nhắc người mới cài chưa ghi gì).
const backupRemindMinDays = 3;

class BackupStatus {
  const BackupStatus({required this.lastAt, required this.place, required this.daysSince, required this.shouldRemind});

  /// Lần sao lưu gần nhất (tệp hay Drive, lấy lần mới hơn); null khi chưa sao lưu.
  final DateTime? lastAt;
  final BackupPlace? place;

  /// Số ngày từ lần gần nhất; null khi chưa sao lưu.
  final int? daysSince;

  /// Nên nhắc: chưa sao lưu hoặc quá 14 ngày, nhật ký đủ 3 ngày, không trong thời gian "Để sau".
  final bool shouldRemind;
}

BackupStatus backupStatus({
  required DateTime? lastFile,
  required DateTime? lastDrive,
  required int journalDays,
  required DateTime? snoozedUntil,
  required DateTime now,
}) {
  final (lastAt, place) = switch ((lastFile, lastDrive)) {
    (null, null) => (null, null),
    (final f?, null) => (f, BackupPlace.file),
    (null, final d?) => (d, BackupPlace.drive),
    (final f?, final d?) => d.isAfter(f) ? (d, BackupPlace.drive) : (f, BackupPlace.file),
  };
  final daysSince = lastAt == null ? null : now.difference(lastAt).inDays;
  final stale = lastAt == null || now.difference(lastAt) > backupRemindAfter;
  final snoozed = snoozedUntil != null && now.isBefore(snoozedUntil);
  return BackupStatus(
    lastAt: lastAt,
    place: place,
    daysSince: daysSince,
    shouldRemind: stale && journalDays >= backupRemindMinDays && !snoozed,
  );
}

/// [backupStatus] đọc mốc sao lưu và "Để sau" từ trạng thái giao diện (mili giây UTC).
BackupStatus backupStatusFromUiState(Map<String, String> uiState, {required int journalDays, required DateTime now}) {
  DateTime? time(String key) {
    final ms = int.tryParse(uiState[key] ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }

  return backupStatus(
    lastFile: time(_lastFileKey),
    lastDrive: time(_lastDriveKey),
    journalDays: journalDays,
    snoozedUntil: time(_snoozeKey),
    now: now,
  );
}

// Trùng `UiStateKeys` (lớp dữ liệu); domain không import data.
const _lastFileKey = 'last_file_backup_at';
const _lastDriveKey = 'last_drive_backup_at';
const _snoozeKey = 'backup_reminder_snoozed_until';
