/// Đặt lịch, Sửa lịch: hộp thoại toàn màn hình (K3); lịch vượt giới hạn thì bảng cảnh báo (K4) trước khi lưu.
library;

import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart' show doseUnits;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/ul_warning_sheet.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/edit_schedule_view_model.dart';

class EditScheduleScreen extends StatefulWidget {
  const EditScheduleScreen({super.key, required this.viewModel});

  final EditScheduleViewModel viewModel;

  @override
  State<EditScheduleScreen> createState() => _EditScheduleScreenState();
}

class _EditScheduleScreenState extends State<EditScheduleScreen> {
  /// Số khẩu phần điền sẵn: của lịch đang sửa, hoặc một khẩu phần.
  late final double _openServings = _vm.existing?.servings ?? 1.0;
  late final TextEditingController _amountCtrl = TextEditingController(
    text: fmt(doseUnits(_openServings, _vm.product.unitsPerServing)),
  );
  bool _amountInvalid = false;
  bool _saving = false;

  /// Đang xử lý một lần bấm (kể cả lúc bảng cảnh báo mở): bấm thêm không làm gì.
  bool _submitting = false;

  EditScheduleViewModel get _vm => widget.viewModel;

  /// Lượng lúc mở; đổi lượng hay tự chọn giờ thì hỏi "Bỏ thay đổi?" khi đóng (đặc tả audit-ux-2026-12, mục B).
  late final String _initialAmount;

  @override
  void initState() {
    super.initState();
    _initialAmount = _amountCtrl.text;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  /// Số khẩu phần ứng với lượng trong ô (theo đơn vị của sản phẩm); ô chưa đổi thì giữ đúng số đang lưu.
  double? get _parsedServings {
    if (_amountCtrl.text == _initialAmount) return _openServings;
    final v = double.tryParse(_amountCtrl.text.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) return null;
    return v / _vm.product.unitsPerServing;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _vm.timeOfDay ~/ 60, minute: _vm.timeOfDay % 60),
    );
    if (picked != null && mounted) _vm.setTimeOfDay(picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    if (_submitting) return;
    final servings = _parsedServings;
    if (servings == null) {
      setState(() => _amountInvalid = true);
      return;
    }
    _submitting = true;
    try {
      final ulFlags = _vm.ulFlags(servings);
      if (ulFlags.isNotEmpty) {
        final l10n = AppLocalizations.of(context);
        final keep = await showUlWarningSheet(
          context,
          flags: ulFlags,
          pack: _vm.pack,
          caution: _vm.caution,
          backLabel: l10n.scheduleEdit,
          confirmLabel: l10n.labelSaveAnyway,
        );
        if (!mounted || !keep) return;
      }

      setState(() => _saving = true);
      await _vm.save.execute(servings);
      if (!mounted) return;
      if (_vm.save.error) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }

      if (!_vm.notificationsEnabled) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (!mounted) return;
      if (_vm.appliesFromTomorrow) {
        AppFeedback.showSnack(context, AppLocalizations.of(context).scheduleSavedFromTomorrow);
      }
      Navigator.of(context).pop(true);
    } finally {
      _submitting = false;
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_submitting) return;
    final ex = _vm.existing;
    if (ex == null) return;
    _submitting = true;
    try {
      final l10n = AppLocalizations.of(context);
      final ok = await showConfirmDialog(
        context,
        title: l10n.scheduleEndTitle(formatMinutesHhMm(ex.timeOfDay)),
        message: l10n.scheduleEndBody,
        confirmLabel: l10n.scheduleEndAction,
        destructive: true,
      );
      if (!ok || !mounted) return;
      setState(() => _saving = true);
      await _vm.end.execute();
      if (!mounted) return;
      if (_vm.end.error) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }
      if (_vm.appliesFromTomorrow) AppFeedback.showSnack(context, l10n.scheduleEndsFromTomorrow);
      Navigator.of(context).pop(true);
    } finally {
      _submitting = false;
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final settings = vm.dayTimes;
    final notices = vm.notices(_parsedServings ?? 1.0);
    final mealTimes = [
      if (settings.hasBreakfast) (settings.breakfast, l10n.meMealBreakfast(formatMinutesHhMm(settings.breakfast))),
      if (settings.hasLunch) (settings.lunch, l10n.meMealLunch(formatMinutesHhMm(settings.lunch))),
      if (settings.hasDinner) (settings.dinner, l10n.meMealDinner(formatMinutesHhMm(settings.dinner))),
    ];

    return FormDialog(
      title: vm.isEdit ? l10n.scheduleEditTitle : l10n.scheduleAddTitle,
      onConfirm: _save,
      busy: _saving,
      hasChanges: () => vm.timeChosen || _amountCtrl.text != _initialAmount,
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        children: [
          Gutter(child: Text(vm.product.name, style: Theme.of(context).textTheme.headlineSmall)),
          ValueTile(
            icon: Symbols.schedule,
            label: l10n.scheduleTime,
            value: formatMinutesHhMm(vm.timeOfDay),
            onTap: _pickTime,
          ),
          if (mealTimes.isNotEmpty)
            Gutter(
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final (minutes, label) in mealTimes)
                    FilterChip(
                      label: Text(label),
                      selected: vm.timeOfDay == minutes,
                      onSelected: (selected) {
                        if (selected) vm.setTimeOfDay(minutes);
                      },
                    ),
                ],
              ),
            ),
          Gutter(
            top: AppSpacing.lg,
            child: TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _amountInvalid = false),
              decoration: amountDecoration(
                l10n,
                label: l10n.scheduleAmountLabel,
                product: vm.product,
                servings: _parsedServings,
                errorText: _amountInvalid ? l10n.scheduleAmountError : null,
              ),
            ),
          ),
          for (final (:notice, :suggestion) in notices)
            Gutter(
              top: AppSpacing.md,
              child: ScheduleRuleNote(
                message: suggestion ? l10n.scheduleSuggestion(notice.messageVi) : notice.messageVi,
                detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(notice), notice.timesOfDay),
              ),
            ),
          if (vm.isEdit)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: DestructiveTile(label: l10n.scheduleDelete, onPressed: _delete),
            ),
        ],
      ),
    );
  }
}
