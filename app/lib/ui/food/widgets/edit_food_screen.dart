/// Màn Sửa mục cho món ăn đã ghi (khẩu phần, bữa, ngày, giờ, xóa).
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/edit_food_view_model.dart';

class EditFoodScreen extends StatefulWidget {
  const EditFoodScreen({super.key, required this.viewModel});

  final EditFoodViewModel viewModel;

  @override
  State<EditFoodScreen> createState() => _EditFoodScreenState();
}

class _EditFoodScreenState extends State<EditFoodScreen> {
  late final TextEditingController _qtyCtrl = TextEditingController(text: fmt(_vm.qty));
  int _qtyRevision = 0;

  EditFoodViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _qtyRevision = _vm.qtyRevision;
    _vm.addListener(_syncQtyText);
  }

  void _syncQtyText() {
    if (_vm.qtyRevision == _qtyRevision) return;
    _qtyRevision = _vm.qtyRevision;
    _qtyCtrl.text = fmt(_vm.qty);
  }

  @override
  void dispose() {
    _vm.removeListener(_syncQtyText);
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = clock.now();
    final at = _vm.at;
    final picked = await showDatePicker(
      context: context,
      initialDate: at.isAfter(now) ? now : at,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) {
      _vm.setAt(DateTime(picked.year, picked.month, picked.day, at.hour, at.minute));
    }
  }

  Future<void> _pickTime() async {
    final at = _vm.at;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
    );
    if (picked != null && mounted) {
      _vm.setAt(DateTime(at.year, at.month, at.day, picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    if (_vm.save.running || _vm.qty <= 0) return;
    final failedText = AppLocalizations.of(context).saveFailedSnack;
    await _vm.save.execute();
    if (!mounted) return;
    final fb = switch (_vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
    };
    Navigator.of(context).pop(fb);
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final name = _vm.entry.name;
    final ok = await showConfirmDialog(
      context,
      title: l10n.editDeleteTitle(name),
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _vm.delete.execute();
    if (!mounted) return;
    Navigator.of(context).pop(
      _vm.delete.completed
          ? FoodLogFeedback(summary: TextSummary(l10n.editDeleted(name)))
          : const FoodLogFeedback(summary: SaveFailedSummary(), failed: true),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final detail = vm.libraryDetail;
    final entry = vm.entry;
    final saving = vm.save.running;

    return Scaffold(
      appBar: AppBar(title: Text(entry.name)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(entry.name, style: t.titleLarge),
                    if (detail?.isEstimate ?? (entry.foodRef?.startsWith('recipe:') ?? false)) const EstimateChip(),
                  ],
                ),
                const SizedBox(height: 16),
                Text(l10n.portionHeader, style: t.titleSmall),
                const SizedBox(height: 8),
                if (detail != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in detail.portions)
                        ChoiceChip(
                          label: Text(p.labelVi),
                          selected: vm.unitLabel == p.labelVi,
                          onSelected: (_) => vm.selectUnit(p.labelVi, gram: false),
                        ),
                      ChoiceChip(
                        label: Text(l10n.portionGram),
                        selected: vm.unitLabel.toLowerCase() == 'gram',
                        onSelected: (_) => vm.selectUnit(EditFoodViewModel.gramLabel, gram: true),
                      ),
                    ],
                  )
                else
                  Wrap(
                    spacing: 8,
                    children: [ChoiceChip(label: Text(vm.unitLabel), selected: true, onSelected: (_) {})],
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => vm.step(-1),
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                        child: Icon(LucideIcons.minus, semanticLabel: AppLocalizations.of(context).foodPortionDecrease),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _qtyCtrl,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(suffixText: vm.unitLabel),
                        onChanged: vm.setQtyText,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => vm.step(1),
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                        child: Icon(LucideIcons.plus, semanticLabel: AppLocalizations.of(context).foodPortionIncrease),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CalorieText(
                  vm.currentKcal,
                  hide: vm.hideCalories,
                  prefix: l10n.kcalApproxPrefix,
                  suffix: l10n.kcalSuffix,
                  style: t.titleMedium,
                ),
                if (vm.missingFromLibrary) ...[
                  const SizedBox(height: 12),
                  SafetyNote(message: l10n.editMissingFromLibrary),
                ],
                const SizedBox(height: 20),
                Text(l10n.editMeal, style: t.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<Meal>(
                  segments: enabledMealSegments(AppLocalizations.of(context), vm.dayTimes, alwaysInclude: vm.meal),
                  selected: {vm.meal},
                  onSelectionChanged: (s) => vm.setMeal(s.first),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.editDate),
                  trailing: Text(fmtShortDay(AppLocalizations.of(context), vm.at), style: t.bodyLarge),
                  onTap: _pickDate,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.editTime),
                  trailing: Text(fmtTime24(vm.at), style: t.bodyLarge),
                  onTap: _pickTime,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: saving || vm.qty <= 0 ? null : _save,
                      child: saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l10n.saveAction),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: TextButton(
                      onPressed: _confirmDelete,
                      style: TextButton.styleFrom(foregroundColor: cs.error),
                      child: Text(l10n.editDeleteFromDiary),
                    ),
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
