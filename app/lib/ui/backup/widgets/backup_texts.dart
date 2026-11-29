import 'package:app_core/app_core.dart';

import '../../../l10n/app_localizations.dart';
import '../view_models/backup_view_model.dart';

/// Lời báo cho kết quả khôi phục.
String restoreResultMessage(AppLocalizations l10n, RestoreResult r) => switch (r) {
  RestoreResult.succeeded => l10n.restoreSucceeded,
  RestoreResult.wrongSecretOrCorrupted => l10n.restoreWrongSecret,
  RestoreResult.needsUpdate => l10n.restoreNeedsUpdate,
  RestoreResult.failed => l10n.restoreFailed,
};

/// Giá trị của lần chạy gần nhất khi thành công; null khi lỗi hoặc chưa chạy.
T? okValue<T>(Command<T> c) => switch (c.result) {
  Ok<T>(:final value) => value,
  _ => null,
};

/// Lỗi chưa phân loại hiện đúng lời của lỗi gốc (như màn cũ hiện `e.toString()`).
String rawErrorText(Exception e) => e is UnknownException && e.cause != null ? '${e.cause}' : '$e';
