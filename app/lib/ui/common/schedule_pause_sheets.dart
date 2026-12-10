/// Bảng Tạm dừng lịch uống và bảng sản phẩm đang tạm dừng (đặc tả planner, đợt 1), mở từ Thời gian biểu và từ Chi tiết
/// sản phẩm.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import 'common_widgets.dart';
import 'form_dialog.dart';
import 'ul_warning_sheet.dart';
import 'view_models/schedule_pause_view_model.dart';

/// Ngày uống lại viết giữa câu: "thứ bảy 12/12". Ngày chưa rõ ([isIndefiniteResume]) không bao giờ hiện ra: ghi "Chưa rõ"
/// (các câu có chữ "uống lại từ {ngày}" dùng bản riêng cho trường hợp này).
String resumeDayText(AppLocalizations l10n, String day) =>
    isIndefiniteResume(day) ? l10n.pauseResumeUnknownValue : dayWithWeekdayInline(l10n, day, clock.now());

/// "Tạm dừng, uống lại từ {ngày}" hay "Tạm dừng, chưa rõ ngày uống lại".
String pausedUntilText(AppLocalizations l10n, String day) =>
    isIndefiniteResume(day) ? l10n.pausedUnknown : l10n.pausedUntil(resumeDayText(l10n, day));

/// "Uống lại từ {ngày}" hay "Chưa rõ ngày uống lại".
String resumeFromText(AppLocalizations l10n, String day) =>
    isIndefiniteResume(day) ? l10n.timetableResumeUnknown : l10n.timetableResumeFrom(resumeDayText(l10n, day));

/// Câu báo sau khi tạm dừng hay đổi ngày.
String pauseDoneText(AppLocalizations l10n, String day) =>
    isIndefiniteResume(day) ? l10n.pauseDoneUnknown : l10n.pauseDone(resumeDayText(l10n, day));

/// Từ chừng này sản phẩm có thể tạm dừng trở lên thì bảng Tạm dừng mở sẵn dạng hết màn.
const _expandFromProducts = 4;

/// Ô tích của Material rộng 40 dp, hình vuông thấy được 18 dp nằm giữa; biểu tượng của dòng ngày rộng 24 dp.
const double _checkboxSize = 40;
const double _checkboxBox = 18;
const double _iconSize = 24;

/// Phần thừa mỗi bên của hình vuông trong ô tích: lùi lề phải chừng này thì hình vuông thẳng hàng với cây bút.
const double _checkboxInset = (_checkboxSize - _checkboxBox) / 2;

/// Lề trái của dòng ô tích trong danh sách: tâm hình vuông trùng tâm biểu tượng lịch ở dòng ngày (chủ dự án 07/12/2026).
const double _listCheckStart = AppSpacing.lg + (_iconSize - _checkboxSize) / 2;

/// Dòng ô tích của danh sách sản phẩm: hình vuông cùng cột với biểu tượng lịch, chữ cùng cột với chữ "Uống lại từ".
const _listCheckPadding = EdgeInsetsDirectional.only(start: _listCheckStart, end: AppSpacing.lg);

/// Khoảng từ ô tích đến chữ: chữ dòng ngày bắt đầu sau biểu tượng 24 dp và khoảng [AppSize.rowGap]; ô tích rộng hơn
/// biểu tượng nên khoảng ngắn lại phần ô tích thò ra bên phải.
const double _listCheckGap = AppSize.rowGap - (_checkboxSize - _iconSize) / 2;

Widget _sheetTitle(BuildContext context, String text) => Gutter(
  bottom: AppSpacing.sm,
  child: Text(text, style: Theme.of(context).textTheme.titleLarge),
);

