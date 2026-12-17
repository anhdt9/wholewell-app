import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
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
    final error = _errorText;
    // Đoạn văn đọc trước khi đồng ý: cỡ đoạn văn 15/22 (thiết kế dai-tu-giao-dien, Văn bản dài).
    final body = Theme.of(context).textTheme.bodyLarge;
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.driveConsentTitle)),
      body: BottomFade(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
          children: [
            Gutter(child: Text(l10n.driveConsentIntro, style: body)),
            Gutter(
              top: AppSpacing.md,
              child: Text(l10n.driveConsentPoint1, style: body),
            ),
            Gutter(
              top: AppSpacing.sm,
              child: Text(l10n.driveConsentPoint2, style: body),
            ),
            Gutter(
              top: AppSpacing.sm,
              bottom: AppSpacing.lg,
              child: Text(l10n.driveConsentPoint3, style: body),
            ),
            Gutter(
              child: GroupCard(
                children: [
                  CheckboxRow(
                    value: _agreed,
                    onChanged: _busy ? null : (v) => setState(() => _agreed = v),
                    title: l10n.driveConsentAgree,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      // Nút ghim đáy, khóa tới khi tích đồng ý; lỗi đăng nhập hiện ngay trên nút để luôn thấy.
      bottomNavigationBar: BottomActions(
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: FieldErrorText(error),
            ),
          FilledButton(
            onPressed: _agreed && !_busy ? _continue : null,
            child: _busy ? ButtonSpinner(semanticsLabel: l10n.driveConnecting) : Text(l10n.driveContinue),
          ),
        ],
      ),
    );
  }
}
