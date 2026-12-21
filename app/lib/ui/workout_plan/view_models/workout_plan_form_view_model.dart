/// ViewModel của màn Thêm lịch tập, Sửa lịch tập (thiết kế planner, "Đợt 4. Lịch tập"): tên, các hoạt động và số phút,
/// lặp lại, ngày bắt đầu (chỉ khi thêm), ngày kết thúc, giờ, nhắc; lưu, xóa và Hoàn tác.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/workout_plan_repository.dart';
import '../../../domain/repeat_range.dart';
import '../../../domain/workout_plans.dart';

/// Một dòng hoạt động đang sửa: mã và chữ số phút người dùng gõ.
class PlanItemDraft {
  PlanItemDraft(this.activityCode, this.minutesText);

  final String activityCode;
  String minutesText;

  /// Số phút hợp lệ (số nguyên 1–600); null khi trống hay sai.
  int? get minutes {
    final v = int.tryParse(minutesText.trim());
    return v != null && v >= 1 && v <= maxWorkoutPlanMinutes ? v : null;
  }
}

class WorkoutPlanFormViewModel extends ChangeNotifier {
  WorkoutPlanFormViewModel({
    required WorkoutPlanRepository plans,
    required SettingsRepository settings,
    required this.pack,
    this.editing,
  }) : _repo = plans {
    _settings = settings.watch(notifyListeners);
    final now = clock.now();
    final today = dayKey(now);
    _data = plans.watch(today, notifyListeners);
    final e = editing;
    _name = e?.name ?? '';
    _items = [for (final i in e?.items ?? const <WorkoutPlanItem>[]) PlanItemDraft(i.activityCode, '${i.minutes}')];
    _weekdays = e?.weekdays ?? allWeekdays;
    _weekly = e != null && !e.daily;
    // Từ 23 giờ, giờ tròn kế tiếp là 00:00 ngày mai: bắt đầu từ ngày mai, không phải một buổi đã qua của hôm nay.
    _start = e?.validFrom ?? (now.hour == 23 ? shiftDay(today, 1) : today);
    _endDay = e?.validTo == null ? null : shiftDay(e!.validTo!, -1);
    _timeOfDay = e?.timeOfDay ?? _defaultTime(now);
    _remind = e?.remind ?? true;
    save = Command0(_save);
    delete = Command0(() => _repo.end(editing!.id, today: dayKey(clock.now())));
    undoDelete = Command1(_repo.undoEnd);
  }

  final WorkoutPlanRepository _repo;
  final ReferencePack pack;

  /// Lịch đang sửa; null khi thêm.
  final WorkoutPlan? editing;

  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<WorkoutPlanData> _data;

  late String _name;
  late List<PlanItemDraft> _items;
  late int _weekdays;
  late bool _weekly;
  late String _start;
  String? _endDay;
  late int _timeOfDay;
  late bool _remind;
  bool _touched = false;

  /// Thêm hay sửa; kết quả là thay đổi khi sửa (để biết áp dụng từ ngày mai), null khi thêm.
  late final Command0<WorkoutPlanChange?> save;

  /// Xóa lịch đang sửa; kết quả là dữ liệu để Hoàn tác.
  late final Command0<WorkoutPlanDeletion> delete;
  late final Command1<void, WorkoutPlanDeletion> undoDelete;

  /// Giờ mặc định của lịch mới: giờ tròn kế tiếp.
  static int _defaultTime(DateTime now) => ((now.hour + 1) % 24) * 60;

  bool get isEdit => editing != null;
  String get name => _name;
  List<PlanItemDraft> get items => List.unmodifiable(_items);
  bool get weekly => _weekly;
  int get weekdays => _weekdays;
  String get startDay => _start;
  String? get endDay => _endDay;
  int get timeOfDay => _timeOfDay;
  bool get remind => _remind;

  /// Người dùng đã đổi gì đó (để hỏi "Bỏ thay đổi?").
  bool get touched => _touched;

  /// Nhắc giờ của app đã bật.
  bool get notificationsEnabled => _settings.value.notificationConsent != null;

