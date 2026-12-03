/// Màn Chọn khẩu phần cho món từ thư viện hoặc Món bạn đã lưu.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../labels.dart';
import '../view_models/food_portion_view_model.dart';

class FoodPortionScreen extends StatefulWidget {
  const FoodPortionScreen({super.key, required this.viewModel});

  final FoodPortionViewModel viewModel;

  @override
  State<FoodPortionScreen> createState() => _FoodPortionScreenState();
}

class _FoodPortionScreenState extends State<FoodPortionScreen> {
  late final TextEditingController _qtyCtrl = TextEditingController(text: fmt(_vm.qty));
  int _qtyRevision = 0;

  FoodPortionViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _qtyRevision = _vm.qtyRevision;
    _vm.addListener(_syncQtyText);
  }

  /// Nút − / + hoặc đổi khẩu phần: cập nhật ô nhập (gõ tay thì giữ nguyên chữ đang gõ).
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

  Future<void> _save() async {
    final vm = _vm;
    if (vm.save.running || vm.qty <= 0) return;
    final failedText = AppLocalizations.of(context).saveFailedSnack;
    await vm.save.execute();
    if (!mounted) return;
    final fb = switch (vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
    };
    if (fb.failed) {
      await presentFoodFeedback(context, feedback: fb, pack: vm.pack);
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    // Đóng màn Chọn khẩu phần và Ghi món về màn trước, rồi hiện đúng 1 phản hồi.
    Navigator.of(context).pop(fb);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final lib = vm.libraryFood;
    final cus = vm.customFood;
    final title = lib?.nameVi ?? cus!.name;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final scrollWholePage = textScale >= 1.5 && screenHeight < 760;
    final isGram = vm.unitId == FoodPortionViewModel.gramId;
    final saving = vm.save.running;

    final FoodPortionPreview preview;
    try {
      preview = vm.preview();
    } on FormatException {
      // Món đã lưu có đơn vị không đọc được (chỉ khi dữ liệu hỏng): báo lỗi, không đoán đơn vị.
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ErrorState(message: l10n.portionReadFailed),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: null, child: Text(l10n.saveAction)),
            ),
          ),
        ),
      );
    }

    final summaryCard = _NutritionPreviewCard(
      preview: preview,
      hideCalories: vm.hideCalories,
      summaryKey: '${vm.qty.toStringAsFixed(2)}-${vm.unitId}-${preview.kcal.round()}',
    );

    final formWidgets = <Widget>[
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: t.titleLarge),
          if (lib != null && lib.isEstimate) const EstimateChip(),
          if (vm.isCustom) EstimateChip(label: l10n.addFoodSelfEntered),
        ],
      ),
      if (lib?.nameEn != null && lib!.nameEn!.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(lib.nameEn!, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
      const SizedBox(height: AppSpacing.lg),
      Text(l10n.portionHeader, style: t.titleSmall),
      const SizedBox(height: AppSpacing.sm),
      if (vm.isCustom)
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: Text(cus!.labelBasisUnit),
              selected: true,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (_) {},
            ),
          ],
        )
      else
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final p in lib!.portions)
              ChoiceChip(
                label: Text(p.labelVi),
                selected: vm.unitId == p.id,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => vm.selectUnit(p.id),
              ),
            ChoiceChip(
              label: Text(l10n.portionGram),
              selected: isGram,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (_) => vm.selectUnit(FoodPortionViewModel.gramId),
            ),
          ],
        ),
      const SizedBox(height: AppSpacing.lg),
      Text(l10n.portionQuantity, style: t.titleSmall),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: OutlinedButton(
              onPressed: () => vm.step(-1),
              style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
              child: Icon(Symbols.remove, semanticLabel: AppLocalizations.of(context).foodPortionDecrease),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: TextField(
              controller: _qtyCtrl,
              textAlign: TextAlign.center,
              style: tabularNumberStyle(t.bodyLarge),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(suffixText: vm.isCustom || isGram ? vm.unitLabel : null),
              onChanged: vm.setQtyText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 48,
            height: 48,
            child: OutlinedButton(
              onPressed: () => vm.step(1),
              style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
              child: Icon(Symbols.add, semanticLabel: AppLocalizations.of(context).foodPortionIncrease),
            ),
          ),
        ],
      ),
      if (!vm.isCustom && !isGram) ...[
        const SizedBox(height: 6),
        Text(l10n.portionGrams(fmt(vm.grams)), style: tabularNumberStyle(t.bodySmall)),
      ],
      if (!preview.sugarKnown) ...[
        const SizedBox(height: AppSpacing.md),
        SafetyNote(message: l10n.portionSugarUnknown),
      ],
      if (lib != null && lib.folateUnseparated) ...[
        const SizedBox(height: AppSpacing.sm),
        SafetyNote(message: l10n.portionFolateNote),
      ],
      if (lib != null && lib.niacinFortifiedUnseparated) ...[
        const SizedBox(height: AppSpacing.sm),
        SafetyNote(message: l10n.portionNiacinNote),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          if (!scrollWholePage)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
              child: summaryCard,
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (scrollWholePage) ...[summaryCard, const SizedBox(height: AppSpacing.lg)],
                ...formWidgets,
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: saving || vm.qty <= 0 ? null : _save,
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(l10n.saveAction),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionPreviewCard extends StatelessWidget {
  const _NutritionPreviewCard({required this.preview, required this.hideCalories, required this.summaryKey});

  final FoodPortionPreview preview;
  final bool hideCalories;
  final String summaryKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final p = preview;
    final totalSugar = p.totalSugar;

    return SurfaceCard(
      color: ww.scheme.surfaceContainerHighest,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Column(
          key: ValueKey('${summaryKey}_$hideCalories'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!hideCalories) ...[
              CalorieText(
                p.kcal,
                hide: hideCalories,
                prefix: l10n.kcalApproxPrefix,
                suffix: l10n.kcalSuffix,
                style: tabularNumberStyle(t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(l10n.previewMacros(fmt(p.protein), fmt(p.fat), fmt(p.carb)), style: tabularNumberStyle(t.bodyMedium)),
            if (p.fiber > 0) ...[
              const SizedBox(height: 2),
              Text(l10n.previewFiber(fmt(p.fiber)), style: tabularNumberStyle(t.bodyMedium)),
            ],
            if (p.sugarKnown) ...[
              const SizedBox(height: 2),
              Text(l10n.previewAddedSugar(fmt(p.addedSugar)), style: tabularNumberStyle(t.bodyMedium)),
            ],
            if (totalSugar != null && (!p.sugarKnown || (totalSugar - p.addedSugar).abs() > 0.05)) ...[
              const SizedBox(height: 2),
              Text(
                l10n.previewTotalSugar(fmt(totalSugar)),
                style: tabularNumberStyle(t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
