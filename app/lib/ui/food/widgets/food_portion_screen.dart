/// Màn Chọn khẩu phần cho món từ thư viện hoặc Món bạn đã lưu: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart' show Meal;
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/form_dialog.dart';
import '../../common/ul_preview_card.dart';
import '../../labels.dart';
import '../view_models/food_portion_view_model.dart';
import 'quantity_stepper.dart';

class FoodPortionScreen extends StatefulWidget {
  const FoodPortionScreen({super.key, required this.viewModel, this.onCustomizeRecipe});

  final FoodPortionViewModel viewModel;

  /// Món Việt mẫu: dòng "Chỉnh nguyên liệu cho nhà mình" (đặc tả home-recipe-from-template). Chạm thì gọi hàm này rồi
  /// đóng màn, không ghi, không hỏi; màn trước mở Tạo món nhà nấu điền sẵn. Null thì không có dòng.
  final VoidCallback? onCustomizeRecipe;

  @override
  State<FoodPortionScreen> createState() => _FoodPortionScreenState();
}

class _FoodPortionScreenState extends State<FoodPortionScreen> {
  late final TextEditingController _qtyCtrl = TextEditingController(text: fmt(_vm.qty));
  late final double _initialQty;
  late final String _initialUnit;
  late final Meal _initialMeal;
  int _qtyRevision = 0;

  /// Đã bấm Lưu khi số lượng chưa hợp lệ: hiện lỗi dưới ô.
  bool _showQtyError = false;

  FoodPortionViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: màn mở bằng `Navigator.push`, bên gọi hủy ViewModel khi màn bắt đầu đóng; màn còn dựng lại trong
  /// lúc đóng thì vẫn dùng bản gộp cũ, không đăng ký lại người nghe vào ViewModel đã hủy.
  final _changes = ListenableMemo();

