/// Ghi bổ sung (chọn sản phẩm, K2), Ghi lần uống và Sửa lần uống (hộp thoại toàn màn hình, K3). Thẻ cảnh báo báo trước
/// chất sẽ vượt giới hạn an toàn nếu lưu (đặc tả alerts-improve-1, mục B); vẫn lưu được.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../core/push_once.dart';
import '../../labels.dart';
import '../view_models/supplement_dose_view_model.dart';
import '../../core/system_bar_padding.dart';

class SupplementDoseScreen extends StatefulWidget {
  const SupplementDoseScreen({super.key, required this.viewModel});

  final SupplementDoseViewModel viewModel;

  @override
  State<SupplementDoseScreen> createState() => _SupplementDoseScreenState();
}

class _SupplementDoseScreenState extends State<SupplementDoseScreen> {
  late final TextEditingController _amountCtrl = TextEditingController(text: _vm.amountText);

  /// Giá trị điền sẵn đã đưa vào ô lượng.
  late String _filled;
  late final TextEditingController _nameCtrl = TextEditingController(text: _vm.existing?.name ?? '');

  /// Mở ở bước chọn sản phẩm: đóng biểu mẫu thì quay lại bước đó.
  late final bool _fromChooser;

  /// Giá trị lúc mở biểu mẫu, để hỏi "Bỏ thay đổi?" khi đã sửa.
  late final String _initial;

  /// Lỗi chỉ hiện sau khi bấm Lưu; sửa ô thì hết.
  bool _amountError = false;
  bool _linesError = false;

  SupplementDoseViewModel get _vm => widget.viewModel;

  String _snapshot() => [
    _vm.minutes,
    // Lượng điền sẵn khi đọc xong sản phẩm không tính là đã sửa.
    if (_amountCtrl.text.trim() == _vm.initialAmountText) '' else _amountCtrl.text,
    _nameCtrl.text,
    for (final l in _vm.lines) '${l.nutrientId}:${l.amountText}:${l.iu}:${l.eForm.name}:${l.vitAPreformed}',
  ].join('|');

  @override
  void initState() {
    super.initState();
    _fromChooser = _vm.choosing;
    _filled = _vm.initialAmountText;
    _initial = _snapshot();
    _vm.addListener(_syncAmount);
  }

