/// Màn Giờ trong ngày (`Tôi -> Giờ trong ngày` hoặc bước xác nhận lần đầu khi Đặt lịch), route `/me/day-times`.
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../view_models/day_times_view_model.dart';

class DayTimesScreen extends StatefulWidget {
  const DayTimesScreen({super.key, required this.viewModel, this.onboardingFlow = false});

  final DayTimesViewModel viewModel;

  /// Bước xác nhận lần đầu: nút là "Xác nhận và tiếp tục", lưu xong trả `true`.
  final bool onboardingFlow;

  @override
  State<DayTimesScreen> createState() => _DayTimesScreenState();
}

class _DayTimesScreenState extends State<DayTimesScreen> {
  DayTimesViewModel get _vm => widget.viewModel;

  Future<void> _pickTime(int current, DayTimesSettings Function(DayTimesSettings s, int minutes) apply) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null && mounted) _vm.update((s) => apply(s, picked.hour * 60 + picked.minute));
  }

  Future<void> _save() async {
    await _vm.save.execute();
    if (!mounted || _vm.save.result == null) return;
    if (_vm.save.completed) {
      Navigator.of(context).pop(true);
    } else {
      _vm.save.clearResult();
      AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = _vm.draft;
    final saving = _vm.save.running;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.meDayTimes)),
      body: !_vm.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.dayTimesIntro),
                const SizedBox(height: 12),
                _timeRow(l10n.dayTimesWake, s.wake, (s, v) => s.copyWith(wake: v)),
                _mealRow(
                  label: l10n.dayTimesBreakfast,
                  enabled: s.hasBreakfast,
                  mins: s.breakfast,
                  saving: saving,
                  onToggle: (v) => _vm.update((s) => s.copyWith(hasBreakfast: v)),
                  apply: (s, v) => s.copyWith(breakfast: v),
                ),
                _mealRow(
                  label: l10n.dayTimesLunch,
                  enabled: s.hasLunch,
                  mins: s.lunch,
                  saving: saving,
                  onToggle: (v) => _vm.update((s) => s.copyWith(hasLunch: v)),
                  apply: (s, v) => s.copyWith(lunch: v),
                ),
                _mealRow(
                  label: l10n.dayTimesDinner,
                  enabled: s.hasDinner,
                  mins: s.dinner,
                  saving: saving,
                  onToggle: (v) => _vm.update((s) => s.copyWith(hasDinner: v)),
                  apply: (s, v) => s.copyWith(dinner: v),
                ),
                _timeRow(l10n.dayTimesSleep, s.sleep, (s, v) => s.copyWith(sleep: v)),
                if (_vm.allMealsOff) ...[const SizedBox(height: 12), SafetyNote(message: l10n.dayTimesAllMealsOff)],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text(widget.onboardingFlow ? l10n.dayTimesConfirmContinue : l10n.saveAction),
                ),
              ],
            ),
    );
  }

  Widget _mealRow({
    required String label,
    required bool enabled,
    required int mins,
    required bool saving,
    required ValueChanged<bool> onToggle,
    required DayTimesSettings Function(DayTimesSettings s, int minutes) apply,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
          if (enabled) ...[
            OutlinedButton(onPressed: () => _pickTime(mins, apply), child: Text(formatMinutesHhMm(mins))),
            const SizedBox(width: 8),
          ],
          Switch(value: enabled, onChanged: saving ? null : onToggle),
        ],
      ),
    );
  }

  Widget _timeRow(String label, int mins, DayTimesSettings Function(DayTimesSettings s, int minutes) apply) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: OutlinedButton(onPressed: () => _pickTime(mins, apply), child: Text(formatMinutesHhMm(mins))),
    );
  }
}
