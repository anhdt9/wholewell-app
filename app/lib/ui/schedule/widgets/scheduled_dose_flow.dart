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
import '../../core/expired_box_dialog.dart';
import '../../../routing/app_router.dart';
import '../view_models/scheduled_dose_actions.dart';
import '../../../domain/schedule_phase.dart';

/// Nơi hiện phản hồi sau khi ghi: ngữ cảnh của Navigator, còn nguyên khi nút vừa bấm đã rời cây. Nút "Đã uống cả N"
/// bỏ đi ngay khi không còn lần chờ, dòng và mục ngày ở Chưa đánh dấu bỏ đi khi đã ghi, nên nút có thể mất trước khi
/// lưu xong. Repository đã ghi chất mới vượt là đã đọc, nên bảng cảnh báo phải hiện được (kiểm toán S24 22/12/2026,
/// mục 1). Đã rời màn thì phản hồi hiện ở màn đang mở; Hoàn tác chỉ gọi repository nên vẫn dùng được.
BuildContext _feedbackHost(BuildContext context) => Navigator.of(context).context;

Future<void> logScheduledDose(
  BuildContext context, {
  required ScheduledDoseActions actions,
  required ReferencePack pack,
  required Schedule schedule,
  required String scheduleDay,
  required DateTime at,
  required Product? product,
  bool asExtra = false,
}) async {
  final host = _feedbackHost(context);
  final router = GoRouter.maybeOf(context);
  var expired = ExpiredBoxChoice.ask;
  while (true) {
    await actions.take.execute((schedule: schedule, day: scheduleDay, at: at, asExtra: asExtra, expiredBoxes: expired));
    final result = actions.take.result;
    if (result == null || !host.mounted) return; // đang ghi lần khác (bấm hai lần) hoặc app đã đóng
    actions.take.clearResult();
    final l10n = AppLocalizations.of(host);
    final DoseLogOutcome? outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(host, l10n.saveFailedSnack);
        return;
    }
    switch (outcome) {
      case null:
        return;
      case DoseNeedsExpiredChoice():
        // Chưa ghi gì: nút đã rời cây (lần này vừa được ghi ở nơi khác, màn đã đóng) thì thôi, không hỏi nữa.
        if (!context.mounted) return;
        final choice = await askExpiredBox(context);
        if (choice == null || !context.mounted) return;
        expired = choice;
      case DoseLogged(:final feedback):
        if (!feedback.failed) unawaited(HapticFeedback.lightImpact());
        final doseId = feedback.savedDoseId;
        await presentFoodFeedback(
          host,
          feedback: feedback,
          pack: pack,
          onUndo: doseId == null ? null : actions.undoFor(doseId),
          onAddBox: product == null || router == null
              ? null
              : () => unawaited(router.push<void>(AppRoutes.productBoxAdd(product.id))),
        );
        return;
    }
  }
}

/// Ghi cả khung giờ ("Đã uống cả N", "Ghi đã chọn (N)") cùng giờ [at] trong một giao dịch: hỏi hộp hết hạn một lần,
/// một phản hồi chung, Hoàn tác gỡ cả nhóm (đặc tả audit-ux-2026-12, mục A). Một lịch thì như [logScheduledDose].
/// [atScheduleTime]: mỗi lần ghi đúng giờ lịch của nó (đánh dấu bù cả một ngày); [at] khi đó chỉ chọn ngày để so báo cáo.
Future<void> logScheduledDoses(
  BuildContext context, {
  required ScheduledDoseActions actions,
  required ReferencePack pack,
  required List<({Schedule schedule, String day, Product? product})> items,
  required DateTime at,
  bool atScheduleTime = false,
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
      at: atScheduleTime ? scheduledAt(it.day, it.schedule.timeOfDay) : at,
      product: it.product,
    );
  }
  final group = [for (final it in items) (schedule: it.schedule, day: it.day)];
  final host = _feedbackHost(context);
  final router = GoRouter.maybeOf(context);
  var expired = ExpiredBoxChoice.ask;
  while (true) {
    await actions.takeGroup.execute((items: group, at: at, expiredBoxes: expired, atScheduleTime: atScheduleTime));
    final result = actions.takeGroup.result;
    if (result == null || !host.mounted) return; // đang ghi (bấm hai lần) hoặc app đã đóng
    actions.takeGroup.clearResult();
    final l10n = AppLocalizations.of(host);
    final DoseLogOutcome? outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(host, l10n.saveFailedSnack);
        return;
    }
    switch (outcome) {
      case null:
        return;
      case DoseNeedsExpiredChoice():
        // Chưa ghi gì: nút đã rời cây (nhóm vừa đổi, màn đã đóng) thì thôi, không hỏi nữa.
        if (!context.mounted) return;
        final choice = await askExpiredBox(context);
        if (choice == null || !context.mounted) return;
        expired = choice;
      case DoseLogged(:final feedback):
        if (!feedback.failed) unawaited(HapticFeedback.lightImpact());
        final ids = feedback.savedDoseIds;
        final shortProduct = feedback.shortfallProductId;
        await presentFoodFeedback(
          host,
          feedback: feedback,
          pack: pack,
          onUndo: ids.isEmpty ? null : actions.undoGroup(ids),
          onAddBox: shortProduct == null || router == null
              ? null
              : () => unawaited(router.push<void>(AppRoutes.productBoxAdd(shortProduct))),
        );
        return;
    }
  }
}
