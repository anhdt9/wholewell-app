/// Màn Sản phẩm đã lưu trữ (thiết kế archived-products), route `/archived-products`: mỗi sản phẩm một dòng, dòng phụ là
/// ngày uống lần cuối và số còn lại khi còn kho; chạm mở Chi tiết sản phẩm.
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/archived_products_view_model.dart';

class ArchivedProductsScreen extends StatelessWidget {
  const ArchivedProductsScreen({super.key, required this.viewModel});

  final ArchivedProductsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.archivedProductsTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.loadFailed) {
            return ErrorState(
              message: l10n.supplementsLoadFailed,
              actionLabel: l10n.retryAction,
              onAction: vm.retryLoad,
            );
          }
          if (!vm.loaded) return const DelayedProgress();
          final products = vm.products;
          if (products.isEmpty) return EmptyState(icon: AppDuotone.archive, message: l10n.archivedProductsEmpty);
          final now = clock.now();
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              Gutter(
                child: GroupCard(
                  dividerInset: GroupCard.textRowTextInset,
                  children: [
                    for (final a in products)
                      ListRow(
                        key: ValueKey(a.product.id),
                        title: a.product.name,
                        subtitle: archivedProductSubtitle(l10n, a, now),
                        trailing: const Chevron(),
                        onTap: () => context.pushOnce<void>(AppRoutes.product(a.product.id)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Uống lần cuối 28/11" hoặc "Chưa uống lần nào"; còn kho thì thêm " · còn 90 viên" (sản phẩm lưu trữ hầu như đã hết
/// kho nên dòng phụ là ngày uống lần cuối, không phải "Kho đã hết").
String archivedProductSubtitle(AppLocalizations l10n, ArchivedProduct a, DateTime now) {
  final last = a.lastDay;
  final taken = last == null ? l10n.archivedNeverTaken : l10n.archivedLastTaken(fmtDayMonth(last, now));
  return a.validRemaining > 0
      ? l10n.archivedWithStock(taken, fmt(a.validRemaining), l10n.countUnit(a.product.countUnit))
      : taken;
}
