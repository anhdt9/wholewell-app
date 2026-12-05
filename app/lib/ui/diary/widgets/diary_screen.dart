import 'dart:async';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../../domain/models/food_log_feedback.dart';
import '../../common/common_widgets.dart';
import '../../core/activity_icon.dart';
import '../../common/food_feedback_sheet.dart';
import '../../food/widgets/edit_food_screen.dart';
import '../../labels.dart';
import '../view_models/diary_view_model.dart';
import '../../core/push_once.dart';
import '../../common/delete_undo.dart';
import '../../../domain/models/journal_entry_ref.dart';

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
  }

  /// Xóa ngay, "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _delete(JournalEntryRef ref, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    showDeleteResult(messenger, l10n, name, await _vm.deleteEntry(ref));
  }

  /// Dòng vuốt sang trái để xóa (không hỏi), kèm thao tác trợ năng "Xóa" thay cho vuốt.
  Widget _swipeToDelete(JournalEntryKind kind, int id, String name, Widget child) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final ref = (kind: kind, id: id);
    return Dismissible(
      key: ValueKey('${kind.name}-$id-${_vm.failedDeletes}'),
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: cs.error,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(l10n.swipeDeleteLabel, style: TextStyle(color: cs.onError)),
              const SizedBox(width: AppSpacing.sm),
              Icon(Symbols.delete, color: cs.onError),
            ],
          ),
        ),
      ),
      onDismissed: (_) => unawaited(_delete(ref, name)),
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.swipeDeleteLabel): () => unawaited(_delete(ref, name)),
        },
        child: child,
      ),
    );
  }

  static String _mealSectionTitle(AppLocalizations l10n, Meal m) => switch (m) {
    Meal.breakfast => l10n.mealBreakfast,
    Meal.lunch => l10n.mealLunch,
    Meal.dinner => l10n.mealDinner,
    Meal.snack => l10n.mealSnack,
  };

  /// Lượng và bữa; dưới tiêu đề bữa ([withMeal] false) chỉ ghi lượng (rà soát UX 04/12/2026, mục 24).
  static String _foodSubtitle(AppLocalizations l10n, FoodEntry f, {required bool withMeal}) {
    final qty = fmt(f.portionQty);
    if (!withMeal) return portionLabel(qty, f.portionUnit);
    final slot = switch (f.meal) {
      Meal.breakfast => MealSlot.breakfast,
      Meal.lunch => MealSlot.lunch,
      Meal.dinner => MealSlot.dinner,
      Meal.snack => MealSlot.snack,
    };
    return l10n.diaryFoodSubtitle(portionQtyText(qty, f.portionUnit), f.portionUnit, l10n.mealInSentence(slot));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  /// Nội dung đã dựng gần nhất: giữ tới khi ngày mới tải xong, không hiện ngày trống (rà soát 03/12, L4).
  Widget? _lastBody;

  Widget _build(BuildContext context) {
    if (!_vm.loaded) return _lastBody ?? const SizedBox.shrink();
    return _lastBody = _buildLoaded(context);
  }

  Widget _buildLoaded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final foods = vm.foods;
    final doses = vm.doses;
    final waters = vm.waters;
    final ws = vm.workouts;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final byTime = vm.sortByTime;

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
    Widget foodTile(FoodEntry f) => _swipeToDelete(
      JournalEntryKind.food,
      f.id,
      f.name,
      EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: f.lines.any((l) => l.source == IntakeSource.fortified) ? Symbols.local_drink : Symbols.restaurant,
        title: f.name,
        subtitle: _foodSubtitle(l10n, f, withMeal: byTime),
        timeText: fmtTime24(f.at),
        kcal: f.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0)),
        isEstimate: f.foodRef?.startsWith('recipe:') ?? false,
        onTap: () => editFood(f),
      ),
    );
    Widget doseTile(DoseEntry d) => _swipeToDelete(
      JournalEntryKind.dose,
      d.id,
      d.name ?? l10n.diarySupplement,
      EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: Symbols.pill,
        title: d.name ?? l10n.diarySupplement,
        subtitle: [
          ?l10n.doseAmount(d.servings, productId: d.productId, product: vm.product(d.productId)),
          l10n.diaryDoseSubtitle(d.lines.length),
        ].join(' · '),
        timeText: fmtTime24(d.at),
        onTap: () => context.pushOnce<void>(AppRoutes.logSupplement, extra: d),
      ),
    );
    Widget waterTile(WaterRecord w) => _swipeToDelete(
      JournalEntryKind.water,
      w.id,
      l10n.deletedWaterName(fmtWaterMl(w.ml)),
      EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: Symbols.water_drop,
        title: l10n.diaryWaterMl(fmtWaterMl(w.ml)),
        // Theo bữa, nước có tiêu đề riêng; theo giờ thì dòng phụ nói đây là nước.
        subtitle: byTime ? l10n.diaryWaterSubtitle : null,
        timeText: fmtTime24(w.at),
        onTap: () => context.pushOnce<void>(AppRoutes.logWater, extra: w),
      ),
    );
    Widget workoutTile(WorkoutRecord w) => _swipeToDelete(
      JournalEntryKind.workout,
      w.id,
      activityLabel(vm.activityName(w.workout.activityCode)),
      EntryTile(
        hideCalories: vm.hideCalories,
        leadingIcon: activityIcon(w.workout.activityCode),
        title: activityLabel(vm.activityName(w.workout.activityCode)),
        subtitle: l10n.diaryWorkoutMinutes(fmt(w.workout.minutes)),
        timeText: fmtTime24(w.startAt),
        kcal: vm.kcalFor(w.workout),
        onTap: () => context.pushOnce<void>(AppRoutes.logWorkout, extra: w),
      ),
    );

    final showFood = _filter == _DiaryFilter.all || _filter == _DiaryFilter.food;
    final showSupplement = _filter == _DiaryFilter.all || _filter == _DiaryFilter.supplement;
    final showWater = _filter == _DiaryFilter.all || _filter == _DiaryFilter.water;
    final showWorkout = _filter == _DiaryFilter.all || _filter == _DiaryFilter.workout;

    final foodsByMeal = <Meal, List<FoodEntry>>{
      for (final m in Meal.values)
        m: [
          for (final f in foods)
            if (f.meal == m) f,
        ],
    };

    // Thẻ lọc một hàng cuộn ngang; nút sắp xếp đứng yên ở lề phải (đặc tả diary-sort).
    final filterRow = Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: AppSpacing.lg),
            child: Row(
              children: [
                for (final (filter, label) in [
                  (_DiaryFilter.all, l10n.diaryFilterAll),
                  (_DiaryFilter.food, l10n.diaryFood),
                  (_DiaryFilter.supplement, l10n.diarySupplement),
                  (_DiaryFilter.water, l10n.diaryWater),
                  (_DiaryFilter.workout, l10n.diaryWorkout),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: FilterChip(
                      label: Text(label),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
        ),
        // Nút bật/tắt hai trạng thái, chạm là đổi; không menu (chủ dự án góp ý 01/12/2026).
        IconButton.filledTonal(
          tooltip: byTime ? l10n.diarySortTimeOn : l10n.diarySortTimeOff,
          isSelected: byTime,
          icon: const Icon(Symbols.swap_vert),
          onPressed: () => unawaited(vm.setSortByTime(!byTime)),
        ),
        const SizedBox(width: AppSpacing.sm),
      ],
    );

    // Cả ngày chưa có gì (không lọc): một câu; ghi bằng nút nổi của màn chính (rà soát UX 04/12/2026, mục 24).
    if (_filter == _DiaryFilter.all && foods.isEmpty && doses.isEmpty && waters.isEmpty && ws.isEmpty) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: filterRow,
          ),
          Expanded(
            child: EmptyState(icon: Symbols.restaurant, message: l10n.diaryTimelineEmpty),
          ),
        ],
      );
    }

    Widget emptyLine(String text) => Gutter(
      bottom: AppSpacing.sm,
      child: Text(text, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
    );

    final List<Widget> sections;
    if (byTime) {
      final items = vm.timeline(food: showFood, supplement: showSupplement, water: showWater, workout: showWorkout);
      sections = [
        const SizedBox(height: AppSpacing.sm),
        if (items.isEmpty) emptyLine(l10n.diaryTimelineEmpty),
        for (final it in items)
          switch (it) {
            DiaryFoodItem(:final entry) => foodTile(entry),
            DiaryDoseItem(:final entry) => doseTile(entry),
            DiaryWaterItem(:final entry) => waterTile(entry),
            DiaryWorkoutItem(:final entry) => workoutTile(entry),
          },
      ];
    } else {
      sections = [
        if (showFood) ...[
          if (foods.isEmpty) ...[SectionHeader(l10n.diaryFood), emptyLine(l10n.diaryNoFood)],
          for (final meal in Meal.values)
            if (foodsByMeal[meal]!.isNotEmpty) ...[
              SectionHeader(_mealSectionTitle(l10n, meal)),
              for (final f in foodsByMeal[meal]!) foodTile(f),
            ],
        ],
        if (showSupplement) ...[
          SectionHeader(l10n.diarySupplement),
          if (doses.isEmpty) emptyLine(l10n.diaryNone),
          for (final d in doses) doseTile(d),
        ],
        if (showWater) ...[
          SectionHeader(
            waters.isEmpty ? l10n.diaryWater : l10n.diaryWaterHeader(fmtWaterMl(vm.waterTotalMl), waters.length),
          ),
          if (waters.isEmpty) emptyLine(_filter == _DiaryFilter.water ? l10n.diaryNoWaterDay : l10n.diaryNoWater),
          for (final w in waters) waterTile(w),
        ],
        if (showWorkout) ...[
          SectionHeader(l10n.diaryWorkout),
          if (ws.isEmpty) emptyLine(l10n.diaryNone),
          for (final w in ws) workoutTile(w),
        ],
      ];
    }

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.fabClearance),
      children: [
        filterRow,
        Gutter(
          child: Text(l10n.diaryHint, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ),
        ...sections,
      ],
    );
  }
}
