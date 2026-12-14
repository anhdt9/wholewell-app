/// Nhật ký drift thật trên SQLite trong bộ nhớ, cho test của app.
///
/// Cùng lược đồ và cùng mã truy vấn với CSDL trên máy (`DriftJournalRepository`), chỉ khác: không mã hóa, không có
/// tệp, không qua `DbOpener`. Trạng thái đầu giống CSDL `DbOpener.createNew` vừa tạo ở bước Đồng ý: có `meta` (bước
/// hồ sơ), `settings`, đồng ý dữ liệu sức khỏe và dòng hồ sơ chỉ có tuổi, giới tính, câu thận trọng (chưa có chiều
/// cao, cân nặng nên `loadProfile()` trả null). Ngoài đời app không có nhật ký nào trước bước Đồng ý.
library;

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:health_engine/health_engine.dart';

import 'drift_repository.dart';
import 'journal_database.dart';
import 'models.dart';
import 'opener.dart' show ConsentInput;
import 'schema.dart';

/// Đồng ý mặc định của [memoryJournalRepository]: bản đồng ý hiện hành, 35 tuổi, nam, không thận trọng.
const memoryJournalConsent = ConsentInput(
  contentVersion: mvpConsentVersion,
  ageYears: 35,
  sex: Sex.male,
  caution: false,
);

/// Mở một nhật ký mới trong bộ nhớ, như vừa tạo ở bước Đồng ý với [consent]. Đóng bằng `close()` (không đóng thì mất
/// khi xong tiến trình).
DriftJournalRepository memoryJournalRepository({
  ConsentInput consent = memoryJournalConsent,
  String? ageEnteredOn,
  DateTime Function()? now,
}) => DriftJournalRepository(
  memoryJournalDatabase(consent: consent, ageEnteredOn: ageEnteredOn, now: now),
  now: now,
);

/// CSDL trong bộ nhớ của [memoryJournalRepository], cho lớp con của `DriftJournalRepository` trong test (vd. giả lập
/// lỗi ghi). [ageEnteredOn]: ngày nhập tuổi (`YYYY-MM-DD`), mặc định hôm nay.
JournalDatabase memoryJournalDatabase({
  ConsentInput consent = memoryJournalConsent,
  String? ageEnteredOn,
  DateTime Function()? now,
}) {
  final t = now?.call() ?? clock.now();
  final ms = t.toUtc().millisecondsSinceEpoch;
  final today = dayKey(t);
  // Mỗi CSDL trong bộ nhớ có executor riêng, nên nhiều JournalDatabase cùng lúc không tranh nhau.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return JournalDatabase(
    NativeDatabase.memory(
      setup: (db) {
        db.execute('PRAGMA foreign_keys = ON');
        db.execute('PRAGMA temp_store = MEMORY');
        for (final s in schemaCurrent) {
          db.execute(s);
        }
        db.execute(
          "INSERT INTO meta (id, schema_version, created_at, onboarding_step) VALUES (1, ?, ?, 'body_profile')",
          [currentSchemaVersion, ms],
        );
        db.execute('INSERT INTO settings (id) VALUES (1)');
        db.execute("INSERT INTO consents (kind, content_version, granted_at) VALUES ('health_data', ?, ?)", [
          consent.contentVersion,
          ms,
        ]);
        db.execute(
          'INSERT INTO profile (id, age_years, age_entered_on, sex, caution, caution_answered_on, updated_at) '
          'VALUES (1, ?, ?, ?, ?, ?, ?)',
          [consent.ageYears, ageEnteredOn ?? today, consent.sex?.name, if (consent.caution) 1 else 0, today, ms],
        );
      },
    ),
  );
}
