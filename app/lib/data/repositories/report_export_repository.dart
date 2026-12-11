/// Xuất báo cáo CSV theo khoảng ngày (đặc tả report-export): đọc nhật ký của khoảng (kèm 6 ngày trước để tính như app)
/// và lưu tệp qua bộ chọn tệp của hệ thống. Không cache: màn đọc lại khi đổi khoảng ngày.
library;

import 'dart:convert';

import 'package:app_core/app_core.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/report_builder.dart';
import '../services/backup_file_service.dart';
import '../services/journal_db_service.dart';

export '../../domain/report_builder.dart' show ReportJournal;

abstract interface class ReportExportRepository {
  /// Nhật ký cho báo cáo [from]–[to]; lỗi khi chưa mở dữ liệu hay chưa có hồ sơ.
  Future<Result<ReportJournal>> read(DateTime from, DateTime to);

  /// Lưu [csv] (UTF-8) qua bộ chọn tệp; tên tệp đã lưu, null khi người dùng hủy.
  Future<Result<String?>> save(String fileName, String csv);
}

class JournalReportExportRepository implements ReportExportRepository {
  JournalReportExportRepository({required JournalDbService db, required BackupFileService files})
    : _db = db,
      _files = files;

  final JournalDbService _db;
  final BackupFileService _files;

  @override
  Future<Result<ReportJournal>> read(DateTime from, DateTime to) => _guard(() async {
    final j = _db.journal;
    if (j == null) throw const StorageException('Chưa mở dữ liệu.');
    final a = dayKey(reportReadFrom(from));
    final b = dayKey(to);
    final (profile, hide, consent, foods, doses, workouts, water) = await (
      j.loadProfile(),
      j.loadHideCalories(),
      j.loadConsentProfile(),
      j.foodsBetween(a, b),
      j.dosesBetween(a, b),
      j.workoutsBetween(a, b),
      j.waterBetween(dayKey(from), b),
    ).wait;
    if (profile == null) throw const StorageException('Chưa có hồ sơ.');
    return (
      profile: profile,
      caution: consent?.caution ?? false,
      hideCalories: hide ?? false,
      foods: foods,
      doses: doses,
      workouts: workouts,
      water: water,
    );
  });

  @override
  Future<Result<String?>> save(String fileName, String csv) => _guard(
    () => _files.saveStream(suggestedName: fileName, mimeType: 'text/csv', content: Stream.value(utf8.encode(csv))),
  );

  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on Exception catch (e) {
      return Result.error(e);
    } on Object catch (e) {
      return Result.error(UnknownException('$e', cause: e));
    }
  }
}
