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

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/dose_result.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/form_dialog.dart';
import '../../common/ul_preview_card.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../core/expired_box_dialog.dart';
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

  /// Đã bấm Lưu khi có dòng chất lượng trống hay sai: hiện lỗi dưới từng ô đó (tự hết khi sửa đúng).
  bool _lineAmountErrors = false;

  SupplementDoseViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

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
      _lineAmountErrors = false;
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
      _lineAmountErrors = error == DoseInputError.lineAmountInvalid;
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
      final choice = await askExpiredBox(context);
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
          : () => unawaited(router.push<void>(AppRoutes.productBoxAdd(product.id))),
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
    if (vm.inviteReminders) {
      final invited = await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      // Quay lại bằng nút Back thì không có câu trả lời: xem nhắc giờ đã bật chưa.
      enabled = invited ?? vm.notificationsEnabled;
      if (!mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    AppFeedback.show(
      messenger,
      enabled ? l10n.reminderSetSnack(time) : l10n.reminderSetSnackOff(time),
      action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, undo)),
    );
  }

  /// Ghi nhanh một lần uống [productId] từ bước chọn sản phẩm (đặc tả supplement-quick-log). Thông báo nhỏ có một nút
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
      final choice = await askExpiredBox(context);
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
      onAddBox: router == null ? null : () => unawaited(router.push<void>(AppRoutes.productBoxAdd(productId))),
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
    listenable: _changes([_vm, _vm.save, _vm.delete, _vm.quickLog]),
    builder: (context, _) => _vm.choosing ? _buildChooser(context) : _buildForm(context),
  );

  /// Bước chọn sản phẩm (mở từ Bảng Ghi → Bổ sung): ghi nhanh trên từng dòng, chạm dòng mở biểu mẫu.
  Widget _buildChooser(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final products = vm.products;
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.doseLogTitle)),
      body: vm.productMissing
          ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
          : !vm.loaded
          ? const DelayedProgress()
          : ListView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
              children: [
                if (vm.loggingDay case final day?) _LoggingDayLine(day),
                if (products.isEmpty)
                  Gutter(bottom: AppSpacing.md, child: Text(l10n.doseNoProducts))
                else ...[
                  SectionHeader.aboveCard(l10n.doseChooseProduct, top: AppSpacing.sm),
                  ...GroupCardSlice.of([
                    for (final s in products)
                      _ProductChoiceRow(
                        name: s.product.name,
                        stock: [
                          // Số viên nút "Ghi" sẽ ghi (thiết kế so-vien-thuc-uong).
                          if (vm.canQuickLog(s.product.id))
                            l10n.doseUsualEach(fmt(s.product.doseUnitsPrefill), l10n.countUnit(s.product.countUnit)),
                          stockStatusText(l10n, s),
                        ].join(' · '),
                        quickLogLabel: l10n.doseQuickLog,
                        quickLogSemantics: l10n.doseQuickLogSemantics(
                          fmt(s.product.doseUnitsPrefill),
                          l10n.countUnit(s.product.countUnit),
                          s.product.name,
                        ),
                        canQuickLog: vm.canQuickLog(s.product.id),
                        busy: vm.quickLog.running,
                        loading: vm.quickLoggingProductId == s.product.id,
                        onOpen: () => vm.pickProduct(s.product.id),
                        onQuickLog: () => _quickLog(s.product.id),
                      ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                ],
                Gutter(
                  child: GroupCard(
                    children: [
                      if (products.isEmpty)
                        ListRow(
                          leading: IconBadge(AppDuotone.add, tone: context.dsColors.series2),
                          title: l10n.supplementsAddProduct,
                          trailing: const Chevron(),
                          onTap: () => context.pushOnce<void>(AppRoutes.addProduct),
                        ),
                      ListRow(
                        leading: IconBadge(AppDuotone.manualEntry, tone: context.dsColors.series2),
                        title: l10n.doseOneOffOption,
                        trailing: const Chevron(),
                        onTap: vm.startOneOff,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final product = vm.product?.product;
    return FormDialog(
      title: vm.isEditing ? l10n.doseEditTitle : l10n.doseNewTitle,
      confirmLabel: vm.remindsInstead ? l10n.reminderSetAction : null,
      onConfirm: _save,
      busy: vm.save.running || vm.delete.running || vm.remind.running,
      hasChanges: () => _snapshot() != _initial,
      onClose: _fromChooser ? _backToChooser : null,
      confirmEnabled: !vm.productMissing,
      body: vm.productMissing
          ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
          : !vm.loaded
          ? const DelayedProgress()
          : SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (product != null) ObjectHeader(product.name),
                  if (vm.loggingDay case final day?) _LoggingDayLine(day),
                  Gutter(
                    top: product == null ? 0 : AppSpacing.lg,
                    child: GroupCard(
                      children: [
                        ValueTile(
                          icon: AppDuotone.time,
                          tone: context.dsColors.series2,
                          label: l10n.scheduleTime,
                          value: formatMinutesHhMm(vm.minutes),
                          onTap: _pickTime,
                          errorText: vm.timeNotYet && !vm.remindsInstead ? l10n.entryTimeNotYet : null,
                        ),
                      ],
                    ),
                  ),
                  if (vm.remindsInstead)
                    Gutter(
                      top: AppSpacing.sm,
                      child: Text(l10n.reminderNote(formatMinutesHhMm(vm.minutes)), style: context.secondaryText),
                    ),
                  if (product != null) ...[
                    Gutter(
                      top: AppSpacing.md,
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
                          result: doseResultText(
                            l10n,
                            NutrientUnits.of(context),
                            vm.pack,
                            vm.product!.ingredients,
                            vm.typedServings,
                          ),
                          errorText: _amountError ? l10n.doseAmountInvalid : null,
                        ),
                      ),
                    ),
                    if (!vm.remindsInstead)
                      if (vm.linkCandidate case final candidate?) _LinkChoice(vm, candidate, product),
                  ] else ...[
                    Gutter(
                      top: AppSpacing.md,
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(labelText: l10n.doseNameField),
                      ),
                    ),
                    Gutter(
                      top: AppSpacing.md,
                      child: Text(l10n.doseOneOffHint, style: context.secondaryText),
                    ),
                    for (final line in vm.lines)
                      Gutter(
                        key: ObjectKey(line),
                        top: AppSpacing.md,
                        child: _OneOffLineFields(viewModel: vm, line: line, showErrors: _lineAmountErrors),
                      ),
                    Gutter(
                      top: AppSpacing.md,
                      child: GroupCard(
                        children: [
                          SearchViewButton(
                            hint: l10n.labelSearchNutrient,
                            clearTooltip: l10n.searchClearTooltip,
                            anchor: (context, open) => ListRow(
                              leading: IconBadge(AppDuotone.add, tone: context.dsColors.series2),
                              title: l10n.doseAddNutrient,
                              onTap: open,
                            ),
                            results: _nutrientResults,
                          ),
                        ],
                      ),
                    ),
                    if (_linesError) Gutter(top: AppSpacing.sm, child: FieldErrorText(l10n.doseNoLines)),
                  ],
                  AnimatedSize(
                    duration: Durations.short4,
                    alignment: Alignment.topCenter,
                    child: vm.ulPreview.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Gutter(
                            top: AppSpacing.md,
                            child: UlPreviewCard(title: l10n.dosePreviewTitle, flags: vm.ulPreview, pack: vm.pack),
                          ),
                  ),
                  if (vm.isEditing) DestructiveCard(label: l10n.removeFromDiary, onPressed: _deleteExisting),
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
        ListRow(
          title: d.nameVi,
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
  const _LoggingDayLine(this.day);

  final String day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Gutter(
      bottom: AppSpacing.sm,
      child: Text(l10n.doseLoggingDay(dayWithWeekdayInline(l10n, day, clock.now())), style: context.secondaryText),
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
    // Lịch không giờ cố định: giờ chỉ là giờ nhắc nên ghi "trong ngày".
    final time = candidate.anytime ? l10n.doseLinkAnytime : formatMinutesHhMm(candidate.timeOfDay);
    final amount = fmt(doseUnits(candidate.servings, product.unitsPerServing));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader.aboveCard(l10n.doseLinkTitle),
        Gutter(
          child: RadioGroup<bool>(
            groupValue: vm.countsAsScheduled,
            onChanged: (v) {
              if (v != null) vm.chooseLink(scheduled: v);
            },
            child: GroupCard(
              children: [
                RadioRow<bool>(
                  value: true,
                  title: switch (vm.candidateDay) {
                    CandidateDay.same => l10n.doseEarlyScheduled(time),
                    CandidateDay.yesterday => l10n.doseLinkYesterday(time),
                    CandidateDay.dayBefore => l10n.doseLinkDayBefore(time),
                  },
                  subtitle: l10n.doseLinkScheduledSub(amount, l10n.countUnit(product.countUnit)),
                ),
                RadioRow<bool>(
                  value: false,
                  title: l10n.doseEarlyExtra,
                  subtitle: vm.candidateWaiting ? l10n.doseLinkExtraWaiting(time) : l10n.doseLinkExtraUnmarked(time),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Thẻ của một chất khi ghi một lần: lượng, đơn vị (µg/mg hay IU), dạng vitamin E, dạng vitamin A.
class _OneOffLineFields extends StatelessWidget {
  const _OneOffLineFields({required this.viewModel, required this.line, required this.showErrors});

  final SupplementDoseViewModel viewModel;
  final OneOffLine line;

  /// Đã bấm Lưu khi còn dòng lượng sai: hiện lỗi dưới ô lượng của dòng này nếu còn sai.
  final bool showErrors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final l = line;
    final def = vm.pack.nutrients[l.nutrientId]!;
    final iuCapable = vm.iuCapable(l.nutrientId);
    final massUnit = unitLabel(l.unit?.name ?? def.unit);
    final counted = vm.countedAmount(l);
    return AppCard(
      title: def.nameVi,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            initialValue: l.amountText,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.doseAmountField,
              suffixText: l.iu ? 'IU' : massUnit,
              helperText: counted == null
                  ? null
                  : l10n.doseLineCounted('${fmtGrouped(counted)}\u00a0${unitLabel(def.unit)}'),
              errorText: showErrors && vm.lineAmountInvalid(l) ? l10n.doseAmountInvalid : null,
            ),
            onChanged: (v) => vm.updateLine(l, (x) => x.amountText = v),
          ),
          if (iuCapable) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PillSegmented<bool>(
                expand: false,
                segments: [
                  PillSegment(value: false, label: massUnit),
                  const PillSegment(value: true, label: 'IU'),
                ],
                selected: l.iu,
                onChanged: (iu) => vm.updateLine(l, (x) => x.iu = iu),
              ),
            ),
          ],
          if (l.nutrientId == 'vitE') ...[
            const SizedBox(height: AppSpacing.md),
            DsDropdown<OneOffVitEForm>(
              label: l10n.vitEFormLabel,
              value: l.eForm,
              entries: [
                (value: OneOffVitEForm.unknown, label: l10n.doseVitEUnknown),
                (value: OneOffVitEForm.natural, label: l10n.doseVitENatural),
                (value: OneOffVitEForm.synthetic, label: l10n.doseVitESynthetic),
              ],
              onSelected: (f) => vm.updateLine(l, (x) => x.eForm = f),
            ),
          ],
          if (l.nutrientId == 'vitA')
            CheckboxRow(
              flush: true,
              title: l10n.doseVitAPreformed,
              subtitle: l10n.doseVitABetaHint,
              value: l.vitAPreformed,
              onChanged: (v) => vm.updateLine(l, (x) => x.vitAPreformed = v),
            ),
        ],
      ),
    );
  }
}

/// Một sản phẩm ở bước chọn: chạm dòng mở biểu mẫu; nút "Ghi" ghi nhanh số viên mỗi lần (đặc tả supplement-quick-log).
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
    final badge = IconBadge(AppDuotone.supplement, tone: context.dsColors.series2);
    if (!canQuickLog) {
      return ListRow(leading: badge, title: name, subtitle: stock, trailing: const Chevron(), onTap: onOpen);
    }
    final button = Semantics(
      container: true,
      button: true,
      label: quickLogSemantics,
      excludeSemantics: true,
      onTap: busy ? null : onQuickLog,
      child: FilledButton.tonalIcon(
        style: DsButtonStyles.small(context),
        onPressed: busy ? null : onQuickLog,
        icon: loading ? const ButtonSpinner() : const Icon(AppIcons.add),
        label: Text(quickLogLabel),
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return ListRow(
      leading: badge,
      title: name,
      subtitle: large ? null : stock,
      subtitleWidget: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stock),
                RowActions(children: [button]),
              ],
            )
          : null,
      trailing: large ? null : button,
      onTap: onOpen,
    );
  }
}
