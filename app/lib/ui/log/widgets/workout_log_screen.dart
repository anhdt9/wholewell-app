/// Thêm buổi tập mới hoặc sửa/xóa một buổi tập đã ghi: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3; thiết kế
/// audit-ux-2026-12-04, mục 16). Thêm: chọn trong danh sách (nhóm "Gần đây" ở đầu, rồi "Hoạt động của bạn" kèm dòng
/// "Thêm hoạt động", đặc tả custom-activity). Sửa: biểu mẫu ngắn.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../domain/activity_choice.dart';
import '../../../domain/workout_plans.dart' show PlanSession;
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../core/activity_icon.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/workout_log_view_model.dart';
import 'custom_activity_form_screen.dart';
import '../../core/push_once.dart';

class WorkoutLogScreen extends StatefulWidget {
  const WorkoutLogScreen({super.key, required this.viewModel});

  final WorkoutLogViewModel viewModel;

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen> {
  static const _defaultMinutes = '30';

  late String? _code = _vm.editing?.workout.activityCode;
  late final _minutes = TextEditingController(
    text: _vm.editing == null ? _defaultMinutes : fmt(_vm.editing!.workout.minutes),
  );

  /// Ô lọc tại chỗ (đặc tả bot-thao-tac-thua, mục B): có chữ thì phần dưới thay bằng hoạt động khớp.
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  /// Lỗi chỉ hiện sau khi bấm Lưu; sửa ô thì hết.
  bool _minutesError = false;

  /// Người dùng đã gõ vào ô phút: chọn hoạt động không ghi đè số đã gõ.
  bool _minutesTouched = false;
  bool _readingMinutes = false;

  /// Có buổi theo lịch cùng hoạt động: true là "Thay cho buổi theo lịch", false là "Ghi thêm". null khi chưa chọn: chọn
  /// sẵn "Thay cho" khi buổi lệch giờ chọn không quá 2 giờ, xa hơn chọn sẵn "Ghi thêm" (kiểm toán S24 22/12/2026, mục 9).
  bool? _replacePlanChoice;
  bool _pickError = false;

  /// Giá trị lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?").
  late final (String?, String, DateTime) _initial;

  WorkoutLogViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  (String?, String, DateTime) get _current => (_code, _minutes.text, _vm.at);

  @override
  void initState() {
    super.initState();
    _initial = _current;
  }

  @override
  void dispose() {
    _minutes.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Số phút hợp lệ (số nguyên 1–600, như lịch tập; chủ dự án chốt 22/12/2026), null khi trống hay sai.
  double? get _parsedMinutes => validWorkoutMinutes(int.tryParse(_minutes.text.trim()))?.toDouble();

  /// Calo của [a] theo số phút đang nhập; null khi chưa tính được hoặc đang ẩn calo.
  int? _kcal(ActivityChoice a) {
    final minutes = _parsedMinutes;
    if (minutes == null || _vm.hideCalories) return null;
    return _vm.kcal(a, minutes)?.round();
  }

  /// Hoạt động đang chọn. Hoạt động tự thêm vừa bị xóa thì coi như bỏ chọn (Hoàn tác thì chọn lại), trừ khi đó là
  /// hoạt động của buổi tập đang sửa.
  ActivityChoice? get _selected {
    final a = _vm.activity(_code);
    final deleted = a?.custom?.archived ?? false;
    return deleted && _code != _vm.editing?.workout.activityCode ? null : a;
  }

  /// Mở biểu mẫu thêm ([editing] null, tên điền sẵn [name]) hay sửa hoạt động tự thêm; thêm xong thì chọn hoạt động mới.
  Future<void> _openActivityForm({CustomActivity? editing, String name = ''}) async {
    final id = await context.pushScreenOnce<int>(
      (_) => CustomActivityFormScreen(viewModel: _vm, editing: editing, initialName: name),
    );
    if (id != null && editing == null && mounted) _select(customActivityCode(id));
  }

  /// Xóa từ nút ⋮: xóa ngay, báo "Đã xóa …" kèm Hoàn tác.
  Future<void> _deleteActivity(CustomActivity c) async {
    if (_vm.deleteActivity.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _vm.deleteActivity.execute(c.id);
    final result = _vm.deleteActivity.result;
    _vm.deleteActivity.clearResult();
    if (result != null) showDeleteResult(messenger, l10n, c.name, result);
  }

  /// Xóa chữ lọc, đóng bàn phím, danh sách trở lại và về đầu.
  void _clearSearch() {
    _searchFocus.unfocus();
    if (_search.text.isEmpty) return;
    _search.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Quay lại của hệ thống khi ô lọc có chữ: chỉ xóa chữ, ở lại màn.
  bool _onBack() {
    if (_search.text.isEmpty) return false;
    _clearSearch();
    return true;
  }

  /// Chạm một kết quả lọc: chọn hoạt động đó, xóa chữ.
  void _pickFromSearch(String code) {
    _clearSearch();
    _select(code);
  }

  void _select(String code) {
    // Màn Chọn hoạt động của lịch tập: chọn là xong.
    if (_vm.pickOnly) {
      Navigator.of(context).pop(code);
      return;
    }
    setState(() {
      _code = code;
      _readingMinutes = !_vm.isEditing && !_minutesTouched;
      _pickError = false;
      _replacePlanChoice = null;
    });
    if (_readingMinutes) unawaited(_prefillMinutes(code));
  }

  /// Thêm buổi tập: chọn hoạt động mà chưa gõ ô phút thì điền số phút lần trước của hoạt động đó (đặc tả
  /// ux-thao-tac-2026-12-18, mục 5). Chưa ghi lần nào mà số trong ô do app tự điền thì đưa về 30.
  Future<void> _prefillMinutes(String code) async {
    final last = await _vm.lastMinutesOf(code);
    if (!mounted || _minutesTouched || _code != code) return;
    final valid = last == null ? null : validWorkoutMinutes(last.round());
    final next = valid == null ? _defaultMinutes : '$valid';

    setState(() {
      _readingMinutes = false;
      _minutes.text = next;
      _minutesError = false;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_vm.at));
    if (picked != null && mounted) _vm.setTime(picked.hour, picked.minute);
  }

  Future<void> _save() async {
    if (_readingMinutes || _vm.save.running || _vm.delete.running) return;
    final selected = _selected;
    final minutes = _parsedMinutes;
    setState(() {
      _minutesError = minutes == null;
      _pickError = selected == null;
    });
    if (_vm.isEditing && (_minutesError || _pickError || _vm.timeNotYet)) revealFirstError(context);
    // Lỗi giờ nằm dưới dòng Giờ: cuộn danh sách về đầu cho thấy, không lưu.
    if (_vm.timeNotYet && !_vm.plansOneOff) {
      if (!_vm.isEditing && _scroll.hasClients) {
        _scroll.animateTo(0, duration: Durations.medium2, curve: Easing.standard);
      }
      return;
    }
    if (selected == null || minutes == null) return;
    final match = _vm.matchingSession(selected.code);
    final oneOff = _vm.plansOneOff;
    final replace = match != null && _replacesPlan(match);
    await _vm.save.execute((entry: selected.entry(minutes), replace: replace ? match : null));
    if (!mounted || _vm.save.result == null) return;
    if (_vm.save.completed) {
      final l10n = AppLocalizations.of(context);
      final name = activityLabel(selected.name);
      AppFeedback.showSnack(
        context,
        oneOff
            ? l10n.workoutPlannedSnack(fmtTime24(_vm.at))
            : _vm.isEditing
            ? l10n.workoutUpdatedSnack(name)
            : l10n.workoutLoggedSnack(name),
      );
      Navigator.of(context).pop();
    } else {
      _vm.save.clearResult();
      await showSaveFailedDialog(context);
    }
  }

  /// Xóa ngay, không hỏi; xóa được thì đóng màn, màn trước hiện "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _delete() async {
    if (_vm.editing == null || _vm.save.running || _vm.delete.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = activityLabel(_vm.editingName);
    await _vm.delete.execute();
    final result = _vm.delete.result;
    if (result == null) return;
    if (result is Ok && mounted) Navigator.of(context).pop();
    showDeleteResult(messenger, l10n, name, result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.save, _vm.delete, _vm.quickLog]),
    builder: (context, _) => FormDialog(
      title: _vm.pickOnly
          ? AppLocalizations.of(context).planPickActivityTitle
          : _vm.isEditing
          ? AppLocalizations.of(context).workoutEditTitle
          : AppLocalizations.of(context).workoutAddTitle,
      showConfirm: !_vm.pickOnly,
      confirmLabel: _vm.plansOneOff ? AppLocalizations.of(context).workoutFutureSave : null,
      onConfirm: _save,
      confirmEnabled: !_readingMinutes,
      busy: _vm.save.running || _vm.delete.running,
      hasChanges: () => _current != _initial,
      onBack: _vm.isEditing ? null : _onBack,
      body: _vm.isEditing ? _editForm(context) : _addList(context),
    ),
  );

  Widget _minutesField(AppLocalizations l10n) => Gutter(
    child: TextField(
      controller: _minutes,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: l10n.workoutDuration,
        suffixText: l10n.workoutMinutesSuffix,
        errorText: _minutesError ? l10n.planMinutesError : null,
      ),
      onChanged: (_) => setState(() {
        _minutesError = false;
        _minutesTouched = true;
        _readingMinutes = false;
      }),
    ),
  );

  Widget _timeTile(AppLocalizations l10n) => ValueTile(
    icon: AppDuotone.time,
    tone: context.dsColors.series5,
    label: l10n.workoutTime,
    value: fmtTime24(_vm.at),
    onTap: _pickTime,
    errorText: _vm.timeNotYet && !_vm.plansOneOff ? l10n.entryTimeNotYet : null,
  );

  /// Dưới dòng Giờ: giờ chưa tới thì báo sẽ đặt lịch một lần kèm công tắc nhắc; có buổi theo lịch cùng hoạt động thì
  /// cho chọn thay cho buổi đó hay ghi thêm (thiết kế planner, đợt 4).
  List<Widget> _planRows(AppLocalizations l10n) {
    if (_vm.plansOneOff) {
      return [
        Gutter(top: AppSpacing.sm, bottom: AppSpacing.xs, child: Text(l10n.workoutFutureNote)),
        SwitchRow(
          leading: IconBadge(AppDuotone.reminder, tone: context.dsColors.series5),
          title: l10n.workoutFutureRemind(fmtTime24(_vm.at)),
          value: _vm.remindOneOff,
          onChanged: _vm.setRemindOneOff,
        ),
      ];
    }
    final match = _vm.matchingSession(_selected?.code);
    if (match == null) return const [];
    final plan = match.plan;
    return [
      Gutter(
        top: AppSpacing.sm,
        bottom: AppSpacing.xs,
        child: Text(l10n.workoutPlanMatch(plan.name ?? l10n.planDefaultName, formatMinutesHhMm(plan.timeOfDay))),
      ),
      RadioGroup<bool>(
        groupValue: _replacesPlan(match),
        onChanged: (v) {
          if (v != null) setState(() => _replacePlanChoice = v);
        },
        child: Column(
          children: [
            RadioRow<bool>(
              value: true,
              title: l10n.workoutPlanReplace,
              // Buổi nhiều hoạt động: thay cho buổi là đánh dấu cả buổi, dù chỉ ghi một hoạt động.
              subtitle: plan.items.length > 1 ? l10n.workoutPlanReplaceMany(plan.items.length) : null,
            ),
            RadioRow<bool>(value: false, title: l10n.workoutPlanExtra),
          ],
        ),
      ),
    ];
  }

  Widget _pickErrorLine(AppLocalizations l10n) =>
      Gutter(bottom: AppSpacing.sm, child: FieldErrorText(l10n.workoutPickRequired));

  Widget _addList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final vm = _vm;
    final selected = _selected;
    final summary = selected == null ? null : _summary(l10n, selected);
    // Chữ từ 150%: phần đầu chiếm gần hết màn, cuộn cùng danh sách. Chỉ xét cỡ chữ và chiều cao màn (không xét bàn phím)
    // để ô đang gõ không bị chuyển chỗ khi bàn phím mở.
    final unpinned = MediaQuery.textScalerOf(context).scale(1) >= 1.5 && MediaQuery.sizeOf(context).height < 900;
    final header = [
      if (!vm.viewingToday && !vm.pickOnly) LoggingDayNote(vm.viewedDay),
      if (!vm.pickOnly) _minutesField(l10n),
      Gutter(
        top: AppSpacing.md,
        bottom: AppSpacing.sm,
        child: InlineSearchField(
          controller: _search,
          focusNode: _searchFocus,
          hint: l10n.workoutSearch,
          clearTooltip: l10n.searchClearTooltip,
          // Lọc trên máy: danh sách bên dưới tự nghe chữ trong ô.
          onChanged: (_) {},
        ),
      ),
      // Hoạt động đang chọn: calo rồi MET (danh sách bên dưới chỉ có calo).
      if (summary != null && !vm.pickOnly)
        Gutter(
          bottom: AppSpacing.sm,
          child: _withAgeNote(l10n, selected!, Text(summary, style: tabularNumberStyle(theme.textTheme.bodyMedium))),
        ),
      if (_pickError) _pickErrorLine(l10n),
    ];

    return RadioGroup<String>(
      groupValue: _code,
      onChanged: (v) {
        if (v != null) _select(v);
      },
      // Thời lượng, ô tìm và dòng tóm tắt ghim trên đầu; chỉ danh sách cuộn (chủ dự án yêu cầu 04/12/2026).
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Chỗ còn quá thấp (bàn phím mở, chữ rất lớn) thì phần ghim tự cuộn thay vì tràn.
            if (!unpinned)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                child: _PinnedHeader(list: _scroll, children: header),
              ),
            Expanded(
              // Chỉ danh sách dựng lại theo chữ lọc; phần ghim (ô phút, ô tìm) giữ nguyên.
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _search,
                builder: (context, value, _) {
                  final query = value.text.trim();
                  return ListView(
                    controller: _scroll,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                    children: [
                      if (unpinned) ...[const SizedBox(height: AppSpacing.sm), ...header],
                      if (query.isNotEmpty)
                        ..._resultTiles(context, query, _pickFromSearch, (name) {
                          _clearSearch();
                          unawaited(_openActivityForm(name: name));
                        })
                      else ...[
                        if (!vm.pickOnly) Gutter(child: GroupCard(children: [_timeTile(l10n), ..._planRows(l10n)])),
                        // Chờ nhóm "Gần đây" rồi mới dựng danh sách, để không chèn dòng vào giữa lúc đang xem.
                        if (!vm.recentLoaded)
                          const DelayedProgress()
                        else ...[
                          if (vm.recent.isNotEmpty) ...[
                            SectionHeader.aboveCard(l10n.workoutRecent),
                            ..._radioCard(l10n, vm.recent, quick: true),
                          ],
                          // Luôn hiện, kể cả khi chưa có hoạt động nào: dòng cuối là "Thêm hoạt động" (thiết kế
                          // custom-activity, khác đặc tả 1).
                          SectionHeader.aboveCard(l10n.workoutMine),
                          ...GroupCardSlice.of([
                            for (final a in vm.mine) _mineRow(l10n, a),
                            ListRow(
                              leading: IconBadge(AppDuotone.add, tone: context.dsColors.series5),
                              title: l10n.workoutAddActivity,
                              subtitle: l10n.workoutAddActivityHint,
                              trailing: const Chevron(),
                              onTap: _openActivityForm,
                            ),
                          ]),
                          SectionHeader.aboveCard(l10n.workoutOthers),
                          ..._radioCard(l10n, vm.others),
                        ],
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Dòng tóm tắt hoạt động đang chọn: calo, hay MET khi chưa tính được calo (thư viện); hoạt động tự thêm ghi "(số
  /// bạn nhập)", không có số thì "chưa có số calo", đang ẩn calo thì không có dòng.
  String? _summary(AppLocalizations l10n, ActivityChoice a) {
    final name = activityLabel(a.name);
    final kcal = _kcal(a);
    final library = a.library;
    if (library != null) {
      return kcal == null ? l10n.workoutSummaryMet(name, fmt(library.met)) : l10n.workoutSummary(name, kcal);
    }
    if (_vm.hideCalories) return null;
    if (kcal != null) return l10n.workoutSummaryCustom(name, kcal);
    return a.custom!.kcalPerHour == null ? l10n.workoutSummaryCustomNoKcal(name) : null;
  }

  String? _kcalLine(AppLocalizations l10n, ActivityChoice a) {
    // Giờ chưa tới thì lưu thành lịch, không phải buổi đã tập: không có số calo. Chọn cho lịch tập cũng vậy.
    if (_vm.hideCalories || _vm.plansOneOff || _vm.pickOnly) return null;
    if (a.custom?.kcalPerHour == null && a.isCustom) return l10n.workoutNoKcal;
    final kcal = _kcal(a);
    return kcal == null ? null : l10n.todayKcal(kcal);
  }

  /// Hơn 50 hoạt động: thẻ nhóm dựng dần theo chỗ đang xem.
  /// [quick]: nhóm "Gần đây", dòng có số phút lần trước thì có nút "Ghi" ghi nhanh (đặc tả workout-quick-log).
  List<Widget> _radioCard(AppLocalizations l10n, List<ActivityChoice> activities, {bool quick = false}) =>
      GroupCardSlice.of([
        for (final a in activities)
          // Chọn hoạt động cho lịch tập: chạm là xong, nên là dòng thường, không phải ô chọn một.
          if (_vm.pickOnly)
            ListRow(
              leading: IconBadge(activityIcon(a.code), tone: context.dsColors.series5),
              title: activityLabel(a.name),
              onTap: () => _select(a.code),
            )
          else if (quick && _vm.quickMinutes(a.code) != null)
            _quickRow(l10n, a, _vm.quickMinutes(a.code)!)
          else
            RadioRow<String>(
              value: a.code,
              title: activityLabel(a.name),
              subtitle: _kcalLine(l10n, a),
              trailing: DuotoneIcon(activityIcon(a.code)),
            ),
      ]);

  /// Dòng "Gần đây" có nút "Ghi": dòng phụ là số phút lần trước (kèm calo của số phút đó).
  Widget _quickRow(AppLocalizations l10n, ActivityChoice a, double minutes) {
    final name = activityLabel(a.name);
    final m = fmt(minutes);
    final kcal = _vm.hideCalories ? null : _vm.kcal(a, minutes)?.round();
    final busy = _vm.quickLog.running || _vm.save.running;
    return RadioRow<String>(
      value: a.code,
      title: name,
      subtitle: kcal == null ? l10n.workoutQuickMinutes(m) : l10n.workoutQuickMinutesKcal(m, kcal),
      action: Semantics(
        container: true,
        button: true,
        label: l10n.workoutQuickLogSemantics(name, m),
        excludeSemantics: true,
        onTap: busy ? null : () => unawaited(_quickLog(a)),
        child: FilledButton.tonalIcon(
          style: DsButtonStyles.small(context),
          onPressed: busy ? null : () => unawaited(_quickLog(a)),
          icon: _vm.quickLoggingCode == a.code ? const ButtonSpinner() : const Icon(AppIcons.add),
          label: Text(l10n.workoutQuickLog),
        ),
      ),
    );
  }

  bool _replacesPlan(PlanSession match) => _replacePlanChoice ?? _vm.isNearSession(match);

  /// Ghi nhanh [a] với số phút lần trước: ghi được thì đóng màn, màn trước báo kèm Hoàn tác; lỗi thì ở lại màn.
  Future<void> _quickLog(ActivityChoice a) async {
    final vm = _vm;
    final minutes = vm.quickMinutes(a.code);
    if (minutes == null || vm.quickLog.running || vm.save.running) return;
    final l10n = AppLocalizations.of(context);
    await vm.quickLog.execute(a);
    if (!mounted) return;
    final result = vm.quickLog.result;
    vm.quickLog.clearResult();
    switch (result) {
      case Ok(:final value):
        unawaited(HapticFeedback.lightImpact());
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        // Đã đánh dấu buổi theo lịch (lệch không quá 2 giờ) thì nêu buổi đó (kiểm toán S24 22/12/2026, mục 9).
        final plan = vm.quickLoggedPlan;
        AppFeedback.show(
          messenger,
          plan == null
              ? l10n.workoutQuickLoggedSnack(activityLabel(a.name), fmt(minutes))
              : l10n.workoutQuickLoggedPlanSnack(
                  activityLabel(a.name),
                  fmt(minutes),
                  formatMinutesHhMm(plan.plan.timeOfDay),
                ),
          action: SnackBarAction(
            label: l10n.undoAction,
            onPressed: undoReporting(messenger, l10n, vm.undoQuickLog(value)),
          ),
        );
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
      case null:
        break;
    }
  }

  /// Dòng hoạt động tự thêm: chạm để chọn, ⋮ để sửa hay xóa.
  Widget _mineRow(AppLocalizations l10n, ActivityChoice a) {
    final c = a.custom!;
    final menu = RowMenuButton(
      tooltip: l10n.workoutActivityMenu(c.name),
      items: [
        RowMenuItem(
          label: l10n.editAction,
          icon: AppIcons.edit,
          onPressed: () => _openActivityForm(editing: c),
        ),
        RowMenuItem(
          label: l10n.deleteAction,
          icon: AppIcons.delete,
          destructive: true,
          onPressed: () => _deleteActivity(c),
        ),
      ],
    );
    if (_vm.pickOnly) {
      return ListRow(
        leading: IconBadge(activityIcon(a.code), tone: context.dsColors.series5),
        title: c.name,
        trailing: menu,
        onTap: () => _select(a.code),
      );
    }
    return RadioRow<String>(value: a.code, title: c.name, subtitle: _kcalLine(l10n, a), trailing: menu);
  }

  /// Biểu mẫu ngắn: hoạt động, thời lượng, giờ, calo, xóa.
  Widget _editForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final selected = _selected;
    final energy = selected == null ? null : _energyLine(l10n, selected);

    return FormScrollBody(
      children: [
        Gutter(
          bottom: AppSpacing.md,
          child: GroupCard(
            children: [
              SearchViewButton(
                hint: l10n.workoutSearch,
                clearTooltip: l10n.searchClearTooltip,
                anchor: (context, open) => ListRow(
                  leading: IconBadge(activityIcon(_code ?? ''), tone: context.dsColors.series5),
                  title: activityLabel(selected?.name ?? _vm.editingName),
                  subtitle: l10n.workoutActivity,
                  trailing: const Chevron(),
                  onTap: open,
                ),
                results: (context, query, close) => _resultTiles(
                  context,
                  query,
                  (code) {
                    close();
                    _select(code);
                  },
                  (name) {
                    close();
                    unawaited(_openActivityForm(name: name));
                  },
                ),
              ),
            ],
          ),
        ),
        if (_pickError) _pickErrorLine(l10n),
        _minutesField(l10n),
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(children: [_timeTile(l10n)]),
        ),
        if (_vm.editingPlan case final plan?)
          Gutter(
            top: AppSpacing.xs,
            child: Text(
              l10n.workoutFromPlan(plan.name ?? l10n.planDefaultName, formatMinutesHhMm(plan.timeOfDay)),
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (energy != null)
          Gutter(
            top: AppSpacing.md,
            child: _withAgeNote(l10n, selected!, Text(energy, style: tabularNumberStyle(theme.textTheme.titleMedium))),
          ),
        DestructiveCard(label: l10n.removeFromDiary, onPressed: _delete),
      ],
    );
  }

  /// Dòng calo [line] của [a], kèm câu về tuổi của số liệu khi app đang hiện calo tự tính cho người 18 tuổi hay từ 60
  /// tuổi (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8).
  Widget _withAgeNote(AppLocalizations l10n, ActivityChoice a, Widget line) =>
      _kcal(a) == null || !_vm.outsideMetAges(a)
      ? line
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line,
            Text(l10n.workoutAdultAgeNote, style: context.noteText),
          ],
        );

  /// Calo của buổi tập đang sửa: như dòng tóm tắt của màn Thêm, không kèm tên.
  String? _energyLine(AppLocalizations l10n, ActivityChoice a) {
    final kcal = _kcal(a);
    final library = a.library;
    if (library != null) return kcal == null ? l10n.workoutMet(fmt(library.met)) : l10n.workoutEnergy(kcal);
    if (_vm.hideCalories) return null;
    if (kcal != null) return l10n.workoutEnergyCustom(kcal);
    return a.custom!.kcalPerHour == null ? l10n.workoutNoKcal : null;
  }

  /// Kết quả tìm (lọc tại chỗ ở màn Thêm, màn tìm khi sửa): chưa gõ thì chia "Gần đây", "Hoạt động của bạn" và "Hoạt
  /// động khác"; đang gõ thì một danh sách. Chạm một dòng là chọn ([onPick]); không có kết quả thì có nút thêm hoạt
  /// động mang chữ đang gõ ([onAdd]).
  List<Widget> _resultTiles(
    BuildContext context,
    String query,
    ValueChanged<String> onPick,
    ValueChanged<String> onAdd,
  ) {
    final l10n = AppLocalizations.of(context);
    final tone = context.dsColors.series5;
    Widget tile(ActivityChoice a) => Semantics(
      selected: a.code == _code,
      child: ListRow(
        leading: IconBadge(activityIcon(a.code), tone: tone),
        title: activityLabel(a.name),
        subtitle: _kcalLine(l10n, a),
        trailing: a.code == _code ? Icon(AppIcons.check, color: context.dsColors.brand.text) : null,
        onTap: () => onPick(a.code),
      ),
    );
    if (query.isEmpty && _vm.recent.isNotEmpty) {
      final mine = _vm.mine;
      return [
        SectionHeader(l10n.workoutRecent),
        for (final a in _vm.recent) tile(a),
        if (mine.isNotEmpty) ...[SectionHeader(l10n.workoutMine), for (final a in mine) tile(a)],
        SectionHeader(l10n.workoutOthers),
        for (final a in _vm.others) tile(a),
      ];
    }
    final acts = _vm.activities(query);
    if (acts.isEmpty) {
      final name = query.trim();
      return [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Text(l10n.workoutNoMatch, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: () => onAdd(name),
                icon: const Icon(AppIcons.add),
                label: Text(l10n.workoutAddNamed(name)),
              ),
            ],
          ),
        ),
      ];
    }
    return [for (final a in acts) tile(a)];
  }
}

/// Phần ghim dưới thanh tiêu đề: khi danh sách [list] cuộn bên dưới thì đổi sang nền nổi cùng thanh tiêu đề.
class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({required this.list, required this.children});

  final ScrollController list;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return ListenableBuilder(
      listenable: list,
      builder: (context, child) {
        final under = list.hasClients && list.position.extentBefore > 0;
        return Material(color: under ? ds.raised : ds.canvas, child: child);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}