  @override
  void didUpdateWidget(SupplementDoseScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.viewModel, widget.viewModel)) return;
    oldWidget.viewModel.removeListener(_syncAmount);
    _filled = _vm.initialAmountText;
    _amountCtrl.text = _vm.amountText;
    _vm.addListener(_syncAmount);
  }

  void _syncAmount() {
    if (_vm.initialAmountText == _filled) return;
    _filled = _vm.initialAmountText;
    _amountCtrl.text = _vm.amountText;
  }

  @override
  void dispose() {
    _vm.removeListener(_syncAmount);
    _amountCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _backToChooser() {
    _nameCtrl.clear();
    setState(() {
      _amountError = false;
      _linesError = false;
    });
    _vm.backToChoosing();
  }

  Future<void> _pickTime() async {
    final m = _vm.minutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked != null) _vm.setMinutes(picked.hour * 60 + picked.minute);
  }

  Future<void> _save({ExpiredBoxChoice expired = ExpiredBoxChoice.ask}) async {
    final vm = _vm;
    if (!vm.loaded || vm.save.running || vm.delete.running) return;
    final error = vm.validate(_amountCtrl.text);
    setState(() {
      _amountError = error == DoseInputError.amountInvalid;
      _linesError = error == DoseInputError.noLines;
    });
    if (error != null) return;
    // Giờ chưa tới, ghi mới cho hôm nay một sản phẩm trong kho: đặt nhắc một lần, không ghi nhật ký.
    if (vm.remindsInstead) return _remind();
    // Lỗi giờ đã hiện dưới ô Giờ: không lưu.
    if (vm.timeNotYet) return;
    await vm.save.execute((amountText: _amountCtrl.text, name: _nameCtrl.text, expired: expired));
    if (!mounted) return;
    final result = vm.save.result;
    if (result == null) return; // đang lưu (bấm hai lần)
    vm.save.clearResult();
    final DoseLogOutcome outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        unawaited(showSaveFailedDialog(context));
        return;
    }
    if (outcome is DoseNeedsExpiredChoice) {
      final choice = await _askExpired();
      if (choice != null && mounted) await _save(expired: choice);
      return;
    }

    final feedback = (outcome as DoseLogged).feedback;
    if (feedback.failed) {
      // Chưa lưu (nhật ký, kho giữ nguyên): ở lại màn, giữ nội dung để thử lại (rà soát logic 03/12/2026, mục 5).
      await showFoodSaveFailed(context, feedback);
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final rootCtx = navigator.context;
    final pack = vm.pack;
    final doseId = feedback.savedDoseId;
    // Sửa: Hoàn tác trả lần uống về như trước khi sửa; ghi mới: Hoàn tác xóa lần vừa ghi.
    final undo = vm.isEditing ? vm.undoEdit() : (doseId == null ? null : vm.undoFor(doseId));
    final product = vm.product?.product;
    navigator.pop();
    if (!rootCtx.mounted) return;
    await presentFoodFeedback(
      rootCtx,
      feedback: feedback,
      pack: pack,
      onUndo: undo,
      onAddBox: product == null || router == null
          ? null
          : () => unawaited(router.push<void>(AppRoutes.productBoxes(product.id))),
    );
  }

  /// "Đặt nhắc": lịch chỉ hôm nay cho giờ chưa tới (đặc tả planner, đợt 2). Chưa bật nhắc giờ thì mời bật sau khi lưu;
  /// không bật vẫn lưu. Thông báo nhỏ kèm Hoàn tác.
  Future<void> _remind() async {
    final vm = _vm;
    if (vm.remind.running) return;
    final l10n = AppLocalizations.of(context);
    final time = formatMinutesHhMm(vm.minutes);
    await vm.remind.execute(_amountCtrl.text);
    if (!mounted) return;
    final result = vm.remind.result;
    if (result == null) return;
    vm.remind.clearResult();
    if (result is! Ok<int>) {
      unawaited(showSaveFailedDialog(context));
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final undo = vm.undoReminder(result.value);
    var enabled = vm.notificationsEnabled;
    if (!enabled) {
      final invited = await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      enabled = invited ?? false;
      if (!mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    AppFeedback.show(
      messenger,
      enabled ? l10n.reminderSetSnack(time) : l10n.reminderSetSnackOff(time),
      action: SnackBarAction(label: l10n.undoAction, onPressed: undo),
    );
  }

  /// Chỉ còn hộp hết hạn: trừ vào hộp hết hạn hay chỉ ghi lần uống; null khi đóng hộp thoại (không ghi).
  Future<ExpiredBoxChoice?> _askExpired() {
    final l10n = AppLocalizations.of(context);
    return showDialog<ExpiredBoxChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.doseExpiredTitle),
        content: Text(l10n.doseExpiredBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip), child: Text(l10n.doseExpiredSkip)),
          TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct), child: Text(l10n.doseExpiredDeduct)),
        ],
      ),
    );
  }

  /// Ghi nhanh 1 khẩu phần [productId] từ bước chọn sản phẩm (đặc tả supplement-quick-log). Thông báo nhỏ có một nút
  /// Hoàn tác; bảng cảnh báo (khi vượt) có thêm "Sửa".
  Future<void> _quickLog(int productId, {ExpiredBoxChoice expired = ExpiredBoxChoice.ask}) async {
    final vm = _vm;
    if (vm.quickLog.running) return;
    final l10n = AppLocalizations.of(context);
    await vm.quickLog.execute((productId: productId, expired: expired));
    if (!mounted) return;
    final result = vm.quickLog.result;
    if (result == null) return;
    vm.quickLog.clearResult();
    final DoseLogOutcome outcome;
    switch (result) {
      case Ok(:final value):
        outcome = value;
      case Err():
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
        return;
    }
    if (outcome is DoseNeedsExpiredChoice) {
      final choice = await _askExpired();
      if (choice != null && mounted) await _quickLog(productId, expired: choice);
      return;
    }

    final feedback = (outcome as DoseLogged).feedback;
    if (feedback.failed) {
      // Chưa lưu: ở lại bước chọn sản phẩm để thử lại.
      AppFeedback.showSnack(context, feedbackSummaryText(l10n, feedback.summary));
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final rootCtx = navigator.context;
    final pack = vm.pack;
    final doseId = feedback.savedDoseId;
    final undo = doseId == null ? null : vm.undoFor(doseId);
    final load = doseId == null ? null : vm.quickLoggedDoseLoader(doseId);
    navigator.pop();
    if (!rootCtx.mounted) return;
    await presentFoodFeedback(
      rootCtx,
      feedback: feedback,
      pack: pack,
      onUndo: undo,
      onEdit: load == null || router == null
          ? null
          : () async {
              final dose = await load();
              if (dose != null) unawaited(router.push<void>(AppRoutes.logSupplement, extra: dose));
            },
      onAddBox: router == null ? null : () => unawaited(router.push<void>(AppRoutes.productBoxes(productId))),
    );
  }

  /// Xóa ngay; xóa được thì đóng màn, màn trước hiện "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _deleteExisting() async {
    if (_vm.delete.running || _vm.save.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _vm.existing?.name ?? l10n.diarySupplement;
    await _vm.delete.execute();
    final result = _vm.delete.result;
    if (result == null) return;
    if (result is Ok && mounted) Navigator.pop(context);
    showDeleteResult(messenger, l10n, name, result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_vm, _vm.save, _vm.delete, _vm.quickLog]),
    builder: (context, _) => _vm.choosing ? _buildChooser(context) : _buildForm(context),
  );

  /// Bước chọn sản phẩm (mở từ Bảng Ghi → Bổ sung): ghi nhanh trên từng dòng, chạm dòng mở biểu mẫu.
  Widget _buildChooser(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final products = vm.products;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.doseLogTitle)),
      body: !vm.loaded
          ? const DelayedProgress()
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
              children: [
                if (vm.loggingDay case final day?) _LoggingDayLine(day, top: AppSpacing.sm),
                if (products.isEmpty) ...[
                  Gutter(top: AppSpacing.lg, bottom: AppSpacing.sm, child: Text(l10n.doseNoProducts)),
                  ListTile(
                    leading: const Icon(Symbols.add),
                    title: Text(l10n.supplementsAddProduct),
                    trailing: const Icon(Symbols.chevron_right),
                    onTap: () => context.pushOnce<void>(AppRoutes.addProduct),
                  ),
                ] else ...[
                  SectionHeader(l10n.doseChooseProduct),
                  for (final s in products)
                    _ProductChoiceRow(
                      name: s.product.name,
                      stock: s.validRemaining > 0
                          ? l10n.stockRemaining(fmt(s.validRemaining), l10n.countUnit(s.product.countUnit))
                          : l10n.stockEmpty,
                      quickLogLabel: l10n.doseQuickLog,
                      quickLogSemantics: l10n.doseQuickLogSemantics(s.product.name),
                      canQuickLog: vm.canQuickLog(s.product.id),
                      busy: vm.quickLog.running,
                      loading: vm.quickLoggingProductId == s.product.id,
                      onOpen: () => vm.pickProduct(s.product.id),
                      onQuickLog: () => _quickLog(s.product.id),
                    ),
                  const Divider(),
                ],
                ListTile(
                  leading: const Icon(Symbols.edit_document),
                  title: Text(l10n.doseOneOffOption),
                  trailing: const Icon(Symbols.chevron_right),
                  onTap: vm.startOneOff,
                ),
              ],
            ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final product = vm.product?.product;
    return FormDialog(
      title: vm.isEditing ? l10n.doseEditTitle : l10n.doseNewTitle,
      confirmLabel: vm.remindsInstead ? l10n.reminderSetAction : null,
      onConfirm: _save,
      busy: vm.save.running || vm.delete.running || vm.remind.running,
      hasChanges: () => _snapshot() != _initial,
      onClose: _fromChooser ? _backToChooser : null,
      body: !vm.loaded
          ? const DelayedProgress()
          : SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (product != null) Gutter(child: Text(product.name, style: t.headlineSmall)),
                  if (vm.loggingDay case final day?) _LoggingDayLine(day),
                  ValueTile(
                    icon: Symbols.schedule,
                    label: l10n.scheduleTime,
                    value: formatMinutesHhMm(vm.minutes),
                    onTap: _pickTime,
                    errorText: vm.timeNotYet && !vm.remindsInstead ? l10n.entryTimeNotYet : null,
                  ),
                  if (vm.remindsInstead)
                    Gutter(
                      top: AppSpacing.xs,
                      child: Text(
                        l10n.reminderNote(formatMinutesHhMm(vm.minutes)),
                        style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  if (product != null) ...[
                    Gutter(
                      top: AppSpacing.sm,
                      child: TextField(
                        controller: _amountCtrl,
                        onChanged: (v) {
                          if (_amountError) setState(() => _amountError = false);
                          vm.setAmountText(v);
                        },
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: amountDecoration(
                          l10n,
                          label: l10n.doseAmountLabel,
                          product: product,
                          servings: vm.typedServings,
                          errorText: _amountError ? l10n.doseAmountInvalid : null,
                        ),
                      ),
                    ),
                    if (!vm.remindsInstead)
                      if (vm.linkCandidate case final candidate?) _LinkChoice(vm, candidate, product),
                  ] else ...[
                    Gutter(
                      top: AppSpacing.sm,
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(labelText: l10n.doseNameField),
                      ),
                    ),
                    Gutter(
                      top: AppSpacing.md,
                      child: Text(l10n.doseOneOffHint, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                    for (final line in vm.lines) _OneOffLineFields(key: ObjectKey(line), viewModel: vm, line: line),
                    if (_linesError) _ErrorLine(l10n.doseNoLines),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SearchViewButton(
                          hint: l10n.labelSearchNutrient,
                          clearTooltip: l10n.searchClearTooltip,
                          anchor: (context, open) => TextButton.icon(
                            onPressed: open,
                            icon: const Icon(Symbols.add),
                            label: Text(l10n.doseAddNutrient),
                          ),
                          results: _nutrientResults,
                        ),
                      ),
                    ),
                  ],
                  AnimatedSize(
                    duration: Durations.short4,
                    alignment: Alignment.topCenter,
                    child: vm.ulPreview.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Gutter(
                            top: AppSpacing.md,
                            child: _UlPreviewCard(flags: vm.ulPreview, pack: vm.pack),
                          ),
                  ),
                  if (vm.isEditing)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: DestructiveTile(label: l10n.removeFromDiary, onPressed: _deleteExisting),
                    ),
                ],
              ),
            ),
    );
  }

  /// Dòng của màn tìm chất khi ghi một lần; chọn thì thêm dòng nhập chất đó.
  List<Widget> _nutrientResults(BuildContext context, String query, VoidCallback close) {
    final l10n = AppLocalizations.of(context);
    final q = normalizeSearchAscii(query);
    final shown = [
      for (final d in _vm.oneOffOptions)
        if (q.isEmpty || normalizeSearchAscii(d.nameVi).contains(q)) d,
    ];
    if (shown.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(l10n.labelNoNutrientMatch, textAlign: TextAlign.center),
        ),
      ];
    }
    return [
      for (final d in shown)
        ListTile(
          title: Text(d.nameVi),
          trailing: Text(unitLabel(d.unit)),
          onTap: () {
            close();
            setState(() => _linesError = false);
            _vm.addLine(d.id);
          },
        ),
    ];
  }
}

