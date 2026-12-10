/// Màn Nhắc giờ (`Tôi -> Nhắc giờ` hoặc màn xin đồng ý lần đầu sau khi đặt lịch), route `/me/reminders`.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/notification_settings_view_model.dart';
import '../../core/system_bar_padding.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, required this.viewModel, this.firstSetupFlow = false});

  final NotificationSettingsViewModel viewModel;

  /// Màn xin đồng ý lần đầu: có nút "Để sau" (trả `false`); bật được thì trả `true`. Máy chưa cho nhắc đúng giờ thì ở
  /// lại xin thêm rồi mới đóng.
  final bool firstSetupFlow;

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _checked = false;

  // Quay lại từ cài đặt của máy thì đọc lại quyền (rà soát UX 04/12/2026, mục 8).
  late final AppLifecycleListener _lifecycle;

  NotificationSettingsViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_onResume()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onResume() async {
    final waitingForExact = widget.firstSetupFlow && _vm.needsExactAlarms;
    await _vm.refreshPermissions();
    // Lần đầu bật: vừa cho phép nhắc đúng giờ xong thì đóng màn như khi bật xong.
    if (waitingForExact && mounted && _vm.exactAlarmsOk) Navigator.of(context).pop(true);
  }

  Future<void> _enableFirstTime() async {
    await _vm.enable.execute();
    if (!mounted) return;
    final res = _vm.enable.result;
    _vm.enable.clearResult();
    if (res case Ok(value: true) when widget.firstSetupFlow) {
      if (_vm.exactAlarmsOk) Navigator.of(context).pop(true);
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

  Future<void> _toggleLowStock(bool on) async {
    await _vm.setLowStock.execute(on);
    if (!mounted) return;
    final failed = _vm.setLowStock.error;
    _vm.setLowStock.clearResult();
    if (failed) AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.enable, _vm.disable, _vm.setShowDetails, _vm.setLowStock]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final busy = vm.busy;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.meReminders)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
        children: [
          // Chưa bật: lời giới thiệu và ba lưu ý quyền riêng tư là lời người dùng đọc trước khi đồng ý. Đã bật: ba ý này
          // nằm ở dòng phụ từng công tắc, không nói lặp ở đầu màn (chủ dự án thấy lộn xộn 06/12/2026).
          if (!vm.enabled) ...[
            Gutter(
              top: AppSpacing.sm,
              child: Text(l10n.remindersIntro, style: t.bodyLarge),
            ),
            Gutter(
              top: AppSpacing.md,
              bottom: AppSpacing.md,
              child: Text(l10n.remindersPrivacyNotes, style: t.bodySmall),
            ),
            Gutter(
              child: GroupCard(
                children: [
                  CheckboxRow(
                    value: _checked,
                    onChanged: busy ? null : (v) => setState(() => _checked = v),
                    title: l10n.remindersConsent,
                  ),
                ],
              ),
            ),
          ] else ...[
            SectionHeader.aboveCard(l10n.remindersGroupReminder, top: AppSpacing.sm),
            Gutter(
              child: GroupCard(
                dividerInset: GroupCard.textRowTextInset,
                children: [
                  SwitchRow(
                    title: l10n.remindersSwitch,
                    subtitle: l10n.remindersSwitchHint,
                    value: true,
                    onChanged: busy ? null : _toggle,
                  ),
                  SwitchRow(
                    title: l10n.remindersShowDetails,
                    subtitle: l10n.remindersShowDetailsExample,
                    value: vm.showDetails,
                    onChanged: busy ? null : _toggleShowDetails,
                  ),
                ],
              ),
            ),
            // Không có thẻ cảnh báo khi bật: lời giải thích của công tắc đã nói màn hình khóa hiện gì (chủ dự án bỏ thẻ
            // 09/12/2026).
            SectionHeader.aboveCard(l10n.remindersGroupOther),
            Gutter(
              child: GroupCard(
                children: [
                  SwitchRow(
                    title: l10n.remindersLowStock,
                    subtitle: l10n.remindersLowStockHint,
                    value: vm.lowStockNotice,
                    onChanged: busy ? null : _toggleLowStock,
                  ),
                ],
              ),
            ),
          ],
          if (!vm.hasPermission)
            Gutter(
              top: AppSpacing.md,
              child: NoticeCard(
                tone: NoticeTone.warning,
                message: l10n.remindersNoPermission,
                actions: [OutlinedButton(onPressed: vm.openSystemSettings, child: Text(l10n.openSettingsAction))],
              ),
            ),
          if (vm.needsExactAlarms)
            Gutter(
              top: AppSpacing.md,
              child: NoticeCard(
                tone: NoticeTone.warning,
                message: l10n.remindersInexact,
                // Lần đầu bật thì nút nằm ở đáy.
                actions: [
                  if (!widget.firstSetupFlow)
                    OutlinedButton(onPressed: vm.openExactAlarmSettings, child: Text(l10n.remindersAllowExact)),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: _bottomActions(l10n),
    );
  }

  /// Nút ghim đáy. Chưa bật: nút bật, khóa tới khi tích đồng ý. Lần đầu bật mà máy chưa cho nhắc đúng giờ: xin thêm.
  Widget? _bottomActions(AppLocalizations l10n) {
    final vm = _vm;
    final busy = vm.busy;
    if (!vm.enabled) {
      return BottomActions(
        children: [
          FilledButton(onPressed: _checked && !busy ? _enableFirstTime : null, child: Text(l10n.remindersEnable)),
          if (widget.firstSetupFlow)
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: Text(l10n.reminderLater),
            ),
        ],
      );
    }
    if (!widget.firstSetupFlow || !vm.needsExactAlarms) return null;
    return BottomActions(
      children: [
        FilledButton(onPressed: busy ? null : vm.openExactAlarmSettings, child: Text(l10n.remindersAllowExact)),
        TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(true), child: Text(l10n.reminderLater)),
      ],
    );
  }
}
