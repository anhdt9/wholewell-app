/// ViewModel dùng chung của bảng Tạm dừng và bảng sản phẩm đang tạm dừng (đặc tả planner, đợt 1), mở từ Thời gian biểu
/// và từ Chi tiết sản phẩm: chọn sản phẩm và ngày uống lại, tạm dừng, cho uống lại, đổi ngày, xóa lịch. Màn mở bảng tạo
/// khi mở và hủy khi bảng đóng.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';

export '../../../domain/timetable.dart' show PausedGroup;

/// Ngày uống lại điền sẵn: sau chừng này ngày.
const defaultPauseDays = 7;

class SchedulePauseViewModel extends ChangeNotifier {
  SchedulePauseViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
  }) : _schedules = schedules,
       _safety = ScheduleSafetyUseCase(pack),
       _openedDay = dayKey(clock.now()) {
    _upcoming = schedules.watchFrom(_openedDay, notifyListeners);
    _day = schedules.watchDay(_openedDay, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
    _resumeDate = _daysAhead(defaultPauseDays);
    pause = Command0(_pause);
    resume = Command1((group) => _apply(resumeEdits(group.schedules, _upcoming.value, today)));
    reschedule = Command1((args) => _apply(pauseEdits(args.group.schedules, resumeDay: args.resumeDay, today: today)));
    remove = Command1((group) => _apply([for (final s in group.schedules) StopSchedule(s)]));
  }

  final ScheduleRepository _schedules;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Ngày lúc mở bảng: lịch, dấu đã đọc là của ngày này (lịch đọc từ ngày này nên gồm cả lịch của ngày sau).
  final String _openedDay;

  /// Hôm nay lúc dùng (`YYYY-MM-DD`): bảng mở qua 0 giờ thì tạm dừng, uống lại theo ngày mới (rà soát logic các luồng
  /// 17/12/2026, mục 9).
  String get today => dayKey(clock.now());

  late final CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<ScheduleDay> _day;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;

  /// Tạm dừng các sản phẩm đang chọn tới [resumeDay]. Mỗi lệnh trả số thay đổi chỉ có hiệu lực từ ngày sau hôm nay.
  late final Command0<int> pause;

  /// Cho các lịch đang tạm dừng uống lại ngay.
  late final Command1<int, PausedGroup> resume;

  /// Đổi ngày uống lại.
  late final Command1<int, ({PausedGroup group, String resumeDay})> reschedule;

  /// Xóa các lịch đang tạm dừng.
  late final Command1<int, PausedGroup> remove;

  final _selected = <int>{};
  late DateTime _resumeDate;
  bool _resumeUnknown = false;

  Timetable get _timetable => buildTimetable(_upcoming.value, today);

  /// Sản phẩm có lịch đang chạy, theo thứ tự trong kho.
  List<Product> get pausable {
    final running = _timetable.runningProducts;
    return [
      for (final s in _catalog.value.products)
        if (running.contains(s.product.id)) s.product,
    ];
  }

  Product? productOf(int id) {
    for (final s in _catalog.value.products) {
      if (s.product.id == id) return s.product;
    }
    return null;
  }

  bool get caution => _settings.value.caution;

  bool isSelected(int productId) => _selected.contains(productId);

  bool get allSelected {
    final products = pausable;
    return products.isNotEmpty && products.every((p) => _selected.contains(p.id));
  }

  /// Đã chọn ít nhất một sản phẩm.
  bool get canPause => _selected.isNotEmpty;

  /// Bắt đầu một lần tạm dừng với [preselected] đã tích.
  void startPause(Set<int> preselected) {
    _selected
      ..clear()
      ..addAll(preselected);
    _resumeDate = _daysAhead(defaultPauseDays);
    _resumeUnknown = false;
    pause.clearResult();
  }

  void setSelected(int productId, bool selected) {
    selected ? _selected.add(productId) : _selected.remove(productId);
    notifyListeners();
  }

  void selectAll(bool selected) {
    _selected.clear();
    if (selected) _selected.addAll([for (final p in pausable) p.id]);
    notifyListeners();
  }

  DateTime _daysAhead(int days) {
    final t = DateTime.parse(today);
    return DateTime(t.year, t.month, t.day + days);
  }

  /// Ngày uống lại đang chọn; sớm nhất là ngày mai, muộn nhất sau một năm.
  DateTime get resumeDate => _resumeDate.isBefore(firstResumeDate) ? firstResumeDate : _resumeDate;
  DateTime get firstResumeDate => _daysAhead(1);
  DateTime get lastResumeDate => _daysAhead(365);

  /// Ngày uống lại sẽ ghi: [indefiniteResumeDay] khi tích "Chưa biết ngày uống lại" (đặc tả pause-no-date).
  String get resumeDay => _resumeUnknown ? indefiniteResumeDay : dayKey(resumeDate);

  /// Đang tích "Chưa biết ngày uống lại": tạm dừng không hẹn ngày.
  bool get resumeUnknown => _resumeUnknown;

  void setResumeUnknown(bool unknown) {
    _resumeUnknown = unknown;
    notifyListeners();
  }

  /// Chọn một ngày thật thì bỏ tích "Chưa biết ngày uống lại" (ngày thật thắng).
  void setResumeDate(DateTime date) {
    _resumeDate = DateTime(date.year, date.month, date.day);
    _resumeUnknown = false;
    notifyListeners();
  }

  /// Chất sẽ vượt giới hạn an toàn nếu [group] uống lại ngay, trong các chất mà sản phẩm đó góp vào.
  List<UlFlag> resumeUlFlags(PausedGroup group) => _safety.worstUlFlags(
    profile: _settings.value.profile,
    days: previewEdits(
      _upcoming.value,
      resumeEdits(group.schedules, _upcoming.value, today),
      markedToday: today == _openedDay ? {for (final o in _day.value.occurrences) o.scheduleId} : const {},
      today: today,
    ).values,
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
    forProductIds: {group.productId},
  );

  Future<Result<int>> _pause() =>
      _apply(pauseEdits(_timetable.openSchedules(_selected), resumeDay: resumeDay, today: today));

  Future<Result<int>> _apply(List<ScheduleEdit> edits) => _schedules.applyEdits(edits, today: today);

  @override
  void dispose() {
    _upcoming.cancel();
    _day.cancel();
    _catalog.cancel();
    _settings.cancel();
    pause.dispose();
    resume.dispose();
    reschedule.dispose();
    remove.dispose();
    super.dispose();
  }
}
