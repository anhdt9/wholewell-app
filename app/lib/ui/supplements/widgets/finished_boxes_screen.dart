/// Màn Hộp đã dùng hết (thiết kế stock-overview-expiry), route `/product/:id/finished-boxes`: mỗi hộp một dòng chỉ để
/// xem, mới nhất trên: ngày thêm, ngày dùng hết, số ngày dùng, hạn dùng.
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/use_cases/stock_overview_use_case.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/finished_boxes_view_model.dart';

class FinishedBoxesScreen extends StatelessWidget {
  const FinishedBoxesScreen({super.key, required this.viewModel});

  final FinishedBoxesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.finishedBoxesTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed || vm.missing) {
            return ErrorState(message: l10n.finishedBoxesLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
          }
          final product = vm.product;
          if (!vm.loaded || product == null) return const DelayedProgress();
          if (vm.boxes.isEmpty) return EmptyState(icon: AppDuotone.archive, message: l10n.finishedBoxesEmpty);
          final now = clock.now();
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              ObjectHeader(product.name),
              Gutter(
                child: GroupCard(
                  dividerInset: GroupCard.textRowTextInset,
                  children: [
                    for (final b in vm.boxes)
                      ListRow(
                        key: ValueKey('finished-${b.id}'),
                        title: finishedBoxTitle(l10n, b, now),
                        titleMaxLines: null,
                        subtitle: finishedBoxSubtitle(l10n, b),
                        subtitleMaxLines: null,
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

/// "Thêm 01/10/2026 · dùng hết 28/11" hoặc "Thêm 05/06/2026 · chưa rõ ngày dùng hết".
String finishedBoxTitle(AppLocalizations l10n, StockBox b, DateTime now) {
  final added = b.addedAt == null ? '' : fmtIsoDate(dayKey(b.addedAt!));
  final done = b.finishedAt;
  return done == null
      ? l10n.finishedBoxAddedUnknown(added)
      : l10n.finishedBoxAdded(added, fmtDayMonth(dayKey(done), now));
}

/// "58 ngày · hạn 06/2027"; không rõ số ngày thì chỉ hạn dùng.
String finishedBoxSubtitle(AppLocalizations l10n, StockBox b) {
  final days = boxDaysUsed(b);
  final exp = b.expiryMonth;
  return [
    if (days != null) l10n.finishedBoxDays(days),
    exp == null ? l10n.boxNoExpiry : l10n.finishedBoxExpiry(fmtExpiryMonth(exp)),
  ].join(' · ');
}
