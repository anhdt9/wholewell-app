import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../view_models/backup_view_model.dart';

/// Màn đồng ý riêng trước khi bật sao lưu Google Drive (`consents.kind = 'drive'`), route `/backup/drive-consent`.
class DriveConsentScreen extends StatefulWidget {
  const DriveConsentScreen({super.key, required this.viewModel});

  final BackupViewModel viewModel;

  @override
  State<DriveConsentScreen> createState() => _DriveConsentScreenState();
}

class _DriveConsentScreenState extends State<DriveConsentScreen> {
  bool _agreed = false;
  bool _busy = false;
  String? _errorText;

  void _fail(String message) => setState(() {
    _busy = false;
    _errorText = message;
  });

  Future<void> _continue() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final vm = widget.viewModel;
    await vm.signInDrive.execute(false);
    if (!mounted) return;
    switch (vm.signInDrive.result) {
      case Ok<DriveSignInResult>(value: DriveSignInResult.signedIn):
        await vm.grantDriveConsent.execute();
        if (!mounted) return;
        if (vm.grantDriveConsent.error) {
          _fail(l10n.driveConsentSaveFailed);
          return;
        }
        context.pushReplacement(AppRoutes.backupDriveCreate);
      case Ok<DriveSignInResult>(value: DriveSignInResult.cancelled):
        setState(() => _busy = false);
      case Ok<DriveSignInResult>(value: DriveSignInResult.failed):
        _fail(l10n.driveSignInFailed);
      case Ok<DriveSignInResult>(value: DriveSignInResult.networkError) || Err<DriveSignInResult>() || null:
        _fail(l10n.driveConnectFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.driveConsentTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.driveConsentIntro),
          const SizedBox(height: 12),
          Text(l10n.driveConsentPoint1),
          const SizedBox(height: 6),
          Text(l10n.driveConsentPoint2),
          const SizedBox(height: 6),
          Text(l10n.driveConsentPoint3),
          const SizedBox(height: 16),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _agreed,
            onChanged: _busy ? null : (v) => setState(() => _agreed = v ?? false),
            title: Text(l10n.driveConsentAgree),
          ),
          if (_errorText != null) ...[const SizedBox(height: 8), Text(_errorText!, style: TextStyle(color: cs.error))],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _agreed && !_busy ? _continue : null,
            child: _busy
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Text(l10n.driveConnecting),
                    ],
                  )
                : Text(l10n.driveContinue),
          ),
        ],
      ),
    );
  }
}
