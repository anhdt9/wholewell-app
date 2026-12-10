/// Chuông cảnh báo hôm nay và bảng tổng hợp (đặc tả today-alerts-bell): mọi chất vượt giới hạn an toàn và mọi lưu ý
/// lịch hôm nay, lấy đúng dữ liệu tab Hôm nay đang dùng và tự cập nhật khi dữ liệu đổi. Đợt cải thiện 1 (đặc tả
/// alerts-improve-1): dòng nguồn mỗi chất, câu khuyên theo nguồn, tên sản phẩm trong lưu ý; chuông hiện cả khi đã đọc
/// hết, huy hiệu chỉ đếm mục chưa đọc.
library;

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../core/text_measure.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'ul_source_text.dart';
import '../../core/push_once.dart';

/// Nút chuông có huy hiệu: đỏ khi còn chất vượt chưa đọc, hổ phách khi chỉ còn lưu ý chưa hiểu; đọc hết thì
/// không huy hiệu. Nhãn trợ năng nói mọi chất vượt, lưu ý đang có và số mục chưa đọc.
class TodayAlertsBell extends StatelessWidget {
  final TodayViewModel viewModel;
  const TodayAlertsBell({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);
    final hasUl = vm.unseenUlFlags.isNotEmpty;
    final count = vm.alertsBadgeCount;
    return Semantics(
      button: true,
      label: l10n.todayAlertsBellSemantics(vm.ulFlags.length, vm.groupedScheduleNotices.length, count),
      excludeSemantics: true,
      child: IconButton(
        iconSize: AppSize.barIcon,
        onPressed: () {
          unawaited(HapticFeedback.selectionClick());
          unawaited(showTodayAlertsSheet(context, vm));
        },
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: hasUl ? ww.scheme.error : ww.warning,
          textColor: hasUl ? ww.scheme.onError : ww.onWarning,
          child: const Icon(AppIcons.reminder),
        ),
      ),
    );
  }
}

/// Mở bảng cảnh báo hôm nay (K4): tiêu đề và "Đánh dấu đã đọc" đứng yên, nội dung dựng lại mỗi khi [vm] báo đổi.
/// Chạm một chất: ghi đã đọc rồi mở Chi tiết chất.
Future<void> showTodayAlertsSheet(BuildContext context, TodayViewModel vm) => showDsBottomSheet<void>(
  context: context,
  // Tiêu đề nhóm, thẻ tự có lề màn.
  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
  header: (ctx) => ListenableBuilder(
    listenable: vm,
    builder: (ctx, _) => _AlertsHeader(viewModel: vm),
  ),
  builder: (ctx) => ListenableBuilder(
    listenable: vm,
    builder: (ctx, _) => _AlertsContent(
      viewModel: vm,
      onOpenNutrient: (id) {
        Navigator.of(ctx).pop();
        unawaited(vm.markUlSeen(id));
        unawaited(context.pushOnce<void>(AppRoutes.nutrient(id)));
      },
    ),
  ),
);

/// Tiêu đề bảng và nút "Đánh dấu đã đọc" (chỉ khi còn mục chưa đọc). Không đủ chỗ trên một hàng (chữ lớn, màn hẹp) thì
/// nút xuống dưới tiêu đề, căn phải.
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
    final title = Semantics(header: true, child: Text(l10n.todayAlertsTitle, style: t.titleMedium));
    final showButton = widget.viewModel.alertsBadgeCount > 0;
    if (showButton) _buttonShown = true;
    final visibleButton = Semantics(
      button: true,
      label: l10n.todayAlertsMarkAllReadSemantics,
      excludeSemantics: true,
      child: TextButton.icon(
        onPressed: _busy ? null : _markAll,
        icon: const Icon(AppIcons.checkAll),
        label: Text(l10n.todayAlertsMarkAllRead, textAlign: TextAlign.end),
      ),
    );
    final button = Visibility(
      visible: showButton,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: visibleButton,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.sm, AppSpacing.sm),
      child: !_buttonShown
          // Cao bằng hàng có nút, để tiêu đề cùng chỗ dù có nút hay không.
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSize.textButton),
              child: Align(alignment: AlignmentDirectional.centerStart, child: title),
            )
          : LayoutBuilder(
              builder: (context, box) => _fitsOneRow(context, box.maxWidth)
                  ? Row(
                      children: [
                        Expanded(child: title),
                        button,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title,
                        Align(alignment: AlignmentDirectional.centerEnd, child: button),
                      ],
                    ),
            ),
    );
  }

  /// Tiêu đề và nút chữ có biểu tượng (lề trong 12 và 16, biểu tượng 18, cách 8) cùng nằm trọn một hàng rộng [width].
  static bool _fitsOneRow(BuildContext context, double width) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text, TextStyle? style) =>
        measureTextWidth(text, style, scaler: scaler, direction: direction);
    const buttonChrome = AppSpacing.md + 18 + AppSpacing.sm + AppSpacing.lg;
    return measure(l10n.todayAlertsTitle, t.titleMedium) +
            measure(l10n.todayAlertsMarkAllRead, t.labelLarge) +
            buttonChrome <=
        width;
  }
}

