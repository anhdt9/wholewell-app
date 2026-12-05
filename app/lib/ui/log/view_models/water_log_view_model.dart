/// ViewModel của màn Ghi nước và Sửa lần uống nước (PR 6.8a): lượng mặc định (lần ghi gần nhất), giờ mặc định theo
/// ngày đang xem; ghi, sửa, xóa.
///
/// Ghi và đọc lần gần nhất qua `JournalDayRepository`, ngày đang xem từ `ViewedDayRepository`. Builder của route tạo.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/entry_time.dart';

class WaterLogViewModel extends ChangeNotifier {
  WaterLogViewModel({required JournalDayRepository journalDay, required ViewedDayRepository viewedDay, this.editing})
    : _journalDay = journalDay,
      _viewedDay = viewedDay {
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.water, id: editing!.id)));
    final e = editing;
    if (e != null) {
      _initialMl = e.ml;
      _loaded = true;
    } else {
      // Hôm nay đã đọc sẵn thì có số ngay, màn có ô nhập từ khung hình đầu.
      _last = journalDay.watchLastWaterMl(_onLast);
      _takeLast();
    }
  }

  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;

  /// Lần uống đang sửa; null khi ghi mới.
  final WaterRecord? editing;

  /// Lượng chọn nhanh (ml), theo một lần uống. Ba ô để vừa một hàng cả trên máy hẹp 320 dp.
  static const presets = [100.0, 150.0, 200.0];

  /// Ghi (kết quả là mã lần mới, để hoàn tác) hoặc sửa (kết quả null) với lượng ml và giờ.
  late final Command1<int?, ({double ml, DateTime at})> save;

  /// Xóa lần uống đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  CacheHandle<double?>? _last;
  double _initialMl = 200;
  bool _loaded = false;

  bool get isEditing => editing != null;

  /// Đã đọc lượng của lần ghi gần nhất.
  bool get loaded => _loaded;

  /// Lượng điền sẵn: lần đang sửa, hoặc lần ghi gần nhất (chưa có thì 200 ml).
  double get initialMl => _initialMl;

  DateTime get viewedDay => _viewedDay.day;
  bool get viewingToday => dayKey(_viewedDay.day) == dayKey(clock.now());

  /// Giờ điền sẵn: lần đang sửa; ngày đang xem là hôm nay thì giờ hiện tại; ngày khác thì 12:00.
  DateTime get initialAt {
    final e = editing;
    if (e != null) return e.at;
    final now = clock.now();
    final d = _viewedDay.day;
    return viewingToday
        ? DateTime(d.year, d.month, d.day, now.hour, now.minute, now.second)
        : DateTime(d.year, d.month, d.day, 12);
  }

  /// Giờ chọn chưa tới (giữ nguyên giờ của lần đang sửa thì không tính).
  bool timeNotYet(DateTime at) => isFutureEntryTime(at, kept: editing?.at);

  /// Lượng hợp lệ: từ trên 0 tới 5.000 ml.
  static bool validMl(double? ml) => ml != null && ml.isFinite && ml > 0 && ml <= 5000;

  void _onLast() {
    if (_loaded) return;
    _takeLast();
    if (_loaded) notifyListeners();
  }

  /// Lấy lượng lần gần nhất khi đã đọc xong; chưa ghi lần nào hay đọc lỗi thì giữ 200 ml. Chỉ lấy một lần: ô nhập
  /// không tự đổi khi người dùng đang gõ.
  void _takeLast() {
    final last = _last!;
    if (!last.loaded && last.error == null) return;
    _initialMl = last.value ?? _initialMl;
    _loaded = true;
  }

  Future<Result<int?>> _save(({double ml, DateTime at}) input) async {
    if (timeNotYet(input.at)) return const Result.error(FormatException('timeNotYet'));
    final e = editing;
    if (e != null) {
      final r = await _journalDay.updateWater(e.id, at: input.at, ml: input.ml);
      return switch (r) {
        Ok() => const Result.ok(null),
        Err(:final error) => Result.error(error),
      };
    }
    final r = await _journalDay.addWater(input.at, input.ml);
    return switch (r) {
      Ok(:final value) => Result.ok(value),
      Err(:final error) => Result.error(error),
    };
  }

  /// Hoàn tác lần vừa ghi; dùng được cả sau khi màn đóng (không giữ ViewModel).
  Future<void> Function() undoFor(int waterId) {
    final journalDay = _journalDay;
    return () async {
      await journalDay.deleteWater(waterId);
    };
  }

  @override
  void dispose() {
    _last?.cancel();
    save.dispose();
    delete.dispose();
    super.dispose();
  }
}
