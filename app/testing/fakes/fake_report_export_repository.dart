/// Bản giả của `ReportExportRepository` (refactor-plan 3.6): kết quả do test đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:wholewell/data/repositories/report_export_repository.dart';

class FakeReportExportRepository implements ReportExportRepository {
  FakeReportExportRepository(this.journal);

  /// Nhật ký trả cho mọi lần đọc; [readError] khác null thì đọc lỗi.
  ReportJournal journal;
  Exception? readError;
  Exception? saveError;

  /// Hủy bộ chọn tệp.
  bool cancelSave = false;

  final reads = <(DateTime, DateTime)>[];
  final saved = <(String, String)>[];

  @override
  Future<Result<ReportJournal>> read(DateTime from, DateTime to) async {
    reads.add((from, to));
    final e = readError;
    return e == null ? Result.ok(journal) : Result.error(e);
  }

  @override
  Future<Result<String?>> save(String fileName, String csv) async {
    final e = saveError;
    if (e != null) return Result.error(e);
    if (cancelSave) return const Result.ok(null);
    saved.add((fileName, csv));
    return Result.ok(fileName);
  }
}
