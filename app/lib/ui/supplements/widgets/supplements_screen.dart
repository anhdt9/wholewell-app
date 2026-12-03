/// Tab Bổ sung: thẻ Lần uống hôm nay và kho từng sản phẩm (số còn lại, hạn dùng, lịch vượt giới hạn, lưu ý lịch).
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/supplements_view_model.dart';
import '../../core/push_once.dart';

class SupplementsScreen extends StatefulWidget {
  const SupplementsScreen({super.key, required this.viewModel});

  final SupplementsViewModel viewModel;

  @override
  State<SupplementsScreen> createState() => _SupplementsScreenState();
}

class _SupplementsScreenState extends State<SupplementsScreen> {
  SupplementsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.activate();
  }

  @override
  void didUpdateWidget(SupplementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) _vm.activate();
  }

  Future<void> _addProduct() => context.pushOnce<void>(AppRoutes.addProduct);

  static double _stockBarRatio(ProductSummary s) {
    if (s.validRemaining <= 0) return 0;
    if (s.estimatedDaysLeft != null) {
      return (s.estimatedDaysLeft! / 30.0).clamp(0.06, 1.0);
    }
    final servings = s.validRemaining / s.product.unitsPerServing;
    return (servings / 30.0).clamp(0.06, 1.0);
  }

  static String _statusMark(OccurrenceStatus? s) => switch (s) {
    OccurrenceStatus.taken => '✓',
    OccurrenceStatus.skipped => '—',
    null => '○',
  };

  static String _scheduleLine(SupplementsViewModel vm, Schedule s) =>
      '${_statusMark(vm.statusOf(s))} ${formatMinutesHhMm(s.timeOfDay)} ${vm.productName(s.productId) ?? ''}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final vm = _vm;

    if (vm.failed) {
      return ErrorState(message: l10n.supplementsLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    }
    if (!vm.loaded) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LoadingSkeletonBox(height: 76, borderRadius: AppRadius.cardRadius),
            SizedBox(height: AppSpacing.lg),
            LoadingSkeletonBox(height: 20, width: 80),
            SizedBox(height: AppSpacing.sm),
            LoadingSkeletonBox(height: 84, borderRadius: AppRadius.cardRadius),
            SizedBox(height: AppSpacing.sm),
            LoadingSkeletonBox(height: 84, borderRadius: AppRadius.cardRadius),
          ],
        ),
      );
    }
    final items = vm.products;
    if (items.isEmpty) {
      return EmptyState(message: l10n.supplementsEmpty, actionLabel: l10n.supplementsAddProduct, onAction: _addProduct);
    }

    final schedules = vm.schedules;
    final overLimit = vm.overLimitProducts;
    final withNotice = vm.noticeProducts;

    // Không lồng Scaffold trong thân của màn chính: nút Thêm sản phẩm là [SupplementsAddProductFab] (rà soát P2-3).
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 88),
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            minTileHeight: 60,
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: ww.subtleSurface,
              child: Icon(LucideIcons.clock, size: 20, color: cs.primary),
            ),
            title: Text(l10n.todayDosesTitle, style: t.titleSmall),
            subtitle: schedules.isEmpty
                ? Text(l10n.todayDosesEmpty)
                // Mỗi lần uống một dòng, xem trước 2 lần đầu; dòng dài cắt "…" (đặc tả diary-sort, mục D).
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in schedules.take(2))
                        Text(
                          _scheduleLine(vm, s),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tabularNumberStyle(t.bodySmall),
                        ),
                    ],
                  ),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => context.pushOnce<void>(AppRoutes.todayDoses),
          ),
        ),
        Text(l10n.supplementsStock, style: t.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) Divider(height: 1, color: ww.outlineSubtle.withValues(alpha: 0.5)),
                _ProductRow(
                  summary: items[i],
                  overLimit: overLimit.contains(items[i].product.id),
                  hasNotice: withNotice.contains(items[i].product.id),
                  ratio: _stockBarRatio(items[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Nút "Thêm sản phẩm" của tab Bổ sung, đặt ở Scaffold của màn chính. Chỉ hiện khi đã có sản phẩm (danh sách trống thì
/// nút nằm trong màn trống), không hiện khi đang tải hoặc lỗi.
class SupplementsAddProductFab extends StatelessWidget {
  const SupplementsAddProductFab({super.key, required this.viewModel});

  final SupplementsViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      if (viewModel.failed || !viewModel.loaded || viewModel.products.isEmpty) return const SizedBox.shrink();
      return FloatingActionButton.extended(
        heroTag: 'add_product',
        onPressed: () => context.pushOnce<void>(AppRoutes.addProduct),
        icon: const Icon(LucideIcons.plus),
        label: Text(AppLocalizations.of(context).supplementsAddProduct),
      );
    },
  );
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.summary, required this.overLimit, required this.hasNotice, required this.ratio});

  final ProductSummary summary;
  final bool overLimit;
  final bool hasNotice;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final s = summary;
    final p = s.product;
    final u = l10n.countUnit(p.countUnit);
    final stock = s.validRemaining > 0 ? l10n.stockRemaining(fmt(s.validRemaining), u) : l10n.stockEmpty;
    final barColor = s.isLowStock || s.validRemaining <= 0 ? ww.warningBorder : ww.foodSource;

    return InkWell(
      onTap: () => context.pushOnce<void>(AppRoutes.product(p.id)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ResponsiveStatRow(
                    leading: Text(p.name, style: t.titleSmall),
                    trailing: Text(
                      stock,
                      style: tabularNumberStyle(
                        t.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: s.validRemaining <= 0 ? cs.error : cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(LucideIcons.chevronRight, size: 18, color: cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label: stock,
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                borderRadius: AppRadius.pillRadius,
                backgroundColor: ww.subtleSurface,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            if (s.isLowStock || s.nearestExpiryMonth != null || s.expiredRemaining > 0 || hasNotice || overLimit) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (s.isLowStock)
                    _StockStatusPill(
                      label: l10n.stockLowPill,
                      backgroundColor: ww.warningContainer,
                      foregroundColor: ww.onWarningContainer,
                      borderColor: ww.warningBorder,
                    ),
                  if (s.nearestExpiryMonth != null)
                    _StockStatusPill(
                      label: l10n.boxExpiry(fmtExpiryMonth(s.nearestExpiryMonth!)),
                      backgroundColor: ww.subtleSurface,
                      foregroundColor: cs.onSurfaceVariant,
                    ),
                  if (s.expiredRemaining > 0)
                    _StockStatusPill(
                      label: l10n.stockExpired(fmt(s.expiredRemaining), u),
                      backgroundColor: cs.errorContainer,
                      foregroundColor: cs.onErrorContainer,
                    ),
                  if (hasNotice)
                    _StockStatusPill(
                      label: l10n.scheduleNoticePill,
                      backgroundColor: ww.subtleSurface,
                      foregroundColor: cs.onSurfaceVariant,
                    ),
                  if (overLimit)
                    _StockStatusPill(
                      label: l10n.scheduleOverLimitPill,
                      backgroundColor: ww.warningContainer,
                      foregroundColor: ww.onWarningContainer,
                      borderColor: ww.warningBorder,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StockStatusPill extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;

  const _StockStatusPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppRadius.pillRadius,
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Text(
        label,
        style: tabularNumberStyle(t.labelSmall?.copyWith(color: foregroundColor, fontWeight: FontWeight.w500)),
      ),
    );
  }
}
