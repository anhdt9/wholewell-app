/// Thêm buổi tập mới hoặc sửa/xóa một buổi tập đã ghi.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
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
  String _query = '';

  WorkoutLogViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _save(Activity selected, double minutes) async {
    await _vm.save.execute(WorkoutEntry(activityCode: selected.code, minutes: minutes));
    if (!mounted || _vm.save.result == null) return;
    if (_vm.save.completed) {
      Navigator.of(context).pop();
    } else {
      _vm.save.clearResult();
      AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
    }
  }

  Future<void> _delete() async {
    if (_vm.editing == null || _vm.save.running || _vm.delete.running) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.workoutDeleteTitle,
      message: l10n.workoutDeleteBody,
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _vm.delete.execute();
    if (!mounted) return;
    if (_vm.delete.completed) {
      Navigator.of(context).pop();
    } else {
      _vm.delete.clearResult();
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_vm, _vm.save, _vm.delete]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final acts = vm.activities(_query);
    final rawMinutes = double.tryParse(_minutes.text.trim().replaceAll(',', '.'));
    final minutes = (rawMinutes != null && rawMinutes.isFinite) ? rawMinutes : 0.0;
    final selected = vm.activity(_code);
    final kcal = selected == null ? null : vm.kcal(selected, minutes);
    final saving = vm.save.running || vm.delete.running;

    return Scaffold(
      appBar: AppBar(
        title: Text(vm.isEditing ? l10n.workoutEditTitle : l10n.workoutAddTitle),
        actions: [
          if (vm.isEditing)
            IconButton(
              tooltip: l10n.removeFromDiary,
              icon: Icon(LucideIcons.trash2, color: Theme.of(context).colorScheme.error),
              onPressed: saving ? null : _delete,
            ),
          TextButton(
            onPressed: saving || selected == null || minutes <= 0 ? null : () => _save(selected, minutes),
            child: Text(l10n.saveAction),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: l10n.workoutSearch,
                      prefixIcon: const Icon(LucideIcons.search),
                    ),
                    onChanged: (s) => setState(() => _query = s),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.workoutMinutes),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          if (selected != null && kcal != null && !vm.hideCalories)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l10n.workoutSummary(selected.nameVi, fmt(selected.met), kcal.round())),
            ),
          Expanded(
            child: RadioGroup<String>(
              groupValue: _code,
              onChanged: (v) => setState(() => _code = v),
              child: ListView(
                children: [
                  for (final a in acts)
                    RadioListTile<String>(
                      value: a.code,
                      secondary: Icon(activityIcon(a.code)),
                      title: Text(a.nameVi),
                      subtitle: Text(l10n.workoutMet(fmt(a.met))),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
