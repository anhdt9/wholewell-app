/// Chuông cảnh báo hôm nay và bảng tổng hợp (đặc tả today-alerts-bell): mọi chất vượt giới hạn an toàn và mọi lưu ý
/// lịch hôm nay, lấy đúng dữ liệu tab Hôm nay đang dùng và tự cập nhật khi dữ liệu đổi. Đợt cải thiện 1 (đặc tả
/// alerts-improve-1): dòng nguồn mỗi chất, câu khuyên theo nguồn, tên sản phẩm trong lưu ý; chuông hiện cả khi đã đọc
/// hết, huy hiệu chỉ đếm mục chưa đọc.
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
import '../../core/nutrient_units.dart';
import '../view_models/today_view_model.dart';
import 'ul_source_text.dart';

/// Nút chuông 48 dp có huy hiệu: đỏ khi còn chất vượt chưa đọc, hổ phách khi chỉ còn lưu ý chưa hiểu; đọc hết thì
/// không huy hiệu.
class TodayAlertsBell extends StatelessWidget {
  final TodayViewModel viewModel;
  const TodayAlertsBell({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final ul = vm.unseenUlFlags.length;
    final notices = vm.unacknowledgedNotices.length;
    final hasUl = ul > 0;
    final count = vm.alertsBadgeCount;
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
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: hasUl ? ww.danger : ww.warningBorder,
          textColor: hasUl ? const Color(0xFFFFFFFF) : ww.onWarningContainer,
          child: const Icon(LucideIcons.bell),
        ),
      ),
    );
  }
}

/// Mở bảng cảnh báo hôm nay; nội dung dựng lại mỗi khi [vm] báo đổi. Chạm một chất: ghi đã đọc rồi mở Chi tiết chất.
Future<void> showTodayAlertsSheet(BuildContext context, TodayViewModel vm) => showAppModalSheet<void>(
  context: context,
  builder: (ctx) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
    child: ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hàng tiêu đề đứng yên khi cuộn (đặc tả alerts-mark-all-read).
          _AlertsHeader(viewModel: vm),
          Flexible(
            child: _AlertsContent(
              viewModel: vm,
              onOpenNutrient: (id) {
                Navigator.of(ctx).pop();
                unawaited(vm.markUlSeen(id));
                unawaited(context.push<void>(AppRoutes.nutrient(id)));
              },
            ),
          ),
        ],
      ),
    ),
  ),
);

/// Chi tiết một lưu ý lịch: "{sp1} + {sp2} lúc {giờ}; …" (đặc tả alerts-improve-1, mục C).
String scheduleNoticeDetailText(AppLocalizations l10n, TodayViewModel vm, GroupedScheduleNotice notice) {
  final parts = vm.noticeDetail(notice);
  if (parts.isEmpty) return notice.timesOfDay.map(formatMinutesHhMm).join(' · ');
  return [
    for (final o in parts)
      l10n.scheduleNoticeOccurrence(
        [for (final n in o.names) n ?? l10n.scheduleNoticeDeletedProduct].join(' + '),
        formatMinutesHhMm(o.timeOfDay),
      ),
  ].join('; ');
}

/// Tiêu đề bảng và nút "Đánh dấu đã đọc" (chỉ khi còn mục chưa đọc). Cỡ chữ lớn thì nút xuống dòng, căn phải.
class _AlertsHeader extends StatefulWidget {
  final TodayViewModel viewModel;
  const _AlertsHeader({required this.viewModel});

  @override
  State<_AlertsHeader> createState() => _AlertsHeaderState();
}

class _AlertsHeaderState extends State<_AlertsHeader> {
  bool _busy = false;

  /// Nút đã hiện trong lần mở bảng này: ẩn nút thì vẫn giữ chỗ, để bảng không co lại (nháy) khi bấm.
  bool _buttonShown = false;

  Future<void> _markAll() async {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _busy = true);
    try {
      await widget.viewModel.markAllAlertsRead();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final title = Text(l10n.todayAlertsTitle, style: t.titleMedium);
    final showButton = widget.viewModel.alertsBadgeCount > 0;
    if (showButton) _buttonShown = true;
    final visibleButton = Semantics(
      button: true,
      label: l10n.todayAlertsMarkAllReadSemantics,
      excludeSemantics: true,
      child: TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: _busy ? null : _markAll,
        child: Text(l10n.todayAlertsMarkAllRead, textAlign: TextAlign.end),
      ),
    );
    final button = Visibility(
      visible: showButton,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: visibleButton,
    );
    // Chữ phóng to từ 1,5 lần: hàng không đủ chỗ cho cả tiêu đề và nút, nên nút xuống dòng dưới tiêu đề.
    final stacked = MediaQuery.textScalerOf(context).scale(16) >= 24;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.sm, AppSpacing.sm),
      child: !_buttonShown
          // Cao bằng hàng có nút (48 dp), để tiêu đề cùng chỗ dù có nút hay không.
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(alignment: AlignmentDirectional.centerStart, child: title),
            )
          : stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                Align(alignment: AlignmentDirectional.centerEnd, child: button),
              ],
            )
          : Row(
              children: [
                Expanded(child: title),
                button,
              ],
            ),
    );
  }
}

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
    // Câu khuyên chung về liều bổ sung chỉ khi có ít nhất một chất có phần từ bổ sung (mục A).
    final anySupplement = flags.any((f) => !ulFromFoodOnly(vm.ulSourceSplit(f)));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: AppSpacing.sm),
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
                    _UlRow(
                      flag: flags[i],
                      split: vm.ulSourceSplit(flags[i]),
                      pack: vm.pack,
                      onTap: () => onOpenNutrient(flags[i].nutrientId),
                    ),
                  ],
                ],
              ),
            ),
            if (anySupplement) ...[const SizedBox(height: AppSpacing.sm), Text(l10n.todayUlFooter, style: grey)],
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
                          Text(scheduleNoticeDetailText(l10n, vm, notices[i]), style: tabularNumberStyle(grey)),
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
  final UlSourceSplit? split;
  final ReferencePack pack;
  final VoidCallback onTap;
  const _UlRow({required this.flag, required this.split, required this.pack, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final f = flag;
    final def = pack.nutrients[f.nutrientId]!;
    final nu = NutrientUnits.of(context);
    final unit = nu.unit(def);
    String n(double v) => nu.text(def.id, v);
    final scope = switch (f.scope) {
      UlScope.total => null,
      UlScope.supplement => l10n.todayUlScopeSupplement,
      UlScope.synthetic => l10n.todayUlScopeSynthetic,
    };
    final source = ulSourceLine(l10n, split, unit, format: n);
    final grey = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);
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
                          l10n.todayUlAmount(n(f.amount), unit),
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
                            text: l10n.todayUlLimitPart(n(f.ul), unit),
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          TextSpan(
                            text: l10n.todayUlExcessPart(n(f.excess), unit, f.percentOver.round()),
                            style: TextStyle(color: ww.danger, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      style: tabularNumberStyle(t.bodySmall),
                    ),
                    if (scope != null) ...[
                      const SizedBox(height: 2),
                      Text(scope.isEmpty ? scope : scope[0].toUpperCase() + scope.substring(1), style: grey),
                    ],
                    if (source != null) ...[const SizedBox(height: 2), Text(source, style: tabularNumberStyle(grey))],
                    if (ulFromFoodOnly(split)) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(l10n.todayUlFoodAdvice, style: grey),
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
