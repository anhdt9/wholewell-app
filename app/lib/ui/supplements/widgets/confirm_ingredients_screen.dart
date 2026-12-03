/// Màn Xác nhận thành phần (sau khi đọc nhãn, chọn từ thư viện DSLD, nhập tay, hoặc sửa thành phần sản phẩm đã lưu).
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import 'edit_ingredient_sheet.dart';
import '../../core/unsaved_changes.dart';

/// [onConfirmed] nhận thành phần đã xác nhận; màn mở nó quyết định lưu hay đi tiếp.
class ConfirmIngredientsScreen extends StatefulWidget {
  const ConfirmIngredientsScreen({super.key, required this.viewModel, required this.onConfirmed});

  final ConfirmIngredientsViewModel viewModel;
  final Future<void> Function(BuildContext ctx, List<IngredientDraft> drafts) onConfirmed;

  @override
  State<ConfirmIngredientsScreen> createState() => _ConfirmIngredientsScreenState();
}

class _ConfirmIngredientsScreenState extends State<ConfirmIngredientsScreen> {
  bool _saving = false;

  ConfirmIngredientsViewModel get _vm => widget.viewModel;

  Future<void> _confirmAllAndSubmit() async {
    _vm.setAllConfirmed(true);
    if (_vm.allConfirmed && !_saving) await _submit();
  }

  Future<void> _editOrAddLine([int? index]) async {
    final initial = index == null ? EditableIngredient() : _vm.lines[index];
    final edited = await showAppModalSheet<EditableIngredient>(
      context: context,
      builder: (_) => EditIngredientSheet(viewModel: _vm, initial: initial),
    );
    if (edited != null) _vm.saveLine(index, edited);
  }

  Future<void> _submit() async {
    if (!_vm.allConfirmed || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConfirmed(context, _vm.drafts());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _note(String text, {bool error = false}) {
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: error ? cs.errorContainer : ww.warningContainer,
        borderRadius: AppRadius.controlRadius,
        border: error ? null : Border.all(color: ww.warningBorder),
      ),
      child: Text('⚠ $text', style: t.bodySmall?.copyWith(color: error ? cs.onErrorContainer : ww.onWarningContainer)),
    );
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesScope(
    hasChanges: () => _vm.hasUnsavedChanges,
    busy: () => _saving,
    child: ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context)),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final lines = vm.lines;
    final cs = Theme.of(context).colorScheme;
    final confirmedCount = vm.confirmedCount;
    final reviewCount = vm.reviewCount;
    final allConfirmed = vm.allConfirmed;

