/// `Listenable.merge` nhớ theo nguồn, cho `ListenableBuilder` trong `build()` (rà soát 09/12/2026, mục 9.1).
library;

import 'package:flutter/foundation.dart';

/// Gộp các nguồn thành một `Listenable`, nhớ theo nguồn: cùng các nguồn (so `identical`) thì trả lại đúng đối tượng đã
/// gộp, nên `ListenableBuilder` không gỡ rồi gắn lại người nghe mỗi lần dựng. Màn được dựng lại với ViewModel khác thì
/// gộp lại theo nguồn mới.
///
/// Giữ trong `State`: `final _changes = ListenableMemo();`, rồi `ListenableBuilder(listenable: _changes([_vm, ...]))`.
class ListenableMemo {
  List<Listenable>? _sources;
  Listenable? _merged;

  Listenable call(List<Listenable> sources) {
    final prev = _sources;
    final merged = _merged;
    if (merged != null && prev != null && _same(prev, sources)) return merged;
    _sources = sources;
    return _merged = Listenable.merge(sources);
  }

  static bool _same(List<Listenable> a, List<Listenable> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}
