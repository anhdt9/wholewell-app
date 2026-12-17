/// Tìm nguyên liệu cho món nhà nấu (thiết kế home-recipes): chỉ món trong thư viện; chọn rồi nhập gam (hoặc chọn khẩu
/// phần của nguyên liệu, đổi ra gam) ở bảng đáy. Trả về nguyên liệu đã chọn.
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
  bool _opening = false;

  HomeRecipeViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.search('');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pick(FoodSummary s) async {
    if (_opening) return;
    _opening = true;
    try {
      final l10n = AppLocalizations.of(context);
      final food = await _vm.detailOf(s);
      if (!mounted) return;
      if (food == null) {
        AppFeedback.showSnack(context, l10n.addFoodReadFailed);
        return;
      }
      final grams = await showIngredientAmountSheet(context, food: food, initialGrams: null);
      if (grams != null && mounted) Navigator.of(context).pop<HomeIngredient>((food: food, grams: grams));
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.homeRecipeAddIngredient)),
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
                child: TextField(
                  controller: _ctrl,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.homeRecipeSearchHint,
                    prefixIcon: const Icon(AppIcons.search),
                    suffixIcon: _ctrl.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.searchClearTooltip,
                            icon: const Icon(AppIcons.close),
                            onPressed: () {
                              _ctrl.clear();
                              vm.search('');
                              setState(() {});
                            },
                          ),
                  ),
                  onChanged: (v) {
                    setState(() {});
                    vm.search(v);
                  },
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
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
