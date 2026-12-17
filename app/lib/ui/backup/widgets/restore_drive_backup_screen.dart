import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../view_models/backup_view_model.dart';
import 'backup_secret_dialog.dart';
import 'backup_texts.dart';
import 'restore_backup_screen.dart';

/// Khôi phục từ Google Drive (không hỏi màn đồng ý bật Drive), hộp thoại toàn màn hình: route con `restore-drive` của
/// Chào mừng, màn lỗi khóa và `/backup`.
class RestoreDriveBackupScreen extends StatefulWidget {
  const RestoreDriveBackupScreen({super.key, required this.viewModel, required this.hasExistingData, this.guard});

  final BackupViewModel viewModel;
  final bool hasExistingData;

  /// Chặn chụp màn hình khi mã hay mật khẩu đang hiện rõ.
  final SecretScreenGuard? guard;

  @override
  State<RestoreDriveBackupScreen> createState() => _RestoreDriveBackupScreenState();
}

class _RestoreDriveBackupScreenState extends State<RestoreDriveBackupScreen> {
  List<CloudBackupInfo>? _backups;
  String? _selectedId;
  final _secretCtl = TextEditingController();
  bool _loadingList = false;
  bool _busy = false;

  /// Chưa đăng nhập hay tải danh sách hỏng.
  String? _accountError;
  String? _secretError;

  BackupViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    if (_vm.driveAccount != null) unawaited(_loadBackups());
  }

  @override
  void dispose() {
    _secretCtl.dispose();
    super.dispose();
  }

  void _failLoading() => setState(() {
    _loadingList = false;
    _accountError = AppLocalizations.of(context).driveConnectFailed;
  });

  Future<void> _signInAndLoad({bool switchAccount = false}) async {
    if (_loadingList || _busy) return;
    setState(() {
      _loadingList = true;
      _accountError = null;
    });
    await _vm.signInDrive.execute(switchAccount);
    if (!mounted) return;
    switch (_vm.signInDrive.result) {
      case Ok<DriveSignInResult>(value: DriveSignInResult.signedIn):
        await _loadBackups();
      case Ok<DriveSignInResult>(value: DriveSignInResult.cancelled):
        setState(() => _loadingList = false);
      case Ok<DriveSignInResult>() || Err<DriveSignInResult>() || null:
        _failLoading();
    }
  }

  Future<void> _loadBackups() async {
    setState(() {
      _loadingList = true;
      _accountError = null;
      // Danh sách đang có có thể của tài khoản trước (vừa đổi tài khoản): bỏ ngay, tải hỏng thì còn "Thử lại".
      _backups = null;
      _selectedId = null;
    });
    await _vm.listDriveBackups.execute();
    if (!mounted) return;
    final list = okValue(_vm.listDriveBackups);
    if (list == null) {
      _failLoading();
      return;
    }
    setState(() {
      _backups = list;
      _selectedId = list.isEmpty ? null : list.first.id;
      _loadingList = false;
    });
  }

  Future<void> _restore() async {
    if (_busy || _loadingList) return;
    final l10n = AppLocalizations.of(context);
    if (_vm.driveAccount == null) {
      setState(() => _accountError = l10n.driveSignInRequired);
      return;
    }
    final id = _selectedId;
    if (id == null) return;
    final secret = _secretCtl.text;
    final secretMissing = secret.trim().isEmpty;
    setState(() => _secretError = secretMissing ? l10n.restoreSecretRequired : null);
    if (secretMissing) {
      revealFirstError(context);
      return;
    }
    if (widget.hasExistingData && !await confirmReplaceData(context)) return;
    if (!mounted) return;

    setState(() => _busy = true);
    await _vm.restoreFromDrive.execute((backupId: id, secret: secret));
    if (!mounted) return;
    switch (_vm.restoreFromDrive.result) {
      case Ok<RestoreResult>(value: RestoreResult.succeeded):
        finishRestore(context);
      case Ok<RestoreResult>(value: RestoreResult.wrongSecretOrCorrupted):
        setState(() {
          _busy = false;
          _secretError = l10n.restoreWrongSecret;
        });
      case Ok<RestoreResult>(:final value):
        setState(() => _busy = false);
        await showRestoreFailedDialog(context, restoreResultMessage(l10n, value));
      case Err<RestoreResult>() || null:
        setState(() => _busy = false);
        await showRestoreFailedDialog(context, l10n.driveConnectFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => FormDialog(
        title: l10n.restoreAction,
        confirmLabel: l10n.restoreAction,
        onConfirm: _restore,
        // Đã đăng nhập mà chưa có bản nào để chọn: khóa nút thay vì bấm không có gì xảy ra.
        confirmEnabled: _vm.driveAccount == null || _selectedId != null,
        busy: _busy,
        busyMessage: l10n.driveDownloading,
        hasChanges: () => _secretCtl.text.isNotEmpty,
        body: SingleChildScrollView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(l10n)),
        ),
      ),
    );
  }

  List<Widget> _body(AppLocalizations l10n) {
    final account = _vm.driveAccount;
    final backups = _backups;
    final error = _accountError;
    final errorLine = error == null ? null : Gutter(top: AppSpacing.sm, child: FieldErrorText(error));
    if (account == null) {
      return [
        Gutter(child: Text(l10n.driveRestoreSignInHint)),
        Gutter(
          top: AppSpacing.lg,
          child: FilledButton.icon(
            onPressed: _loadingList ? null : _signInAndLoad,
            icon: const Icon(AppIcons.signIn),
            label: Text(l10n.driveSignIn),
          ),
        ),
        ?errorLine,
        if (_loadingList) const DelayedProgress(),
      ];
    }
    return [
      Gutter(child: Text(l10n.backupDriveAccount(account.email))),
      StandaloneTextButton(
        icon: AppIcons.switchAccount,
        label: l10n.driveSwitchAccount,
        onPressed: _loadingList ? null : () => _signInAndLoad(switchAccount: true),
      ),
      ?errorLine,
      if (_loadingList)
        const DelayedProgress()
      else if (backups == null)
        StandaloneTextButton(icon: AppIcons.retry, label: l10n.retryAction, onPressed: _loadBackups)
      else if (backups.isEmpty)
        Gutter(top: AppSpacing.sm, child: Text(l10n.driveNoBackups))
      else ...[
        SectionHeader.aboveCard(l10n.driveChooseBackup),
        Gutter(
          child: RadioGroup<String>(
            groupValue: _selectedId,
            onChanged: (id) => setState(() {
              _selectedId = id;
              _secretError = null;
            }),
            child: GroupCard(
              children: [
                for (final b in backups)
                  RadioRow(
                    value: b.id,
                    title: l10n.driveBackupItem(fmtBackupDateTime(b.modifiedAt), (b.sizeBytes / 1024).ceil()),
                  ),
              ],
            ),
          ),
        ),
        Gutter(
          top: AppSpacing.md,
          child: RestoreSecretField(
            controller: _secretCtl,
            guard: widget.guard,
            errorText: _secretError,
            onChanged: () => setState(() => _secretError = null),
          ),
        ),
        if (widget.hasExistingData)
          Gutter(
            top: AppSpacing.lg,
            child: SafetyNote(message: l10n.restoreReplaceNotice),
          ),
      ],
    ];
  }
}
