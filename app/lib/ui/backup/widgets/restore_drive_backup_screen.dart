import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../view_models/backup_view_model.dart';
import 'backup_radio_row.dart';
import 'backup_texts.dart';
import 'restore_backup_screen.dart';

/// Màn Khôi phục từ Google Drive (không hỏi màn đồng ý bật Drive): route con `restore-drive` của Chào mừng, màn lỗi
/// khóa và `/backup`.
class RestoreDriveBackupScreen extends StatefulWidget {
  const RestoreDriveBackupScreen({super.key, required this.viewModel, required this.hasExistingData});

  final BackupViewModel viewModel;
  final bool hasExistingData;

  @override
  State<RestoreDriveBackupScreen> createState() => _RestoreDriveBackupScreenState();
}

class _RestoreDriveBackupScreenState extends State<RestoreDriveBackupScreen> {
  List<CloudBackupInfo>? _backups;
  String? _selectedId;
  final _secretCtl = TextEditingController();
  bool _obscure = true;
  bool _loadingList = false;
  bool _busy = false;
  String? _errorText;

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
    _errorText = AppLocalizations.of(context).driveConnectFailed;
  });

  Future<void> _signInAndLoad({bool switchAccount = false}) async {
    if (_loadingList || _busy) return;
    setState(() {
      _loadingList = true;
      _errorText = null;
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
      _errorText = null;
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
    if (_busy) return;
    final id = _selectedId;
    if (id == null || _secretCtl.text.trim().isEmpty) return;
    if (widget.hasExistingData && !await confirmReplaceData(context)) return;
    if (!mounted) return;

    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    await _vm.restoreFromDrive.execute((backupId: id, secret: _secretCtl.text.trim()));
    if (!mounted) return;
    switch (_vm.restoreFromDrive.result) {
      case Ok<RestoreResult>(value: RestoreResult.succeeded):
        finishRestore(context);
      case Ok<RestoreResult>(:final value):
        setState(() {
          _busy = false;
          _errorText = restoreResultMessage(l10n, value);
        });
      case Err<RestoreResult>() || null:
        setState(() {
          _busy = false;
          _errorText = l10n.driveConnectFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.driveRestoreTitle)),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final acc = _vm.driveAccount;
          final backups = _backups;
          final canRestore =
              !_busy && !_loadingList && acc != null && _selectedId != null && _secretCtl.text.trim().isNotEmpty;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (acc == null) ...[
                Text(l10n.driveRestoreSignInHint),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: _loadingList ? null : _signInAndLoad,
                  icon: const Icon(LucideIcons.logIn),
                  label: Text(l10n.driveSignIn),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(child: Text(l10n.backupDriveAccount(acc.email), style: t.bodyMedium)),
                    TextButton(
                      onPressed: _busy || _loadingList ? null : () => _signInAndLoad(switchAccount: true),
                      child: Text(l10n.driveSwitchAccount),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loadingList)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Column(
                      children: [
                        LoadingSkeletonBox(height: 52),
                        SizedBox(height: AppSpacing.sm),
                        LoadingSkeletonBox(height: 52),
                      ],
                    ),
                  )
                else if (backups == null || backups.isEmpty)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l10n.driveNoBackups))
                else ...[
                  Text(l10n.driveChooseBackup, style: t.titleSmall),
                  const SizedBox(height: 6),
                  for (final b in backups)
                    BackupRadioRow(
                      label: l10n.driveBackupItem(fmtBackupDateTime(b.modifiedAt), (b.sizeBytes / 1024).ceil()),
                      selected: _selectedId == b.id,
                      enabled: !_busy,
                      onTap: () => setState(() {
                        _selectedId = b.id;
                        _errorText = null;
                      }),
                    ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _secretCtl,
                    enabled: !_busy,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: l10n.restoreSecretLabel,
                      suffixIcon: IconButton(
                        tooltip: _obscure ? l10n.showAction : l10n.hideAction,
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff),
                      ),
                    ),
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                  if (widget.hasExistingData) ...[const SizedBox(height: 16), const ReplaceDataNotice()],
                ],
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(_errorText!, style: TextStyle(color: cs.error)),
              ],
              if (acc != null && backups != null && backups.isNotEmpty) ...[
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: canRestore ? _restore : null,
                  child: _busy
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            const SizedBox(width: 12),
                            Text(l10n.driveDownloading),
                          ],
                        )
                      : Text(l10n.restoreAction),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
