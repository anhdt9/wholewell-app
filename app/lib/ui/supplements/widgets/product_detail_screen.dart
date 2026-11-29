/// Màn Chi tiết sản phẩm: kho, thành phần mỗi khẩu phần, cách dùng trên nhãn, lịch uống hôm nay, ghi lần uống.
library;

import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../add_supplement_screen.dart';
import '../../common/common_widgets.dart';
import '../../confirm_ingredients_screen.dart';
import '../../day_times_screen.dart';
import '../../labels.dart';
import '../../schedule/widgets/edit_schedule_screen.dart';
import '../view_models/product_detail_view_model.dart';
import 'product_info_screen.dart';

class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.viewModel});

  final ProductDetailViewModel viewModel;

  Future<void> _editInfo(BuildContext context) async {
    final vm = viewModel.createEditInfo();
    try {
      await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => ProductInfoScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
  }

  Future<void> _archive(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.productArchive,
      message: l10n.productArchiveBody,
      confirmLabel: l10n.productArchiveAction,
    );
    if (!ok || !context.mounted) return;
    await viewModel.archive.execute();
    if (!context.mounted) return;
    if (viewModel.archive.completed) {
      Navigator.of(context).pop();
    } else {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    }
  }

  Future<void> _editIngredients(BuildContext context, ProductDetail detail) async {
    final failed = AppLocalizations.of(context).saveFailedSnack;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConfirmIngredientsScreen(
          editingProductId: detail.product.id,
          initialLines: [for (final i in detail.ingredients) EditableIngredient.fromSaved(i)],
          onConfirmed: (ctx, drafts) async {
            await viewModel.saveIngredients.execute(drafts);
            if (!ctx.mounted) return;
            if (viewModel.saveIngredients.completed) {
              Navigator.pop(ctx);
            } else {
              AppFeedback.showSnack(ctx, failed);
            }
          },
        ),
      ),
    );
  }

  Future<void> _openSchedule(BuildContext context, [Schedule? existing]) async {
    final nav = Navigator.of(context);
    if (!viewModel.dayTimesConfirmed) {
      final confirmed = await nav.push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const DayTimesScreen(onboardingFlow: true)),
      );
      if (confirmed != true || !context.mounted) return;
    }
    final vm = viewModel.createEditSchedule(existing);
    try {
      await nav.push(MaterialPageRoute<void>(builder: (_) => EditScheduleScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
  }

  String _ingredientName(AppLocalizations l10n, ProductIngredient ing, ReferencePack pack) => ing.nutrientId == null
      ? (ing.freeName ?? l10n.ingredientOther)
      : (pack.nutrients[ing.nutrientId!]?.nameVi ?? ing.nutrientId!);

  String _ingredientSub(AppLocalizations l10n, ProductIngredient ing, ReferencePack pack) {
    if (ing.nutrientId == null) return l10n.ingredientNoReference;
    final parts = <String>[];
    if (ing.form != NutrientForm.unknown) {
      final meta = pack.compoundMeta[ing.nutrientId!]?[ing.form];
      parts.add(meta?.nameVi ?? ing.form);
    } else if (ing.isCompound) {
      parts.add(l10n.ingredientUnknownForm);
    }
    if (ing.labelAmount != null && ing.labelUnit != null) {
      parts.add(l10n.ingredientLabelAmount(fmt(ing.labelAmount!), unitLabel(ing.labelUnit!)));
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final vm = viewModel;
        final detail = vm.detail;
        final summary = vm.summary;
        if (!vm.loaded || detail == null || summary == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.productDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final p = detail.product;
        final unit = countUnitLabel(p.countUnit);
        final stock = summary.validRemaining > 0
            ? l10n.stockRemaining(fmt(summary.validRemaining), unit)
            : l10n.stockEmpty;
        final expiry = summary.nearestExpiryMonth;
        final label = vm.label;
        final schedules = vm.schedules;
        final t = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(
            title: Text(p.name),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') {
                    await _editInfo(context);
                  } else if (v == 'archive') {
                    await _archive(context);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(l10n.productInfoEditTitle)),
                  PopupMenuItem(value: 'archive', child: Text(l10n.productArchive)),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l10n.scheduleServingHelper(fmt(p.unitsPerServing), unit)),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  title: Text(expiry == null ? stock : l10n.stockWithExpiry(stock, fmtExpiryMonth(expiry))),
                  subtitle: summary.expiredRemaining > 0
                      ? Text(l10n.stockExpired(fmt(summary.expiredRemaining), unit))
                      : Text(l10n.stockBoxesHint(detail.boxes.length)),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => context.push<void>(AppRoutes.productBoxes(p.id)),
                ),
              ),
              const SizedBox(height: 16),
              Text(l10n.productIngredientsTitle(detail.ingredients.length), style: t.titleMedium),
              const SizedBox(height: 8),
              for (final ing in detail.ingredients)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_ingredientName(l10n, ing, vm.pack)),
                  subtitle: Text(_ingredientSub(l10n, ing, vm.pack)),
                  trailing: Text(
                    ing.amountPerServing != null && ing.unit != null
                        ? '${fmt(ing.amountPerServing!)} ${unitLabel(ing.unit!)}'
                        : (ing.labelAmount != null && ing.labelUnit != null
                              ? '${fmt(ing.labelAmount!)} ${unitLabel(ing.labelUnit!)}'
                              : ''),
                    style: t.titleSmall,
                  ),
                ),
              const SizedBox(height: 16),
              if (label != null && (label.suggestedUse.isNotEmpty || label.otherIngredients.isNotEmpty)) ...[
                if (label.suggestedUse.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(l10n.productSuggestedUse),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Align(alignment: Alignment.centerLeft, child: Text(label.suggestedUse)),
                      ),
                    ],
                  ),
                if (label.otherIngredients.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(l10n.productOtherIngredients),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Align(alignment: Alignment.centerLeft, child: Text(label.otherIngredients)),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                onPressed: () => _editIngredients(context, detail),
                child: Text(l10n.productEditIngredients),
              ),
              const SizedBox(height: 12),
              if (schedules.isEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.productSchedules),
                  subtitle: Text(l10n.productNoSchedule),
                )
              else
                for (final s in schedules)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.productScheduleLine(
                        fmt(s.servings * p.unitsPerServing),
                        unit,
                        formatMinutesHhMm(s.timeOfDay),
                      ),
                    ),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => _openSchedule(context, s),
                  ),
              for (final n in vm.notices) ...[SafetyNote(message: n), const SizedBox(height: 8)],
              OutlinedButton(
                onPressed: () => _openSchedule(context),
                child: Text(schedules.isEmpty ? l10n.productSetSchedule : l10n.productAddSchedule),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => AddSupplementScreen(initialProductId: p.id))),
                child: Text(l10n.productLogDose),
              ),
            ],
          ),
        );
      },
    );
  }
}
