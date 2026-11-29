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
        final choice = await showDialog<ExpiredBoxChoice>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.doseExpiredTitle),
            content: Text(l10n.doseExpiredBody),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip), child: Text(l10n.doseExpiredSkip)),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct),
                child: Text(l10n.doseExpiredDeduct),
              ),
            ],
          ),
        );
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
          onUndo: doseId == null ? null : () => unawaited(actions.undo.execute(doseId)),
          onAddBox: product == null || router == null
              ? null
              : () => unawaited(router.push<void>(AppRoutes.productBoxes(product.id))),
        );
        return;
    }
  }
}