/// Mở bảng tạm dừng với [preselected] đã tích; tạm dừng xong thì báo ngày uống lại.
Future<void> showPauseSheet(
  BuildContext context,
  SchedulePauseViewModel viewModel, {
  Set<int> preselected = const {},
}) async {
  viewModel.startPause(preselected);
  // Tạo một lần: bên gọi hủy ViewModel khi bảng vừa đóng, bảng đang trượt xuống không được đăng ký nghe lại.
  final changes = Listenable.merge([viewModel, viewModel.pause]);
  final message = await showDsBottomSheet<String>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    // Từ chừng này sản phẩm trở lên bảng nửa màn sẽ giấu bớt danh sách: mở sẵn dạng hết màn để thấy đủ ngay (chủ dự án
    // 07/12/2026, thay thanh cuộn luôn hiện vì bảng có hai chế độ nên thanh cuộn không giúp được gì).
    initiallyExpanded: viewModel.pausable.length >= _expandFromProducts,
    header: (ctx) => _sheetTitle(ctx, AppLocalizations.of(ctx).pauseTitle),
    builder: (ctx) => ListenableBuilder(
      listenable: changes,
      builder: (ctx, _) => AbsorbPointer(absorbing: viewModel.pause.running, child: _PauseForm(viewModel)),
    ),
    actions: (ctx) => ListenableBuilder(
      listenable: changes,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx);
        final running = viewModel.pause.running;
        return FilledButton(
          onPressed: viewModel.canPause && !running ? () => _pause(ctx, viewModel) : null,
          child: running ? ButtonSpinner(semanticsLabel: l10n.pauseAction) : Text(l10n.pauseAction),
        );
      },
    ),
  );
  if (message != null && context.mounted) AppFeedback.showSnack(context, message);
}

Future<void> _pause(BuildContext context, SchedulePauseViewModel vm) async {
  final l10n = AppLocalizations.of(context);
  final day = vm.resumeDay;
  await vm.pause.execute();
  if (!context.mounted) return;
  if (vm.pause.error) {
    await showSaveFailedDialog(context);
    return;
  }
  Navigator.pop(context, pauseDoneText(l10n, day));
}

class _PauseForm extends StatelessWidget {
  const _PauseForm(this.vm);

  final SchedulePauseViewModel vm;

  Future<void> _pickDate(BuildContext context) async {
    // Chạm dòng ngày thì không còn "chưa biết ngày uống lại": ngày thật thắng, huỷ ô chọn vẫn giữ ngày đã điền sẵn.
    if (vm.resumeUnknown) vm.setResumeUnknown(false);
    final picked = await pickDate(context, initial: vm.resumeDate, first: vm.firstResumeDate, last: vm.lastResumeDate);
    if (picked != null) vm.setResumeDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(
          bottom: AppSpacing.sm,
          child: Text(l10n.pauseBody, style: muted),
        ),
        // Ngày uống lại đứng trên danh sách: bảng mở nửa màn, danh sách dài đẩy dòng này ra ngoài tầm nhìn.
        // Tích "Chưa biết ngày uống lại": dòng ngày mờ đi và ghi "Chưa rõ", chạm vào vẫn chọn được ngày.
        Opacity(
          opacity: vm.resumeUnknown ? 0.6 : 1,
          child: ValueTile(
            icon: Symbols.event,
            label: l10n.pauseResumeDate,
            value: resumeDayText(l10n, vm.resumeDay),
            onTap: () => _pickDate(context),
          ),
        ),
        // Ngay dưới ngày uống lại, tách khỏi danh sách sản phẩm (nó là tùy chọn của ngày, không phải một sản phẩm): chữ rồi ô
        // tích, neo lề phải sao cho hình vuông ô tích thẳng hàng với cây bút ở dòng trên.
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.trailing,
          visualDensity: VisualDensity.compact,
          contentPadding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.lg - _checkboxInset),
          title: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(l10n.pauseResumeUnknown, style: muted),
          ),
          value: vm.resumeUnknown,
          onChanged: (v) => vm.setResumeUnknown(v ?? false),
        ),
        const Divider(height: 1),
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: _listCheckPadding,
          horizontalTitleGap: _listCheckGap,
          title: Text(l10n.pauseAll),
          value: vm.allSelected,
          onChanged: (v) => vm.selectAll(v ?? false),
        ),
        for (final p in vm.pausable)
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: _listCheckPadding,
            horizontalTitleGap: _listCheckGap,
            title: Text(p.name),
            value: vm.isSelected(p.id),
            onChanged: (v) => vm.setSelected(p.id, v ?? false),
          ),
        Gutter(
          top: AppSpacing.sm,
          child: Text(l10n.pauseTodayNote, style: muted),
        ),
      ],
    );
  }
}

