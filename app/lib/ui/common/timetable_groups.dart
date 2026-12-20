/// Các nhóm giờ của một thời gian biểu (Mỗi ngày, Theo thứ, Không giờ cố định, Chỉ hôm nay): dùng chung cho màn Thời
/// gian biểu uống của chủ máy và màn Thời gian biểu người nhà (đặc tả kho-dung-chung).
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/timetable.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../labels.dart';
import 'common_widgets.dart';
import 'schedule_pause_sheets.dart' show startsFromText;

/// Lượng mỗi lần của [s] theo đơn vị của [product]: (số, đơn vị).
(String, String) scheduleAmountOf(AppLocalizations l10n, Schedule s, Product? product) {
  if (product == null) return (fmt(s.servings), '');
  return (fmt(doseUnits(s.servings, product.unitsPerServing)), l10n.countUnit(product.countUnit));
}

/// "Magie 250 mg · 1 viên".
String scheduleProductText(AppLocalizations l10n, Schedule s, Product? product) {
  final (amount, unit) = scheduleAmountOf(l10n, s, product);
  return l10n.timetableRow(product?.name ?? '', amount, unit);
}

/// Các dòng của thời gian biểu [timetable]: một dòng mỗi giờ (bên dưới là các sản phẩm của giờ đó), một dòng mỗi lịch
/// không giờ cố định. Chạm một giờ gọi [onOpenSlot] (giờ, các thứ); chạm lịch không giờ gọi [onEditSchedule] (null:
/// không sửa được ở đây). [TimetableGroups] xếp các dòng theo nhóm; thẻ của một người nhà xếp liền nhau ([flat]).
class TimetableRows {
  TimetableRows(
    this.context, {
    required this.timetable,
    required this.productOf,
    required this.today,
    required this.onOpenSlot,
    this.onEditSchedule,
  }) : l10n = AppLocalizations.of(context);

  final BuildContext context;
  final AppLocalizations l10n;
  final Timetable timetable;
  final Product? Function(int productId) productOf;
  final String today;
  final void Function(int timeOfDay, int weekdays) onOpenSlot;
  final void Function(Schedule schedule)? onEditSchedule;

  List<Widget> get daily => [for (final slot in timetable.slots) _slotRow(slot)];

  List<Widget> get weekly => [
    for (final slot in timetable.weekly)
      _slotRow((timeOfDay: slot.timeOfDay!, rows: slot.rows), weekdays: slot.weekdays),
  ];

  List<Widget> get anytime => [
    for (final slot in timetable.anytime)
      for (final row in slot.rows) _anytimeRow(slot.weekdays, row),
  ];

  /// Lịch chỉ hôm nay, gom theo giờ; [labelled]: ghi "Chỉ hôm nay" cạnh giờ (khi không có tiêu đề nhóm).
  List<Widget> onlyToday({bool labelled = false}) => [
    for (final time in {for (final r in timetable.onlyToday) r.schedule.timeOfDay})
      _slotRow((
        timeOfDay: time,
        rows: [
          for (final r in timetable.onlyToday)
            if (r.schedule.timeOfDay == time) r,
        ],
      ), label: labelled ? l10n.scheduleOnlyToday : null),
  ];

  /// Mọi dòng liền nhau, không tiêu đề nhóm: Mỗi ngày, Theo thứ (giờ kèm các thứ), Không giờ cố định ("Trong ngày"),
  /// Chỉ hôm nay (giờ kèm "Chỉ hôm nay").
  List<Widget> get flat => [...daily, ...weekly, ...anytime, ...onlyToday(labelled: true)];

  String _productText(Schedule s) => scheduleProductText(l10n, s, productOf(s.productId));

  /// Dòng ghi chú của một lịch: ngày kết thúc, nhắc giờ của lịch không giờ, đổi từ ngày mai.
  List<Widget> _notes(TimetableRow row, {bool remind = true}) {
    final s = row.schedule;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return [
      if (row.state == ScheduleRowState.notStarted) Text(startsFromText(l10n, s.validFrom), style: muted),
      if (s.validTo != null && _endIsAhead(row.state))
        Text(l10n.scheduleUntil(fmtDayMonth(_previousDay(s.validTo!), clock.now())), style: muted),
      if (remind && s.anytime && s.remind) Text(l10n.timetableRemindAt(formatMinutesHhMm(s.timeOfDay)), style: muted),
      if (row.state == ScheduleRowState.untilToday) Text(l10n.productScheduleUntilToday, style: muted),
      if (row.state == ScheduleRowState.fromTomorrow) Text(l10n.productScheduleFromTomorrow, style: muted),
    ];
  }

  /// Lịch còn chạy tới ngày kết thúc xa: ghi thêm "Đến hết".
  static bool _endIsAhead(ScheduleRowState state) =>
      state == ScheduleRowState.current ||
      state == ScheduleRowState.fromTomorrow ||
      state == ScheduleRowState.notStarted;

