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
import '../../common/delete_undo.dart';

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
      final choice = await _askExpired();
      if (choice != null && mounted) await _save(expired: choice);
      return;
    }

    final feedback = (outcome as DoseLogged).feedback;
    if (feedback.failed) {
      // Chưa lưu (nhật ký, kho giữ nguyên): ở lại màn, giữ nội dung để thử lại (rà soát logic 03/12/2026, mục 5).
      AppFeedback.showSnack(context, feedbackSummaryText(l10n, feedback.summary));
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final rootCtx = navigator.context;
    final pack = vm.pack;
    final doseId = feedback.savedDoseId;
    // Sửa: Hoàn tác trả lần uống về như trước khi sửa; ghi mới: Hoàn tác xóa lần vừa ghi.
    final undo = vm.isEditing ? vm.undoEdit() : (doseId == null ? null : vm.undoFor(doseId));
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

  /// Chỉ còn hộp hết hạn: trừ vào hộp hết hạn hay chỉ ghi lần uống; null khi đóng hộp thoại (không ghi).
  Future<ExpiredBoxChoice?> _askExpired() {
    final l10n = AppLocalizations.of(context);
    return showDialog<ExpiredBoxChoice>(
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
  }

  /// Ghi nhanh 1 khẩu phần [productId] từ bước chọn sản phẩm (đặc tả supplement-quick-log); cùng phản hồi với nút Lưu,
  /// thêm "Sửa" cạnh "Hoàn tác" trên thông báo nhỏ.
  Future<void> _quickLog(int productId, {ExpiredBoxChoice expired = ExpiredBoxChoice.ask}) async {
    final vm = _vm;
    if (vm.quickLog.running) return;
    final l10n = AppLocalizations.of(context);
    await vm.quickLog.execute((productId: productId, expired: expired));
    if (!mounted) return;
    final result = vm.quickLog.result;
    if (result == null) return;
    vm.quickLog.clearResult();
    final DoseLogOutcome outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
    }
    if (outcome is DoseNeedsExpiredChoice) {
      final choice = await _askExpired();
      if (choice != null && mounted) await _quickLog(productId, expired: choice);
      return;
    }

    final feedback = (outcome as DoseLogged).feedback;
    if (feedback.failed) {
      // Chưa lưu: ở lại bước chọn sản phẩm để thử lại.
      AppFeedback.showSnack(context, feedbackSummaryText(l10n, feedback.summary));
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final rootCtx = navigator.context;
    final pack = vm.pack;
    final doseId = feedback.savedDoseId;
    final undo = doseId == null ? null : vm.undoFor(doseId);
    final load = doseId == null ? null : vm.quickLoggedDoseLoader(doseId);
    navigator.pop();
    if (!rootCtx.mounted) return;
    await presentFoodFeedback(
      rootCtx,
      feedback: feedback,
      pack: pack,
      onUndo: undo,
      onEdit: load == null || router == null
          ? null
          : () async {
              final dose = await load();
              if (dose != null) unawaited(router.push<void>(AppRoutes.logSupplement, extra: dose));
            },
      onAddBox: router == null ? null : () => unawaited(router.push<void>(AppRoutes.productBoxes(productId))),
      editBesideUndo: true,
    );
  }

  /// Xóa ngay; xóa được thì đóng màn, màn trước hiện "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _deleteExisting() async {
    if (_vm.delete.running || _vm.save.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _vm.existing?.name ?? l10n.diarySupplement;
    await _vm.delete.execute();
    final result = _vm.delete.result;
    if (result == null) return;
    if (result is Ok && mounted) Navigator.pop(context);
    showDeleteResult(messenger, l10n, name, result);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([_vm, _vm.quickLog]), builder: (context, _) => _build(context));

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
                _ProductChoiceRow(
                  name: s.product.name,
                  stock: s.validRemaining > 0
                      ? l10n.stockRemaining(fmt(s.validRemaining), l10n.countUnit(s.product.countUnit))
                      : l10n.stockEmpty,
                  quickLogLabel: l10n.doseQuickLog,
                  quickLogSemantics: l10n.doseQuickLogSemantics(s.product.name),
                  canQuickLog: vm.canQuickLog(s.product.id),
                  busy: vm.quickLog.running,
                  loading: vm.quickLoggingProductId == s.product.id,
                  onOpen: () => vm.pickProduct(s.product.id),
                  onQuickLog: () => _quickLog(s.product.id),
                ),
              const Divider(),
            ] else
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(l10n.doseNoProducts)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Symbols.edit_document),
              title: Text(l10n.doseOneOffOption),
              trailing: const Icon(Symbols.chevron_right),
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
              icon: Icon(Symbols.delete, color: Theme.of(context).colorScheme.error),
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
            leading: const Icon(Symbols.schedule),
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
              icon: const Icon(Symbols.add),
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
    final red = TextStyle(color: ww.scheme.error, fontWeight: FontWeight.w600);
    return SurfaceCard(
      color: ww.warningContainer,
      borderColor: ww.warning,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Symbols.warning, size: 18, color: ww.scheme.error),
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

/// Một sản phẩm ở bước chọn: chạm dòng mở màn nhập; nút "Ghi" ghi nhanh 1 khẩu phần (đặc tả supplement-quick-log).
/// Chữ lớn (từ 130%) thì nút xuống dưới tên để tên không bị ép.
class _ProductChoiceRow extends StatelessWidget {
  const _ProductChoiceRow({
    required this.name,
    required this.stock,
    required this.quickLogLabel,
    required this.quickLogSemantics,
    required this.canQuickLog,
    required this.busy,
    required this.loading,
    required this.onOpen,
    required this.onQuickLog,
  });

  final String name;
  final String stock;
  final String quickLogLabel;
  final String quickLogSemantics;
  final bool canQuickLog;

  /// Đang ghi nhanh (bất kỳ sản phẩm nào): mọi nút tắt.
  final bool busy;

  /// Sản phẩm này đang ghi: vòng xoay thay cho icon.
  final bool loading;
  final VoidCallback onOpen;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: t.bodyLarge),
        Text(stock, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
    if (!canQuickLog) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(name),
        subtitle: Text(stock),
        trailing: const Icon(Symbols.chevron_right),
        onTap: onOpen,
      );
    }
    final button = Semantics(
      container: true,
      button: true,
      label: quickLogSemantics,
      excludeSemantics: true,
      onTap: busy ? null : onQuickLog,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: busy ? null : onQuickLog,
        icon: loading
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Symbols.add),
        label: Text(quickLogLabel),
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onOpen,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(alignment: Alignment.centerLeft, child: text),
                  ),
                ),
                const SizedBox(height: 4),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpen,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Align(alignment: Alignment.centerLeft, child: text),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                button,
              ],
            ),
    );
  }
}
