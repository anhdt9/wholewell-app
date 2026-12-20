/// Màn Kho (thiết kế stock-overview-expiry), route `/stock`: cả kho một lần, bốn nhóm "Sắp hết", "Sắp hết hạn", "Đã hết
/// hạn", "Đủ dùng"; nhóm trống không hiện. Chạm một dòng mở Chi tiết sản phẩm. Không có nút mua, không link cửa hàng.
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/use_cases/stock_overview_use_case.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/stock_overview_view_model.dart';
import '../../common/forecast_text.dart';

class StockOverviewScreen extends StatelessWidget {
  const StockOverviewScreen({super.key, required this.viewModel});

  final StockOverviewViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.supplementsStock)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed) {
            return ErrorState(message: l10n.stockOverviewLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
          }
          if (!vm.loaded) return const DelayedProgress();
          final o = vm.overview;
          if (o.isEmpty) {
            return EmptyState(
              icon: AppDuotone.stock,
              tone: context.dsColors.series2,
              message: l10n.stockOverviewEmpty,
              actionLabel: l10n.supplementsAddProduct,
              onAction: () => context.pushOnce<void>(AppRoutes.addProduct),
            );
          }
          final now = clock.now();
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              if (o.low.isNotEmpty)
                ..._section(l10n.stockGroupLow(o.low.length), [
                  for (final s in o.low) _productRow(context, l10n, s, now, group: 'low'),
                ]),
              if (o.expiringSoon.isNotEmpty)
                ..._section(l10n.stockGroupExpiring(o.expiringSoon.length), [
                  for (final g in o.expiringSoon) _expiryRow(context, l10n, g, showExpiring: true),
                ]),
              if (o.expired.isNotEmpty)
                ..._section(l10n.stockGroupExpired(o.expired.length), [
                  for (final g in o.expired) _expiryRow(context, l10n, g, showExpiring: false),
                ]),
              if (o.enough.isNotEmpty)
                ..._section(l10n.stockGroupEnough(o.enough.length), [
                  for (final s in o.enough) _productRow(context, l10n, s, now, group: 'enough'),
                ]),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(String title, List<Widget> rows) => [
    SectionHeader.aboveCard(title),
    Gutter(
      child: GroupCard(dividerInset: GroupCard.textRowTextInset, children: rows),
    ),
  ];

  Widget _productRow(
    BuildContext context,
    AppLocalizations l10n,
    ProductSummary s,
    DateTime now, {
    required String group,
  }) {
    final p = s.product;
    return ListRow(
      key: ValueKey('stock-$group-${p.id}'),
      title: p.name,
      subtitle: stockOverviewLine(l10n, s, now),
      subtitleMaxLines: null,
      trailing: const Chevron(),
      // "Sắp hết": việc cần làm là thêm hộp, mở thẳng Quản lý hộp như nhóm hết hạn (đặc tả ux-thao-tac-2026-12-18,
      // mục 4). "Đủ dùng" mở Chi tiết sản phẩm.
      onTap: () => context.pushOnce<void>(group == 'low' ? AppRoutes.productBoxes(p.id) : AppRoutes.product(p.id)),
    );
  }

  Widget _expiryRow(BuildContext context, AppLocalizations l10n, ExpiryGroup g, {required bool showExpiring}) {
    final p = g.summary.product;
    final unit = l10n.countUnit(p.countUnit);
    final line = l10n.stockExpiryGroupLine(g.count, fmt(g.remaining), unit, fmtExpiryMonth(g.expiryMonth));
    final expiring = g.summary.forecast?.expiringUnits ?? 0;
    return ListRow(
      key: ValueKey('stock-expiry-${p.id}-${g.expiryMonth}'),
      title: p.name,
      subtitle: showExpiring && expiring > 0 ? '$line\n${l10n.forecastExpiring(fmt(expiring), unit)}' : line,
      subtitleMaxLines: null,
      trailing: const Chevron(),
      // Việc cần làm là với hộp (sửa, bỏ hộp hết hạn): mở thẳng Quản lý hộp.
      onTap: () => context.pushOnce<void>(AppRoutes.productBoxes(p.id)),
    );
  }
}

/// Dòng hai của một sản phẩm trên màn Kho: "Còn 6 viên · đến 13/12", "Còn 30 viên · chưa có lịch", "Chưa có hộp".
String stockOverviewLine(AppLocalizations l10n, ProductSummary s, DateTime now) {
  if (s.boxes.isEmpty) return l10n.stockNoBoxes;
  final stock = stockStatusText(l10n, s);
  final f = s.forecast;
  return l10n.stockLineWithForecast(stock, f == null ? l10n.stockNoSchedule : forecastShort(l10n, f, now));
}
