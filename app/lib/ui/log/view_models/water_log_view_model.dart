/// ViewModel của màn Ghi nước và Sửa lần uống nước (PR 6.8a): lượng mặc định 50 ml (đặc tả water-quick-add, thay lượng
/// của lần ghi gần nhất), giờ mặc định theo ngày đang xem; ghi, sửa, xóa.
///
/// Ghi qua `JournalDayRepository`, ngày đang xem từ `ViewedDayRepository`. Builder của route tạo.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/water_quick_add.dart';

class WaterLogViewModel extends ChangeNotifier {
  WaterLogViewModel({required JournalDayRepository journalDay, required ViewedDayRepository viewedDay, this.editing})
    : _journalDay = journalDay,
      _viewedDay = viewedDay {
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.water, id: editing!.id)));
  }

  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;

  /// Lần uống đang sửa; null khi ghi mới.
  final WaterRecord? editing;

  /// Lượng chọn nhanh (ml), theo một lần uống; uống lẻ tẻ nên bắt đầu từ 50 ml (đặc tả water-quick-add). Các ô nằm trong
  /// `Wrap`, máy hẹp hay chữ lớn thì tự xuống dòng.
  static const presets = [waterQuickMl, 100.0, 150.0, 200.0];

  /// Ghi (kết quả là mã lần mới, để hoàn tác) hoặc sửa (kết quả null) với lượng ml và giờ.
  late final Command1<int?, ({double ml, DateTime at})> save;

  /// Xóa lần uống đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  bool get isEditing => editing != null;

  /// Lượng điền sẵn: lần đang sửa, hoặc 50 ml khi ghi mới.
  double get initialMl => editing?.ml ?? waterQuickMl;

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
  static bool validMl(double? ml) => validWaterMl(ml);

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
    save.dispose();
    delete.dispose();
    super.dispose();
  }
}
