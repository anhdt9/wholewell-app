import 'dart:async';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/food_log_feedback.dart';
import '../../../domain/models/journal_entry_ref.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/swipe_to_delete.dart';
import '../../core/activity_icon.dart';
import '../../core/push_once.dart';
import '../../food/widgets/edit_food_screen.dart';
import '../../labels.dart';
import '../view_models/diary_view_model.dart';
import '../../../domain/home_recipe_food.dart' show isEstimateFoodRef;

/// Một lần ghi (món, bổ sung, nước, buổi tập): chạm mở màn sửa đúng loại, vuốt sang trái xóa ngay kèm Hoàn tác. Dùng ở
/// Nhật ký ngày và mục "Đã ghi hôm nay" của Hôm nay (đặc tả today-diary-merge).
class DiaryEntryTile extends StatelessWidget {
  const DiaryEntryTile({super.key, required this.item, required this.viewModel, required this.byTime});

  final DiaryItem item;
  final DiaryViewModel viewModel;

  /// Khóa của dòng: theo loại và mã lần ghi, kèm số lần xóa hỏng (dòng hiện lại sau khi xóa hỏng là phần tử mới, không
  /// phải dòng đã vuốt; Flutter không cho phần tử đã vuốt ở lại trong cây).
  static Key keyOf(DiaryItem item, DiaryViewModel vm) {
    final (kind, id) = switch (item) {
      DiaryFoodItem(:final entry) => ('food', entry.id),
      DiaryDoseItem(:final entry) => ('dose', entry.id),
      DiaryWaterItem(:final entry) => ('water', entry.id),
      DiaryWorkoutItem(:final entry) => ('workout', entry.id),
    };
    return ValueKey('$kind-$id-${vm.failedDeletes}');
  }

  /// Danh sách theo giờ: món ghi kèm bữa, nước có dòng phụ "Nước"; theo bữa thì tiêu đề nhóm đã nói.
  final bool byTime;

  Future<void> _editFood(BuildContext context, FoodEntry f) async {
    final editVm = viewModel.createEditFood(f);
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => EditFoodScreen(viewModel: editVm)));
    } finally {
      editVm.dispose();
    }
    if (fb != null && context.mounted) {
      await presentFoodFeedback(context, feedback: fb, pack: viewModel.pack);
    }
  }

  /// Xóa ngay, "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _delete(BuildContext context, JournalEntryRef ref, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    showDeleteResult(messenger, l10n, name, await viewModel.deleteEntry(ref));
  }

  /// Dòng vuốt sang trái để xóa (không hỏi), kèm thao tác trợ năng "Xóa" thay cho vuốt.
  Widget _swipeToDelete(BuildContext context, JournalEntryKind kind, int id, String name, Widget child) =>
      SwipeToDelete(
        dismissKey: ValueKey('${kind.name}-$id-${viewModel.failedDeletes}'),
        onDelete: () => unawaited(_delete(context, (kind: kind, id: id), name)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final ds = context.dsColors;
    return switch (item) {
      DiaryFoodItem(entry: final f) => _swipeToDelete(
        context,
        JournalEntryKind.food,
        f.id,
        f.name,
        EntryTile(
          hideCalories: vm.hideCalories,
          leadingIcon: f.lines.any((l) => l.source == IntakeSource.fortified)
              ? AppDuotone.fortifiedFood
              : AppDuotone.food,
          tone: ds.brand,
          title: f.name,
          subtitle: l10n.foodEntrySubtitle(f, withMeal: byTime),
          timeText: fmtTime24(f.at),
          kcal: f.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0)),
          isEstimate: isEstimateFoodRef(f.foodRef),
          onTap: () => _editFood(context, f),
        ),
      ),
      DiaryDoseItem(entry: final d) => _swipeToDelete(
        context,
        JournalEntryKind.dose,
        d.id,
        d.name ?? l10n.diarySupplement,
        EntryTile(
          hideCalories: vm.hideCalories,
          leadingIcon: AppDuotone.supplement,
          tone: ds.series2,
          title: d.name ?? l10n.diarySupplement,
          subtitle: [
            ?l10n.doseAmount(d.servings, productId: d.productId, product: vm.product(d.productId)),
            l10n.diaryDoseSubtitle(d.lines.length),
          ].join(' · '),
          timeText: fmtTime24(d.at),
          onTap: () => context.pushOnce<void>(AppRoutes.logSupplement, extra: d),
        ),
      ),
      DiaryWaterItem(entry: final w) => _swipeToDelete(
        context,
        JournalEntryKind.water,
        w.id,
        l10n.deletedWaterName(fmtWaterMl(w.ml)),
        EntryTile(
          hideCalories: vm.hideCalories,
          leadingIcon: AppDuotone.water,
          tone: ds.series4,
          title: l10n.diaryWaterMl(fmtWaterMl(w.ml)),
          // Theo bữa, nước có tiêu đề riêng; theo giờ thì dòng phụ nói đây là nước.
          subtitle: byTime ? l10n.diaryWaterSubtitle : null,
          timeText: fmtTime24(w.at),
          onTap: () => context.pushOnce<void>(AppRoutes.logWater, extra: w),
        ),
      ),
      DiaryWorkoutItem(entry: final w) => _swipeToDelete(
        context,
        JournalEntryKind.workout,
        w.id,
        activityLabel(vm.activityName(w.workout.activityCode, customName: w.customName)),
        EntryTile(
          hideCalories: vm.hideCalories,
          leadingIcon: activityIcon(w.workout.activityCode),
          tone: ds.series5,
          title: activityLabel(vm.activityName(w.workout.activityCode, customName: w.customName)),
          subtitle: l10n.diaryWorkoutMinutes(fmt(w.workout.minutes)),
          timeText: fmtTime24(w.startAt),
          kcal: vm.kcalFor(w.workout),
          onTap: () => context.pushOnce<void>(AppRoutes.logWorkout, extra: w),
        ),
      ),
    };
  }
}
