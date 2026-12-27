/// Màn Nhập theo nhãn: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3; theo `docs/design/food-library.md`).
library;

import '../../../domain/number_input.dart';

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/label_food_view_model.dart';

/// Một dòng vi chất trên form (trạng thái của form, không lưu ở ViewModel).
class _MicroFormRow {
  final String nutrientId;
  final TextEditingController amount = TextEditingController();
  final TextEditingController secondaryFolicAcid = TextEditingController();
  LabelUnit unit;
  String form;
  LabelFolateMode? folateMode;

  _MicroFormRow(this.nutrientId, {required LabelUnit defaultUnit})
    : unit = defaultUnit,
      form = NutrientForm.unknown,
      folateMode = nutrientId == 'folate' ? LabelFolateMode.folateGeneral : null {
    if (nutrientId == 'folicAcid') {
      unit = LabelUnit.ug;
      form = NutrientForm.folicAcid;
      folateMode = LabelFolateMode.folicAcidOnly;
    }
  }

  void setFolateMode(LabelFolateMode mode) {
    folateMode = mode;
    unit = mode == LabelFolateMode.folateWithFolicAcid ? LabelUnit.ugDfe : LabelUnit.ug;
    form = mode == LabelFolateMode.folicAcidOnly ? NutrientForm.folicAcid : NutrientForm.unknown;
  }

  void dispose() {
    amount.dispose();
    secondaryFolicAcid.dispose();
  }
}

class LabelFoodScreen extends StatefulWidget {
  const LabelFoodScreen({super.key, required this.viewModel});

  final LabelFoodViewModel viewModel;

  @override
  State<LabelFoodScreen> createState() => _LabelFoodScreenState();
}

