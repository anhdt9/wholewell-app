/// Bản giả của `ErrorLogRepository`: kết quả do test đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:wholewell/data/repositories/error_log_repository.dart';

class FakeErrorLogRepository implements ErrorLogRepository {
  FakeErrorLogRepository({this.outcome = ErrorLogExportOutcome.saved});

  ErrorLogExportOutcome outcome;
  Exception? error;
  int exports = 0;

  @override
  Future<Result<ErrorLogExportOutcome>> export() async {
    exports++;
    final e = error;
    return e == null ? Result.ok(outcome) : Result.error(e);
  }
}
