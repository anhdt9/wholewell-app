/// ViewModel của màn tìm trong thư viện nhãn DSLD (PR 6.7b): tìm theo tên sản phẩm, tên hãng hoặc mã vạch khi gõ, lấy
/// chi tiết sản phẩm đã chọn.
library;

import 'dart:async';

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

  /// ViewModel và các lệnh của màn, gộp một lần cho `ListenableBuilder` (rà soát 09/12/2026, mục 9.1).
  late final Listenable changes = Listenable.merge([this, pick]);

  List<DsldProductSummary> _results = const [];
  bool _searching = false;
  bool _searched = false;
  bool _searchFailed = false;
  String _query = '';

  /// Lần tìm gần nhất đọc thư viện lỗi: màn báo lỗi kèm "Thử lại", không báo "không thấy" (rà soát code và luồng
  /// 18/12/2026, mục 10).
  bool get searchFailed => _searchFailed;

  /// Tìm lại đúng câu vừa tìm.
  Future<void> retrySearch() => search(_query);
  int _seq = 0;
  bool _disposed = false;
  Timer? _typing;

  /// Chờ sau lần gõ cuối rồi mới tìm (PR 7), như ô tìm món: gõ nhanh không gửi một truy vấn sang isolate mỗi ký tự.
  static const typingDelay = Duration(milliseconds: 150);

  bool get available => _dsld.available;
  List<DsldProductSummary> get results => _results;
  bool get searching => _searching;

  /// Đã có kết quả cho câu tìm hiện tại.
  bool get searched => _searched;

  /// Gõ vào ô tìm: dưới 2 ký tự thì xóa kết quả ngay; còn lại tìm sau [typingDelay] kể từ lần gõ cuối.
  void searchAsTyped(String raw) {
    _typing?.cancel();
    if (raw.trim().length < 2) {
      unawaited(search(raw));
      return;
    }
    _typing = Timer(typingDelay, () => unawaited(search(raw)));
  }

  /// Tìm ngay; dưới 2 ký tự thì xóa kết quả. Chỉ giữ kết quả của câu tìm mới nhất.
  Future<void> search(String raw) async {
    final q = raw.trim();
    _query = q;
    _searchFailed = false;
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
      hits = await _find(q);
    } on Exception {
      if (_disposed || seq != _seq) return;
      _searchFailed = true;
      hits = const [];
    }
    if (_disposed || seq != _seq) return;
    _results = hits;
    _searching = false;
    _searched = true;
    notifyListeners();
  }

  /// Câu tìm là mã vạch (8–14 chữ số, bỏ khoảng trắng và gạch nối) thì tra theo mã; còn lại tìm theo tên. Chỉ mục tìm
  /// của thư viện chỉ có tên sản phẩm và tên hãng.
  Future<List<DsldProductSummary>> _find(String q) async {
    final digits = q.replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp(r'^\d{8,14}$').hasMatch(digits)) return _dsld.searchByName(q);
    return [
      for (final p in await _dsld.matchesByBarcode(digits))
        DsldProductSummary(
          dsldId: p.dsldId,
          barcode: p.barcode,
          productName: p.productName,
          brandName: p.brandName,
          servingSize: p.servingSize,
          supplementForm: p.supplementForm,
        ),
    ];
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
    _typing?.cancel();
    pick.dispose();
    super.dispose();
  }
}
