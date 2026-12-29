/// Phản hồi hợp nhất sau khi ghi hoặc sửa món: Bảng cảnh báo hoặc UndoSnack (chỉ một phản hồi).
library;

import 'dart:async';

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/food_log_feedback.dart';
import '../../domain/models/journal_entry_ref.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../core/nutrient_units.dart';
import '../labels.dart';
import 'common_widgets.dart';
import 'delete_undo.dart';
import 'form_dialog.dart';
import 'ul_flag_views.dart';

/// Thẻ của bảng sau khi ghi: mỗi chất một thẻ. Có cờ trong ngày thì thẻ theo ngày, kèm cờ trung bình cùng chất khi
/// trung bình tính trên từ 2 ngày (1 ngày thì trùng số, bỏ). Chỉ có cờ trung bình thì thẻ theo cờ đó.
List<({UlFlag flag, UlFlag? average})> feedbackUlCards(List<UlFlag> flags) {
  final daily = {
    for (final f in flags)
      if (!f.isSevenDayAverage) f.nutrientId: f,
  };
  final average = {
    for (final f in flags)
      if (f.isSevenDayAverage) f.nutrientId: f,
  };
  UlFlag? alsoOver(String id) {
    final a = average[id];
    return a != null && (a.dayCount ?? 0) > 1 ? a : null;
  }

  return [
    for (final f in flags)
      if (!f.isSevenDayAverage)
        (flag: f, average: alsoOver(f.nutrientId))
      else if (!daily.containsKey(f.nutrientId))
        (flag: f, average: null),
  ];
}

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
  LoggedSummary(:final name, :final portion, :final stock) => _withStock(
    l10n,
    portion == null ? l10n.feedbackLoggedName(name) : l10n.feedbackLogged(name, portion),
    stock,
  ),
  ScheduledLoggedSummary(:final timeOfDay, :final stock) => _withStock(
    l10n,
    timeOfDay == null ? l10n.feedbackLoggedExtra : l10n.feedbackLoggedScheduled(formatMinutesHhMm(timeOfDay)),
    stock,
  ),
  LinkedLoggedSummary(:final name, :final timeOfDay, :final anytime, :final stock) => _withStock(
    l10n,
    timeOfDay == null
        ? l10n.feedbackLoggedNearExtra(name)
        : l10n.feedbackLoggedLinked(name, anytime ? l10n.doseLinkAnytime : formatMinutesHhMm(timeOfDay)),
    stock,
  ),
  ScheduledGroupSummary(:final count, :final stock) => _withStock(l10n, l10n.feedbackLoggedGroup(count), stock),
  MealRepeatedSummary(:final count, :final meal) => l10n.feedbackMealRepeated(count, l10n.mealInSentence(meal)),
  SavedSummary(:final name, :final portion) => l10n.feedbackSaved(name, portion),
  DoseUpdatedSummary(:final name, :final stock) => _withStock(l10n, l10n.savedNameSnack(name), stock),
  SaveFailedSummary() => l10n.saveFailedSnack,
  StorageFullSummary() => l10n.feedbackStorageFull,
  CustomFoodUnreadableSummary() => l10n.portionReadFailed,
  TextSummary(:final text) => text,
};

String _withStock(AppLocalizations l10n, String text, StockNotice stock) => switch (stock) {
  StockNotice.none => text,
  StockNotice.empty => l10n.feedbackOutOfStock(text),
  StockNotice.noBoxes => l10n.feedbackNoBoxes(text),
};

/// Phản hồi sau khi ghi: có chất vượt giới hạn mới thì bảng cảnh báo (K4), không thì thông báo nhỏ (K6) tối đa hai
/// câu, một nút: "Hoàn tác" khi gỡ được, không thì "Sửa" (đặc tả ui-dong-bo, C1).
Future<void> presentFoodFeedback(
  BuildContext context, {
  required FoodLogFeedback feedback,
  required ReferencePack pack,
  VoidCallback? onEdit,
  UndoAction? onUndo,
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
      header: (ctx) => SheetTitle(AppLocalizations.of(ctx).feedbackUlSheetTitle),
      builder: (ctx) => _WarningContent(feedback: feedback, pack: pack, onEdit: onEdit, onAddBox: onAddBox),
      actions: (ctx) => SheetActions(
        primary: FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.gotItAction)),
        secondary: onUndo == null
            ? null
            : TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (messenger == null) {
                    unawaited(onUndo());
                  } else {
                    undoReporting(messenger, l10n, onUndo)();
                  }
                },
                child: Text(l10n.feedbackUndoLog),
              ),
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
        ? SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, onUndo))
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
    final ds = context.dsColors;
    final units = NutrientUnits.of(context);
    final small = DsButtonStyles.small(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in feedbackUlCards(feedback.newUlFlags)) ...[
          UlFlagCard(
            flag: c.flag,
            pack: pack,
            before: [if (c.flag.isSevenDayAverage) Text(l10n.feedbackUlAverageOnly(c.flag.dayCount ?? 0))],
            after: [
              if (c.average case final a?)
                Text(
                  l10n.feedbackUlAverageAlso(
                    a.dayCount ?? 0,
                    l10n.todayUlAmount(units.text(a.nutrientId, a.amount), units.unitOf(pack, a.nutrientId)),
                  ),
                  style: tabularNumberStyle(t.bodySmall),
                ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.scheduleAskDoctor, style: t.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Dòng trải ngang: lề do bảng đáy chừa.
        ListRow(
          flush: true,
          leading: IconBadge(AppDuotone.check, tone: ds.positive),
          title: feedbackSummaryText(l10n, feedback.summary),
          trailing: onEdit == null
              ? null
              : OutlinedButton(
                  style: small,
                  onPressed: () {
                    Navigator.pop(context);
                    onEdit!();
                  },
                  child: Text(l10n.editAction),
                ),
        ),
        for (final s in feedback.mealsOverSugar)
          ListRow(
            flush: true,
            leading: IconBadge(AppDuotone.warning, tone: ds.warning),
            title: _sugarOverMeal(l10n, pack, s),
          ),
        if (feedback.stockShortfall > 0)
          ListRow(
            flush: true,
            leading: IconBadge(AppDuotone.stock, tone: ds.warning),
            title: feedback.shortfallNoBoxes ? l10n.stockNoBoxes : l10n.feedbackStockOut,
            trailing: onAddBox == null
                ? null
                : OutlinedButton(
                    style: small,
                    onPressed: () {
                      Navigator.pop(context);
                      onAddBox!();
                    },
                    child: Text(l10n.boxAdd),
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
