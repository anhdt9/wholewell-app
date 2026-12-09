/// Phản hồi hợp nhất sau khi ghi hoặc sửa món: Bảng cảnh báo hoặc UndoSnack (chỉ một phản hồi).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/food_log_feedback.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../core/nutrient_units.dart';
import '../labels.dart';
import 'common_widgets.dart';
import 'form_dialog.dart';

String _ulScopeText(AppLocalizations l10n, UlScope s) => switch (s) {
  UlScope.total => l10n.ulScopeTotal,
  UlScope.supplement => l10n.ulScopeSupplement,
  UlScope.synthetic => l10n.ulScopeSynthetic,
};

String _sugarOverMeal(AppLocalizations l10n, ReferencePack pack, MealSugarAlert s) =>
    l10n.feedbackSugarOverMeal(l10n.mealInSentence(s.meal), fmt(s.grams), fmt(pack.addedSugarMaxGramsPerMeal));

/// Chữ của câu tóm tắt phản hồi (rà soát 03/12, L6: lớp dữ liệu trả kiểu, chữ lấy từ `app_vi.arb`).
/// Lưu món hỏng ở hộp thoại toàn màn hình: giữ biểu mẫu, hộp thoại "Chưa lưu được" kèm lý do riêng nếu có.
Future<void> showFoodSaveFailed(BuildContext context, FoodLogFeedback? feedback) {
  final l10n = AppLocalizations.of(context);
  final summary = feedback?.summary;
  return showSaveFailedDialog(
    context,
    message: summary == null || summary is SaveFailedSummary ? null : feedbackSummaryText(l10n, summary),
  );
}

String feedbackSummaryText(AppLocalizations l10n, FeedbackSummary s) => switch (s) {
  LoggedSummary(:final name, :final portion, :final outOfStock) => _withStock(
    l10n,
    portion == null ? l10n.feedbackLoggedName(name) : l10n.feedbackLogged(name, portion),
    outOfStock,
  ),
  ScheduledLoggedSummary(:final timeOfDay, :final outOfStock) => _withStock(
    l10n,
    timeOfDay == null ? l10n.feedbackLoggedExtra : l10n.feedbackLoggedScheduled(formatMinutesHhMm(timeOfDay)),
    outOfStock,
  ),
  LinkedLoggedSummary(:final name, :final timeOfDay, :final outOfStock) => _withStock(
    l10n,
    timeOfDay == null
        ? l10n.feedbackLoggedNearExtra(name)
        : l10n.feedbackLoggedLinked(name, formatMinutesHhMm(timeOfDay)),
    outOfStock,
  ),
  ScheduledGroupSummary(:final count, :final outOfStock) => _withStock(
    l10n,
    l10n.feedbackLoggedGroup(count),
    outOfStock,
  ),
  MealRepeatedSummary(:final count, :final meal) => l10n.feedbackMealRepeated(count, l10n.mealInSentence(meal)),
  SavedSummary(:final name, :final portion) => l10n.feedbackSaved(name, portion),
  SaveFailedSummary() => l10n.saveFailedSnack,
  StorageFullSummary() => l10n.feedbackStorageFull,
  CustomFoodUnreadableSummary() => l10n.portionReadFailed,
  TextSummary(:final text) => text,
};

String _withStock(AppLocalizations l10n, String text, bool outOfStock) =>
    outOfStock ? l10n.feedbackOutOfStock(text) : text;

