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
import 'backup_texts.dart';

/// Màn Tạo tệp sao lưu mã hóa (`.wwbackup`), route `/backup/create`.
class CreateBackupScreen extends StatefulWidget {
  const CreateBackupScreen({super.key, required this.viewModel});

  final BackupViewModel viewModel;

  @override
  State<CreateBackupScreen> createState() => _CreateBackupScreenState();
}

class _CreateBackupScreenState extends State<CreateBackupScreen> {
  late final String _recoveryKey = widget.viewModel.newRecoveryKey();

  Future<String?> _submit(String secret) async {
    final l10n = AppLocalizations.of(context);
    final command = widget.viewModel.createFileBackup;
    await command.execute(secret);
    switch (command.result) {
      case Ok<String?>(value: != null):
        if (mounted) {
          AppFeedback.showSnack(context, l10n.backupFileSaved);
          context.pop();
        }
        return null;
      case Ok<String?>():
        return l10n.backupFileNotSaved;
      case Err<String?>(error: BackupSizeLimitExceeded()):
        if (mounted) unawaited(showSaveFailedDialog(context, message: l10n.backupTooLarge));
        return null;
      case Err<String?>(:final error):
        return rawErrorText(error);
      case null:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupCreateFileTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          BackupSecretSection(
            recoveryKey: _recoveryKey,
            primaryLabel: l10n.backupChooseLocation,
            busyLabel: l10n.backupEncrypting,
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}
