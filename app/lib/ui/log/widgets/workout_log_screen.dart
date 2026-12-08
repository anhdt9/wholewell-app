/// Thêm buổi tập mới hoặc sửa/xóa một buổi tập đã ghi: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3; thiết kế
/// audit-ux-2026-12-04, mục 16). Thêm: chọn trong danh sách (nhóm "Gần đây" ở đầu). Sửa: biểu mẫu ngắn.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../core/activity_icon.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/workout_log_view_model.dart';

class WorkoutLogScreen extends StatefulWidget {
  const WorkoutLogScreen({super.key, required this.viewModel});

  final WorkoutLogViewModel viewModel;

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen> {
  late String? _code = _vm.editing?.workout.activityCode;
  late final _minutes = TextEditingController(text: _vm.editing == null ? '30' : fmt(_vm.editing!.workout.minutes));
  final _search = SearchController();
  final _scroll = ScrollController();

  /// Lỗi chỉ hiện sau khi bấm Lưu; sửa ô thì hết.
  bool _minutesError = false;
  bool _pickError = false;

  /// Giá trị lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?").
  late final (String?, String, DateTime) _initial;

  WorkoutLogViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _searchChanges = ListenableMemo();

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
    _scroll.dispose();
    super.dispose();
  }

  /// Số phút hợp lệ (lớn hơn 0), null khi trống hay sai.
  double? get _parsedMinutes {
    final v = double.tryParse(_minutes.text.trim().replaceAll(',', '.'));
    return v != null && v.isFinite && v > 0 ? v : null;
  }

  /// Calo của [a] theo số phút đang nhập; null khi chưa tính được hoặc đang ẩn calo.
  int? _kcal(Activity a) {
    final minutes = _parsedMinutes;
    if (minutes == null || _vm.hideCalories) return null;
    return _vm.kcal(a, minutes)?.round();
  }

