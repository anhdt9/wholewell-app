/// Thư viện món chỉ đọc (USDA, SQLite FTS5, isolate nền) sau khi mở (PR 6.9a).
///
/// Thư viện mở song song với màn Hôm nay (không chờ trước khi hiện màn): việc cần thư viện gọi `ready` để chờ nó mở
/// xong, nên tìm món ngay sau khi mở app không trả danh sách rỗng. `AppBootstrap` mở thư viện rồi gắn vào đây.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';

class FoodLibraryService extends ChangeNotifier {
  FoodLibraryService({FoodLibraryRepository? library}) : _library = library;

  FoodLibraryRepository? _library;
  bool _broken = false;
  Future<void>? _opening;

  /// Thư viện đã mở; null khi chưa mở hoặc hỏng.
  FoodLibraryRepository? get library => _broken ? null : _library;

  /// Thư viện hỏng (tệp sai mã băm hoặc không mở được): chỉ còn nhập theo nhãn.
  bool get broken => _broken;

  /// Gắn thư viện đã mở, hoặc đánh dấu hỏng ([library] null, [broken] `true`).
  void attach(FoodLibraryRepository? library, {bool broken = false}) {
    _library = library;
    _broken = broken;
    notifyListeners();
  }

  /// Thư viện đang mở; [ready] chờ [opening] xong.
  void opening(Future<void> opening) {
    final f = opening.whenComplete(() {});
    _opening = f;
    unawaited(
      f.then((_) {
        if (identical(_opening, f)) _opening = null;
      }, onError: (Object _) {}),
    );
  }

  /// Chờ thư viện mở xong (nếu đang mở); trả thư viện, null khi chưa có hoặc hỏng.
  Future<FoodLibraryRepository?> ready() async {
    final f = _opening;
    if (f != null) {
      try {
        await f;
      } on Object catch (e, st) {
        ErrorReporter.report(e, st, source: 'food_library_service');
        // Lỗi mở thư viện đã được ghi vào [broken].
      }
    }
    return library;
  }
}