    return Scaffold(
      appBar: AppBar(title: Text(vm.editing ? l10n.productEditIngredients : l10n.confirmTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Text(
            vm.editing
                ? l10n.confirmEditIntro
                : vm.fromDsld
                ? l10n.confirmDsldIntro
                : l10n.confirmIntro,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (vm.showAiNote) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.info, size: 18, color: cs.onSurfaceVariant),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l10n.confirmAiNote, style: Theme.of(context).textTheme.bodyMedium)),
              ],
            ),
          ],
          if (reviewCount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            _note(l10n.confirmReviewCount(reviewCount)),
          ] else if (vm.fromDsld && lines.isNotEmpty && !allConfirmed) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _saving ? null : _confirmAllAndSubmit,
              icon: const Icon(LucideIcons.checkCheck),
              label: Text(l10n.confirmAll(lines.length)),
            ),
          ] else if (!vm.fromDsld && lines.length > 1) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _saving ? null : () => vm.setAllConfirmed(!allConfirmed),
                icon: Icon(allConfirmed ? LucideIcons.circleX : LucideIcons.checkCheck),
                label: Text(allConfirmed ? l10n.confirmDeselectAll : l10n.confirmSelectAll(lines.length)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(l10n.confirmNoLines)),
            ),
          for (var i = 0; i < lines.length; i++) ...[_buildLineTile(l10n, i, lines[i]), const Divider(height: 1)],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _editOrAddLine,
            icon: const Icon(LucideIcons.plus),
            label: Text(l10n.confirmAddLine),
          ),
          if (vm.rawOcrLines.isNotEmpty) ...[
            const SizedBox(height: 12),
            ExpansionTile(
              title: Text(l10n.confirmOcrText(vm.rawOcrLines.length)),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SelectableText(vm.rawOcrLines.join('\n')),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: allConfirmed && !_saving ? _submit : null,
            child: Text(
              vm.editing
                  ? l10n.confirmSaveIngredients(confirmedCount, lines.length)
                  : l10n.confirmContinue(confirmedCount, lines.length),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLineTile(AppLocalizations l10n, int index, EditableIngredient l) {
    final t = Theme.of(context).textTheme;
    final pack = _vm.pack;
    final def = l.nutrientId == null ? null : pack.nutrients[l.nutrientId!];
    final title = l.nutrientId != null
        ? l10n.ingredientNutrientName(pack, l.nutrientId!)
        : (l.freeName ?? l10n.ingredientNotChosen);
    final reason = _vm.reviewReason(l);
    final unit = l.labelUnit;

    var subtitle = '';
    final amount = l.labelAmount;
    if (amount != null) {
      if (unit == null) {
        subtitle = l10n.ingredientUnitUnknown(fmt(amount));
      } else {
        subtitle = '${fmt(amount)} ${unitLabel(unit.name)}';
        if (l.isCompound && l.nutrientId != null) {
          final meta = pack.compoundMeta[l.nutrientId!]?[l.form];
          if (meta != null && def != null) {
            final ratio = pack.compounds[l.nutrientId!]?[l.form];
            subtitle = ratio != null
                ? l10n.ingredientCompoundLine(meta.nameVi, fmt(amount), fmt(amount * ratio), unitLabel(def.unit))
                : l10n.ingredientWithForm(meta.nameVi, subtitle);
          } else {
            subtitle = l10n.ingredientWithForm(l10n.ingredientUnknownForm, subtitle);
          }
        }
        final folic = _vm.folicAcidOf(l);
        if (folic != null) subtitle = l10n.ingredientFolicAcidPart(subtitle, fmt(folic));
      }
    }

    final Widget? note = switch (reason) {
      IngredientReviewReason.noAmount => _note(l10n.reviewNoAmount),
      IngredientReviewReason.noUnit => _note(l10n.reviewNoUnit),
      IngredientReviewReason.unitIncompatible => _note(l10n.reviewUnitIncompatible(unitLabel(unit!.name)), error: true),
      IngredientReviewReason.notOnImage => _note(l10n.reviewNotOnImage),
      IngredientReviewReason.ambiguousNumber => _note(l10n.reviewAmbiguousNumber),
      IngredientReviewReason.groupsDiffer => _note(l10n.reviewGroupsDiffer),
      IngredientReviewReason.duplicateNutrient => _note(l10n.reviewDuplicateNutrient),
      null => _vm.largeAmountWarning(l) ? _note(l10n.largeAmountWarning) : null,
    };

    final checkbox = Checkbox(
      value: reason == null && l.confirmed,
      onChanged: reason == null ? (v) => _vm.setConfirmed(index, v ?? false) : null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reason == null) checkbox else Semantics(label: l10n.reviewSemantics, child: checkbox),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall),
                if (subtitle.isNotEmpty) Text(subtitle, style: tabularNumberStyle(t.bodySmall)),
                ?note,
              ],
            ),
          ),
          TextButton(onPressed: () => _editOrAddLine(index), child: Text(l10n.editAction)),
          IconButton(
            tooltip: l10n.removeLineTooltip,
            icon: const Icon(LucideIcons.trash2),
            onPressed: () => _vm.removeLine(index),
          ),
        ],
      ),
    );
  }
}