/// Phản hồi sau khi ghi: có chất vượt giới hạn mới thì bảng cảnh báo (K4), không thì thông báo nhỏ (K6) tối đa hai
/// câu, một nút: "Hoàn tác" khi gỡ được, không thì "Sửa" (đặc tả ui-dong-bo, C1).
Future<void> presentFoodFeedback(
  BuildContext context, {
  required FoodLogFeedback feedback,
  required ReferencePack pack,
  VoidCallback? onEdit,
  VoidCallback? onUndo,
  VoidCallback? onAddBox,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  if (feedback.failed) {
    if (messenger != null) AppFeedback.show(messenger, feedbackSummaryText(l10n, feedback.summary));
    return;
  }

  // Theo mvp-overview.md: có cờ vượt mới thì mở bảng cảnh báo (không hiện thông báo nhỏ).
  if (feedback.newUlFlags.isNotEmpty) {
    messenger?.clearSnackBars();
    await showDsBottomSheet<void>(
      context: context,
      builder: (ctx) => _WarningContent(feedback: feedback, pack: pack, onEdit: onEdit, onAddBox: onAddBox),
      actions: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.gotItAction)),
          if (onUndo != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onUndo();
                },
                child: Text(l10n.feedbackUndoLog),
              ),
            ),
          ],
        ],
      ),
    );
    return;
  }

  if (messenger == null) return;
  // Câu cảnh báo trước (các chất vẫn vượt gộp một câu, không thì đường bổ sung), rồi câu đã ghi.
  final units = NutrientUnits.of(context);
  final warnings = <String>[
    if (feedback.stillOverUl case [final only])
      _stillOverLine(l10n, pack, units, only)
    else if (feedback.stillOverUl.isNotEmpty)
      l10n.feedbackStillOverMany(
        [for (final s in feedback.stillOverUl) pack.nutrients[s.nutrientId]?.nameVi ?? s.nutrientId].join(', '),
      ),
    for (final s in feedback.mealsOverSugar) _sugarOverMeal(l10n, pack, s),
  ];
  final text = [?warnings.firstOrNull, feedbackSummaryText(l10n, feedback.summary)].join('\n');
  AppFeedback.show(
    messenger,
    text,
    action: onUndo != null
        ? SnackBarAction(label: l10n.undoAction, onPressed: onUndo)
        : (onEdit != null ? SnackBarAction(label: l10n.editAction, onPressed: onEdit) : null),
  );
}

/// Nội dung bảng cảnh báo sau khi ghi: thẻ cảnh báo từng chất lên đầu, rồi câu đã ghi, đường bổ sung, kho.
class _WarningContent extends StatelessWidget {
  const _WarningContent({required this.feedback, required this.pack, required this.onEdit, required this.onAddBox});

  final FoodLogFeedback feedback;
  final ReferencePack pack;
  final VoidCallback? onEdit;
  final VoidCallback? onAddBox;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final fg = context.wwColors.onWarningContainer;
    final units = NutrientUnits.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in feedback.newUlFlags) ...[
          NoticeCard(
            tone: NoticeTone.warning,
            accentColor: cs.error,
            title: l10n.feedbackUlTitle(
              pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
              f.isSevenDayAverage ? l10n.todayUlAverage(f.dayCount ?? 0) : '',
            ),
            children: [
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.feedbackUlAmounts(
                  units.text(f.nutrientId, f.amount),
                  units.unitOf(pack, f.nutrientId),
                  units.text(f.nutrientId, f.ul),
                  units.text(f.nutrientId, f.excess),
                  f.percentOver.round(),
                ),
                style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(_ulScopeText(l10n, f.scope), style: t.bodySmall?.copyWith(color: fg)),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.scheduleAskDoctor, style: t.bodySmall?.copyWith(color: fg)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(child: Text(feedbackSummaryText(l10n, feedback.summary), style: t.bodyMedium)),
            if (onEdit != null)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onEdit!();
                },
                icon: const Icon(Symbols.edit),
                label: Text(l10n.editAction),
              ),
          ],
        ),
        for (final s in feedback.mealsOverSugar)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(_sugarOverMeal(l10n, pack, s), style: t.bodyMedium),
          ),
        if (feedback.stockShortfall > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Symbols.package_2, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l10n.feedbackStockOut, style: t.bodyMedium)),
                if (onAddBox != null)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      onAddBox!();
                    },
                    icon: const Icon(Symbols.add),
                    label: Text(l10n.boxAdd),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Câu "vẫn vượt giới hạn": lượng theo đơn vị người dùng chọn (vitamin D theo µg hoặc IU).
String _stillOverLine(AppLocalizations l10n, ReferencePack pack, NutrientUnits units, StillOverUl s) {
  final def = pack.nutrients[s.nutrientId];
  final name = def?.nameVi ?? s.nutrientId;
  final amount = s.amount;
  if (def == null || amount == null) return l10n.feedbackStillOver(name);
  return l10n.feedbackStillOverAmount(name, units.text(s.nutrientId, amount), units.unit(def));
}
