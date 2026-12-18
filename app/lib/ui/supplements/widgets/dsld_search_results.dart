/// Thân màn tìm thư viện nhãn (NIH DSLD, offline) mở từ ô tìm của màn Thêm sản phẩm (K7): chưa gõ thì gợi ý cách tìm;
/// có kết quả thì danh sách, dòng cuối mời chụp bảng thành phần; không thấy thì nút chụp ảnh nhãn.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/dsld_search_view_model.dart';
import '../../core/system_bar_padding.dart';

class DsldSearchResults extends StatelessWidget {
  const DsldSearchResults({super.key, required this.viewModel, required this.onPick, required this.onScanLabel});

  final DsldSearchViewModel viewModel;
  final ValueChanged<DsldProductSummary> onPick;

  /// Không thấy sản phẩm: đóng màn tìm để chụp bảng thành phần.
  final VoidCallback onScanLabel;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: viewModel.changes, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    if (!vm.available) return _message(context, l10n.dsldUnavailable);
    if (vm.searching || vm.pick.running) return const DelayedProgress();
    if (vm.searchFailed) {
      return ErrorState(message: l10n.dsldSearchFailed, actionLabel: l10n.retryAction, onAction: vm.retrySearch);
    }
    if (!vm.searched) return _message(context, l10n.dsldSearchPrompt);
    final results = vm.results;
    if (results.isEmpty) {
      return _message(
        context,
        l10n.dsldNoResults,
        action: TextButton.icon(
          onPressed: onScanLabel,
          icon: const Icon(AppIcons.camera),
          label: Text(l10n.dsldScanLabel),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
      itemCount: results.length + 1,
      itemBuilder: (context, i) {
        if (i == results.length) {
          return ListRow(
            leading: IconBadge(AppDuotone.camera, tone: context.dsColors.series2),
            title: l10n.dsldNotFoundScan,
            trailing: const Chevron(),
            onTap: onScanLabel,
          );
        }
        final item = results[i];
        final sub = [
          if (item.brandName.isNotEmpty) item.brandName,
          if (item.servingSize.isNotEmpty) item.servingSize,
        ].join(' · ');
        return ListRow(
          title: item.productName,
          subtitle: sub.isEmpty ? null : sub,
          trailing: const Chevron(),
          onTap: () => onPick(item),
        );
      },
    );
  }

  Widget _message(BuildContext context, String text, {Widget? action}) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        if (action != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(alignment: AlignmentDirectional.centerStart, child: action),
        ],
      ],
    );
  }
}