  static String _previousDay(String day) {
    final p = day.split('-').map(int.parse).toList();
    return dayKey(DateTime(p[0], p[1], p[2] - 1));
  }

  /// Dòng một lịch không giờ cố định: sản phẩm, các thứ, ghi chú; chạm mở Sửa lịch của lịch đó, vì màn Sửa giờ chỉ dành
  /// cho lịch có giờ.
  Widget _anytimeRow(int weekdays, TimetableRow row) {
    final edit = onEditSchedule;
    final editable = edit != null && canEditSchedule(row, today);
    return ListRow(
      title: _productText(row.schedule),
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(l10n.timetableAnytimeDays(weekdaysSummary(l10n, weekdays))), ..._notes(row)],
      ),
      trailing: editable ? const Chevron() : null,
      onTap: editable ? () => edit(row.schedule) : null,
    );
  }

  /// Dòng một giờ: giờ (kèm các thứ nếu không phải mỗi ngày, hoặc kèm [label]), bên dưới là các sản phẩm của giờ đó;
  /// chạm cả dòng mở Sửa giờ của đúng giờ và thứ đó. Mỗi ngày và Theo thứ dùng chung bố cục (chủ dự án 07/12/2026).
  Widget _slotRow(TimeSlot slot, {int weekdays = allWeekdays, String? label}) {
    final time = formatMinutesHhMm(slot.timeOfDay);
    // Giờ chỉ còn lịch đến hết hôm nay thì không sửa được nữa.
    final editable = slot.rows.any(isEditableRow);
    final suffix = label ?? (weekdays == allWeekdays ? null : weekdaysSummary(l10n, weekdays));
    return ListRow(
      title: suffix == null ? time : l10n.timetableWeeklyCard(time, suffix),
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in slot.rows) ...[Text(_productText(row.schedule)), ..._notes(row, remind: false)],
        ],
      ),
      trailing: editable ? const Chevron() : null,
      onTap: editable ? () => onOpenSlot(slot.timeOfDay, weekdays) : null,
    );
  }
}

/// Thời gian biểu [timetable] chia nhóm (xem [TimetableRows]). Các nhóm Mỗi ngày, Theo thứ gập được; trạng thái gập giữ
/// theo widget.
class TimetableGroups extends StatefulWidget {
  const TimetableGroups({
    super.key,
    required this.timetable,
    required this.productOf,
    required this.today,
    required this.onOpenSlot,
    this.onEditSchedule,
  });

  final Timetable timetable;
  final Product? Function(int productId) productOf;
  final String today;
  final void Function(int timeOfDay, int weekdays) onOpenSlot;
  final void Function(Schedule schedule)? onEditSchedule;

  /// Thời gian biểu không có giờ nào để hiện.
  static bool isEmpty(Timetable t) => t.slots.isEmpty && t.weekly.isEmpty && t.anytime.isEmpty && t.onlyToday.isEmpty;

  @override
  State<TimetableGroups> createState() => _TimetableGroupsState();
}

class _TimetableGroupsState extends State<TimetableGroups> {
  /// Các nhóm đang gập; mặc định mở hết.
  final _folded = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final timetable = widget.timetable;
    final rows = TimetableRows(
      context,
      timetable: timetable,
      productOf: widget.productOf,
      today: widget.today,
      onOpenSlot: widget.onOpenSlot,
      onEditSchedule: widget.onEditSchedule,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (timetable.slots.isNotEmpty) ..._foldable('daily', l10n.timetableDaily, rows.daily),
        if (timetable.weekly.isNotEmpty) ..._foldable('weekly', l10n.timetableWeekly, rows.weekly),
        if (timetable.anytime.isNotEmpty) ...[SectionHeader.aboveCard(l10n.timetableAnytime), _rows(rows.anytime)],
        if (timetable.onlyToday.isNotEmpty) ...[
          SectionHeader.aboveCard(l10n.scheduleOnlyToday),
          _rows(rows.onlyToday()),
        ],
      ],
    );
  }

  /// Các dòng không có đầu dòng, trong một thẻ nhóm.
  Widget _rows(List<Widget> children) => Gutter(
    child: GroupCard(dividerInset: GroupCard.textRowTextInset, children: children),
  );

  /// Nhóm Mỗi ngày, Theo thứ: chạm tiêu đề để gập hoặc mở các dòng.
  List<Widget> _foldable(String key, String title, List<Widget> rows) {
    final folded = _folded.contains(key);
    return [
      SectionHeader.aboveCard(
        title,
        expanded: !folded,
        onTap: () => setState(() => folded ? _folded.remove(key) : _folded.add(key)),
      ),
      if (!folded) _rows(rows),
    ];
  }
}
