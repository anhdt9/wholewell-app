/// ViewModel của màn Thêm giờ, Sửa giờ của thời gian biểu uống nước (thiết kế water-schedule): giờ uống, lượng; trùng
/// giờ thì báo; bỏ giờ (giờ cuối cùng thì xóa cả thời gian biểu).
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../domain/water_quick_add.dart';

export '../../../domain/water_quick_add.dart' show waterPresetsMl;

/// Kết quả của Bỏ giờ: bỏ một giờ, hoặc xóa cả thời gian biểu (giờ cuối cùng) kèm dữ liệu để Hoàn tác.
typedef WaterSlotRemoval = ({bool wholeSchedule, WaterScheduleDeletion? deletion});

class WaterSlotViewModel extends ChangeNotifier {
  WaterSlotViewModel({required WaterScheduleRepository waterSchedule, this.editing}) : _repo = waterSchedule {
    _day = waterSchedule.watchDay(dayKey(clock.now()), notifyListeners);
    if (editing case final slot?) {
      _time = slot.timeOfDay;
      if (waterPresetsMl.contains(slot.ml)) {
        _presetMl = slot.ml;
      } else {
        _customMl = slot.ml;
      }
    }
    save = Command0(_save);
    remove = Command0(_remove);
  }

  /// Giờ đang sửa; null khi thêm giờ.
  final WaterSlot? editing;
  final WaterScheduleRepository _repo;
  late final CacheHandle<WaterScheduleDay> _day;

  int? _time;
  double? _presetMl;
  double? _customMl;
  bool _customInvalid = false;

  /// Lưu; kết quả là `true` khi lần lưu này tạo luôn thời gian biểu (thêm giờ lúc chưa có).
  late final Command0<bool> save;
  late final Command0<WaterSlotRemoval> remove;

  bool get isEdit => editing != null;

  List<WaterSlot> get _slots => _day.value.schedule?.slots ?? const [];

  /// Giờ uống (phút trong ngày); null khi chưa chọn.
  int? get time => _time;
  double? get presetMl => _presetMl;
  double? get customMl => _customMl;
  bool get customInvalid => _customInvalid;

  double? get ml {
    final v = _presetMl ?? _customMl;
    return validWaterMl(v) ? v : null;
  }

  void setTime(int minutes) {
    _time = minutes;
    notifyListeners();
  }

  void selectPreset(double ml) {
    _presetMl = ml;
    _customMl = null;
    _customInvalid = false;
    notifyListeners();
  }

  void setCustomText(String text) {
    final raw = text.trim();
    _presetMl = null;
    _customMl = parseNumberInput(raw);
    _customInvalid = raw.isNotEmpty && !validWaterMl(_customMl);
    notifyListeners();
  }

  /// Giờ đã có ở một giờ khác.
  bool get duplicate {
    final t = _time;
    return t != null && _slots.any((s) => s.id != editing?.id && s.timeOfDay == t);
  }

  /// Giờ mới đã qua lúc này nên tính từ ngày mai (giờ đã đánh dấu hôm nay thì vẫn ở hôm nay).
  bool get startsTomorrow {
    final t = _time;
    if (t == null || t == editing?.timeOfDay) return false;
    final now = clock.now();
    if (t >= now.hour * 60 + now.minute) return false;
    final today = dayKey(now);
    final id = editing?.id;
    return id == null || !_day.value.occurrences.any((o) => o.slotId == id && o.day == today);
  }

  bool get _changed {
    final slot = editing;
    return slot == null || _time != slot.timeOfDay || ml != slot.ml;
  }

  /// Đã chọn hay sửa gì đó (để hỏi "Bỏ thay đổi?").
  bool get hasUnsavedChanges =>
      editing == null ? _time != null || _presetMl != null || _customMl != null || _customInvalid : _changed;

  bool get canSave => _time != null && ml != null && !duplicate && _changed && !save.running && !remove.running;

  /// Giờ cuối cùng của thời gian biểu: bỏ thì xóa cả thời gian biểu.
  bool get isLastSlot => isEdit && _slots.length <= 1;

  Future<Result<bool>> _save() async {
    final t = _time;
    final v = ml;
    if (t == null || v == null) return const Result.error(ValidationException('water slot: time or amount missing'));
    final now = clock.now();
    final slot = editing;
    if (slot != null) {
      final r = await _repo.updateSlot(slot.id, timeOfDay: t, ml: v, now: now);
      return r is Err<void> ? Result.error(r.error) : const Result.ok(false);
    }
    if (_day.value.schedule == null) {
      final r = await _repo.create([(timeOfDay: t, ml: v)], now: now);
      return r is Err<void> ? Result.error(r.error) : const Result.ok(true);
    }
    final r = await _repo.addSlot(t, v, now: now);
    return r is Err<int> ? Result.error(r.error) : const Result.ok(false);
  }

  Future<Result<WaterSlotRemoval>> _remove() async {
    final slot = editing;
    if (slot == null) return const Result.error(ValidationException('water slot: nothing to remove'));
    if (isLastSlot) {
      final r = await _repo.delete();
      return switch (r) {
        Ok(:final value) => Result.ok((wholeSchedule: true, deletion: value)),
        Err(:final error) => Result.error(error),
      };
    }
    final r = await _repo.removeSlot(slot.id);
    return r is Err<void> ? Result.error(r.error) : const Result.ok((wholeSchedule: false, deletion: null));
  }

  /// Hoàn tác việc xóa cả thời gian biểu; dùng được cả khi màn đã đóng (không đọc trạng thái của ViewModel).
  Future<Result<void>> Function() undoDeleteOf(WaterScheduleDeletion deletion) {
    final repo = _repo;
    return () => repo.undoDelete(deletion);
  }

  @override
  void dispose() {
    _day.cancel();
    save.dispose();
    remove.dispose();
    super.dispose();
  }
}