/// "Ghi cho {thứ ngày}": lần uống mới sẽ ghi vào ngày khác hôm nay.
class _LoggingDayLine extends StatelessWidget {
  const _LoggingDayLine(this.day, {this.top = 0});

  final String day;
  final double top;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Gutter(
      top: top,
      child: Text(
        l10n.doseLoggingDay(dayWithWeekdayInline(l10n, day, clock.now())),
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Gần giờ một lần theo lịch: tính lần này cho lần đó hay là lần uống thêm (đặc tả planner, đợt 0).
class _LinkChoice extends StatelessWidget {
  const _LinkChoice(this.vm, this.candidate, this.product);

  final SupplementDoseViewModel vm;
  final DoseLinkCandidate candidate;
  final Product product;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = formatMinutesHhMm(candidate.timeOfDay);
    final amount = fmt(doseUnits(candidate.servings, product.unitsPerServing));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.doseLinkTitle),
        RadioGroup<bool>(
          groupValue: vm.countsAsScheduled,
          onChanged: (v) {
            if (v != null) vm.chooseLink(scheduled: v);
          },
          child: Column(
            children: [
              RadioListTile<bool>(
                value: true,
                title: Text(switch (vm.candidateDay) {
                  CandidateDay.same => l10n.doseEarlyScheduled(time),
                  CandidateDay.yesterday => l10n.doseLinkYesterday(time),
                  CandidateDay.dayBefore => l10n.doseLinkDayBefore(time),
                }),
                subtitle: Text(l10n.doseLinkScheduledSub(amount, l10n.countUnit(product.countUnit))),
              ),
              RadioListTile<bool>(
                value: false,
                title: Text(l10n.doseEarlyExtra),
                subtitle: Text(
                  vm.candidateWaiting ? l10n.doseLinkExtraWaiting(time) : l10n.doseLinkExtraUnmarked(time),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ô nhập của một chất khi ghi một lần: lượng, đơn vị (µg/mg hay IU), dạng vitamin E, dạng vitamin A.
class _OneOffLineFields extends StatelessWidget {
  const _OneOffLineFields({super.key, required this.viewModel, required this.line});

  final SupplementDoseViewModel viewModel;
  final OneOffLine line;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final l = line;
    final def = vm.pack.nutrients[l.nutrientId]!;
    final iuCapable = vm.iuCapable(l.nutrientId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(def.nameVi),
        Gutter(
          child: TextFormField(
            initialValue: l.amountText,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.doseAmountField, suffixText: l.iu ? 'IU' : unitLabel(def.unit)),
            onChanged: (v) => vm.updateLine(l, (x) => x.amountText = v),
          ),
        ),
        if (iuCapable)
          Gutter(
            top: AppSpacing.sm,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(unitLabel(def.unit))),
                  const ButtonSegment(value: true, label: Text('IU')),
                ],
                selected: {l.iu},
                onSelectionChanged: (s) => vm.updateLine(l, (x) => x.iu = s.single),
              ),
            ),
          ),
        if (l.nutrientId == 'vitE')
          Gutter(
            top: AppSpacing.md,
            child: DsDropdown<OneOffVitEForm>(
              label: l10n.vitEFormLabel,
              value: l.eForm,
              entries: [
                (value: OneOffVitEForm.unknown, label: l10n.doseVitEUnknown),
                (value: OneOffVitEForm.natural, label: l10n.doseVitENatural),
                (value: OneOffVitEForm.synthetic, label: l10n.doseVitESynthetic),
              ],
              onSelected: (f) => vm.updateLine(l, (x) => x.eForm = f),
            ),
          ),
        if (l.nutrientId == 'vitA')
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.doseVitAPreformed),
            subtitle: Text(l10n.doseVitABetaHint),
            value: l.vitAPreformed,
            onChanged: (v) => vm.updateLine(l, (x) => x.vitAPreformed = v ?? false),
          ),
      ],
    );
  }
}

