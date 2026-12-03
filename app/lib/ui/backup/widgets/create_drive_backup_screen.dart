import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/backup_size_limit.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../view_models/backup_view_model.dart';
import 'backup_secret_section.dart';

/// Màn Tạo bản sao lưu mã hóa và tải lên Google Drive `appDataFolder`, route `/backup/drive-create`.
class CreateDriveBackupScreen extends StatefulWidget {
  const CreateDriveBackupScreen({super.key, required this.viewModel});

  final BackupViewModel viewModel;

  @override
  State<CreateDriveBackupScreen> createState() => _CreateDriveBackupScreenState();
}

class _CreateDriveBackupScreenState extends State<CreateDriveBackupScreen> {
  late final String _recoveryKey = widget.viewModel.newRecoveryKey();

  Future<String?> _submit(String secret) async {
    final l10n = AppLocalizations.of(context);
    final command = widget.viewModel.createDriveBackup;
    await command.execute(secret);
    if (command.result case Err(error: BackupSizeLimitExceeded())) {
      if (mounted) unawaited(showSaveFailedDialog(context, message: l10n.backupTooLarge));
      return null;
    }
    if (!command.completed) return l10n.driveUploadFailed;
    if (mounted) {
      AppFeedback.showSnack(context, l10n.driveUploaded);
      context.pop();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final email = widget.viewModel.driveAccount?.email;
    final notice = [if (email != null) l10n.backupDriveAccount(email), l10n.driveBackupNotice].join('\n');

    return Scaffold(
      appBar: AppBar(title: Text(l10n.driveBackupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          BackupSecretSection(
            recoveryKey: _recoveryKey,
            noticeText: notice,
            primaryLabel: l10n.driveUpload,
            busyLabel: l10n.driveUploading,
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}
