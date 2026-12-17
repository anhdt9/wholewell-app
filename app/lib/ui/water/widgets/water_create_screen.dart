/// Màn Tạo nhanh (và Tạo lại nhanh) thời gian biểu uống nước (thiết kế water-schedule), route `/water-schedule/create`:
/// từ, đến, cách nhau, mỗi lần; xem trước các giờ và tổng. Lưu xong trả `true` và báo "Hôm nay nhắc từ …".
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../../core/listenable_memo.dart';
import '../../labels.dart';
import '../view_models/water_create_view_model.dart';

class WaterCreateScreen extends StatefulWidget {
  const WaterCreateScreen({super.key, required this.viewModel});

  final WaterCreateViewModel viewModel;

  @override
  State<WaterCreateScreen> createState() => _WaterCreateScreenState();
}

class _WaterCreateScreenState extends State<WaterCreateScreen> {
  WaterCreateViewModel get _vm => widget.viewModel;
  final _customCtl = TextEditingController();
  final _changes = ListenableMemo();
  bool _customFilled = false;

  @override
  void dispose() {
    _customCtl.dispose();
    super.dispose();
  }

  static String _plainNumber(double v) =>
      (v - v.roundToDouble()).abs() < 0.05 ? '${v.round()}' : v.toString().replaceAll('.', ',');

  Future<void> _pickTime({required bool from}) async {
    final current = from ? _vm.from : _vm.to;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    from ? _vm.setFrom(minutes) : _vm.setTo(minutes);
  }

  Future<void> _save() async {
    final vm = _vm;
    if (!vm.canSave) return;
    final l10n = AppLocalizations.of(context);
    if (vm.replace) {
      final ok = await showConfirmDialog(
        context,
        title: l10n.waterRecreateConfirmTitle,
        message: l10n.waterRecreateConfirmBody(vm.oldCount, vm.times.length),
        confirmLabel: l10n.waterRecreateAction,
      );
      if (!ok || !mounted) return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    await vm.save.execute();
    if (!mounted) return;
    final result = vm.save.result;
    vm.save.clearResult();
    switch (result) {
      case Ok(value: final first):
        final time = first == null ? null : formatMinutesHhMm(first);
        final done = vm.replace
            ? (time == null ? l10n.waterRecreatedTomorrow : l10n.waterRecreatedFrom(time))
            : (time == null ? l10n.waterCreatedTomorrow : l10n.waterCreatedFrom(time));
        navigator.pop(true);
        if (messenger != null) AppFeedback.show(messenger, done);
      case Err():
        await showSaveFailedDialog(context);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    if (vm.loaded && !_customFilled) {
      // Tạo lại với lượng không thuộc mức chọn nhanh: điền sẵn ô số khác một lần.
      _customFilled = true;
      if (vm.customMl case final ml?) _customCtl.text = _plainNumber(ml);
    }
    return FormDialog(
      title: vm.replace ? l10n.waterRecreateTitle : l10n.waterCreateTitle,
      confirmLabel: vm.replace ? l10n.waterRecreateAction : l10n.waterCreateAction,
      confirmEnabled: vm.canSave,
      busy: vm.save.running,
      hasChanges: () => vm.touched,
      onConfirm: () => unawaited(_save()),
      body: !vm.loaded ? const DelayedProgress() : _form(context, l10n),
    );
  }

  Widget _form(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final times = vm.times;
    final ml = vm.ml;
    final first = vm.firstToday;
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
      children: [
        Gutter(
          child: GroupCard(
            children: [
              ValueTile(
                icon: AppDuotone.wakeUp,
                tone: ds.series4,
                label: l10n.waterCreateFrom,
                value: formatMinutesHhMm(vm.from),
                onTap: () => unawaited(_pickTime(from: true)),
              ),
              ValueTile(
                icon: AppDuotone.sleep,
                tone: ds.series4,
                label: l10n.waterCreateTo,
                value: formatMinutesHhMm(vm.to),
                onTap: () => unawaited(_pickTime(from: false)),
              ),
            ],
          ),
        ),
        if (vm.toBeforeFrom)
          Gutter(
            top: AppSpacing.xs,
            child: Text(l10n.waterCreateToBeforeFrom, style: t.bodySmall?.copyWith(color: ds.danger.text)),
          ),
        SectionHeader(l10n.waterCreateInterval),
        Gutter(
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final minutes in waterQuickIntervals)
                PillChip(
                  label: l10n.waterIntervalHours(fmt(minutes / 60)),
                  selected: vm.interval == minutes,
                  onSelected: (_) => vm.setInterval(minutes),
                ),
            ],
          ),
        ),
        SectionHeader(l10n.waterCreateAmount),
        Gutter(
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              // Như màn Ghi nước: chỉ ghi số (đơn vị ở tiêu đề nhóm), trình đọc màn hình đọc "50 ml".
              for (final preset in waterPresetsMl)
                PillChip(
                  label: '${preset.round()}',
                  semanticLabel: l10n.waterPresetMl(preset.round()),
                  selected: vm.presetMl == preset,
                  onSelected: (_) {
                    _customCtl.clear();
                    vm.selectPreset(preset);
                  },
                ),
            ],
          ),
        ),
        Gutter(
          top: AppSpacing.md,
          child: TextField(
            controller: _customCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.waterOtherAmount,
              suffixText: 'ml',
              errorText: vm.customInvalid ? l10n.waterInvalid : null,
            ),
            onChanged: vm.setCustomText,
          ),
        ),
        if (times.isNotEmpty) ...[
          SectionHeader.aboveCard(l10n.waterCreatePreview),
          Gutter(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ml == null
                        ? l10n.waterCreatePreviewCount(times.length)
                        : l10n.waterScheduleSummary(times.length, fmtWaterMl(vm.totalMl!)),
                    style: tabularNumberStyle(t.titleSmall),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    times.map(formatMinutesHhMm).join(' · '),
                    style: tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textSecondary)),
                  ),
                ],
              ),
            ),
          ),
          if (vm.hasPast)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: SectionNote(
                first == null ? l10n.waterCreateAllPastNote : l10n.waterCreatePastNote(formatMinutesHhMm(first)),
              ),
            ),
        ],
      ],
    );
  }
}
