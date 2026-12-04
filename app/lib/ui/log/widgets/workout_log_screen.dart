/// Thêm buổi tập mới hoặc sửa/xóa một buổi tập đã ghi: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3).
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../core/activity_icon.dart';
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
  late final (String?, String) _initial;

  WorkoutLogViewModel get _vm => widget.viewModel;

  (String?, String) get _current => (_code, _minutes.text);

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

  void _select(String code) => setState(() {
    _code = code;
    _pickError = false;
  });

  Future<void> _save() async {
    if (_vm.save.running || _vm.delete.running) return;
    final selected = _vm.activity(_code);
    final minutes = _parsedMinutes;
    setState(() {
      _minutesError = minutes == null;
      _pickError = selected == null;
    });
    if (selected == null || minutes == null) return; // lỗi hiện ở phần ghim trên đầu, luôn thấy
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
    listenable: Listenable.merge([_vm, _vm.save, _vm.delete]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final theme = Theme.of(context);
    final selected = vm.activity(_code);
    final minutes = _parsedMinutes;
    final kcal = selected == null || minutes == null ? null : vm.kcal(selected, minutes);

    return FormDialog(
      title: vm.isEditing ? l10n.workoutEditTitle : l10n.workoutAddTitle,
      onConfirm: _save,
      busy: vm.save.running || vm.delete.running,
      hasChanges: () => _current != _initial,
      body: RadioGroup<String>(
        groupValue: _code,
        onChanged: (v) {
          if (v != null) _select(v);
        },
        // Thời lượng, ô tìm và dòng tóm tắt ghim trên đầu; chỉ danh sách hoạt động cuộn (chủ dự án yêu cầu 04/12/2026).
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
                    if (!vm.isEditing && !vm.viewingToday) LoggingDayNote(vm.viewedDay),
                    Gutter(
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
                    ),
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
                    if (selected != null && kcal != null && !vm.hideCalories)
                      Gutter(
                        bottom: AppSpacing.sm,
                        child: Text(
                          l10n.workoutSummary(activityLabel(selected.nameVi), fmt(selected.met), kcal.round()),
                          style: tabularNumberStyle(theme.textTheme.bodyMedium),
                        ),
                      ),
                    if (_pickError)
                      Gutter(
                        bottom: AppSpacing.sm,
                        child: Semantics(
                          liveRegion: true,
                          child: Row(
                            children: [
                              Icon(Symbols.error, size: 18, color: theme.colorScheme.error),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  l10n.workoutPickRequired,
                                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  children: [
                    for (final a in vm.activities(''))
                      RadioListTile<String>(
                        value: a.code,
                        secondary: Icon(activityIcon(a.code)),
                        title: Text(activityLabel(a.nameVi)),
                        subtitle: Text(l10n.workoutMet(fmt(a.met))),
                      ),
                    if (vm.isEditing) DestructiveButton(label: l10n.removeFromDiary, onPressed: _delete),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Kết quả trong màn tìm: chạm là chọn và đóng màn tìm.
  Widget _searchResults(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _search,
    builder: (context, query, _) {
      final l10n = AppLocalizations.of(context);
      final acts = _vm.activities(query.text);
      if (acts.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Align(alignment: Alignment.topCenter, child: Text(l10n.workoutNoMatch)),
        );
      }
      return ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        children: [
          for (final a in acts)
            ListTile(
              leading: Icon(activityIcon(a.code)),
              title: Text(activityLabel(a.nameVi)),
              subtitle: Text(l10n.workoutMet(fmt(a.met))),
              selected: a.code == _code,
              trailing: a.code == _code ? const Icon(Symbols.check) : null,
              onTap: () {
                _search.closeView(null);
                _select(a.code);
              },
            ),
        ],
      );
    },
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
