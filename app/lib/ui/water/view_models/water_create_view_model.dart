/// ViewModel của màn Tạo nhanh (và Tạo lại nhanh) thời gian biểu uống nước (đặc tả water-schedule, thiết kế
/// water-schedule): từ, đến, cách nhau, mỗi lần; xem trước các giờ và tổng; lưu.
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../domain/water_quick_add.dart';
import '../../../domain/water_schedule.dart';

export '../../../domain/water_quick_add.dart' show waterPresetsMl;
export '../../../domain/water_schedule.dart' show waterQuickIntervals;

class WaterCreateViewModel extends ChangeNotifier {
  WaterCreateViewModel({
    required WaterScheduleRepository waterSchedule,
    required SettingsRepository settings,
    this.replace = false,
  }) : _repo = waterSchedule {
    _settings = settings.watch(_prefill);
    _day = waterSchedule.watchDay(dayKey(clock.now()), _prefill);
    save = Command0(_save);
    _prefill();
  }

  /// Tạo lại nhanh: thay mọi giờ của thời gian biểu đang có.
  final bool replace;

  final WaterScheduleRepository _repo;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<WaterScheduleDay> _day;
  bool _prefilled = false;

  int _from = 7 * 60;
  int _to = 21 * 60;
  int _interval = waterDefaultInterval;
  double? _presetMl;
  double? _customMl;
  bool _customInvalid = false;
  bool _touched = false;

  /// Người dùng đã đổi gì đó (để hỏi "Bỏ thay đổi?").
  bool get touched => _touched;

  void _changed() {
    _touched = true;
    notifyListeners();
  }

  /// Lưu; kết quả là giờ đầu tiên còn nhắc hôm nay (null: hôm nay hết giờ), để báo "Hôm nay nhắc từ …".
  late final Command0<int?> save;

  /// Điền sẵn một lần, khi đã đọc xong: tạo mới lấy giờ thức dậy, giờ đi ngủ ở Giờ trong ngày (giờ ngủ sau nửa đêm thì
  /// "Đến" là 23:00); tạo lại lấy giờ đầu, giờ cuối, khoảng cách và lượng đang có nếu đều nhau.
  void _prefill() {
    if (_prefilled) return;
    if (replace) {
      if (!_day.loaded) return;
      final slots = _day.value.schedule?.slots ?? const <WaterSlot>[];
      if (slots.isNotEmpty) {
        _from = slots.first.timeOfDay;
        _to = slots.last.timeOfDay;
        final gaps = {for (var i = 1; i < slots.length; i++) slots[i].timeOfDay - slots[i - 1].timeOfDay};
        if (gaps.length == 1 && waterQuickIntervals.contains(gaps.single)) _interval = gaps.single;
        final amounts = {for (final s in slots) s.ml};
        if (amounts.length == 1) _setMl(amounts.single);
      }
    } else {
      if (!_settings.loaded) return;
      final dayTimes = _settings.value.dayTimes;
      _from = dayTimes.wake;
      _to = dayTimes.sleep > dayTimes.wake ? dayTimes.sleep : 23 * 60;
    }
    _prefilled = true;
    notifyListeners();
  }

  void _setMl(double ml) {
    if (waterPresetsMl.contains(ml)) {
      _presetMl = ml;
    } else {
      _customMl = ml;
    }
  }

  bool get loaded => _prefilled;

  int get from => _from;
  int get to => _to;
  int get interval => _interval;

  /// Mức chọn nhanh đang chọn; null khi chưa chọn hay đang gõ số khác.
  double? get presetMl => _presetMl;

  /// Số khác đã gõ (để điền sẵn ô khi tạo lại); null khi chưa có.
  double? get customMl => _customMl;

  /// Lượng mỗi lần; null khi chưa chọn hay số khác chưa hợp lệ.
  double? get ml {
    final v = _presetMl ?? _customMl;
    return validWaterMl(v) ? v : null;
  }

  /// Số khác đã gõ mà không hợp lệ (ngoài 1 tới 5.000 ml, không phải số).
  bool get customInvalid => _customInvalid;

  void setFrom(int minutes) {
    _from = minutes;
    _changed();
  }

  void setTo(int minutes) {
    _to = minutes;
    _changed();
  }

  void setInterval(int minutes) {
    _interval = minutes;
    _changed();
  }

  void selectPreset(double ml) {
    _presetMl = ml;
    _customMl = null;
    _customInvalid = false;
    _changed();
  }

  /// Gõ số khác: bỏ chọn mức chọn nhanh; chữ trống là chưa chọn.
  void setCustomText(String text) {
    final raw = text.trim();
    _presetMl = null;
    _customMl = parseNumberInput(raw);
    _customInvalid = raw.isNotEmpty && !validWaterMl(_customMl);
    _changed();
  }

  /// "Đến" sớm hơn "Từ": lỗi dưới dòng Đến.
  bool get toBeforeFrom => _to < _from;

  /// Các giờ sẽ tạo (phút trong ngày).
  List<int> get times => waterQuickTimes(_from, _to, _interval);

  /// Tổng mỗi ngày (ml); null khi chưa có lượng.
  double? get totalMl {
    final v = ml;
    return v == null ? null : v * times.length;
  }

  /// Giờ đầu tiên chưa qua lúc này (hôm nay nhắc từ giờ đó); null khi mọi giờ đã qua.
  int? get firstToday {
    final now = clock.now();
    final minute = now.hour * 60 + now.minute;
    for (final t in times) {
      if (t >= minute) return t;
    }
    return null;
  }

  /// Có giờ đã qua lúc này (tính từ ngày mai).
  bool get hasPast {
    final now = clock.now();
    final minute = now.hour * 60 + now.minute;
    return times.any((t) => t < minute);
  }

  /// Số giờ đang có (hộp hỏi trước khi tạo lại).
  int get oldCount => _day.value.schedule?.slots.length ?? 0;

  bool get canSave => times.isNotEmpty && ml != null && !save.running;

  Future<Result<int?>> _save() async {
    final v = ml;
    if (v == null || times.isEmpty) {
      return const Result.error(ValidationException('water schedule: times or amount missing'));
    }
    final slots = [for (final t in times) (timeOfDay: t, ml: v)];
    final now = clock.now();
    final first = firstToday;
    final r = replace ? await _repo.replaceSlots(slots, now: now) : await _repo.create(slots, now: now);
    return switch (r) {
      Ok() => Result.ok(first),
      Err(:final error) => Result.error(error),
    };
  }

  @override
  void dispose() {
    _settings.cancel();
    _day.cancel();
    save.dispose();
    super.dispose();
  }
}
