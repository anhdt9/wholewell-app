/// Tìm nguyên liệu cho món nhà nấu (thiết kế home-recipes): chỉ món trong thư viện; chọn rồi nhập gam (hoặc chọn khẩu
/// phần của nguyên liệu, đổi ra gam) ở bảng đáy. "Thêm" đưa nguyên liệu vào món ngay và ở lại để thêm tiếp; "Xong", ←
/// hay Quay lại về Món nhà nấu, giữ mọi nguyên liệu đã thêm (đặc tả bot-thao-tac-thua, mục C).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../domain/number_format.dart';
import '../../../domain/portion_steps.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/home_recipe_view_model.dart';

class HomeIngredientPickerScreen extends StatefulWidget {
  const HomeIngredientPickerScreen({super.key, required this.viewModel});

  final HomeRecipeViewModel viewModel;

  @override
  State<HomeIngredientPickerScreen> createState() => _HomeIngredientPickerScreenState();
}

class _HomeIngredientPickerScreenState extends State<HomeIngredientPickerScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _opening = false;

  /// Tên các nguyên liệu đã thêm trong lượt này, theo thứ tự thêm.
  final _added = <String>[];

  HomeRecipeViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    // Xóa lần tìm trước sau khung hình đầu: ViewModel dùng chung với màn Món nhà nấu, báo đổi trong lúc dựng route
    // mới thì màn đó bị đánh dấu dựng lại giữa lúc dựng.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _vm.search('');
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _pick(FoodSummary s) async {
    if (_opening) return;
    final l10n = AppLocalizations.of(context);
    if (!_vm.canAddMore) {
      AppFeedback.showSnack(context, l10n.homeRecipeTooMany);
      return;
    }
    _opening = true;
    try {
      final food = await _vm.detailOf(s);
      if (!mounted) return;
      if (food == null) {
        AppFeedback.showSnack(context, l10n.addFoodReadFailed);
        return;
      }
      final grams = await showIngredientAmountSheet(context, food: food, initialGrams: null);
      if (grams == null || !mounted) return;
      _vm.addIngredient(food, grams);
      // Đủ 40 nguyên liệu: tự về Món nhà nấu và báo ở đó.
      if (!_vm.canAddMore) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        AppFeedback.show(messenger, l10n.homeRecipeTooMany);
        return;
      }
      setState(() => _added.add(food.nameVi));
      _ctrl.clear();
      _vm.search('');
      _focus.requestFocus();
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(
        title: Text(l10n.homeRecipeAddIngredient),
        actionsPadding: FullScreenDialogScaffold.textActionPadding,
        actions: [
          if (_added.isNotEmpty)
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.addFoodDone)),
        ],
      ),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final vm = _vm;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Gutter(
                top: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: InlineSearchField(
                  controller: _ctrl,
                  focusNode: _focus,
                  autofocus: true,
                  hint: l10n.homeRecipeSearchHint,
                  clearTooltip: l10n.searchClearTooltip,
                  onChanged: vm.search,
                ),
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    if (_added.isNotEmpty) _AddedLine(names: _added),
                    if (vm.searching)
                      const Center(
                        child: Padding(padding: EdgeInsets.all(AppSpacing.md), child: CircularProgressIndicator()),
                      ),
                    if (vm.query.trim().isEmpty) SectionNote(l10n.homeRecipeSearchIntro),
                    if (!vm.searching && vm.query.isNotEmpty && vm.hits.isEmpty)
                      Gutter(top: AppSpacing.lg, child: Text(l10n.homeRecipeNoMatch)),
                    for (final s in vm.hits)
                      ListRow(
                        title: s.nameVi,
                        tags: [if (s.isEstimate) const EstimateChip()],
                        subtitle: s.nameEn != null && s.nameEn != s.nameVi ? s.nameEn : null,
                        trailing: const Chevron(),
                        onTap: () => unawaited(_pick(s)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Đã thêm {n}: …": tên các nguyên liệu đã thêm trong lượt, tối đa hai dòng; trình đọc màn hình đọc đủ tên.
class _AddedLine extends StatelessWidget {
  const _AddedLine({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context).homeRecipeAddedLine(names.length, names.join(', '));
    final ds = context.dsColors;
    return Semantics(
      label: text,
      liveRegion: true,
      excludeSemantics: true,
      child: Gutter(
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.check, color: ds.brand.text, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ds.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bảng đáy nhập gam của một nguyên liệu: ô gam và các khẩu phần của thư viện (chạm đổi ra gam). Trả số gam; null khi
/// đóng.
Future<double?> showIngredientAmountSheet(
  BuildContext context, {
  required FoodDetail food,
  required double? initialGrams,
}) {
  final form = GlobalKey<_AmountFormState>();
  return showDsBottomSheet<double>(
    context: context,
    header: (ctx) => SheetTitle(food.nameVi),
    builder: (ctx) => _AmountForm(key: form, food: food, initialGrams: initialGrams),
    actions: (ctx) => SheetActions(
      primary: FilledButton(
        onPressed: () => form.currentState?._add(),
        child: Text(AppLocalizations.of(ctx).homeRecipeAddAction),
      ),
    ),
  );
}

class _AmountForm extends StatefulWidget {
  const _AmountForm({super.key, required this.food, required this.initialGrams});

  final FoodDetail food;
  final double? initialGrams;

  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  late final _ctrl = TextEditingController(text: widget.initialGrams == null ? '' : fmt(widget.initialGrams!));
  late double _grams = widget.initialGrams ?? 0;
  bool _tried = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    if (!HomeRecipeViewModel.gramsValid(_grams)) {
      setState(() => _tried = true);
      return;
    }
    Navigator.of(context).pop(_grams);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final food = widget.food;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _ctrl,
          autofocus: widget.initialGrams == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.homeRecipeAmount,
            suffixText: 'g',
            errorText: _tried && !HomeRecipeViewModel.gramsValid(_grams) ? l10n.homeRecipeGramsInvalid : null,
          ),
          onChanged: (v) => setState(() => _grams = parseQty(v)),
          onSubmitted: (_) => _add(),
        ),
        if (food.portions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.homeRecipeByPortion, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final p in food.portions)
                PillChip(
                  label: l10n.homeRecipePortionGrams(p.labelVi, fmt(p.grams)),
                  selected: _grams == p.grams,
                  onSelected: (_) => setState(() {
                    _grams = p.grams;
                    _ctrl.text = fmt(p.grams);
                  }),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