class _AlertsContent extends StatelessWidget {
  final TodayViewModel viewModel;
  final ValueChanged<String> onOpenNutrient;
  const _AlertsContent({required this.viewModel, required this.onOpenNutrient});

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final l10n = AppLocalizations.of(context);
    final flags = vm.ulFlags;
    final notices = vm.groupedScheduleNotices;
    // Câu khuyên chung về liều bổ sung chỉ khi có ít nhất một chất có phần từ bổ sung (mục A).
    final anySupplement = flags.any((f) => !ulFromFoodOnly(vm.ulSourceSplit(f)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Vượt giới hạn an toàn.
        SectionHeader.aboveCard(l10n.todayAlertsUlSection(flags.length), top: AppSpacing.sm),
        if (flags.isEmpty) SectionNote(l10n.todayAlertsUlEmpty),
        for (final (i, f) in flags.indexed)
          Gutter(
            top: i == 0 ? 0 : AppSpacing.sm,
            child: _UlCard(
              flag: f,
              split: vm.ulSourceSplit(f),
              pack: vm.pack,
              onTap: () => onOpenNutrient(f.nutrientId),
            ),
          ),
        if (anySupplement) ...[const SizedBox(height: AppSpacing.sm), SectionNote(l10n.todayUlFooter)],
        // Đường bổ sung quá giới hạn mỗi bữa (chủ dự án chọn 08/12/2026): xem lại khi đã ẩn thẻ ở Hôm nay.
        if (vm.report case final r? when vm.sugarOverLimit) ...[
          SectionHeader.aboveCard(l10n.todayAlertsSugarSection),
          Gutter(
            child: NoticeCard(
              tone: NoticeTone.warning,
              message: l10n.todaySugarMealsOver(
                fmt(vm.pack.addedSugarMaxGramsPerMeal),
                [
                  for (final a in r.sugar.mealsOverLimit)
                    l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams)),
                ].join(', '),
              ),
            ),
          ),
        ],
        // 2. Lưu ý lịch hôm nay (cả lưu ý đã "Đã hiểu"); không có thì ẩn cả mục (rà soát UX 04/12/2026, mục 25).
        if (notices.isNotEmpty) ...[
          SectionHeader.aboveCard(l10n.todayAlertsNoticeSection(notices.length)),
          for (final (i, n) in notices.indexed)
            Gutter(
              top: i == 0 ? 0 : AppSpacing.sm,
              child: ScheduleRuleNote(
                message: n.messageVi,
                detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(n), n.timesOfDay),
              ),
            ),
        ],
      ],
    );
  }
}

/// Một chất vượt: thẻ lưu ý mức nguy hiểm. Tên, lượng đã nạp và mũi tên › ở hàng đầu; dưới là phần vượt (đỏ), giới hạn,
/// phạm vi nếu khác mọi nguồn, nguồn của lượng, câu về món ăn khi lượng vượt chỉ từ món ăn. Chạm mở Chi tiết chất.
class _UlCard extends StatelessWidget {
  final UlFlag flag;
  final UlSourceSplit? split;
  final ReferencePack pack;
  final VoidCallback onTap;
  const _UlCard({required this.flag, required this.split, required this.pack, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final red = context.dsColors.danger.text;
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
    final detail = tabularNumberStyle(t.bodySmall);
    return NoticeCard(
      tone: NoticeTone.error,
      icon: AppDuotone.warning,
      title: def.nameVi,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.todayUlAmount(n(f.amount), unit), style: tabularNumberStyle(t.titleSmall?.copyWith(color: red))),
          const SizedBox(width: AppSpacing.xs),
          const Chevron(),
        ],
      ),
      onTap: onTap,
      children: [
        Text(
          l10n.todayUlSheetExcess(n(f.excess), unit, f.percentOver.round()),
          style: tabularNumberStyle(t.labelMedium?.copyWith(color: red)),
        ),
        Text(l10n.todayUlSheetLimit(n(f.ul), unit), style: detail),
        if (scope != null && scope.isNotEmpty) Text(scope[0].toUpperCase() + scope.substring(1), style: detail),
        if (source != null) Text(source, style: detail),
        if (ulFromFoodOnly(split)) Text(l10n.todayUlFoodAdvice, style: detail),
      ],
    );
  }
}