  void _select(String code) => setState(() {
    _code = code;
    _pickError = false;
  });

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_vm.at));
    if (picked != null && mounted) _vm.setTime(picked.hour, picked.minute);
  }

  Future<void> _save() async {
    if (_vm.save.running || _vm.delete.running) return;
    final selected = _vm.activity(_code);
    final minutes = _parsedMinutes;
    setState(() {
      _minutesError = minutes == null;
      _pickError = selected == null;
    });
    // Lỗi giờ nằm dưới dòng Giờ: cuộn danh sách về đầu cho thấy, không lưu.
    if (_vm.timeNotYet) {
      if (!_vm.isEditing && _scroll.hasClients) {
        _scroll.animateTo(0, duration: Durations.medium2, curve: Easing.standard);
      }
      return;
    }
    if (selected == null || minutes == null) return;
    await _vm.save.execute(WorkoutEntry(activityCode: selected.code, minutes: minutes));
    if (!mounted || _vm.save.result == null) return;
    if (_vm.save.completed) {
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
    listenable: _changes([_vm, _vm.save, _vm.delete]),
    builder: (context, _) => FormDialog(
      title: _vm.isEditing
          ? AppLocalizations.of(context).workoutEditTitle
          : AppLocalizations.of(context).workoutAddTitle,
      onConfirm: _save,
      busy: _vm.save.running || _vm.delete.running,
      hasChanges: () => _current != _initial,
      body: _vm.isEditing ? _editForm(context) : _addList(context),
    ),
  );

  Widget _minutesField(AppLocalizations l10n) => Gutter(
    child: TextField(
      controller: _minutes,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: l10n.workoutDuration,
        suffixText: l10n.workoutMinutesSuffix,
        errorText: _minutesError ? l10n.labelInvalidPos : null,
      ),
      onChanged: (_) => setState(() => _minutesError = false),
    ),
  );

  Widget _timeTile(AppLocalizations l10n) => ValueTile(
    icon: Symbols.schedule,
    label: l10n.workoutTime,
    value: fmtTime24(_vm.at),
    onTap: _pickTime,
    errorText: _vm.timeNotYet ? l10n.entryTimeNotYet : null,
  );

  Widget _pickErrorLine(AppLocalizations l10n, ColorScheme cs) => Gutter(
    bottom: AppSpacing.sm,
    child: Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(Symbols.error, size: 18, color: cs.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              l10n.workoutPickRequired,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.error),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _addList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final vm = _vm;
    final selected = vm.activity(_code);
    final kcal = selected == null ? null : _kcal(selected);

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
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight),
              child: _PinnedHeader(
                list: _scroll,
                children: [
                  if (!vm.viewingToday) LoggingDayNote(vm.viewedDay),
                  _minutesField(l10n),
                  Gutter(
                    top: AppSpacing.md,
                    bottom: AppSpacing.sm,
                    child: SearchViewBar(
                      controller: _search,
                      hint: l10n.workoutSearch,
                      clearTooltip: l10n.searchClearTooltip,
                      onQueryChanged: (_) {},
                      onClose: _search.clear,
                      results: _searchResults,
                    ),
                  ),
                  // Hoạt động đang chọn: calo rồi MET (danh sách bên dưới chỉ có calo).
                  if (selected != null)
                    Gutter(
                      bottom: AppSpacing.sm,
                      child: Text(
                        kcal == null
                            ? l10n.workoutSummaryMet(activityLabel(selected.nameVi), fmt(selected.met))
                            : l10n.workoutSummary(activityLabel(selected.nameVi), kcal, fmt(selected.met)),
                        style: tabularNumberStyle(theme.textTheme.bodyMedium),
                      ),
                    ),
                  if (_pickError) _pickErrorLine(l10n, theme.colorScheme),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: [
                  _timeTile(l10n),
                  // Chờ nhóm "Gần đây" rồi mới dựng danh sách, để không chèn dòng vào giữa lúc đang xem.
                  if (!vm.recentLoaded)
                    const DelayedProgress()
                  else if (vm.recent.isEmpty)
                    for (final a in vm.others) _radioTile(l10n, a)
                  else ...[
                    SectionHeader(l10n.workoutRecent),
                    for (final a in vm.recent) _radioTile(l10n, a),
                    SectionHeader(l10n.workoutOthers),
                    for (final a in vm.others) _radioTile(l10n, a),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _kcalLine(AppLocalizations l10n, Activity a) {
    final kcal = _kcal(a);
    return kcal == null ? null : Text(l10n.todayKcal(kcal), style: tabularNumberStyle(null));
  }

  Widget _radioTile(AppLocalizations l10n, Activity a) => RadioListTile<String>(
    value: a.code,
    secondary: Icon(activityIcon(a.code)),
    title: Text(activityLabel(a.nameVi)),
    subtitle: _kcalLine(l10n, a),
  );

  /// Biểu mẫu ngắn: hoạt động, thời lượng, giờ, calo, xóa.
  Widget _editForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final selected = _vm.activity(_code);
    final kcal = selected == null ? null : _kcal(selected);

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
      children: [
        SearchViewButton(
          hint: l10n.workoutSearch,
          clearTooltip: l10n.searchClearTooltip,
          anchor: (context, open) => ListTile(
            leading: Icon(activityIcon(_code ?? '')),
            title: Text(activityLabel(selected?.nameVi ?? _vm.editingName)),
            subtitle: Text(l10n.workoutActivity),
            trailing: const Icon(Symbols.chevron_right),
            onTap: open,
          ),
          results: (context, query, close) => _resultTiles(context, query, (code) {
            close();
            _select(code);
          }),
        ),
        if (_pickError) _pickErrorLine(l10n, theme.colorScheme),
        const SizedBox(height: AppSpacing.sm),
        _minutesField(l10n),
        const SizedBox(height: AppSpacing.sm),
        _timeTile(l10n),
        if (selected != null)
          Gutter(
            top: AppSpacing.sm,
            child: Text(
              kcal == null ? l10n.workoutMet(fmt(selected.met)) : l10n.workoutEnergy(kcal, fmt(selected.met)),
              style: tabularNumberStyle(theme.textTheme.titleMedium),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        DestructiveTile(label: l10n.removeFromDiary, onPressed: _delete),
      ],
    );
  }

  /// Kết quả trong màn tìm: chưa gõ thì chia "Gần đây" và "Hoạt động khác"; đang gõ thì một danh sách. Chạm một dòng
  /// là chọn ([onPick]).
  List<Widget> _resultTiles(BuildContext context, String query, ValueChanged<String> onPick) {
    final l10n = AppLocalizations.of(context);
    Widget tile(Activity a) => ListTile(
      leading: Icon(activityIcon(a.code)),
      title: Text(activityLabel(a.nameVi)),
      subtitle: _kcalLine(l10n, a),
      selected: a.code == _code,
      trailing: a.code == _code ? const Icon(Symbols.check) : null,
      onTap: () => onPick(a.code),
    );
    if (query.isEmpty && _vm.recent.isNotEmpty) {
      return [
        SectionHeader(l10n.workoutRecent),
        for (final a in _vm.recent) tile(a),
        SectionHeader(l10n.workoutOthers),
        for (final a in _vm.others) tile(a),
      ];
    }
    final acts = _vm.activities(query);
    if (acts.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Align(alignment: Alignment.topCenter, child: Text(l10n.workoutNoMatch)),
        ),
      ];
    }
    return [for (final a in acts) tile(a)];
  }

  /// Thân màn tìm của ô tìm trên màn Thêm.
  Widget _searchResults(BuildContext context) => ListenableBuilder(
    listenable: _searchChanges([_search, _vm]),
    builder: (context, _) => ListView(
      // Bàn phím ẩn thì chừa thanh điều hướng (Android 15+ vẽ app dưới thanh; rà soát 09/12/2026, mục 9.1).
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom).withSystemBottom(context),
      children: _resultTiles(context, _search.text, (code) {
        _search.closeView(null);
        _select(code);
      }),
    ),
  );
}

/// Phần ghim dưới thanh tiêu đề: khi danh sách [list] cuộn bên dưới thì đổi nền cùng thanh tiêu đề (M3, "scrolled under").
class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({required this.list, required this.children});

  final ScrollController list;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: list,
      builder: (context, child) {
        final under = list.hasClients && list.position.extentBefore > 0;
        return Material(color: under ? cs.surfaceContainer : cs.surface, child: child);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}