/// Lỗi của cả nhóm (chưa có chất nào): biểu tượng và câu màu lỗi, trình đọc màn hình đọc ngay.
class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Gutter(
      top: AppSpacing.md,
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(Symbols.error, size: 18, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ báo trước: "Sau lần này sẽ vượt giới hạn an toàn:" và mỗi chất một dòng "Kẽm 80 / 40 mg (vượt 100%)", số và
/// cụm vượt màu lỗi.
class _UlPreviewCard extends StatelessWidget {
  const _UlPreviewCard({required this.flags, required this.pack});

  final List<UlFlag> flags;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = context.wwColors.onWarningContainer;
    final over = TextStyle(color: cs.error, fontWeight: FontWeight.w500);
    final units = NutrientUnits.of(context);
    return NoticeCard(
      tone: NoticeTone.warning,
      accentColor: cs.error,
      title: l10n.dosePreviewTitle,
      children: [
        for (final f in flags) ...[
          const SizedBox(height: AppSpacing.xs),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId} '),
                TextSpan(
                  text: l10n.dosePreviewAmount(
                    units.text(f.nutrientId, f.amount),
                    units.text(f.nutrientId, f.ul),
                    units.unitOf(pack, f.nutrientId),
                  ),
                  style: over,
                ),
                TextSpan(text: l10n.dosePreviewOver(f.percentOver.round()), style: over),
              ],
            ),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
          ),
        ],
      ],
    );
  }
}

