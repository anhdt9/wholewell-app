/// Màn Giờ trong ngày (`Tôi -> Giờ trong ngày` hoặc bước xác nhận lần đầu khi Đặt lịch), hộp thoại toàn màn hình
/// (K3), route `/me/day-times`. Mở từ Tôi thì "Lưu" chỉ hiện khi đã đổi, lưu xong báo đã lưu (chủ dự án yêu cầu
/// 04/12/2026).
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../view_models/day_times_view_model.dart';

class DayTimesScreen extends StatefulWidget {
  const DayTimesScreen({super.key, required this.viewModel, this.onboardingFlow = false});

  final DayTimesViewModel viewModel;

  /// Bước xác nhận lần đầu: nút trên thanh là "Tiếp tục", lưu xong trả `true`.
  final bool onboardingFlow;

  @override
  State<DayTimesScreen> createState() => _DayTimesScreenState();
}

class _DayTimesScreenState extends State<DayTimesScreen> {
  DayTimesViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  Future<void> _pickTime(int current, DayTimesSettings Function(DayTimesSettings s, int minutes) apply) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null && mounted) _vm.update((s) => apply(s, picked.hour * 60 + picked.minute));
  }

  Future<void> _save() async {
    if (!_vm.loaded || _vm.save.running) return;
    await _vm.save.execute();
    if (!mounted || _vm.save.result == null) return;
    final ok = _vm.save.completed;
    _vm.save.clearResult();
    if (!ok) {
      await showSaveFailedDialog(context);
      return;
    }
    // Bước xác nhận lần đầu đi tiếp sang Đặt lịch, không cần báo.
    if (!widget.onboardingFlow) AppFeedback.showSnack(context, AppLocalizations.of(context).dayTimesSaved);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = _vm.draft;

    Widget time(
      String label,
      DuotoneIconData icon,
      int minutes,
      DayTimesSettings Function(DayTimesSettings s, int m) apply,
    ) => _TimeRow(
      leading: IconBadge(icon, tone: context.dsColors.brand),
      label: label,
      minutes: minutes,
      onTap: () => _pickTime(minutes, apply),
    );

    Widget meal(
      String label,
      bool on,
      int minutes,
      DayTimesSettings Function(DayTimesSettings s, bool on) toggle,
      DayTimesSettings Function(DayTimesSettings s, int m) apply,
    ) => _TimeRow(
      leading: Checkbox(value: on, semanticLabel: label, onChanged: (v) => _vm.update((s) => toggle(s, v ?? false))),
      label: label,
      minutes: minutes,
      // Bữa bỏ chọn: giờ mờ, không có bút chì; chạm dòng là bật lại.
      enabled: on,
      onTap: on ? () => _pickTime(minutes, apply) : () => _vm.update((s) => toggle(s, true)),
    );

    return FormDialog(
      title: l10n.meDayTimes,
      confirmLabel: widget.onboardingFlow ? l10n.dayTimesConfirmContinue : null,
      // Bước xác nhận lần đầu luôn cần "Tiếp tục", kể cả khi giữ giờ mặc định.
      showConfirm: widget.onboardingFlow || _vm.hasChanges,
      onConfirm: _save,
      busy: _vm.save.running,
      hasChanges: () => _vm.hasChanges,
      body: !_vm.loaded
          ? const DelayedProgress()
          : SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Gutter(
                    bottom: AppSpacing.md,
                    child: Text(
                      widget.onboardingFlow ? l10n.dayTimesConfirmIntro : l10n.dayTimesIntro,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  Gutter(
                    child: GroupCard(
                      children: [
                        time(l10n.dayTimesWake, AppDuotone.wakeUp, s.wake, (s, v) => s.copyWith(wake: v)),
                        meal(
                          l10n.dayTimesBreakfast,
                          s.hasBreakfast,
                          s.breakfast,
                          (s, v) => s.copyWith(hasBreakfast: v),
                          (s, v) => s.copyWith(breakfast: v),
                        ),
                        meal(
                          l10n.dayTimesLunch,
                          s.hasLunch,
                          s.lunch,
                          (s, v) => s.copyWith(hasLunch: v),
                          (s, v) => s.copyWith(lunch: v),
                        ),
                        meal(
                          l10n.dayTimesDinner,
                          s.hasDinner,
                          s.dinner,
                          (s, v) => s.copyWith(hasDinner: v),
                          (s, v) => s.copyWith(dinner: v),
                        ),
                        time(l10n.dayTimesSleep, AppDuotone.sleep, s.sleep, (s, v) => s.copyWith(sleep: v)),
                      ],
                    ),
                  ),
                  if (_vm.allMealsOff)
                    Gutter(
                      top: AppSpacing.md,
                      child: SafetyNote(message: l10n.dayTimesAllMealsOff),
                    ),
                ],
              ),
            ),
    );
  }
}

/// Một dòng giờ trong thẻ nhóm: ô biểu tượng hoặc ô chọn ở đầu (cùng cột 32 dp), nhãn, giờ ở đuôi (chữ lớn thì giờ
/// xuống dòng phụ).
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.leading,
    required this.label,
    required this.minutes,
    required this.onTap,
    this.enabled = true,
  });

  final Widget leading;
  final String label;
  final int minutes;
  final VoidCallback onTap;

  /// false: bữa đang bỏ chọn, giờ mờ.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final color = !enabled ? theme.colorScheme.onSurface.withValues(alpha: 0.38) : null;
    final time = Text(
      formatMinutesHhMm(minutes),
      style: tabularNumberStyle(theme.textTheme.bodyMedium).copyWith(color: color),
    );
    // Giờ mờ được báo là đang tắt cho trình đọc màn hình.
    final value = !enabled ? Semantics(container: true, enabled: false, child: time) : time;
    return ListRow(
      leading: leading,
      title: label,
      subtitleWidget: large ? value : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!large) value,
          // Chạm mở bộ chọn giờ, không mở màn khác: bút chì thay mũi tên (chủ dự án góp ý 06/12/2026).
          if (enabled) ...[const SizedBox(width: AppSpacing.sm), const Icon(AppIcons.edit)],
        ],
      ),
      trailingOverhang: enabled ? AppSize.iconInset : 0,
      onTap: onTap,
    );
  }
}