class _LabelFoodScreenState extends State<LabelFoodScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name = TextEditingController(text: _vm.initialName ?? '');
  final _basisQty = TextEditingController(text: '100');
  final _usedQty = TextEditingController(text: '100');
  String _basisUnit = 'g';
  bool _usedManuallyEdited = false;
  Set<String> _flaggedNutrients = const {};
  bool _tried = false;

  /// Các chỗ mâu thuẫn của lần bấm Lưu gần nhất còn chưa sửa: câu đỏ dưới ô.
  Set<LabelConflictKind> _conflicts = const {};

  /// Sửa một ô của cặp số mâu thuẫn: bỏ câu đỏ của cặp đó.
  void _clearConflicts(Set<LabelConflictKind> kinds) {
    if (_conflicts.intersection(kinds).isEmpty) return;
    setState(() => _conflicts = _conflicts.difference(kinds));
  }

  /// Người dùng sửa số, đổi đơn vị hay dạng của dòng [nutrientId]: bỏ dấu "kiểm lại mg hay µg" của dòng đó.
  void _clearFlag(String nutrientId) {
    if (nutrientId == 'folate') _clearConflicts(const {LabelConflictKind.folicAcidOverFolate});
    if (_flaggedNutrients.isEmpty) return;
    setState(
      () => _flaggedNutrients = {
        for (final f in _flaggedNutrients)
          if (f != nutrientId && !(nutrientId == 'folate' && f == 'folicAcid')) f,
      },
    );
  }

  final _energy = TextEditingController();
  final _protein = TextEditingController();
  final _fat = TextEditingController();
  final _carb = TextEditingController();
  final _fiber = TextEditingController();
  final _totalSugar = TextEditingController();
  final _addedSugar = TextEditingController();
  final _sodium = TextEditingController();
  final List<_MicroFormRow> _micros = [];

  LabelFoodViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: màn mở bằng `Navigator.push`, bên gọi hủy ViewModel khi màn bắt đầu đóng; màn còn dựng lại trong
  /// lúc đóng thì vẫn dùng bản gộp cũ, không đăng ký lại người nghe vào ViewModel đã hủy.
  final _changes = ListenableMemo();

  /// Giá trị form lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?", đặc tả audit-ux-2026-12, mục B).
  late final List<Object?> _initialForm;

  List<Object?> _formSnapshot() => [
    _name.text,
    _basisQty.text,
    _usedQty.text,
    _basisUnit,
    _vm.meal,
    _vm.saveForReuse,
    for (final c in [_energy, _protein, _fat, _carb, _fiber, _totalSugar, _addedSugar, _sodium]) c.text,
    for (final m in _micros) ...[m.nutrientId, m.amount.text, m.secondaryFolicAcid.text, m.unit, m.form, m.folateMode],
  ];

  bool get _hasUnsavedChanges => !listEquals(_formSnapshot(), _initialForm);

  @override
  void initState() {
    super.initState();
    _initialForm = _formSnapshot();
  }

  @override
  void dispose() {
    _name.dispose();
    _basisQty.dispose();
    _usedQty.dispose();
    _energy.dispose();
    _protein.dispose();
    _fat.dispose();
    _carb.dispose();
    _fiber.dispose();
    _totalSugar.dispose();
    _addedSugar.dispose();
    _sodium.dispose();
    for (final m in _micros) {
      m.dispose();
    }
    super.dispose();
  }

  double? _parseOpt(TextEditingController c) {
    final v = parseNumberInput(c.text);
    return (v != null && v.isFinite) ? v : null;
  }

  String? _validateNonNeg(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final v = parseNumberInput(s);
    if (v == null || !v.isFinite || v < 0) return AppLocalizations.of(context).labelInvalidNonNeg;
    return null;
  }

  String? _validatePos(String? s) {
    final v = parseNumberInput(s ?? '');
    if (v == null || !v.isFinite || v <= 0) return AppLocalizations.of(context).labelInvalidPos;
    return null;
  }

  Future<void> _submit() async {
    final vm = _vm;
    if (vm.save.running) return;
    // Từ lần bấm Lưu đầu tiên, sửa ô nào thì kiểm lại ô đó ngay.
    setState(() => _tried = true);
    if (!validateAndReveal(_formKey)) return;

    final draft = LabelFoodDraft(
      name: _name.text.trim(),
      meal: vm.meal,
      at: vm.defaultAt(),
      labelBasisQty: _parseOpt(_basisQty)!,
      labelBasisUnit: _basisUnit,
      usedQty: _parseOpt(_usedQty)!,
      energyKcal: _parseOpt(_energy),
      proteinG: _parseOpt(_protein),
      fatG: _parseOpt(_fat),
      carbG: _parseOpt(_carb),
      fiberG: _parseOpt(_fiber),
      totalSugarG: _parseOpt(_totalSugar),
      addedSugarG: _parseOpt(_addedSugar),
      sodiumMg: _parseOpt(_sodium),
      micros: [
        for (final row in _micros)
          if ((_parseOpt(row.amount) ?? 0) > 0)
            LabelMicroEntry(
              nutrientId: row.nutrientId,
              labelAmount: _parseOpt(row.amount)!,
              unit: row.unit,
              form: row.form,
              folateMode: row.folateMode,
              secondaryFolicAcidUg: row.folateMode == LabelFolateMode.folateWithFolicAcid
                  ? _parseOpt(row.secondaryFolicAcid)
                  : null,
            ),
      ],
    );

    final conflicts = vm.conflicts(draft);
    final warnings = vm.unitWarnings(draft);
    if (conflicts.isNotEmpty || warnings.isNotEmpty) {
      setState(() {
        _conflicts = {for (final c in conflicts) c.kind};
        _flaggedNutrients = LabelFoodViewModel.flaggedRows(warnings);
      });
      // Bỏ tiêu điểm trước khi hỏi: nếu không, đóng hộp nhắc thì bàn phím mở lại và che câu đỏ dưới ô.
      FocusManager.instance.primaryFocus?.unfocus();
      final proceed = await _confirmLabelProblems(conflicts, warnings);
      if (!mounted) return;
      if (!proceed) {
        revealFirstError(context);
        return;
      }
    }

    await vm.save.execute((draft: draft, saveForReuse: vm.saveForReuse));
    if (!mounted) return;
    final fb = switch (vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => null,
    };
    if (fb == null || fb.failed) {
      await showFoodSaveFailed(context, fb);
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    Navigator.of(context).pop(fb);
  }

  /// Một hộp nhắc cho mọi chỗ cần kiểm: các số mâu thuẫn trước, rồi phần nghi nhầm mg và µg.
  Future<bool> _confirmLabelProblems(List<LabelConflict> conflicts, List<UnitPlausibilityWarning> warnings) {
    final l10n = AppLocalizations.of(context);
    return showConfirmDialog(
      context,
      title: conflicts.isEmpty ? l10n.labelCheckUnits : l10n.labelCheckLabel,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in conflicts)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(_conflictLine(l10n, c)),
            ),
          if (conflicts.isNotEmpty && warnings.isNotEmpty) const SizedBox(height: AppSpacing.sm),
          for (final w in warnings)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(l10n.labelWarningLine(w.nutrientNameVi, fmt(w.displayAmount), unitLabel(w.displayUnit))),
            ),
          if (warnings.isNotEmpty) ...[const SizedBox(height: AppSpacing.sm), Text(l10n.labelWarningBody)],
        ],
      ),
      cancelLabel: l10n.labelRecheck,
      confirmLabel: l10n.labelSaveAnyway,
    );
  }

  static String _conflictLine(AppLocalizations l10n, LabelConflict c) {
    final part = fmt(c.part);
    final whole = fmt(c.whole);
    return switch (c.kind) {
      LabelConflictKind.addedOverTotalSugar => l10n.labelConflictAddedOverTotal(part, whole),
      LabelConflictKind.totalSugarOverCarb => l10n.labelConflictTotalOverCarb(part, whole),
      LabelConflictKind.addedSugarOverCarb => l10n.labelConflictAddedOverCarb(part, whole),
      LabelConflictKind.folicAcidOverFolate => l10n.labelConflictFolicOverFolate(part, whole),
    };
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;

    return FormDialog(
      title: l10n.labelTitle,
      onConfirm: _submit,
      busy: vm.save.running,
      hasChanges: () => _hasUnsavedChanges,
      body: Form(
        key: _formKey,
        autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!vm.isToday) LoggingDayNote(vm.day),
              Gutter(
                child: TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: l10n.labelName),
                  validator: (s) => (s == null || s.trim().isEmpty) ? l10n.labelNameRequired : null,
                ),
              ),
              Gutter(
                top: AppSpacing.sm,
                child: MealChips(
                  selected: vm.meal,
                  settings: vm.dayTimes,
                  alwaysInclude: vm.meal,
                  onSelected: vm.setMeal,
                ),
              ),
              SectionHeader(l10n.labelBasis),
              Gutter(
                child: _pair(
                  large,
                  TextFormField(
                    controller: _basisQty,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: l10n.labelBasisAmount),
                    validator: _validatePos,
                    onChanged: (v) {
                      if (!_usedManuallyEdited) _usedQty.text = v;
                    },
                  ),
                  DsDropdown<String>(
                    label: l10n.unitFieldLabel,
                    value: _basisUnit,
                    entries: [for (final u in LabelFoodViewModel.basisUnits) (value: u, label: u)],
                    onSelected: (u) => setState(() => _basisUnit = u),
                  ),
                ),
              ),
              Gutter(
                top: AppSpacing.md,
                child: TextFormField(
                  controller: _usedQty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l10n.labelUsed, suffixText: _basisUnit),
                  validator: _validatePos,
                  onChanged: (_) => _usedManuallyEdited = true,
                ),
              ),
              _numField(_energy, l10n.labelEnergy, unit: 'kcal'),
              _numField(_protein, l10n.labelProtein, unit: 'g'),
              _numField(_fat, l10n.labelFat, unit: 'g'),
              _numField(
                _carb,
                l10n.labelCarb,
                unit: 'g',
                pairs: const {LabelConflictKind.totalSugarOverCarb, LabelConflictKind.addedSugarOverCarb},
              ),
              _numField(_fiber, l10n.labelFiber, unit: 'g'),
              _numField(
                _totalSugar,
                l10n.labelTotalSugar,
                unit: 'g',
                pairs: const {
                  LabelConflictKind.addedOverTotalSugar,
                  LabelConflictKind.totalSugarOverCarb,
                  LabelConflictKind.addedSugarOverCarb,
                },
                error: _conflicts.contains(LabelConflictKind.totalSugarOverCarb) ? l10n.labelOverCarb : null,
              ),
              _numField(
                _addedSugar,
                l10n.labelAddedSugar,
                unit: 'g',
                helper: l10n.labelAddedSugarHelp,
                pairs: const {LabelConflictKind.addedOverTotalSugar, LabelConflictKind.addedSugarOverCarb},
                error: _conflicts.contains(LabelConflictKind.addedOverTotalSugar)
                    ? l10n.labelOverTotalSugar
                    : _conflicts.contains(LabelConflictKind.addedSugarOverCarb)
                    ? l10n.labelOverCarb
                    : null,
              ),
              _numField(_sodium, l10n.labelSodium, unit: 'mg'),
              SectionHeader.aboveCard(l10n.labelOtherMicros),
              for (final row in _micros)
                Gutter(key: ObjectKey(row), bottom: AppSpacing.md, child: _microCard(l10n, row, large)),
              Gutter(
                child: GroupCard(
                  children: [
                    SearchViewButton(
                      hint: l10n.labelSearchNutrient,
                      clearTooltip: l10n.searchClearTooltip,
                      anchor: (context, open) => ListRow(
                        leading: IconBadge(AppDuotone.add, tone: context.dsColors.brand),
                        title: l10n.labelAddMicro,
                        onTap: open,
                      ),
                      results: _nutrientResults,
                    ),
                  ],
                ),
              ),
              Gutter(
                top: AppSpacing.md,
                child: GroupCard(
                  children: [
                    CheckboxRow(title: l10n.labelSaveForReuse, value: vm.saveForReuse, onChanged: vm.setSaveForReuse),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hai ô cạnh nhau; chữ lớn thì xếp dọc.
  Widget _pair(bool large, Widget first, Widget second) => large
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(height: AppSpacing.md),
            second,
          ],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: second),
          ],
        );

  /// Đơn vị ở đuôi ô (luôn thấy, kể cả chữ 200%), nhãn ngắn; lời dẫn xuống dòng đủ (kiểm giao diện 03/12/2026: nhãn
  /// một dòng mất "(g)", lời dẫn dừng ở "(nhập …"). Nhãn luôn nổi để đơn vị thấy cả khi ô trống (rà soát UX
  /// 04/12/2026, mục 21). [pairs]: các cặp số có ô này, sửa ô thì bỏ câu đỏ của cặp; [error]: câu đỏ đang hiện.
  Widget _numField(
    TextEditingController ctrl,
    String label, {
    required String unit,
    String? helper,
    Set<LabelConflictKind> pairs = const {},
    String? error,
  }) => Gutter(
    top: AppSpacing.md,
    child: TextFormField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        helperText: helper,
        helperMaxLines: 10,
        errorText: error,
        errorMaxLines: 3,
      ),
      onChanged: pairs.isEmpty ? null : (_) => _clearConflicts(pairs),
      validator: _validateNonNeg,
    ),
  );

  /// Dòng của màn tìm vi chất: các chất chưa có trên form; chọn thì thêm thẻ chất.
  List<Widget> _nutrientResults(BuildContext context, String query, VoidCallback close) {
    final l10n = AppLocalizations.of(context);
    final q = normalizeSearchAscii(query);
    final shown = [
      for (final d in _vm.availableMicros({for (final m in _micros) m.nutrientId}))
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
          subtitle: d.group == 'mineral' ? l10n.labelMineralHint : null,
          onTap: () {
            close();
            setState(() => _micros.add(_MicroFormRow(d.id, defaultUnit: _vm.defaultUnit(d.id))));
          },
        ),
    ];
  }

  void _removeMicro(_MicroFormRow row) {
    _clearFlag(row.nutrientId);
    setState(() => _micros.remove(row));
    // Hủy sau khung dựng này: các ô còn đang dùng bộ điều khiển tới khi gỡ.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  Widget _microCard(AppLocalizations l10n, _MicroFormRow row, bool large) {
    final def = _vm.pack.nutrients[row.nutrientId]!;
    final isMineral = def.group == 'mineral';
    final flagged = _flaggedNutrients.contains(row.nutrientId);
    final hasFolicPart = row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateWithFolicAcid;
    final folicPartFlagged = hasFolicPart && _flaggedNutrients.contains('folicAcid');

    return AppCard(
      title: isMineral ? l10n.labelMineralName(def.nameVi) : def.nameVi,
      trailingOverhang: AppSize.iconButtonInset,
      trailing: IconButton(
        onPressed: () => _removeMicro(row),
        icon: const Icon(AppIcons.close),
        tooltip: l10n.labelRemoveRow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (row.nutrientId == 'folate') ...[
            DsDropdown<LabelFolateMode>(
              label: l10n.labelFolateMode,
              value: row.folateMode ?? LabelFolateMode.folateGeneral,
              entries: [
                (value: LabelFolateMode.folicAcidOnly, label: l10n.labelFolicAcid),
                (value: LabelFolateMode.folateWithFolicAcid, label: l10n.labelFolateWithFolic),
                (value: LabelFolateMode.folateGeneral, label: l10n.labelFolate),
              ],
              onSelected: (m) => setState(() {
                _clearFlag(row.nutrientId);
                row.setFolateMode(m);
              }),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          _pair(
            large,
            TextFormField(
              controller: row.amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.labelAmount,
                errorText: flagged && !folicPartFlagged ? l10n.labelCheckMgUg : null,
              ),
              onChanged: (_) => _clearFlag(row.nutrientId),
              validator: (s) =>
                  _validateNonNeg(s) ??
                  // Chỉ gõ phần axit folic mà trống tổng folate: dòng này sẽ bị bỏ khi lưu nên phải báo.
                  (hasFolicPart && (_parseOpt(row.secondaryFolicAcid) ?? 0) > 0 && (_parseOpt(row.amount) ?? 0) <= 0
                      ? l10n.labelInvalidPos
                      : null),
            ),
            _unitSelector(l10n, row),
          ),
          if (LabelFoodViewModel.countsWholeAsFortified(row.nutrientId))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(l10n.labelFortifiedAllCounted, style: context.noteText),
            ),
          if (hasFolicPart) ...[
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: row.secondaryFolicAcid,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.labelFolicPart,
                errorText: _conflicts.contains(LabelConflictKind.folicAcidOverFolate)
                    ? l10n.labelOverFolate
                    : folicPartFlagged
                    ? l10n.labelCheckMgUg
                    : null,
                errorMaxLines: 3,
              ),
              onChanged: (_) => _clearFlag(row.nutrientId),
              validator: _validateNonNeg,
            ),
          ],
          if (_needsForm(row)) ...[const SizedBox(height: AppSpacing.md), _formSelector(l10n, row)],
          if (isMineral)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(l10n.labelMineralHint, style: context.noteText),
            ),
        ],
      ),
    );
  }

  Widget _unitSelector(AppLocalizations l10n, _MicroFormRow row) {
    final candidates = switch (row.nutrientId) {
      'vitA' || 'vitD' => [LabelUnit.ug, LabelUnit.iu],
      'vitE' => [LabelUnit.mg, LabelUnit.iu],
      'folate' => switch (row.folateMode) {
        LabelFolateMode.folicAcidOnly => [LabelUnit.ug],
        LabelFolateMode.folateWithFolicAcid => [LabelUnit.ugDfe],
        _ => [LabelUnit.ug, LabelUnit.ugDfe],
      },
      _ when _vm.defaultUnit(row.nutrientId) == LabelUnit.ug => [LabelUnit.ug, LabelUnit.mg],
      _ => [LabelUnit.mg, LabelUnit.ug],
    };
    final units = _vm.convertibleUnits(row.nutrientId, candidates);
    final generalFolate = row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateGeneral;
    String label(LabelUnit u) => switch (u) {
      LabelUnit.ug => generalFolate ? l10n.labelUgActual : 'µg',
      LabelUnit.mg => 'mg',
      LabelUnit.iu => 'IU',
      LabelUnit.ugDfe => l10n.labelUgConverted,
      _ => u.name,
    };
    return DsDropdown<LabelUnit>(
      label: l10n.unitFieldLabel,
      value: units.contains(row.unit) ? row.unit : units.first,
      entries: [for (final u in units) (value: u, label: label(u))],
      onSelected: (u) => setState(() {
        _clearFlag(row.nutrientId);
        row.unit = u;
        if (row.nutrientId == 'vitE' && u == LabelUnit.iu && row.form == NutrientForm.syntheticMass) {
          row.form = NutrientForm.synthetic2r;
        }
      }),
    );
  }

  bool _needsForm(_MicroFormRow row) =>
      row.nutrientId == 'vitA' ||
      row.nutrientId == 'vitE' ||
      (row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateGeneral);

  Widget _formSelector(AppLocalizations l10n, _MicroFormRow row) {
    final entries = switch (row.nutrientId) {
      'vitA' => [
        (value: NutrientForm.unknown, label: l10n.labelFormUnknown),
        (value: NutrientForm.retinol, label: l10n.labelRetinol),
        (value: NutrientForm.betaCarotene, label: l10n.labelBetaCarotene),
      ],
      'vitE' => [
        (value: NutrientForm.unknown, label: l10n.labelFormUnknown),
        (value: NutrientForm.natural2r, label: l10n.labelNatural),
        if (row.unit == LabelUnit.iu)
          (value: NutrientForm.synthetic2r, label: l10n.labelSynthetic)
        else ...[
          (value: NutrientForm.synthetic2r, label: l10n.labelSyntheticPotency),
          (value: NutrientForm.syntheticMass, label: l10n.labelSyntheticMass),
        ],
      ],
      _ => [
        (value: NutrientForm.unknown, label: l10n.labelSourceUnknown),
        (value: NutrientForm.folicAcid, label: l10n.labelSaysFolicAcid),
      ],
    };
    return DsDropdown<String>(
      label: l10n.labelForm,
      value: entries.any((e) => e.value == row.form) ? row.form : entries.first.value,
      entries: entries,
      onSelected: (v) => setState(() {
        _clearFlag(row.nutrientId);
        row.form = v;
      }),
    );
  }
}
