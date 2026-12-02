/// Màn Ghi bổ sung (từ sản phẩm có sẵn hoặc Ghi một lần) và Sửa lần uống. Khung hổ phách trên nút Lưu báo trước
/// chất sẽ vượt giới hạn an toàn nếu lưu (đặc tả alerts-improve-1, mục B); vẫn lưu được.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../common/food_feedback_sheet.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/supplement_dose_view_model.dart';

class SupplementDoseScreen extends StatefulWidget {
  const SupplementDoseScreen({super.key, required this.viewModel});

  final SupplementDoseViewModel viewModel;

  @override
  State<SupplementDoseScreen> createState() => _SupplementDoseScreenState();
}

class _SupplementDoseScreenState extends State<SupplementDoseScreen> {
  late final TextEditingController _servingsCtrl = TextEditingController(
    text: _vm.existing == null ? '1' : fmt(_vm.existing!.servings),
  );
  late final TextEditingController _nameCtrl = TextEditingController(text: _vm.existing?.name ?? '');

  SupplementDoseViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _servingsCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final m = _vm.minutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked != null) _vm.setMinutes(picked.hour * 60 + picked.minute);
  }

  Future<void> _addOneOffLine() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => ListView(
        children: [
          for (final d in _vm.oneOffOptions)
            ListTile(title: Text(d.nameVi), trailing: Text(unitLabel(d.unit)), onTap: () => Navigator.pop(ctx, d.id)),
        ],
      ),
    );
    if (picked != null) _vm.addLine(picked);
  }

  Future<void> _save({ExpiredBoxChoice expired = ExpiredBoxChoice.ask}) async {
    final vm = _vm;
    final l10n = AppLocalizations.of(context);
    switch (vm.validate(_servingsCtrl.text)) {
      case DoseInputError.servingsInvalid:
        AppFeedback.showSnack(context, l10n.doseServingsInvalid);
        return;
      case DoseInputError.noLines:
        AppFeedback.showSnack(context, l10n.doseNoLines);
        return;
      case null:
    }
    await vm.save.execute((servingsText: _servingsCtrl.text, name: _nameCtrl.text, expired: expired));
    if (!mounted) return;
    final result = vm.save.result;
    if (result == null) return; // đang lưu (bấm hai lần)
    vm.save.clearResult();
    final DoseLogOutcome outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
    }
    if (outcome is DoseNeedsExpiredChoice) {
      final choice = await showDialog<ExpiredBoxChoice>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.doseExpiredTitle),
          content: Text(l10n.doseExpiredBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip), child: Text(l10n.doseExpiredSkip)),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct),
              child: Text(l10n.doseExpiredDeduct),
            ),
          ],
        ),
      );
      if (choice != null && mounted) await _save(expired: choice);
      return;
    }

    unawaited(HapticFeedback.lightImpact());
    final feedback = (outcome as DoseLogged).feedback;
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final rootCtx = navigator.context;
    final pack = vm.pack;
    final doseId = feedback.savedDoseId;
    final undo = doseId == null ? null : vm.undoFor(doseId);
    final product = vm.product?.product;
    navigator.pop();
    if (!rootCtx.mounted) return;
    await presentFoodFeedback(
      rootCtx,
      feedback: feedback,
      pack: pack,
      onUndo: undo,
      onAddBox: product == null || router == null
          ? null
          : () => unawaited(router.push<void>(AppRoutes.productBoxes(product.id))),
    );
  }

  Future<void> _deleteExisting() async {
    final failed = AppLocalizations.of(context).saveFailedSnack;
    await _vm.delete.execute();
    if (!mounted) return;
    if (_vm.delete.completed) {
      Navigator.pop(context);
    } else {
      _vm.delete.clearResult();
      AppFeedback.showSnack(context, failed);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    if (!vm.loaded) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.doseLogTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // Bước chọn sản phẩm (khi mở từ Bảng Ghi -> Bổ sung mà chưa chọn sản phẩm).
    if (vm.choosing) {
      final products = vm.products;
      return Scaffold(
        appBar: AppBar(title: Text(l10n.doseLogTitle)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (products.isNotEmpty) ...[
              Text(l10n.doseChooseProduct, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final s in products)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.product.name),
                  subtitle: Text(
                    s.validRemaining > 0
                        ? l10n.stockRemaining(fmt(s.validRemaining), l10n.countUnit(s.product.countUnit))
                        : l10n.stockEmpty,
                  ),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => vm.pickProduct(s.product.id),
                ),
              const Divider(),
            ] else
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(l10n.doseNoProducts)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.filePenLine),
              title: Text(l10n.doseOneOffOption),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: vm.startOneOff,
            ),
          ],
        ),
      );
    }

    final product = vm.product?.product;
    final saving = vm.save.running;
    return Scaffold(
      appBar: AppBar(
        title: Text(vm.isEditing ? l10n.doseEditTitle : (product?.name ?? l10n.doseOneOffTitle)),
        actions: [
          if (vm.isEditing)
            IconButton(
              tooltip: l10n.deleteAction,
              icon: Icon(LucideIcons.trash2, color: Theme.of(context).colorScheme.error),
              onPressed: _deleteExisting,
            ),
          TextButton(onPressed: saving ? null : _save, child: Text(l10n.saveAction)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.clock),
            title: Text(l10n.scheduleTime),
            trailing: Text(formatMinutesHhMm(vm.minutes), style: Theme.of(context).textTheme.titleMedium),
            onTap: _pickTime,
          ),
          const Divider(),
          if (product != null) ...[
            TextField(
              controller: _servingsCtrl,
              onChanged: vm.setServingsText,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.doseServingsField(fmt(product.unitsPerServing), l10n.countUnit(product.countUnit)),
              ),
            ),
          ] else ...[
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: l10n.doseNameField),
            ),
            const SizedBox(height: 8),
            Text(l10n.doseOneOffHint),
            for (final l in vm.lines) ..._lineFields(l10n, l),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _addOneOffLine,
              icon: const Icon(LucideIcons.plus),
              label: Text(l10n.doseAddNutrient),
            ),
          ],
          const SizedBox(height: 20),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: vm.ulPreview.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _UlPreviewBox(flags: vm.ulPreview, pack: vm.pack),
                  ),
          ),
          FilledButton(onPressed: saving ? null : _save, child: Text(l10n.saveAction)),
        ],
      ),
    );
  }

  List<Widget> _lineFields(AppLocalizations l10n, OneOffLine l) {
    final vm = _vm;
    final def = vm.pack.nutrients[l.nutrientId]!;
    return [
      const Divider(),
      Text(def.nameVi, style: Theme.of(context).textTheme.titleSmall),
      Row(
        children: [
          Expanded(
            child: TextFormField(
              key: ObjectKey(l),
              initialValue: l.amountText,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.doseAmountField),
              onChanged: (v) => vm.updateLine(l, (x) => x.amountText = v),
            ),
          ),
          const SizedBox(width: 12),
          if (vm.iuCapable(l.nutrientId))
            DropdownButton<bool>(
              value: l.iu,
              items: [
                DropdownMenuItem(value: false, child: Text(unitLabel(def.unit))),
                const DropdownMenuItem(value: true, child: Text('IU')),
              ],
              onChanged: (iu) => vm.updateLine(l, (x) => x.iu = iu ?? false),
            )
          else
            Text(unitLabel(def.unit)),
        ],
      ),
      if (l.nutrientId == 'vitE')
        DropdownButton<OneOffVitEForm>(
          value: l.eForm,
          items: [
            DropdownMenuItem(value: OneOffVitEForm.unknown, child: Text(l10n.doseVitEUnknown)),
            DropdownMenuItem(value: OneOffVitEForm.natural, child: Text(l10n.doseVitENatural)),
            DropdownMenuItem(value: OneOffVitEForm.synthetic, child: Text(l10n.doseVitESynthetic)),
          ],
          onChanged: (f) => vm.updateLine(l, (x) => x.eForm = f ?? OneOffVitEForm.unknown),
        ),
      if (l.nutrientId == 'vitA')
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.doseVitAPreformed),
          subtitle: Text(l10n.doseVitABetaHint),
          value: l.vitAPreformed,
          onChanged: (v) => vm.updateLine(l, (x) => x.vitAPreformed = v),
        ),
    ];
  }
}

