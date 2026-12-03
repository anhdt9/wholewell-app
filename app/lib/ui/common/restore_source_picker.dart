import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import '../core/push_once.dart';
import 'common_widgets.dart';

/// Bảng đáy chọn nguồn khôi phục khi bấm khôi phục ở Chào mừng hoặc màn lỗi khóa.
///
/// [base] là vị trí của màn đang mở (`/welcome`, `/status/<trạng thái>`): màn khôi phục là route con của nó.
Future<void> showRestoreSourcePicker(BuildContext context, {required String base}) async {
  final l10n = AppLocalizations.of(context);
  final location = await showDsBottomSheet<String>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    header: (ctx) => Gutter(
      bottom: AppSpacing.sm,
      child: Text(l10n.restoreTitle, style: Theme.of(ctx).textTheme.titleLarge),
    ),
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Symbols.folder_open),
          title: Text(l10n.restorePickerFile),
          onTap: () => Navigator.of(ctx).pop(AppRoutes.restoreFile(base)),
        ),
        ListTile(
          leading: const Icon(Symbols.cloud_download),
          title: Text(l10n.restorePickerDrive),
          onTap: () => Navigator.of(ctx).pop(AppRoutes.restoreDrive(base)),
        ),
      ],
    ),
  );
  if (location == null || !context.mounted) return;
  await context.pushOnce<void>(location);
}
