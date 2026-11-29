/// Màn Nhắc giờ (`Tôi -> Nhắc giờ` hoặc màn xin đồng ý lần đầu sau khi đặt lịch), route `/me/reminders`.
library;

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

  NotificationSettingsViewModel get _vm => widget.viewModel;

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
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.remindersIntro),
          const SizedBox(height: 12),
          Text(l10n.remindersPrivacyNotes, style: t.bodySmall),
          const SizedBox(height: 16),
          if (!vm.enabled) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _checked,
              onChanged: busy ? null : (v) => setState(() => _checked = v ?? false),
              title: Text(l10n.remindersConsent),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _checked && !busy ? _enableFirstTime : null, child: Text(l10n.remindersEnable)),
            if (widget.firstSetupFlow)
              TextButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(false),
                child: Text(l10n.reminderLater),
              ),
          ] else ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.remindersSwitch),
              value: true,
              onChanged: busy ? null : _toggle,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.remindersShowDetails),
              subtitle: Text(l10n.remindersShowDetailsExample),
              value: vm.showDetails,
              onChanged: busy ? null : _toggleShowDetails,
            ),
            if (vm.showDetails) ...[const SizedBox(height: 8), SafetyNote(message: l10n.remindersShowDetailsWarning)],
          ],
          if (!vm.hasPermission) ...[
            const SizedBox(height: 12),
            SafetyNote(message: l10n.remindersNoPermission),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: vm.openSystemSettings,
              icon: const Icon(LucideIcons.settings),
              label: Text(l10n.openSettingsAction),
            ),
          ],
          if (vm.enabled && vm.hasPermission && !vm.exactAlarmsOk) ...[
            const SizedBox(height: 12),
            SafetyNote(message: l10n.remindersInexact),
          ],
        ],
      ),
    );
  }
}