/// Khung báo trước: "Sau lần này sẽ vượt giới hạn an toàn:" và mỗi chất một dòng "Kẽm 80 / 40 mg (vượt 100%)", số và
/// cụm vượt màu đỏ; nền, viền hổ phách như thẻ vượt giới hạn.
class _UlPreviewBox extends StatelessWidget {
  final List<UlFlag> flags;
  final ReferencePack pack;
  const _UlPreviewBox({required this.flags, required this.pack});

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final red = TextStyle(color: ww.danger, fontWeight: FontWeight.w600);
    return SurfaceCard(
      color: ww.warningContainer,
      borderColor: ww.warningBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(LucideIcons.triangleAlert, size: 18, color: ww.danger),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.dosePreviewTitle, style: t.bodyMedium?.copyWith(color: ww.onWarningContainer)),
                for (final f in flags) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId} '),
                        TextSpan(
                          text: l10n.dosePreviewAmount(
                            NutrientUnits.of(context).text(f.nutrientId, f.amount),
                            NutrientUnits.of(context).text(f.nutrientId, f.ul),
                            NutrientUnits.of(context).unitOf(pack, f.nutrientId),
                          ),
                          style: red,
                        ),
                        TextSpan(text: l10n.dosePreviewOver(f.percentOver.round()), style: red),
                      ],
                    ),
                    style: tabularNumberStyle(t.bodyMedium?.copyWith(color: ww.onWarningContainer)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