  @override
  void initState() {
    super.initState();
    _initialQty = _vm.qty;
    _initialUnit = _vm.unitId;
    _initialMeal = _vm.meal;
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
    if (vm.save.running) return;
    if (vm.qty <= 0) {
      setState(() => _showQtyError = true);
      return;
    }
    await vm.save.execute();
    if (!mounted) return;
    final fb = switch (vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => null,
    };
    if (fb == null || fb.failed) {
      await showFoodSaveFailed(context, fb);
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    // Đóng màn Chọn khẩu phần và Ghi món về màn trước, rồi hiện đúng 1 phản hồi.
    Navigator.of(context).pop(fb);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final lib = vm.libraryFood;
    final cus = vm.customFood;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final screenHeight = MediaQuery.sizeOf(context).height;
    // Chữ từ 130% trên máy cao dưới 900: khung dinh dưỡng chiếm nhiều chỗ, bàn phím mở thì không còn chỗ cho ô nhập.
    final scrollWholePage = textScale >= 1.3 && screenHeight < 900;
    final isGram = vm.unitId == FoodPortionViewModel.gramId;

    final FoodPortionPreview preview;
    try {
      preview = vm.preview();
    } on FormatException {
      // Món đã lưu có đơn vị không đọc được (chỉ khi dữ liệu hỏng): báo lỗi, không đoán đơn vị.
      return Scaffold(
        appBar: DsAppBar(leading: const CloseButton(), title: Text(l10n.portionHeader)),
        body: ErrorState(message: l10n.portionReadFailed),
      );
    }

    final summaryCard = _NutritionPreviewCard(
      preview: preview,
      hideCalories: vm.hideCalories,
      summaryKey: '${vm.qty.toStringAsFixed(2)}-${vm.unitId}-${preview.kcal?.round()}',
    );

    final form = <Widget>[
      ObjectHeader(
        lib?.nameVi ?? cus!.name,
        tags: [
          if (lib != null && lib.isEstimate) const EstimateChip(),
          if (vm.isCustom) EstimateChip(label: l10n.addFoodSelfEntered),
        ],
        subtitle: (lib?.nameEn ?? '').isEmpty ? null : lib!.nameEn,
      ),
      if (lib != null)
        PortionChoices(
          options: [
            for (final p in lib.portions) (id: p.id, label: p.labelVi),
            (id: FoodPortionViewModel.gramId, label: l10n.portionGram),
          ],
          selected: vm.unitId,
          onSelected: vm.selectUnit,
        ),
      QuantityStepper(
        controller: _qtyCtrl,
        onChanged: vm.setQtyText,
        onStep: vm.step,
        suffix: vm.isCustom || isGram ? vm.unitLabel : null,
        // Món Việt theo công thức: cỡ bát, tô do app đặt, ghi rõ là ước tính.
        helper: vm.isCustom || isGram
            ? null
            : (lib?.isEstimate ?? false)
            ? l10n.portionGramsEstimate(fmt(vm.grams))
            : l10n.portionGrams(fmt(vm.grams)),
        error: _showQtyError && vm.qty <= 0 ? l10n.labelInvalidPos : null,
      ),
      SectionHeader(l10n.editMeal),
      Gutter(
        bottom: AppSpacing.sm,
        child: MealChips(selected: vm.meal, settings: vm.dayTimes, alwaysInclude: vm.meal, onSelected: vm.setMeal),
      ),
      if (preview.showsPartial(hideCalories: vm.hideCalories)) _note(l10n.homeRecipePartialNote),
      if (!preview.sugarKnown) _note(l10n.portionSugarUnknown),
      if (lib != null && lib.folateUnseparated) _note(l10n.portionFolateNote),
      if (lib != null && lib.niacinFortifiedUnseparated) _note(l10n.portionNiacinNote),
      // Báo trước vượt giới hạn an toàn, cùng chỗ và cách viết với màn ghi lần uống; không chặn Lưu.
      AnimatedSize(
        duration: Durations.short4,
        alignment: Alignment.topCenter,
        child: vm.ulPreview.isEmpty
            ? const SizedBox(width: double.infinity)
            : Gutter(
                top: AppSpacing.md,
                child: UlPreviewCard(title: l10n.foodPreviewTitle, flags: vm.ulPreview, pack: vm.pack),
              ),
      ),
      if (widget.onCustomizeRecipe case final onCustomize?)
        Gutter(
          top: AppSpacing.lg,
          child: GroupCard(
            children: [
              ListRow(
                leading: IconBadge(AppDuotone.homeRecipe, tone: context.dsColors.brand),
                title: l10n.homeRecipeFromTemplate,
                subtitle: l10n.homeRecipeFromTemplateHint,
                trailing: const Chevron(),
                onTap: () {
                  onCustomize();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
    ];

    return FormDialog(
      title: l10n.portionHeader,
      onConfirm: _save,
      busy: vm.save.running,
      hasChanges: () => vm.qty != _initialQty || vm.unitId != _initialUnit || vm.meal != _initialMeal,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Khoảng dinh dưỡng luôn ở đầu; màn thấp với chữ lớn thì cuộn cùng nội dung.
          if (!scrollWholePage) Gutter(top: AppSpacing.sm, bottom: AppSpacing.sm, child: summaryCard),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
              children: [
                if (scrollWholePage) Gutter(bottom: AppSpacing.lg, child: summaryCard),
                ...form,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(String message) => Gutter(
    top: AppSpacing.md,
    child: SafetyNote(message: message),
  );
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
    final p = preview;
    final totalSugar = p.totalSugar;
    String grams(double? v, String key) {
      if (v == null) return l10n.valueUnknown;
      final text = l10n.previewGrams(fmt(v));
      // Dấu cách không ngắt: hết hàng thì cả "ít nhất 28 g" xuống hàng, không rớt lại chữ "g" một mình.
      return p.partial.contains(key) ? l10n.valueAtLeast(text).replaceAll(' ', '\u00A0') : text;
    }

    return AppCard(
      child: AnimatedSwitcher(
        duration: Durations.short4,
        layoutBuilder: (current, previous) =>
            Stack(alignment: AlignmentDirectional.topStart, children: [...previous, ?current]),
        child: Column(
          key: ValueKey('${summaryKey}_$hideCalories'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!hideCalories) ...[
              if (p.kcal == null)
                Text(l10n.previewEnergyUnknown, style: t.titleMedium)
              else
                CalorieText(
                  p.kcal,
                  hide: hideCalories,
                  prefix: p.partial.contains('energyKcal') ? l10n.kcalAtLeastPrefix : l10n.kcalApproxPrefix,
                  suffix: l10n.kcalSuffix,
                  style: tabularNumberStyle(t.titleMedium),
                ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              l10n.previewMacros(grams(p.protein, 'protein'), grams(p.fat, 'fat'), grams(p.carb, 'carbohydrate')),
              style: tabularNumberStyle(t.bodyMedium),
            ),
            if (p.fiber > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.previewFiber(fmt(p.fiber)), style: tabularNumberStyle(t.bodyMedium)),
            ],
            if (p.sugarKnown) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.previewAddedSugar(fmt(p.addedSugar)), style: tabularNumberStyle(t.bodyMedium)),
            ],
            if (totalSugar != null && (!p.sugarKnown || (totalSugar - p.addedSugar).abs() > 0.05)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.previewTotalSugar(fmt(totalSugar)), style: tabularNumberStyle(context.noteText)),
            ],
          ],
        ),
      ),
    );
  }
}
