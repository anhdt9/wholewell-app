import 'dart:async';

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/diary_view_model.dart';
import 'diary_entry_tile.dart';
import '../../core/system_bar_padding.dart';

enum _DiaryFilter { all, food, supplement, water, workout }

/// Thân màn Nhật ký ngày (màn con mở từ Hôm nay): món, bổ sung, nước, buổi tập của ngày đang xem; chạm để sửa, vuốt để
/// xóa.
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

  static String _mealSectionTitle(AppLocalizations l10n, Meal m) => switch (m) {
    Meal.breakfast => l10n.mealBreakfast,
    Meal.lunch => l10n.mealLunch,
    Meal.dinner => l10n.mealDinner,
    Meal.snack => l10n.mealSnack,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  /// Nội dung đã dựng gần nhất: giữ tới khi ngày mới tải xong, không hiện ngày trống (rà soát 03/12, L4).
  Widget? _lastBody;

  Widget _build(BuildContext context) {
    if (_vm.loadFailed) {
      final l10n = AppLocalizations.of(context);
      return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: _vm.retryLoad);
    }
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
    final ds = context.dsColors;
    final byTime = vm.sortByTime;

    // Từng dòng, dùng chung cho "Theo bữa", "Theo giờ" và mục "Đã ghi hôm nay" của Hôm nay: chạm sửa, vuốt xóa.
    Widget tile(DiaryItem it) =>
        DiaryEntryTile(key: DiaryEntryTile.keyOf(it, vm), item: it, viewModel: vm, byTime: byTime);
    Widget foodTile(FoodEntry f) => tile(DiaryFoodItem(f));
    Widget doseTile(DoseEntry d) => tile(DiaryDoseItem(d));
    Widget waterTile(WaterRecord w) => tile(DiaryWaterItem(w));
    Widget workoutTile(WorkoutRecord w) => tile(DiaryWorkoutItem(w));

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
                    child: PillChip(
                      label: label,
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        // Nút bật/tắt hai trạng thái, chạm là đổi; không menu (chủ dự án góp ý 01/12/2026).
        IconButton(
          tooltip: byTime ? l10n.diarySortTimeOn : l10n.diarySortTimeOff,
          isSelected: byTime,
          style: IconButton.styleFrom(
            backgroundColor: byTime ? ds.selected : ds.track,
            foregroundColor: byTime ? ds.brand.text : ds.textSecondary,
          ),
          icon: const Icon(Symbols.swap_vert),
          onPressed: () => unawaited(vm.setSortByTime(!byTime)),
        ),
        const SizedBox(width: AppSpacing.lg),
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

    // Nhóm chưa có gì: một câu dưới tiêu đề, thẳng chữ tiêu đề.
    Widget emptyLine(String text) => Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg + AppSpacing.md, end: AppSpacing.lg),
      child: Text(text, style: t.bodyMedium?.copyWith(color: ds.textSecondary)),
    );

    /// Một nhóm: tiêu đề rồi các lần ghi trong một thẻ, hoặc câu [empty] khi chưa có.
    List<Widget> section(String title, List<Widget> rows, {String? empty}) => [
      SectionHeader.aboveCard(title),
      if (rows.isEmpty) emptyLine(empty!) else ...GroupCardSlice.of(rows),
    ];

    final List<Widget> sections;
    if (byTime) {
      final items = vm.timeline(food: showFood, supplement: showSupplement, water: showWater, workout: showWorkout);
      sections = [
        const SizedBox(height: AppSpacing.md),
        if (items.isEmpty) emptyLine(l10n.diaryTimelineEmpty),
        ...GroupCardSlice.of([for (final it in items) tile(it)]),
      ];
    } else {
      sections = [
        if (showFood) ...[
          if (foods.isEmpty) ...section(l10n.diaryFood, const [], empty: l10n.diaryNoFood),
          for (final meal in Meal.values)
            if (foodsByMeal[meal]!.isNotEmpty)
              ...section(_mealSectionTitle(l10n, meal), [for (final f in foodsByMeal[meal]!) foodTile(f)]),
        ],
        if (showSupplement)
          ...section(l10n.diarySupplement, [for (final d in doses) doseTile(d)], empty: l10n.diaryNone),
        if (showWater)
          ...section(
            waters.isEmpty ? l10n.diaryWater : l10n.diaryWaterHeader(fmtWaterMl(vm.waterTotalMl), waters.length),
            [for (final w in waters) waterTile(w)],
            empty: _filter == _DiaryFilter.water ? l10n.diaryNoWaterDay : l10n.diaryNoWater,
          ),
        if (showWorkout) ...section(l10n.diaryWorkout, [for (final w in ws) workoutTile(w)], empty: l10n.diaryNone),
      ];
    }

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.fabClearance).withSystemBottom(context),
      children: [
        filterRow,
        Gutter(
          top: AppSpacing.sm,
          child: Text(l10n.diaryHint, style: t.bodySmall?.copyWith(color: ds.textSecondary)),
        ),
        ...sections,
      ],
    );
  }
}
