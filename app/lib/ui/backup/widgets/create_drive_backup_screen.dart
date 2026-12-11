import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/backup_size_limit.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/backup_view_model.dart';
import 'backup_secret_dialog.dart';

/// Tạo bản sao lưu mã hóa và tải lên Google Drive `appDataFolder`, hộp thoại toàn màn hình, route
/// `/backup/drive-create`.
class CreateDriveBackupScreen extends StatefulWidget {
  const CreateDriveBackupScreen({super.key, required this.viewModel, this.guard});

  final BackupViewModel viewModel;

  /// Chặn chụp màn hình, chép mã khôi phục có đánh dấu nhạy cảm.
  final SecretScreenGuard? guard;

  @override
  State<CreateDriveBackupScreen> createState() => _CreateDriveBackupScreenState();
}

class _CreateDriveBackupScreenState extends State<CreateDriveBackupScreen> {
  late final String _recoveryKey = widget.viewModel.newRecoveryKey();

  Future<String?> _submit(String secret) async {
    final l10n = AppLocalizations.of(context);
    final command = widget.viewModel.createDriveBackup;
    await command.execute(secret);
    if (!mounted) return null;
    if (command.result case Err(error: BackupSizeLimitExceeded())) return l10n.backupTooLarge;
    if (!command.completed) return l10n.driveUploadFailed;
    AppFeedback.showSnack(context, l10n.driveUploaded);
    context.pop();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final email = widget.viewModel.driveAccount?.email;
    return BackupSecretDialog(
      title: l10n.backupToDrive,
      confirmLabel: l10n.driveUpload,
      busyMessage: l10n.driveUploading,
      recoveryKey: _recoveryKey,
      noticeText: [if (email != null) l10n.backupDriveAccount(email), l10n.driveBackupNotice].join('\n'),
      onSubmit: _submit,
      guard: widget.guard,
    );
  }
}
