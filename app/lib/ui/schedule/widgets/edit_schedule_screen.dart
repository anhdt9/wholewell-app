/// Màn Đặt lịch uống & Bảng cảnh báo giới hạn theo lịch.
library;

import 'package:health_engine/health_engine.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../../core/nutrient_units.dart';
import '../view_models/edit_schedule_view_model.dart';
import '../../core/unsaved_changes.dart';

class EditScheduleScreen extends StatefulWidget {
  const EditScheduleScreen({super.key, required this.viewModel});

  final EditScheduleViewModel viewModel;

  @override
  State<EditScheduleScreen> createState() => _EditScheduleScreenState();
}

class _EditScheduleScreenState extends State<EditScheduleScreen> {
  late final TextEditingController _servingsCtrl = TextEditingController(text: fmt(_vm.existing?.servings ?? 1.0));
  bool _servingsInvalid = false;
  bool _saving = false;

  EditScheduleViewModel get _vm => widget.viewModel;

  /// Số khẩu phần lúc mở; đổi số hay tự chọn giờ thì hỏi "Bỏ thay đổi?" khi Quay lại (đặc tả audit-ux-2026-12, mục B).
  late final String _initialServings;

  bool get _hasUnsavedChanges => _vm.timeChosen || _servingsCtrl.text != _initialServings;

  @override
  void initState() {
    super.initState();
    _initialServings = _servingsCtrl.text;
  }

  @override
  void dispose() {
    _servingsCtrl.dispose();
    super.dispose();
  }

  double? get _parsedServings {
    final v = double.tryParse(_servingsCtrl.text.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) return null;
    return v;
  }

  Future<bool?> _showScheduleUlWarningDialog(List<UlFlag> flags) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final pack = _vm.pack;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.scheduleUlTitle, style: t.titleMedium),
              if (_vm.caution) ...[const SizedBox(height: 8), SafetyNote(message: l10n.cautionBanner)],
              const SizedBox(height: 12),
              for (final f in flags) ...[
                SurfaceCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  color: cs.errorContainer,
                  borderColor: cs.errorContainer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.scheduleUlAmount(
                          pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
                          NutrientUnits.of(context).text(f.nutrientId, f.amount),
                          NutrientUnits.of(context).unitOf(pack, f.nutrientId),
                        ),
                        style: t.titleSmall?.copyWith(color: cs.onErrorContainer, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scheduleUlLimit(
                          NutrientUnits.of(context).text(f.nutrientId, f.ul),
                          NutrientUnits.of(context).text(f.nutrientId, f.excess),
                          f.percentOver.round(),
                        ),
                        style: t.bodyMedium?.copyWith(color: cs.onErrorContainer),
                      ),
                      if (f.scope == UlScope.total) ...[
                        const SizedBox(height: 4),
                        Text(l10n.scheduleUlFoodNote, style: t.bodySmall?.copyWith(color: cs.onErrorContainer)),
                      ],
                      const SizedBox(height: 4),
                      Text(l10n.scheduleAskDoctor, style: t.bodySmall?.copyWith(color: cs.onErrorContainer)),
                    ],
                  ),
                ),
              ],
              Row(
                children: [
                  Expanded(
                    child: FilledButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.scheduleEdit)),
                  ),
                  const SizedBox(width: 12),
                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.labelSaveAnyway)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final servings = _parsedServings;
    if (servings == null) {
      setState(() => _servingsInvalid = true);
      return;
    }
    setState(() {
      _servingsInvalid = false;
      _saving = true;
    });

    try {
      final ulFlags = _vm.ulFlags(servings);
      if (ulFlags.isNotEmpty) {
        final keep = await _showScheduleUlWarningDialog(ulFlags);
        if (!mounted || keep != true) return;
      }

      await _vm.save.execute(servings);
      if (!mounted) return;
      if (_vm.save.error) {
        AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
        return;
      }

      if (!_vm.notificationsEnabled) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_saving) return;
    final ex = _vm.existing;
    if (ex == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.scheduleEndTitle(formatMinutesHhMm(ex.timeOfDay)),
      message: l10n.scheduleEndBody,
      confirmLabel: l10n.scheduleEndAction,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await _vm.end.execute();
      if (!mounted) return;
      if (_vm.end.error) {
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
      }
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesScope(
    hasChanges: () => _hasUnsavedChanges,
    busy: () => _saving,
    child: ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context)),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final settings = vm.dayTimes;
    final relevant = vm.notices(_parsedServings ?? 1.0);
    final notices = [
      for (final n in relevant)
        if (n.severity == 'notice') n,
    ];
    final suggestions = [
      for (final n in relevant)
        if (n.severity == 'suggestion') n,
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.scheduleTitle(vm.product.name))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.scheduleTime),
            trailing: OutlinedButton(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: vm.timeOfDay ~/ 60, minute: vm.timeOfDay % 60),
                );
                if (picked != null && mounted) vm.setTimeOfDay(picked.hour * 60 + picked.minute);
              },
              child: Text(formatMinutesHhMm(vm.timeOfDay)),
            ),
          ),
          if (settings.hasBreakfast || settings.hasLunch || settings.hasDinner)
            Wrap(
              spacing: 8,
              children: [
                if (settings.hasBreakfast)
                  ActionChip(
                    label: Text(l10n.meMealBreakfast(formatMinutesHhMm(settings.breakfast))),
                    onPressed: () => vm.setTimeOfDay(settings.breakfast),
                  ),
                if (settings.hasLunch)
                  ActionChip(
                    label: Text(l10n.meMealLunch(formatMinutesHhMm(settings.lunch))),
                    onPressed: () => vm.setTimeOfDay(settings.lunch),
                  ),
                if (settings.hasDinner)
                  ActionChip(
                    label: Text(l10n.meMealDinner(formatMinutesHhMm(settings.dinner))),
                    onPressed: () => vm.setTimeOfDay(settings.dinner),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _servingsCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.scheduleServingsLabel,
              helperText: l10n.scheduleServingHelper(
                fmt(vm.product.unitsPerServing),
                l10n.countUnit(vm.product.countUnit),
              ),
              errorText: _servingsInvalid ? l10n.scheduleServingsError : null,
            ),
          ),
          const SizedBox(height: 16),
          for (final n in notices) ...[SafetyNote(message: n.messageVi), const SizedBox(height: 8)],
          for (final s in suggestions) ...[
            SafetyNote(message: l10n.scheduleSuggestion(s.messageVi)),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.scheduleSave)),
          if (vm.isEdit) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: _saving ? null : _delete, child: Text(l10n.scheduleDelete)),
          ],
        ],
      ),
    );
  }
}
