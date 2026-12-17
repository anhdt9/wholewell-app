/// Bảng "Ghi buổi tập" (Ghi khác dự kiến; thiết kế planner, "Đợt 4. Lịch tập"): điền sẵn đúng dự kiến, bỏ tích hoạt
/// động không tập, sửa số phút, giờ. Dùng ở thẻ "Buổi tập theo lịch" của Hôm nay và màn Lịch tập.
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/common_widgets.dart';
import 'activity_icon.dart';
import 'date_time_format.dart';

/// Kết quả của bảng: các hoạt động được tích (kèm số phút đã sửa) và giờ bắt đầu.
typedef PlanLogChoice = ({List<WorkoutPlanItem> items, DateTime at});

/// Mở bảng cho buổi [plan] ngày [day] (`YYYY-MM-DD`); [title] là tên hiện của lịch, [activityName] cho tên hoạt động.
/// Giờ mặc định là [initialAt]. Trả null khi đóng hay Hủy.
Future<PlanLogChoice?> showPlanLogSheet(
  BuildContext context, {
  required WorkoutPlan plan,
  required String day,
  required String title,
  required DateTime initialAt,
  required String Function(String code) activityName,
}) {
  final l10n = AppLocalizations.of(context);
  final form = GlobalKey<_PlanLogFormState>();
  return showDsBottomSheet<PlanLogChoice>(
    context: context,
    header: (_) => SheetTitle(l10n.planLogSheetTitle(title, formatMinutesHhMm(plan.timeOfDay))),
    builder: (_) => _PlanLogForm(key: form, plan: plan, initialAt: initialAt, activityName: activityName),
    // Nút ghim đáy bảng: nhiều hoạt động hay chữ lớn thì chỉ phần trên cuộn.
    actions: (ctx) => SheetActions(
      primary: FilledButton(onPressed: () => form.currentState?._save(), child: Text(l10n.saveAction)),
      secondary: TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l10n.cancelAction)),
    ),
  );
}

class _PlanLogForm extends StatefulWidget {
  const _PlanLogForm({super.key, required this.plan, required this.initialAt, required this.activityName});

  final WorkoutPlan plan;
  final DateTime initialAt;
  final String Function(String code) activityName;

  @override
  State<_PlanLogForm> createState() => _PlanLogFormState();
}

class _PlanLogFormState extends State<_PlanLogForm> {
  late final List<bool> _checked = List.filled(widget.plan.items.length, true);
  late final List<TextEditingController> _minutes = [
    for (final i in widget.plan.items) TextEditingController(text: '${i.minutes}'),
  ];
  late DateTime _at = widget.initialAt;
  bool _tried = false;

  @override
  void dispose() {
    for (final c in _minutes) {
      c.dispose();
    }
    super.dispose();
  }

  int? _parsed(int i) {
    final v = int.tryParse(_minutes[i].text.trim());
    return v != null && v >= 1 && v <= maxWorkoutPlanMinutes ? v : null;
  }

  bool get _noneChecked => !_checked.contains(true);

  bool get _timeNotYet => _at.isAfter(clock.now());

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (picked == null || !mounted) return;
    setState(() => _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute));
  }

  void _save() {
    final bad = [
      for (var i = 0; i < _checked.length; i++)
        if (_checked[i] && _parsed(i) == null) i,
    ];
    if (_noneChecked || bad.isNotEmpty || _timeNotYet) {
      setState(() => _tried = true);
      return;
    }
    Navigator.of(context).pop<PlanLogChoice>((
      items: [
        for (var i = 0; i < _checked.length; i++)
          if (_checked[i]) WorkoutPlanItem(widget.plan.items[i].activityCode, _parsed(i)!),
      ],
      at: _at,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = widget.plan.items;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          CheckboxRow(
            flush: true,
            title: activityLabel(widget.activityName(items[i].activityCode)),
            value: _checked[i],
            onChanged: (v) => setState(() => _checked[i] = v),
          ),
          if (_checked[i])
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: GroupCard.iconRowTextInset - AppSpacing.md,
                bottom: AppSpacing.sm,
              ),
              child: TextField(
                controller: _minutes[i],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.planMinutesLabel,
                  suffixText: l10n.workoutMinutesSuffix,
                  errorText: _tried && _parsed(i) == null ? l10n.planMinutesError : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
        ],
        if (_tried && _noneChecked) FieldErrorText(l10n.planLogPickOne),
        ValueTile(
          icon: AppDuotone.time,
          tone: context.dsColors.series5,
          label: l10n.workoutTime,
          value: formatMinutesHhMm(_at.hour * 60 + _at.minute),
          onTap: _pickTime,
          errorText: _timeNotYet ? l10n.entryTimeNotYet : null,
        ),
      ],
    );
  }
}
