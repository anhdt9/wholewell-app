import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../design_system/tokens.dart';
import '../../core/push_once.dart';

/// Sheet chọn nguồn khôi phục khi bấm "Khôi phục từ bản sao lưu" ở Chào mừng hoặc màn lỗi khóa.
///
/// [base] là vị trí của màn đang mở (`/welcome`, `/status/<trạng thái>`): màn khôi phục là route con của nó.
Future<void> showRestoreSourcePicker(BuildContext context, {required String base}) async {
  final l10n = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.restoreTitle, style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.of(ctx).pop('file'),
              icon: const Icon(LucideIcons.folderOpen),
              label: Text(l10n.restorePickerFile),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.of(ctx).pop('drive'),
              icon: const Icon(LucideIcons.cloudDownload),
              label: Text(l10n.restorePickerDrive),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'file') {
    await context.pushOnce<void>(AppRoutes.restoreFile(base));
  } else if (choice == 'drive') {
    await context.pushOnce<void>(AppRoutes.restoreDrive(base));
  }
}
