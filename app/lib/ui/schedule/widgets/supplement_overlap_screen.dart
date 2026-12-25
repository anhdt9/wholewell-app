/// Màn Chất có trong nhiều sản phẩm (thiết kế overlap-and-food-preview), route `/supplement-overlap`, mở từ Thời gian
/// biểu: mỗi chất một thẻ gồm các sản phẩm và lượng theo lịch mỗi ngày, tổng theo lịch, giới hạn an toàn. Chạm tên chất
/// mở Chi tiết chất, chạm sản phẩm mở Chi tiết sản phẩm. Chỉ liệt kê và cộng, không khuyên bỏ hay giảm.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../view_models/supplement_overlap_view_model.dart';

class SupplementOverlapScreen extends StatelessWidget {
  const SupplementOverlapScreen({super.key, required this.viewModel});

  final SupplementOverlapViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.overlapTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed) {
            return ErrorState(message: l10n.overlapLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
          }
          if (!vm.loaded) return const DelayedProgress();
          final overlaps = vm.overlaps;
          if (overlaps.isEmpty) return EmptyState(icon: AppDuotone.list, message: l10n.overlapEmpty);
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              SectionNote(l10n.overlapNote),
              for (final o in overlaps)
                Gutter(
                  top: AppSpacing.md,
                  child: _OverlapCard(overlap: o, vm: vm),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _OverlapCard extends StatelessWidget {
  const _OverlapCard({required this.overlap, required this.vm});

  final NutrientOverlap overlap;
  final SupplementOverlapViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final units = NutrientUnits.of(context);
    final o = overlap;
    final id = o.nutrientId;
    final name = vm.pack.nutrients[id]?.nameVi ?? id;
    // Tổng và giới hạn tính theo chất mang giới hạn, đơn vị có thể khác: folate µg DFE, giới hạn µg axit folic.
    final limitId = o.limitId;
    final named = limitId != id;
    final limitUnit = _limitUnit(l10n, o, units.unitOf(vm.pack, limitId));
    final total = l10n.overlapPerDay(units.text(limitId, o.total), limitUnit);
    String counted(double v) {
      final amount = l10n.todayUlAmount(units.text(limitId, v), limitUnit);
      return named ? amount : l10n.overlapCounted(amount);
    }

    final ul = o.ul;
    final scope = overlapScopeText(l10n, o.scope);
    final danger = context.dsColors.danger.text;
    return GroupCard(
      dividerInset: GroupCard.textRowTextInset,
      children: [
        ListRow(title: name, trailing: const Chevron(), onTap: () => context.pushOnce<void>(AppRoutes.nutrient(id))),
        for (final p in o.products)
          ListSubRow(
            key: ValueKey('overlap-$id-${p.productId}'),
            title: p.name,
            subtitle: o.countedDiffers ? counted(p.counted) : null,
            value: l10n.overlapPerDay(units.text(id, p.perDay), units.unitOf(vm.pack, id)),
            indent: GroupCard.textRowTextInset,
            onTap: () => context.pushOnce<void>(AppRoutes.product(p.productId)),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.overlapTotal(o.varies ? l10n.overlapMaxDay(total) : total),
                style: tabularNumberStyle(t.labelMedium),
              ),
              if (ul != null)
                Text.rich(
                  TextSpan(
                    children: [
                      if (o.flag case final f?) ...[
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                            child: DuotoneIcon(AppDuotone.warning, size: AppSize.chevron, color: danger),
                          ),
                        ),
                        TextSpan(
                          text: l10n.overlapLimitOver(units.withUnit(vm.pack, limitId, ul), f.percentOver.round()),
                          style: TextStyle(color: danger),
                        ),
                      ] else
                        TextSpan(text: l10n.overlapLimit(units.withUnit(vm.pack, limitId, ul))),
                      if (scope != null) TextSpan(text: ' · $scope'),
                    ],
                  ),
                  style: tabularNumberStyle(t.bodyMedium),
                ),
              if (o.over) Text(l10n.scheduleAskDoctor, style: t.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

/// Đơn vị của tổng và giới hạn: thêm tên chất khi giới hạn tính theo chất khác tên thẻ ("µg axit folic", "µg retinol").
String _limitUnit(AppLocalizations l10n, NutrientOverlap o, String unit) => switch (o.scope) {
  OverlapUlScope.folicAcid when o.limitId != o.nutrientId => l10n.overlapUnitFolicAcid(unit),
  OverlapUlScope.retinol when o.limitId != o.nutrientId => l10n.overlapUnitRetinol(unit),
  _ => unit,
};

/// Chữ ngắn của phạm vi giới hạn hẹp; null khi tính mọi nguồn.
String? overlapScopeText(AppLocalizations l10n, OverlapUlScope scope) => switch (scope) {
  OverlapUlScope.total => null,
  OverlapUlScope.supplement => l10n.overlapScopeSupplement,
  OverlapUlScope.synthetic => l10n.overlapScopeSynthetic,
  OverlapUlScope.retinol => l10n.overlapScopeRetinol,
  OverlapUlScope.folicAcid => l10n.overlapScopeFolicAcid,
};
