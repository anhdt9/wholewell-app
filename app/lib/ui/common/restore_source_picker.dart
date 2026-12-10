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
    header: (_) => SheetTitle(l10n.restoreTitle),
    builder: (ctx) {
      final tone = ctx.dsColors.brand;
      return Column(
        children: [
          ListRow(
            leading: IconBadge(const Icon(Symbols.folder_open), tone: tone),
            title: l10n.restorePickerFile,
            onTap: () => Navigator.of(ctx).pop(AppRoutes.restoreFile(base)),
          ),
          ListRow(
            leading: IconBadge(const Icon(Symbols.cloud_download), tone: tone),
            title: l10n.restorePickerDrive,
            onTap: () => Navigator.of(ctx).pop(AppRoutes.restoreDrive(base)),
          ),
        ],
      );
    },
  );
  if (location == null || !context.mounted) return;
  await context.pushOnce<void>(location);
}
