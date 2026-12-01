/// Chuông cảnh báo hôm nay và bảng tổng hợp (đặc tả today-alerts-bell): mọi chất vượt giới hạn an toàn và mọi lưu ý
/// lịch hôm nay, lấy đúng dữ liệu tab Hôm nay đang dùng và tự cập nhật khi dữ liệu đổi.
library;

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';

/// Nút chuông 48 dp có huy hiệu: đỏ khi có chất vượt, hổ phách khi chỉ có lưu ý.
class TodayAlertsBell extends StatelessWidget {
  final TodayViewModel viewModel;
  const TodayAlertsBell({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final ul = vm.ulFlags.length;
    final notices = vm.unacknowledgedNotices.length;
    final hasUl = ul > 0;
    return Semantics(
      button: true,
      label: l10n.todayAlertsBellSemantics(ul, notices),
      excludeSemantics: true,
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () {
          unawaited(HapticFeedback.selectionClick());
          unawaited(showTodayAlertsSheet(context, vm));
        },
        icon: Badge(
          label: Text('${vm.alertsBadgeCount}'),
          backgroundColor: hasUl ? ww.danger : ww.warningBorder,
          textColor: hasUl ? const Color(0xFFFFFFFF) : ww.onWarningContainer,
          child: const Icon(LucideIcons.bell),
        ),
      ),
    );
  }
}

/// Mở bảng cảnh báo hôm nay; nội dung dựng lại mỗi khi [vm] báo đổi.
Future<void> showTodayAlertsSheet(BuildContext context, TodayViewModel vm) => showAppModalSheet<void>(
  context: context,
  builder: (ctx) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
    child: ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) => _AlertsContent(
        viewModel: vm,
        onOpenNutrient: (id) {
          Navigator.of(ctx).pop();
          unawaited(context.push<void>(AppRoutes.nutrient(id)));
        },
      ),
    ),
  ),
);

class _AlertsContent extends StatelessWidget {
  final TodayViewModel viewModel;
  final ValueChanged<String> onOpenNutrient;
  const _AlertsContent({required this.viewModel, required this.onOpenNutrient});

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final flags = vm.ulFlags;
    final notices = vm.groupedScheduleNotices;
    final grey = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.todayAlertsTitle, style: t.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          // 1. Vượt giới hạn an toàn.
          Row(
            children: [
              Icon(LucideIcons.triangleAlert, size: 18, color: flags.isEmpty ? cs.onSurfaceVariant : ww.danger),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.todayAlertsUlSection(flags.length),
                  style: t.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: flags.isEmpty ? cs.onSurface : ww.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (flags.isEmpty)
            Text(l10n.todayAlertsUlEmpty, style: grey)
          else ...[
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              color: ww.warningContainer,
              borderColor: ww.warningBorder,
              child: Column(
                children: [
                  for (var i = 0; i < flags.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg, color: ww.warningBorder),
                    _UlRow(flag: flags[i], pack: vm.pack, onTap: () => onOpenNutrient(flags[i].nutrientId)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.todayUlFooter, style: grey),
          ],
          const SizedBox(height: AppSpacing.xl),
          // 2. Lưu ý lịch hôm nay (cả lưu ý đã "Đã hiểu").
          Row(
            children: [
              Icon(LucideIcons.info, size: 18, color: cs.onSurfaceVariant),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.todayAlertsNoticeSection(notices.length),
                  style: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (notices.isEmpty)
            Text(l10n.todayAlertsNoticeEmpty, style: grey)
          else
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < notices.length; i++) ...[
                    if (i > 0) Divider(height: AppSpacing.lg, color: ww.outlineSubtle),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(notices[i].messageVi, style: t.bodyMedium),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            l10n.scheduleNoteTimes(notices[i].timesOfDay.map(formatMinutesHhMm).join(' · ')),
                            style: tabularNumberStyle(grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Một chất vượt: tên · lượng (đỏ) / "Giới hạn … · vượt …" / phạm vi nếu khác mọi nguồn; chạm mở Chi tiết chất.
class _UlRow extends StatelessWidget {
  final UlFlag flag;
  final ReferencePack pack;
  final VoidCallback onTap;
  const _UlRow({required this.flag, required this.pack, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final f = flag;
    final def = pack.nutrients[f.nutrientId]!;
    final unit = unitLabel(def.unit);
    final scope = switch (f.scope) {
      UlScope.total => null,
      UlScope.supplement => l10n.todayUlScopeSupplement,
      UlScope.synthetic => l10n.todayUlScopeSynthetic,
    };
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(child: Text(def.nameVi, style: t.titleSmall)),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          l10n.todayUlAmount(fmt(f.amount), unit),
                          style: tabularNumberStyle(
                            t.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: ww.danger),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.todayUlLimitPart(fmt(f.ul), unit),
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          TextSpan(
                            text: l10n.todayUlExcessPart(fmt(f.excess), unit, f.percentOver.round()),
                            style: TextStyle(color: ww.danger, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      style: tabularNumberStyle(t.bodySmall),
                    ),
                    if (scope != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        scope.isEmpty ? scope : scope[0].toUpperCase() + scope.substring(1),
                        style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(LucideIcons.chevronRight, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
