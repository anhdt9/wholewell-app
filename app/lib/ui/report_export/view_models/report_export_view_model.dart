/// ViewModel của màn Xuất báo cáo (đặc tả report-export): chọn khoảng ngày (7, 14, 30 ngày tới hôm nay, hoặc tự chọn,
/// tối đa 30 ngày), đọc nhật ký của khoảng, dựng CSV và lưu qua bộ chọn tệp.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';

import '../../../data/repositories/report_export_repository.dart';
import '../../../domain/report_builder.dart';

export '../../../domain/report_builder.dart' show ReportLabels, reportMaxDays;

/// Khoảng ngày chọn sẵn.
enum ReportRange { days7, days14, days30, custom }

class ReportExportViewModel extends ChangeNotifier {
  ReportExportViewModel({required ReportExportRepository repository, required ReferencePack pack})
    : _repository = repository,
      _pack = pack {
    final today = _today();
    _to = today;
    _from = DateTime(today.year, today.month, today.day - 6);
    load = Command0(_load)..addListener(notifyListeners);
    export = Command1(_export)..addListener(notifyListeners);
    unawaited(load.execute());
  }

  final ReportExportRepository _repository;
  final ReferencePack _pack;

  late final Command0<ReportJournal> load;

  /// Dựng và lưu tệp; kết quả là tên tệp đã lưu, null khi hủy bộ chọn.
  late final Command1<String?, ReportLabels> export;

  ReportRange _range = ReportRange.days7;
  late DateTime _from;
  late DateTime _to;
  bool _clamped = false;

  static DateTime _today() {
    final n = clock.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Hôm nay (ngày cuối lớn nhất chọn được).
  DateTime get today => _today();

  ReportRange get range => _range;
  DateTime get from => _from;
  DateTime get to => _to;

  /// Số ngày của khoảng (tính cả hai đầu).
  int get dayCount =>
      DateTime.utc(_to.year, _to.month, _to.day).difference(DateTime.utc(_from.year, _from.month, _from.day)).inDays +
      1;

  /// Lần chọn ngày vừa rồi vượt 30 ngày nên đầu kia đã tự dời.
  bool get clamped => _clamped;

  /// Nhật ký của lần đọc xong gần nhất; giữ trong lúc đọc lại để màn không nháy.
  ReportJournal? get data => _data;
  ReportJournal? _data;

  bool get loaded => _data != null;
  bool get failed => load.error;
  bool get exporting => export.running;

  /// Số ngày trong khoảng có ghi; null khi đang đọc hay chưa đọc được.
  int? get loggedDays => load.running || _data == null ? null : reportLoggedDays(_data!, _from, _to);

  /// Ẩn số calo (tệp không có cột năng lượng); theo dữ liệu đã đọc.
  bool get hideCalories => data?.hideCalories ?? false;

  /// Chọn khoảng có sẵn; [ReportRange.custom] giữ khoảng đang có để người dùng chỉnh từng đầu.
  void selectRange(ReportRange r) {
    _range = r;
    _clamped = false;
    if (r != ReportRange.custom) {
      final n = switch (r) {
        ReportRange.days7 => 7,
        ReportRange.days14 => 14,
        _ => reportMaxDays,
      };
      final today = _today();
      _to = today;
      _from = DateTime(today.year, today.month, today.day - (n - 1));
    }
    _reload();
  }

  /// Đổi ngày đầu (tự chọn); quá 30 ngày thì ngày cuối lùi theo.
  void setFrom(DateTime d) {
    _range = ReportRange.custom;
    _from = DateTime(d.year, d.month, d.day);
    if (_to.isBefore(_from)) _to = _from;
    final maxTo = DateTime(_from.year, _from.month, _from.day + reportMaxDays - 1);
    _clamped = _to.isAfter(maxTo);
    if (_clamped) _to = maxTo;
    _reload();
  }

  /// Đổi ngày cuối (tự chọn, không quá hôm nay); quá 30 ngày thì ngày đầu tiến theo.
  void setTo(DateTime d) {
    _range = ReportRange.custom;
    final today = _today();
    _to = d.isAfter(today) ? today : DateTime(d.year, d.month, d.day);
    if (_from.isAfter(_to)) _from = _to;
    final minFrom = DateTime(_to.year, _to.month, _to.day - (reportMaxDays - 1));
    _clamped = _from.isBefore(minFrom);
    if (_clamped) _from = minFrom;
    _reload();
  }

  /// Đọc nhật ký của khoảng đang chọn; khoảng đổi trong lúc đọc (lần gọi thứ hai bị [Command] bỏ qua) thì đọc lại.
  Future<Result<ReportJournal>> _load() async {
    while (true) {
      final from = _from;
      final to = _to;
      final result = await _repository.read(from, to);
      if (from == _from && to == _to) {
        if (result case Ok(:final value)) _data = value;
        return result;
      }
    }
  }

  void _reload() {
    notifyListeners();
    unawaited(load.execute());
  }

  Future<Result<String?>> _export(ReportLabels labels) async {
    final from = _from;
    final to = _to;
    // Đọc lại ngay lúc xuất để tệp có cả mục vừa ghi.
    final read = await _repository.read(from, to);
    switch (read) {
      case Err(:final error):
        return Result.error(error);
      case Ok(:final value):
        final csv = buildReportCsv(
          pack: _pack,
          journal: value,
          from: from,
          to: to,
          exportedAt: clock.now(),
          labels: labels,
        );
        return _repository.save(reportFileName(from, to), csv);
    }
  }

  @override
  void dispose() {
    load
      ..removeListener(notifyListeners)
      ..dispose();
    export
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
