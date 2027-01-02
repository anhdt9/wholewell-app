/// Màn Nhắc giờ (`Tôi -> Nhắc giờ` hoặc màn xin đồng ý lần đầu sau khi đặt lịch), route `/me/reminders`.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart' show CountUnit;
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../core/push_once.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../../domain/reminder_speech.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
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
    // Ghi sau khung hình đầu: màn phía sau đang nghe cài đặt, không báo đổi trong lúc dựng.
    if (widget.firstSetupFlow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_vm.markInvited());
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onResume() async {
    final waiting = widget.firstSetupFlow && _vm.enabled && (!_vm.hasPermission || _vm.needsExactAlarms);
    await _vm.refreshPermissions();
    // Lần đầu bật: vừa cho phép thông báo, nhắc đúng giờ xong thì đóng màn như khi bật xong.
    if (waiting && mounted && _vm.hasPermission && _vm.exactAlarmsOk) Navigator.of(context).pop(true);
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

  /// Lưu một công tắc. Đang lưu thì chạm thêm ở công tắc nào cũng bỏ qua, nhưng không công tắc nào mờ đi: lưu chỉ mất
  /// một thoáng, mờ rồi sáng lại trông như nháy (chủ dự án báo 10/12/2026).
  Future<void> _save(Command<Object?> cmd, Future<void> Function() execute) async {
    if (_vm.busy) return;
    await execute();
    if (!mounted) return;
    final failed = cmd.error;
    cmd.clearResult();
    if (failed) AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  Future<void> _toggle(bool on) {
    final cmd = on ? _vm.enable : _vm.disable;
    return _save(cmd, cmd.execute);
  }

  Future<void> _toggleLowStock(bool on) => _save(_vm.setLowStock, () => _vm.setLowStock.execute(on));

  /// Bật đọc to: hỏi máy có giọng Việt không trước, thiếu thì mời tải và công tắc vẫn tắt (đặc tả doc-to-nhac-uong).
  Future<void> _toggleSpeech(bool on) async {
    if (_vm.busy) return;
    if (!on) {
      unawaited(_vm.stopSpeaking());
    } else if (!await _vm.checkVietnameseVoice()) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final open = await showConfirmDialog(
        context,
        title: l10n.speechNoVietnameseTitle,
        message: l10n.speechNoVietnameseBody,
        cancelLabel: l10n.reminderLater,
        confirmLabel: l10n.openSettingsAction,
      );
      if (open) await _vm.openVoiceSettings();
      return;
    }
    if (mounted) await _save(_vm.setSpeech, () => _vm.setSpeech.execute(on));
  }

  Future<void> _listen() async {
    if (_vm.speaking) return _vm.stopSpeaking();
    final l10n = AppLocalizations.of(context);
    final ok = await _vm.playNextReminder(
      unitLabel: l10n.countUnit,
      sample: (
        minutesOfDay: 7 * 60 + 30,
        parts: [
          ...nameSpeech(l10n.speechSampleName),
          amountSpeech(1, CountUnit.tablet, l10n.countUnit(CountUnit.tablet)),
        ],
      ),
    );
    if (!ok && mounted) AppFeedback.showSnack(context, l10n.speechFailed);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.enable, _vm.disable, _vm.setLowStock, _vm.setSpeech]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final bottom = _bottomActions(l10n);

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.meReminders)),
      body: BottomFade(
        visible: bottom != null,
        child: ListView(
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
                      onChanged: vm.enable.running ? null : (v) => setState(() => _checked = v),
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
                      // Tắt: gạt sang tắt ngay trong lúc hủy lịch nhắc, xong thì màn đổi sang lời mời bật.
                      value: !vm.disable.running,
                      onChanged: _toggle,
                    ),
                    if (vm.hasSpeech)
                      SwitchRow(
                        title: l10n.remindersSpeech,
                        subtitle: l10n.remindersSpeechHint,
                        value: vm.speechOn,
                        onChanged: _toggleSpeech,
                      ),
                    if (vm.speechOn && !vm.missingVietnamese)
                      ListRow(
                        title: l10n.speechPreview,
                        titleSemanticLabel: vm.speaking ? l10n.speechStop : null,
                        trailing: Icon(
                          vm.speaking ? AppIcons.stop : AppIcons.play,
                          color: context.dsColors.brand.color,
                        ),
                        onTap: _listen,
                      ),
                    // Thời gian biểu uống nước dùng chung công tắc nhắc giờ (đặc tả water-schedule): vào được cả khi đã tắt
                    // thẻ Nước ở Hiển thị.
                    if (vm.hasWaterSchedule)
                      ListRow(
                        title: l10n.waterScheduleTitle,
                        subtitle: switch (vm.waterSchedule) {
                          null => l10n.remindersWaterNone,
                          final w when w.enabled => l10n.remindersWaterOn(w.slots.length),
                          _ => l10n.remindersWaterOff,
                        },
                        trailing: const Chevron(),
                        onTap: () => context.pushOnce<void>(AppRoutes.waterSchedule),
                      ),
                    // Lịch tập (thiết kế planner, đợt 4): bật tắt nhắc từng lịch ở màn Lịch tập.
                    ListRow(
                      title: l10n.planListTitle,
                      trailing: const Chevron(),
                      onTap: () => context.pushOnce<void>(AppRoutes.workoutPlans),
                    ),
                  ],
                ),
              ),
              if (vm.missingVietnamese || vm.missingEnglish)
                Gutter(
                  top: AppSpacing.sm,
                  child: NoticeCard(
                    tone: NoticeTone.warning,
                    message: vm.missingVietnamese ? l10n.speechMissingVietnamese : l10n.speechMissingEnglish,
                    actions: [OutlinedButton(onPressed: vm.openVoiceSettings, child: Text(l10n.speechGetVoices))],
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
                      onChanged: _toggleLowStock,
                    ),
                  ],
                ),
              ),
            ],
            // Chưa bật thì app chưa xin quyền lần nào: nút "Bật nhắc giờ" sẽ xin, không báo trước (chủ dự án duyệt
            // 10/12/2026).
            if (vm.enabled && !vm.hasPermission)
              Gutter(
                top: AppSpacing.md,
                child: NoticeCard(
                  tone: NoticeTone.warning,
                  message: l10n.remindersNoPermission,
                  // Lần đầu bật thì nút nằm ở đáy.
                  actions: [
                    if (!widget.firstSetupFlow)
                      OutlinedButton(onPressed: vm.openSystemSettings, child: Text(l10n.openSettingsAction)),
                  ],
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
      ),
      bottomNavigationBar: bottom,
    );
  }

  /// Nút ghim đáy. Chưa bật: nút bật, khóa tới khi tích đồng ý. Lần đầu bật mà máy chưa cho nhắc đúng giờ: xin thêm.
  /// Chỉ khóa trong lúc đang bật: lúc lưu công tắc hay lúc tắt nhắc giờ sắp xong (màn đã đổi), nút không mờ đi rồi sáng lại.
  Widget? _bottomActions(AppLocalizations l10n) {
    final vm = _vm;
    final enabling = vm.enable.running;
    if (!vm.enabled) {
      return BottomActions(
        children: [
          FilledButton(onPressed: _checked && !enabling ? _enableFirstTime : null, child: Text(l10n.remindersEnable)),
          if (widget.firstSetupFlow)
            TextButton(
              onPressed: enabling ? null : () => Navigator.of(context).pop(false),
              child: Text(l10n.reminderLater),
            ),
        ],
      );
    }
    if (!widget.firstSetupFlow) return null;
    // Vừa bật mà người dùng từ chối quyền thông báo: vẫn phải có lối đi tiếp.
    if (!vm.hasPermission) {
      return BottomActions(
        children: [
          FilledButton(onPressed: vm.openSystemSettings, child: Text(l10n.openSettingsAction)),
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.reminderLater)),
        ],
      );
    }
    if (!vm.needsExactAlarms) return null;
    return BottomActions(
      children: [
        FilledButton(onPressed: vm.openExactAlarmSettings, child: Text(l10n.remindersAllowExact)),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.reminderLater)),
      ],
    );
  }
}
