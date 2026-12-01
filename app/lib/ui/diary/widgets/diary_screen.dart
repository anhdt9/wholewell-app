import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../../domain/models/food_log_feedback.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../food/widgets/edit_food_screen.dart';
import '../../labels.dart';
import '../view_models/diary_view_model.dart';

enum _DiaryFilter { all, food, supplement, water, workout }

/// Tab Nhật ký: món, bổ sung, nước, buổi tập của ngày đang xem; chạm để sửa, vuốt để xóa bổ sung hoặc buổi tập.
class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key, required this.viewModel});

  final DiaryViewModel viewModel;

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  _DiaryFilter _filter = _DiaryFilter.all;

  DiaryViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.activate();
    _vm.deletes.addListener(_onDeleteResult);
  }

  @override
  void dispose() {
    _vm.deletes.removeListener(_onDeleteResult);
    super.dispose();
  }

  /// Xóa lỗi: báo như mọi lần ghi khác (mục đã hiện lại).
  void _onDeleteResult() {
    if (!_vm.deletes.error || !mounted) return;
    _vm.deletes.clearResult();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).saveFailedSnack)));
  }

  Future<bool> _confirmSwipeDelete(BuildContext context, String itemLabel) {
    final l10n = AppLocalizations.of(context);
    return showConfirmDialog(
      context,
      title: l10n.diaryDeleteTitle(itemLabel),
      message: l10n.diaryDeleteBody(itemLabel),
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
  }

  static String _mealSectionTitle(AppLocalizations l10n, Meal m) => switch (m) {
    Meal.breakfast => l10n.mealBreakfast,
    Meal.lunch => l10n.mealLunch,
    Meal.dinner => l10n.mealDinner,
    Meal.snack => l10n.mealSnack,
  };

  static String _foodSubtitle(AppLocalizations l10n, FoodEntry f) {
    final slot = switch (f.meal) {
      Meal.breakfast => MealSlot.breakfast,
      Meal.lunch => MealSlot.lunch,
      Meal.dinner => MealSlot.dinner,
      Meal.snack => MealSlot.snack,
    };
    final qty = fmt(f.portionQty);
    return l10n.diaryFoodSubtitle(portionQtyText(qty, f.portionUnit), f.portionUnit, l10n.mealInSentence(slot));
  }

  Widget _groupedCard(BuildContext context, List<Widget> children) {
    final ww = context.wwColors;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: ww.outlineSubtle.withValues(alpha: 0.5)),
            children[i],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Future<void> _pickSort() async {
    final vm = _vm;
    final l10n = AppLocalizations.of(context);
    final byTime = await showAppModalSheet<bool>(
      context: context,
      isScrollControlled: false,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        final cs = Theme.of(ctx).colorScheme;
        Widget option(String label, bool value) => ListTile(
          leading: Icon(LucideIcons.check, color: vm.sortByTime == value ? cs.primary : const Color(0x00000000)),
          title: Text(label),
          selected: vm.sortByTime == value,
          onTap: () => Navigator.pop(ctx, value),
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
                child: Text(l10n.diarySortTitle, style: t.titleMedium),
              ),
              option(l10n.diarySortByMeal, false),
              option(l10n.diarySortByTime, true),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        );
      },
    );
    if (byTime != null) await vm.setSortByTime(byTime);
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final foods = vm.foods;
    final doses = vm.doses;
    final waters = vm.waters;
    final ws = vm.workouts;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    Future<void> editFood(FoodEntry f) async {
      final editVm = vm.createEditFood(f);
      final FoodLogFeedback? fb;
      try {
        fb = await Navigator.of(context)
            .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => EditFoodScreen(viewModel: editVm)));
      } finally {
        editVm.dispose();
      }
      if (fb != null && context.mounted) {
        await presentFoodFeedback(context, feedback: fb, pack: vm.pack);
      }
    }

    // Từng dòng, dùng chung cho "Theo bữa" và "Theo giờ" (đặc tả diary-sort): chạm sửa, vuốt xóa như cũ.
    Widget foodTile(FoodEntry f) => EntryTile(
      hideCalories: vm.hideCalories,
      leadingIcon: f.lines.any((l) => l.source == IntakeSource.fortified) ? LucideIcons.cupSoda : LucideIcons.utensils,
      title: f.name,
      subtitle: _foodSubtitle(l10n, f),
      timeText: fmtTime24(f.at),
      kcal: f.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0)),
      isEstimate: f.foodRef?.startsWith('recipe:') ?? false,
      onTap: () => editFood(f),
    );
    Widget doseTile(DoseEntry d) => Dismissible(
      key: ValueKey('dose-${d.id}-${vm.failedDeletes}'),
      confirmDismiss: (_) => _confirmSwipeDelete(context, l10n.diaryItemDose),
      onDismissed: (_) => vm.deleteDose(d.id),
      child: EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: LucideIcons.pill,
        title: d.name ?? l10n.diarySupplement,
        subtitle: l10n.diaryDoseSubtitle(fmt(d.servings), d.lines.length),
        timeText: fmtTime24(d.at),
        onTap: () => context.push<void>(AppRoutes.logSupplement, extra: d),
      ),
    );
    Widget waterTile(WaterRecord w) => EntryTile(
      hideCalories: vm.hideCalories,
      leadingIcon: LucideIcons.droplet,
      title: l10n.diaryWaterMl(fmtWaterMl(w.ml)),
      subtitle: l10n.diaryWaterSubtitle,
      timeText: fmtTime24(w.at),
      onTap: () => context.push<void>(AppRoutes.logWater, extra: w),
    );
    Widget workoutTile(WorkoutRecord w) => Dismissible(
      key: ValueKey('workout-${w.id}-${vm.failedDeletes}'),
      confirmDismiss: (_) => _confirmSwipeDelete(context, l10n.diaryItemWorkout),
      onDismissed: (_) => vm.deleteWorkout(w.id),
      child: EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: LucideIcons.footprints,
        title: vm.activityName(w.workout.activityCode),
        subtitle: l10n.diaryWorkoutMinutes(fmt(w.workout.minutes)),
        timeText: fmtTime24(w.startAt),
        kcal: vm.kcalFor(w.workout),
        onTap: () => context.push<void>(AppRoutes.logWorkout, extra: w),
      ),
    );

    final showFood = _filter == _DiaryFilter.all || _filter == _DiaryFilter.food;
    final showSupplement = _filter == _DiaryFilter.all || _filter == _DiaryFilter.supplement;
    final showWater = _filter == _DiaryFilter.all || _filter == _DiaryFilter.water;
    final showWorkout = _filter == _DiaryFilter.all || _filter == _DiaryFilter.workout;
    final byTime = vm.sortByTime;

    final foodsByMeal = <Meal, List<FoodEntry>>{
      for (final m in Meal.values)
        m: [
          for (final f in foods)
            if (f.meal == m) f,
        ],
    };

    // Chip lọc một hàng cuộn ngang; nút sắp xếp đứng yên ở lề phải (đặc tả diary-sort).
    final filterRow = Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in [
                  (_DiaryFilter.all, l10n.diaryFilterAll),
                  (_DiaryFilter.food, l10n.diaryFood),
                  (_DiaryFilter.supplement, l10n.diarySupplement),
                  (_DiaryFilter.water, l10n.diaryWater),
                  (_DiaryFilter.workout, l10n.diaryWorkout),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(item.$2),
                      selected: _filter == item.$1,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _filter = item.$1),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          tooltip: l10n.diarySortTooltip(byTime ? l10n.diarySortByTime : l10n.diarySortByMeal),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          style: byTime ? IconButton.styleFrom(backgroundColor: cs.secondaryContainer) : null,
          color: byTime ? cs.onSecondaryContainer : cs.onSurfaceVariant,
          icon: const Icon(LucideIcons.arrowDownUp),
          onPressed: _pickSort,
        ),
      ],
    );

    if (byTime) {
      final items = vm.timeline(food: showFood, supplement: showSupplement, water: showWater, workout: showWorkout);
      return ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 96),
        children: [
          filterRow,
          const SizedBox(height: AppSpacing.lg),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(l10n.diaryTimelineEmpty, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            )
          else
            _groupedCard(context, [
              for (final it in items)
                switch (it) {
                  DiaryFoodItem(:final entry) => foodTile(entry),
                  DiaryDoseItem(:final entry) => doseTile(entry),
                  DiaryWaterItem(:final entry) => waterTile(entry),
                  DiaryWorkoutItem(:final entry) => workoutTile(entry),
                },
            ]),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.diaryHint, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 96),
      children: [
        filterRow,
        const SizedBox(height: AppSpacing.lg),
        if (showFood) ...[
          Text(l10n.diaryFood, style: t.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (foods.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(l10n.diaryNoFood, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            )
          else
            for (final meal in Meal.values)
              if (foodsByMeal[meal]!.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(_mealSectionTitle(l10n, meal), style: t.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                ),
                _groupedCard(context, [for (final f in foodsByMeal[meal]!) foodTile(f)]),
                const SizedBox(height: AppSpacing.md),
              ],
          const SizedBox(height: AppSpacing.sm),
        ],
        if (showSupplement) ...[
          Text(l10n.diarySupplement, style: t.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (doses.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(l10n.diaryNone, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            )
          else
            _groupedCard(context, [for (final d in doses) doseTile(d)]),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (showWater) ...[
          Text(
            waters.isEmpty ? l10n.diaryWater : l10n.diaryWaterHeader(fmtWaterMl(vm.waterTotalMl), waters.length),
            style: tabularNumberStyle(t.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (waters.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                _filter == _DiaryFilter.water ? l10n.diaryNoWaterDay : l10n.diaryNoWater,
                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            )
          else
            _groupedCard(context, [for (final w in waters) waterTile(w)]),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (showWorkout) ...[
          Text(l10n.diaryWorkout, style: t.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (ws.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(l10n.diaryNone, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            )
          else
            _groupedCard(context, [for (final w in ws) workoutTile(w)]),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(l10n.diaryHint, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
  }
}