  /// Mời bật nhắc giờ sau khi lưu: chỉ một lần.
  bool get inviteReminders => _settings.value.inviteReminders;

  bool get weekdaysMissing => _weekly && _weekdays == 0;
  bool get noItems => _items.isEmpty;
  bool get canAddItem => _items.length < maxWorkoutPlanItems;

  /// Ngày kết thúc sớm nhất chọn được: ngày bắt đầu; sửa lịch đã chạy thì hôm nay.
  String get firstEndDay {
    final today = dayKey(clock.now());
    return _start.compareTo(today) > 0 ? _start : today;
  }

  /// Ngày kết thúc trước [firstEndDay].
  bool get endBeforeStart => _endDay != null && _endDay!.compareTo(firstEndDay) < 0;

  /// Dòng có số phút sai.
  bool minutesInvalid(int index) => _items[index].minutes == null;

  /// Lặp theo thứ có ngày kết thúc mà từ ngày bắt đầu tới hết ngày kết thúc không trúng thứ nào đã chọn: lưu thì lịch
  /// không có buổi nào (rà soát luồng 21/12/2026, mục 5).
  bool get noRunInRange =>
      _weekly &&
      _weekdays != 0 &&
      _endDay != null &&
      !endBeforeStart &&
      firstRunDay(_weekdays, firstEndDay, _endDay) == null;

  bool get canSave =>
      !noItems && !weekdaysMissing && !endBeforeStart && !noRunInRange && _items.every((i) => i.minutes != null);

  String activityName(String code) => planActivityName(pack, _data.value.custom, code);

  void _touch() {
    _touched = true;
    notifyListeners();
  }

  void setName(String v) {
    _name = v;
    _touch();
  }

  /// Số phút điền sẵn cho hoạt động vừa thêm (chỉ để gõ nhanh, không phải khuyến nghị).
  static const defaultMinutes = 30;

  /// Thêm một hoạt động với [defaultMinutes] phút, con trỏ vào ô phút ở màn.
  void addItem(String activityCode) {
    if (!canAddItem) return;
    _items = [..._items, PlanItemDraft(activityCode, '$defaultMinutes')];
    _touch();
  }

  void removeItem(int index) {
    _items = [..._items]..removeAt(index);
    _touch();
  }

  void setMinutes(int index, String text) {
    _items[index].minutesText = text;
    _touch();
  }

  void setWeekly(bool v) {
    _weekly = v;
    _touch();
  }

  void toggleWeekday(int index) {
    _weekdays ^= 1 << index;
    _touch();
  }

  void setStartDay(String day) {
    _start = day;
    _touch();
  }

  void setEndDay(String? day) {
    _endDay = day;
    _touch();
  }

  void setTimeOfDay(int v) {
    _timeOfDay = v;
    _touch();
  }

  void setRemind(bool v) {
    _remind = v;
    _touch();
  }

  WorkoutPlanInput get _input => WorkoutPlanInput(
    name: _name.trim().isEmpty ? null : _name.trim(),
    timeOfDay: _timeOfDay,
    // Theo thứ mà chọn đủ 7 thứ là "Mỗi ngày".
    weekdays: _weekly ? _weekdays : allWeekdays,
    validFrom: _start,
    validTo: _endDay == null ? null : shiftDay(_endDay!, 1),
    remind: _remind,
    items: [for (final i in _items) WorkoutPlanItem(i.activityCode, i.minutes!)],
  );

  Future<Result<WorkoutPlanChange?>> _save() async {
    if (!canSave) return const Result.error(FormatException('invalid'));
    final e = editing;
    if (e == null) {
      return switch (await _repo.add(_input)) {
        Ok() => const Result.ok(null),
        Err(:final error) => Result.error(error),
      };
    }
    return _repo.update(e.id, _input, today: dayKey(clock.now()));
  }

  @override
  void dispose() {
    _settings.cancel();
    _data.cancel();
    save.dispose();
    delete.dispose();
    undoDelete.dispose();
    super.dispose();
  }
}
