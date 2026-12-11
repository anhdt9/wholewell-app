import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/backup_size_limit.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/backup_view_model.dart';
import 'backup_secret_dialog.dart';

/// Tạo tệp sao lưu mã hóa (`.wwbackup`), hộp thoại toàn màn hình, route `/backup/create`.
class CreateBackupScreen extends StatefulWidget {
  const CreateBackupScreen({super.key, required this.viewModel, this.guard});

  final BackupViewModel viewModel;

  /// Chặn chụp màn hình, chép mã khôi phục có đánh dấu nhạy cảm.
  final SecretScreenGuard? guard;

  @override
  State<CreateBackupScreen> createState() => _CreateBackupScreenState();
}

class _CreateBackupScreenState extends State<CreateBackupScreen> {
  late final String _recoveryKey = widget.viewModel.newRecoveryKey();

  Future<String?> _submit(String secret) async {
    final l10n = AppLocalizations.of(context);
    final command = widget.viewModel.createFileBackup;
    await command.execute(secret);
    if (!mounted) return null;
    switch (command.result) {
      case Ok<String?>(value: != null):
        AppFeedback.showSnack(context, l10n.backupFileSaved);
        context.pop();
      case Ok<String?>():
        // Người dùng chưa chọn nơi lưu: báo ngắn, ở lại biểu mẫu.
        AppFeedback.showSnack(context, l10n.backupFileNotSaved);
      case Err<String?>(error: BackupSizeLimitExceeded()):
        return l10n.backupTooLarge;
      case Err<String?>():
        return l10n.backupFileFailed;
      case null:
        break;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BackupSecretDialog(
      title: l10n.backupCreateFile,
      confirmLabel: l10n.backupCreateConfirm,
      busyMessage: l10n.backupEncrypting,
      recoveryKey: _recoveryKey,
      onSubmit: _submit,
      guard: widget.guard,
    );
  }
}
