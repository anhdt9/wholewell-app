/// Thư viện nhãn bổ sung NIH DSLD (chỉ đọc, SQLite FTS5, isolate nền) (PR 6.9b).
///
/// Mở một lần, sau khi nhật ký đã nạp (không chặn màn Hôm nay). Báo người nghe khi bắt đầu chuẩn bị, mở xong hoặc
/// hỏng.
library;

import 'package:app_core/app_core.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/foundation.dart';

class DsldLibraryService extends ChangeNotifier {
  DsldLibraryService({DsldLibraryRepository? library}) : _library = library;

  DsldLibraryRepository? _library;
  bool _preparing = false;
  bool _broken = false;

  /// Thư viện đã mở; null khi chưa mở hoặc hỏng.
  DsldLibraryRepository? get library => _library;
  bool get preparing => _preparing;

  /// Tệp thư viện sai mã băm hoặc không mở được: chỉ còn chụp nhãn.
  bool get broken => _broken;

  /// Mở thư viện bằng [open] nếu chưa mở, chưa hỏng và không đang mở.
  Future<void> ensureOpen(Future<DsldLibraryRepository> Function() open) async {
    if (_library != null || _broken || _preparing) return;
    _preparing = true;
    notifyListeners();
    try {
      _library = await open();
      _broken = false;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'dsld_library_service');
      // Sai mã băm (`DsldLibraryIntegrityException`) hay lỗi mở khác đều coi là hỏng.
      _library = null;
      _broken = true;
    } finally {
      _preparing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _library?.close();
    super.dispose();
  }
}
