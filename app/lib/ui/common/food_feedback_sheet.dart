/// Phản hồi hợp nhất sau khi ghi hoặc sửa món: Bảng cảnh báo hoặc UndoSnack (chỉ một phản hồi).
library;

import 'package:material_ui/material_ui.dart';
import 'package:health_engine/health_engine.dart';

import '../../l10n/app_localizations.dart';
import 'common_widgets.dart';
import '../../domain/models/food_log_feedback.dart';
import '../labels.dart';
import '../core/date_time_format.dart';
import '../core/nutrient_units.dart';

String _ulScopeText(AppLocalizations l10n, UlScope s) => switch (s) {
  UlScope.total => l10n.ulScopeTotal,
  UlScope.supplement => l10n.ulScopeSupplement,
  UlScope.synthetic => l10n.ulScopeSynthetic,
};

String _sugarOverMeal(AppLocalizations l10n, ReferencePack pack, MealSugarAlert s) =>
    l10n.feedbackSugarOverMeal(l10n.mealInSentence(s.meal), fmt(s.grams), fmt(pack.addedSugarMaxGramsPerMeal));

/// Chữ của câu tóm tắt phản hồi (rà soát 03/12, L6: lớp dữ liệu trả kiểu, chữ lấy từ `app_vi.arb`).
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
  ScheduledGroupSummary(:final count, :final outOfStock) => _withStock(
    l10n,
    l10n.feedbackLoggedGroup(count),
    outOfStock,
  ),
  SavedSummary(:final name, :final portion) => l10n.feedbackSaved(name, portion),
  SaveFailedSummary() => l10n.saveFailedSnack,
  StorageFullSummary() => l10n.feedbackStorageFull,
  CustomFoodUnreadableSummary() => l10n.portionReadFailed,
  TextSummary(:final text) => text,
};

String _withStock(AppLocalizations l10n, String text, bool outOfStock) =>
    outOfStock ? l10n.feedbackOutOfStock(text) : text;

Future<void> presentFoodFeedback(
  BuildContext context, {
  required FoodLogFeedback feedback,
  required ReferencePack pack,
  VoidCallback? onEdit,
  VoidCallback? onUndo,
  VoidCallback? onAddBox,
  bool editBesideUndo = false,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  if (feedback.failed) {
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(feedbackSummaryText(l10n, feedback.summary))));
    return;
  }

  // Theo mvp-overview.md: có cờ vượt mới thì mở Bảng cảnh báo (không hiện thông báo nhỏ).
  if (feedback.newUlFlags.isNotEmpty) {
    messenger?.hideCurrentSnackBar();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final t = Theme.of(ctx).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(feedbackSummaryText(l10n, feedback.summary), style: t.bodyMedium)),
                    if (onEdit != null)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onEdit();
                        },
                        child: Text(l10n.editAction),
                      ),
                  ],
                ),
                for (final s in feedback.mealsOverSugar)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_sugarOverMeal(l10n, pack, s), style: t.bodySmall),
                  ),
                const SizedBox(height: 8),
                for (final f in feedback.newUlFlags) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.feedbackUlTitle(
                            pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
                            f.isSevenDayAverage ? l10n.todayUlAverage(f.dayCount ?? 0) : '',
                          ),
                          style: t.titleSmall?.copyWith(color: cs.onErrorContainer, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.feedbackUlAmounts(
                            NutrientUnits.of(ctx).text(f.nutrientId, f.amount),
                            NutrientUnits.of(ctx).unitOf(pack, f.nutrientId),
                            NutrientUnits.of(ctx).text(f.nutrientId, f.ul),
                            NutrientUnits.of(ctx).text(f.nutrientId, f.excess),
                            f.percentOver.round(),
                          ),
                          style: t.bodyMedium?.copyWith(color: cs.onErrorContainer),
                        ),
                        const SizedBox(height: 4),
                        Text(_ulScopeText(l10n, f.scope), style: t.bodySmall?.copyWith(color: cs.onErrorContainer)),
                        const SizedBox(height: 4),
                        Text(l10n.scheduleAskDoctor, style: t.bodySmall?.copyWith(color: cs.onErrorContainer)),
                      ],
                    ),
                  ),
                ],
                if (feedback.stockShortfall > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.package, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l10n.feedbackStockOut)),
                        if (onAddBox != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              onAddBox();
                            },
                            child: Text(l10n.boxAdd),
                          ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.gotItAction)),
                    ),
                  ],
                ),
                if (onUndo != null)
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
            ),
          ),
        );
      },
    );
    return;
  }

  // Không có cờ mới: tối đa 3 dòng gộp trong UndoSnack (3 giây).
  final units = NutrientUnits.of(context);
  final lines = <String>[
    for (final s in feedback.stillOverUl) _stillOverLine(l10n, pack, units, s),
    for (final s in feedback.mealsOverSugar) _sugarOverMeal(l10n, pack, s),
    feedbackSummaryText(l10n, feedback.summary),
  ];
  final shown = lines.take(3).join('\n');

  // [editBesideUndo] (ghi nhanh lần uống, đặc tả supplement-quick-log): thông báo nhỏ chỉ có một nút, nên "Sửa" nằm
  // trong nội dung, cạnh "Hoàn tác".
  final edit = editBesideUndo && onUndo != null ? onEdit : null;
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(
    SnackBar(
      // Tự đóng sau 3 giây, trừ khi trình đọc màn hình đang bật (chủ dự án quyết 03/12/2026).
      duration: actionSnackDuration,
      persist: onUndo == null && onEdit == null ? null : actionSnackPersist(context),
      content: edit == null
          ? Text(shown)
          : Row(
              children: [
                Expanded(child: Text(shown)),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor:
                        Theme.of(context).snackBarTheme.actionTextColor ?? Theme.of(context).colorScheme.inversePrimary,
                  ),
                  onPressed: () {
                    messenger.hideCurrentSnackBar();
                    edit();
                  },
                  child: Text(l10n.editAction),
                ),
              ],
            ),
      action: onUndo != null
          ? SnackBarAction(label: l10n.undoAction, onPressed: onUndo)
          : (onEdit != null ? SnackBarAction(label: l10n.editAction, onPressed: onEdit) : null),
    ),
  );
}

/// Câu "vẫn vượt giới hạn": lượng theo đơn vị người dùng chọn (vitamin D theo µg hoặc IU).
String _stillOverLine(AppLocalizations l10n, ReferencePack pack, NutrientUnits units, StillOverUl s) {
  final def = pack.nutrients[s.nutrientId];
  final name = def?.nameVi ?? s.nutrientId;
  final amount = s.amount;
  if (def == null || amount == null) return l10n.feedbackStillOver(name);
  return l10n.feedbackStillOverAmount(name, units.text(s.nutrientId, amount), units.unit(def));
}