/// Mở bảng của sản phẩm đang tạm dừng [group]: uống lại từ hôm nay, đổi ngày uống lại, xóa lịch.
Future<void> showPausedSheet(BuildContext context, SchedulePauseViewModel viewModel, PausedGroup group) async {
  final name = viewModel.productOf(group.productId)?.name ?? '';
  final changes = Listenable.merge([viewModel, viewModel.resume, viewModel.reschedule, viewModel.remove]);
  final message = await showDsBottomSheet<String>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    header: (ctx) => _sheetTitle(ctx, name),
    builder: (ctx) =>
        ListenableBuilder(listenable: changes, builder: (ctx, _) => _PausedActions(viewModel, group, name)),
  );
  // Xóa lịch đóng bảng không kèm câu báo.
  if (message != null && message.isNotEmpty && context.mounted) AppFeedback.showSnack(context, message);
}

class _PausedActions extends StatelessWidget {
  const _PausedActions(this.vm, this.group, this.name);

  final SchedulePauseViewModel vm;
  final PausedGroup group;
  final String name;

  bool get _busy => vm.resume.running || vm.reschedule.running || vm.remove.running;

  /// Đóng bảng với [message] khi [command] xong; lỗi thì ở lại và báo.
  Future<void> _finish(BuildContext context, Command<int> command, String Function() message) async {
    if (!context.mounted) return;
    if (command.error) {
      await showSaveFailedDialog(context);
      return;
    }
    Navigator.pop(context, message());
  }

  Future<void> _resume(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final flags = vm.resumeUlFlags(group);
    if (flags.isNotEmpty) {
      final ok = await showUlWarningSheet(
        context,
        flags: flags,
        pack: vm.pack,
        caution: vm.caution,
        backLabel: l10n.cancelAction,
        confirmLabel: l10n.resumeAnyway,
      );
      if (!ok || !context.mounted) return;
    }
    await vm.resume.execute(group);
    if (!context.mounted) return;
    await _finish(context, vm.resume, () {
      final later = vm.resume.result;
      return later is Ok<int> && later.value > 0 ? l10n.resumeDoneTomorrow : l10n.resumeDone;
    });
  }

  Future<void> _reschedule(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    // Chưa rõ ngày: ô chọn mở ở ngày điền sẵn (ngày thật của nhóm không có).
    final current = isIndefiniteResume(group.resumeDay) ? vm.resumeDate : DateTime.parse(group.resumeDay);
    final picked = await pickDate(
      context,
      initial: current.isBefore(vm.firstResumeDate) ? vm.firstResumeDate : current,
      first: vm.firstResumeDate,
      last: vm.lastResumeDate,
    );
    if (picked == null || !context.mounted) return;
    final day = dayKey(picked);
    if (day == group.resumeDay) return;
    await vm.reschedule.execute((group: group, resumeDay: day));
    if (!context.mounted) return;
    await _finish(context, vm.reschedule, () => pauseDoneText(l10n, day));
  }

  Future<void> _delete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.pausedDeleteTitle(name),
      message: l10n.pausedDeleteBody,
      confirmLabel: l10n.scheduleEndAction,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await vm.remove.execute(group);
    if (!context.mounted) return;
    await _finish(context, vm.remove, () => '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AbsorbPointer(
      absorbing: _busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gutter(
            bottom: AppSpacing.sm,
            child: Text(
              pausedUntilText(l10n, group.resumeDay),
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          ListTile(
            leading: const Icon(Symbols.play_arrow),
            title: Text(l10n.resumeToday),
            trailing: _busy ? const ButtonSpinner() : null,
            onTap: () => _resume(context),
          ),
          ListTile(
            leading: const Icon(Symbols.event),
            title: Text(isIndefiniteResume(group.resumeDay) ? l10n.resumeSetDate : l10n.resumeChangeDate),
            onTap: () => _reschedule(context),
          ),
          DestructiveTile(label: l10n.scheduleEndAction, onPressed: () => _delete(context)),
        ],
      ),
    );
  }
}
