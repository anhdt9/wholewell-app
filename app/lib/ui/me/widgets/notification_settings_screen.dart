/// Màn Nhắc giờ (`Tôi -> Nhắc giờ` hoặc màn xin đồng ý lần đầu sau khi đặt lịch), route `/me/reminders`.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/notification_settings_view_model.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, required this.viewModel, this.firstSetupFlow = false});

  final NotificationSettingsViewModel viewModel;

  /// Màn xin đồng ý lần đầu: có nút "Để sau" (trả `false`); bật được thì trả `true`.
  final bool firstSetupFlow;

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _checked = false;

  // Quay lại từ cài đặt của máy thì đọc lại quyền (rà soát UX 04/12/2026, mục 8).
  late final AppLifecycleListener _lifecycle;

  NotificationSettingsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_vm.refreshPermissions()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _enableFirstTime() async {
    await _vm.enable.execute();
    if (!mounted) return;
    final res = _vm.enable.result;
    _vm.enable.clearResult();
    if (res case Ok(value: true) when widget.firstSetupFlow) {
      Navigator.of(context).pop(true);
    } else if (res is Err) {
      AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
    }
  }

  Future<void> _toggle(bool on) async {
    final cmd = on ? _vm.enable : _vm.disable;
    await cmd.execute();
    if (!mounted) return;
    final failed = cmd.error;
    cmd.clearResult();
    if (failed) AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  Future<void> _toggleShowDetails(bool v) async {
    await _vm.setShowDetails.execute(v);
    if (!mounted) return;
    final failed = _vm.setShowDetails.error;
    _vm.setShowDetails.clearResult();
    if (failed) AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_vm, _vm.enable, _vm.disable, _vm.setShowDetails]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final busy = vm.busy;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.meReminders)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          Gutter(top: AppSpacing.sm, child: Text(l10n.remindersIntro)),
          Gutter(
            top: AppSpacing.md,
            bottom: AppSpacing.md,
            child: Text(l10n.remindersPrivacyNotes, style: t.bodySmall),
          ),
          if (!vm.enabled)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: _checked,
              onChanged: busy ? null : (v) => setState(() => _checked = v ?? false),
              title: Text(l10n.remindersConsent),
            )
          else ...[
            SwitchListTile(title: Text(l10n.remindersSwitch), value: true, onChanged: busy ? null : _toggle),
            SwitchListTile(
              title: Text(l10n.remindersShowDetails),
              subtitle: Text(l10n.remindersShowDetailsExample),
              value: vm.showDetails,
              onChanged: busy ? null : _toggleShowDetails,
            ),
            if (vm.showDetails)
              Gutter(
                top: AppSpacing.sm,
                child: NoticeCard(tone: NoticeTone.warning, message: l10n.remindersShowDetailsWarning),
              ),
          ],
          if (!vm.hasPermission)
            Gutter(
              top: AppSpacing.md,
              child: NoticeCard(
                tone: NoticeTone.warning,
                message: l10n.remindersNoPermission,
                actions: [TextButton(onPressed: vm.openSystemSettings, child: Text(l10n.openSettingsAction))],
              ),
            ),
          if (vm.enabled && vm.hasPermission && !vm.exactAlarmsOk)
            Gutter(
              top: AppSpacing.md,
              child: SafetyNote(message: l10n.remindersInexact),
            ),
        ],
      ),
      // Chưa bật: nút chính ghim đáy, khóa tới khi tích đồng ý.
      bottomNavigationBar: vm.enabled
          ? null
          : BottomActions(
              children: [
                FilledButton(onPressed: _checked && !busy ? _enableFirstTime : null, child: Text(l10n.remindersEnable)),
                if (widget.firstSetupFlow)
                  TextButton(
                    onPressed: busy ? null : () => Navigator.of(context).pop(false),
                    child: Text(l10n.reminderLater),
                  ),
              ],
            ),
    );
  }
}
