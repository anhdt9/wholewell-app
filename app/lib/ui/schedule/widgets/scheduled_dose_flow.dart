/// Ghi một lần uống theo lịch từ giao diện: hỏi trừ hộp hết hạn khi cần, rồi hiện phản hồi (Bảng cảnh báo hoặc
/// thông báo nhỏ có Hoàn tác, Thêm hộp).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../../routing/app_router.dart';
import '../view_models/scheduled_dose_actions.dart';

/// [onNewUlFlags]: gọi trước khi hiện phản hồi khi lần ghi làm vượt giới hạn an toàn (lần ghi từ thông báo).
Future<void> logScheduledDose(
  BuildContext context, {
  required ScheduledDoseActions actions,
  required ReferencePack pack,
  required Schedule schedule,
  required String scheduleDay,
  required DateTime at,
  required Product? product,
  bool asExtra = false,
  Future<void> Function()? onNewUlFlags,
}) async {
  var expired = ExpiredBoxChoice.ask;
  while (true) {
    await actions.take.execute((schedule: schedule, day: scheduleDay, at: at, asExtra: asExtra, expiredBoxes: expired));
    final result = actions.take.result;
    if (result == null || !context.mounted) return; // đang ghi lần khác (bấm hai lần) hoặc màn đã đóng
    actions.take.clearResult();
    final l10n = AppLocalizations.of(context);
    final DoseLogOutcome? outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
    }
    switch (outcome) {
      case null:
        return;
      case DoseNeedsExpiredChoice():
        final choice = await _askExpired(context, l10n);
        if (choice == null || !context.mounted) return;
        expired = choice;
      case DoseLogged(:final feedback):
        unawaited(HapticFeedback.lightImpact());
        if (onNewUlFlags != null && feedback.newUlFlags.isNotEmpty) await onNewUlFlags();
        if (!context.mounted) return;
        final doseId = feedback.savedDoseId;
        final router = GoRouter.maybeOf(context);
        await presentFoodFeedback(
          context,
          feedback: feedback,
          pack: pack,
          onUndo: doseId == null ? null : actions.undoFor(doseId),
          onAddBox: product == null || router == null
              ? null
              : () => unawaited(router.push<void>(AppRoutes.productBoxes(product.id))),
        );
        return;
    }
  }
}

/// Chỉ còn hộp hết hạn: trừ vào hộp hết hạn hay chỉ ghi lần uống; null khi đóng hộp thoại (không ghi).
Future<ExpiredBoxChoice?> _askExpired(BuildContext context, AppLocalizations l10n) => showDialog<ExpiredBoxChoice>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(l10n.doseExpiredTitle),
    content: Text(l10n.doseExpiredBody),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip), child: Text(l10n.doseExpiredSkip)),
      FilledButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct), child: Text(l10n.doseExpiredDeduct)),
    ],
  ),
);

/// Ghi cả khung giờ ("Đã uống cả N", "Ghi đã chọn (N)") cùng giờ [at] trong một giao dịch: hỏi hộp hết hạn một lần,
/// một phản hồi chung, Hoàn tác gỡ cả nhóm (đặc tả audit-ux-2026-12, mục A). Một lịch thì như [logScheduledDose].
Future<void> logScheduledDoses(
  BuildContext context, {
  required ScheduledDoseActions actions,
  required ReferencePack pack,
  required List<({Schedule schedule, String day, Product? product})> items,
  required DateTime at,
  Future<void> Function()? onNewUlFlags,
}) async {
  if (items.isEmpty) return;
  if (items.length == 1) {
    final it = items.single;
    return logScheduledDose(
      context,
      actions: actions,
      pack: pack,
      schedule: it.schedule,
      scheduleDay: it.day,
      at: at,
      product: it.product,
      onNewUlFlags: onNewUlFlags,
    );
  }
  final group = [for (final it in items) (schedule: it.schedule, day: it.day)];
  var expired = ExpiredBoxChoice.ask;
  while (true) {
    await actions.takeGroup.execute((items: group, at: at, expiredBoxes: expired));
    final result = actions.takeGroup.result;
    if (result == null || !context.mounted) return; // đang ghi (bấm hai lần) hoặc màn đã đóng
    actions.takeGroup.clearResult();
    final l10n = AppLocalizations.of(context);
    final DoseLogOutcome? outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
    }
    switch (outcome) {
      case null:
        return;
      case DoseNeedsExpiredChoice():
        final choice = await _askExpired(context, l10n);
        if (choice == null || !context.mounted) return;
        expired = choice;
      case DoseLogged(:final feedback):
        if (!feedback.failed) unawaited(HapticFeedback.lightImpact());
        if (onNewUlFlags != null && feedback.newUlFlags.isNotEmpty) await onNewUlFlags();
        if (!context.mounted) return;
        final ids = feedback.savedDoseIds;
        final shortProduct = feedback.shortfallProductId;
        final router = GoRouter.maybeOf(context);
        await presentFoodFeedback(
          context,
          feedback: feedback,
          pack: pack,
          onUndo: ids.isEmpty ? null : actions.undoGroup(ids),
          onAddBox: shortProduct == null || router == null
              ? null
              : () => unawaited(router.push<void>(AppRoutes.productBoxes(shortProduct))),
        );
        return;
    }
  }
}
