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
import 'tile_avatar.dart';
import 'ul_source_text.dart';
import '../../core/push_once.dart';

/// Nút chuông 48 dp có huy hiệu: đỏ khi còn chất vượt chưa đọc, hổ phách khi chỉ còn lưu ý chưa hiểu; đọc hết thì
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
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () {
          unawaited(HapticFeedback.selectionClick());
          unawaited(showTodayAlertsSheet(context, vm));
        },
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: hasUl ? ww.scheme.error : ww.warning,
          textColor: hasUl ? ww.scheme.onError : ww.onWarning,
          child: const Icon(Symbols.notifications),
        ),
      ),
    );
  }
}

/// Mở bảng cảnh báo hôm nay (K4): tiêu đề và "Đánh dấu đã đọc" đứng yên, nội dung dựng lại mỗi khi [vm] báo đổi.
/// Chạm một chất: ghi đã đọc rồi mở Chi tiết chất.
Future<void> showTodayAlertsSheet(BuildContext context, TodayViewModel vm) => showDsBottomSheet<void>(
  context: context,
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
    final title = Semantics(header: true, child: Text(l10n.todayAlertsTitle, style: t.titleLarge));
    final showButton = widget.viewModel.alertsBadgeCount > 0;
    if (showButton) _buttonShown = true;
    final visibleButton = Semantics(
      button: true,
      label: l10n.todayAlertsMarkAllReadSemantics,
      excludeSemantics: true,
      child: TextButton.icon(
        onPressed: _busy ? null : _markAll,
        icon: const Icon(Symbols.done_all),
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
          // Cao bằng hàng có nút (48 dp), để tiêu đề cùng chỗ dù có nút hay không.
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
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
    return measure(l10n.todayAlertsTitle, t.titleLarge) +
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
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final flags = vm.ulFlags;
    final notices = vm.groupedScheduleNotices;
    final grey = t.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
    // Câu khuyên chung về liều bổ sung chỉ khi có ít nhất một chất có phần từ bổ sung (mục A).
    final anySupplement = flags.any((f) => !ulFromFoodOnly(vm.ulSourceSplit(f)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Vượt giới hạn an toàn.
        _SectionTitle(
          icon: Symbols.warning,
          text: l10n.todayAlertsUlSection(flags.length),
          color: flags.isEmpty ? cs.onSurface : cs.error,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (flags.isEmpty)
          Text(l10n.todayAlertsUlEmpty, style: grey)
        else ...[
          for (final (i, f) in flags.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            _UlCard(flag: f, split: vm.ulSourceSplit(f), pack: vm.pack, onTap: () => onOpenNutrient(f.nutrientId)),
          ],
          if (anySupplement) ...[const SizedBox(height: AppSpacing.sm), Text(l10n.todayUlFooter, style: grey)],
        ],
        // Đường bổ sung quá giới hạn mỗi bữa (chủ dự án chọn 08/12/2026): xem lại khi đã ẩn thẻ ở Hôm nay.
        if (vm.report case final r? when vm.sugarOverLimit) ...[
          const SizedBox(height: AppSpacing.xl),
          _SectionTitle(icon: Symbols.warning, text: l10n.todayAlertsSugarSection, color: context.wwColors.warning),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.todaySugarMealsOver(
              fmt(vm.pack.addedSugarMaxGramsPerMeal),
              [
                for (final a in r.sugar.mealsOverLimit)
                  l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams)),
              ].join(', '),
            ),
            style: tabularNumberStyle(t.bodyMedium),
          ),
        ],
        // 2. Lưu ý lịch hôm nay (cả lưu ý đã "Đã hiểu"); không có thì ẩn cả mục (rà soát UX 04/12/2026, mục 25).
        if (notices.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          _SectionTitle(icon: Symbols.info, text: l10n.todayAlertsNoticeSection(notices.length), color: cs.onSurface),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, n) in notices.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            ScheduleRuleNote(
              message: n.messageVi,
              detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(n), n.timesOfDay),
            ),
          ],
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color)),
        ),
      ),
    ],
  );
}

/// Một chất vượt: dòng danh sách trên thẻ cảnh báo, biểu tượng tròn và mũi tên › canh giữa dòng. Tên và lượng đã nạp ở
/// dòng đầu; dưới là phần vượt (đỏ), giới hạn, phạm vi nếu khác mọi nguồn, nguồn của lượng. Câu về món ăn là phần chân,
/// thẳng lề chữ và rộng hết thẻ. Chạm mở Chi tiết chất.
class _UlCard extends StatelessWidget {
  final UlFlag flag;
  final UlSourceSplit? split;
  final ReferencePack pack;
  final VoidCallback onTap;
  const _UlCard({required this.flag, required this.split, required this.pack, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final colors = noticeColors(context, NoticeTone.warning);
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
    final detail = tabularNumberStyle(t.bodySmall?.copyWith(color: colors.onContainer));
    final row = ListTile(
      titleAlignment: ListTileTitleAlignment.center,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      minVerticalPadding: AppSpacing.md,
      textColor: colors.onContainer,
      iconColor: colors.onContainer,
      leading: TileAvatar(icon: Symbols.warning, color: cs.error, background: cs.surface),
      title: ResponsiveStatRow(
        leading: Text(def.nameVi, style: t.titleMedium?.copyWith(color: colors.onContainer)),
        trailing: Text(
          l10n.todayUlAmount(n(f.amount), unit),
          style: tabularNumberStyle(t.titleMedium?.copyWith(color: cs.error)),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.todayUlSheetExcess(n(f.excess), unit, f.percentOver.round()),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: cs.error, fontWeight: FontWeight.w500)),
          ),
          Text(l10n.todayUlSheetLimit(n(f.ul), unit), style: detail),
          if (scope != null && scope.isNotEmpty) Text(scope[0].toUpperCase() + scope.substring(1), style: detail),
          if (source != null) Text(source, style: detail),
        ],
      ),
      trailing: const Icon(Symbols.chevron_right),
    );
    return Card.filled(
      margin: EdgeInsets.zero,
      color: colors.container,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row,
              if (ulFromFoodOnly(split))
                Padding(
                  padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.md),
                  child: Text(l10n.todayUlFoodAdvice, style: detail),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
