/// ViewModel của màn Tìm trong thư viện nhãn DSLD (PR 6.7b): tìm theo tên sản phẩm hoặc tên hãng khi gõ, lấy chi tiết
/// sản phẩm đã chọn.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/dsld_repository.dart';

export '../../../data/repositories/dsld_repository.dart' show DsldProductDetail, DsldProductSummary;

class DsldSearchViewModel extends ChangeNotifier {
  DsldSearchViewModel({required DsldRepository dsld}) : _dsld = dsld {
    pick = Command1(_pick);
  }

  final DsldRepository _dsld;

  /// Chi tiết sản phẩm đã chọn (null khi không còn trong thư viện).
  late final Command1<DsldProductDetail?, int> pick;

  List<DsldProductSummary> _results = const [];
  bool _searching = false;
  bool _searched = false;
  int _seq = 0;
  bool _disposed = false;

  bool get available => _dsld.available;
  List<DsldProductSummary> get results => _results;
  bool get searching => _searching;

  /// Đã có kết quả cho câu tìm hiện tại.
  bool get searched => _searched;

  /// Tìm khi gõ; dưới 2 ký tự thì xóa kết quả. Chỉ giữ kết quả của câu tìm mới nhất.
  Future<void> search(String raw) async {
    final q = raw.trim();
    final seq = ++_seq;
    if (q.length < 2 || !available) {
      _results = const [];
      _searched = false;
      _searching = false;
      notifyListeners();
      return;
    }
    _searching = true;
    notifyListeners();
    List<DsldProductSummary> hits;
    try {
      hits = await _dsld.searchByName(q);
    } on Exception {
      hits = const [];
    }
    if (_disposed || seq != _seq) return;
    _results = hits;
    _searching = false;
    _searched = true;
    notifyListeners();
  }

  Future<Result<DsldProductDetail?>> _pick(int dsldId) async {
    try {
      return Result.ok(await _dsld.detail(dsldId));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    pick.dispose();
    super.dispose();
  }
}