/// Một sản phẩm ở bước chọn: chạm dòng mở biểu mẫu; nút "Ghi" ghi nhanh 1 khẩu phần (đặc tả supplement-quick-log).
/// Chữ lớn (từ 130%) thì nút xuống dưới tên để tên không bị ép.
class _ProductChoiceRow extends StatelessWidget {
  const _ProductChoiceRow({
    required this.name,
    required this.stock,
    required this.quickLogLabel,
    required this.quickLogSemantics,
    required this.canQuickLog,
    required this.busy,
    required this.loading,
    required this.onOpen,
    required this.onQuickLog,
  });

  final String name;
  final String stock;
  final String quickLogLabel;
  final String quickLogSemantics;
  final bool canQuickLog;

  /// Đang ghi nhanh (bất kỳ sản phẩm nào): mọi nút tắt.
  final bool busy;

  /// Sản phẩm này đang ghi: vòng quay thay cho biểu tượng.
  final bool loading;
  final VoidCallback onOpen;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    if (!canQuickLog) {
      return ListTile(
        title: Text(name),
        subtitle: Text(stock),
        trailing: const Icon(Symbols.chevron_right),
        onTap: onOpen,
      );
    }
    final button = Semantics(
      container: true,
      button: true,
      label: quickLogSemantics,
      excludeSemantics: true,
      onTap: busy ? null : onQuickLog,
      child: FilledButton.tonalIcon(
        onPressed: busy ? null : onQuickLog,
        icon: loading ? const ButtonSpinner() : const Icon(Symbols.add),
        label: Text(quickLogLabel),
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return ListTile(
      title: Text(name),
      subtitle: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stock),
                const SizedBox(height: AppSpacing.xs),
                button,
              ],
            )
          : Text(stock),
      trailing: large ? null : button,
      onTap: onOpen,
    );
  }
}
