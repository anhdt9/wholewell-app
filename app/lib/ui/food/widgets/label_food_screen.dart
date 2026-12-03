/// Màn Nhập theo nhãn (theo `docs/design/food-library.md`).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
import '../../labels.dart';
import '../view_models/label_food_view_model.dart';
import '../../core/unsaved_changes.dart';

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
  final _scroll = ScrollController();

  late final TextEditingController _name = TextEditingController(text: _vm.initialName ?? '');
  final _basisQty = TextEditingController(text: '100');
  final _usedQty = TextEditingController(text: '100');
  String _basisUnit = 'g';
  bool _usedManuallyEdited = false;
  Set<String> _flaggedNutrients = const {};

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

  /// Gộp một lần: màn còn dựng lại trong lúc đóng (ViewModel đã hủy) thì không đăng ký lại người nghe.
  late final Listenable _changes = Listenable.merge([_vm, _vm.save]);

  /// Giá trị form lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?", đặc tả audit-ux-2026-12, mục B).
  late final List<Object?> _initialForm;

  List<Object?> _formSnapshot() => [
    _name.text,
    _basisQty.text,
    _usedQty.text,
    _basisUnit,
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
    _scroll.dispose();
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
    final s = c.text.trim().replaceAll(',', '.');
    if (s.isEmpty) return null;
    final v = double.tryParse(s);
    return (v != null && v.isFinite) ? v : null;
  }

  String? _validateNonNeg(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final v = double.tryParse(s.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v < 0) return AppLocalizations.of(context).labelInvalidNonNeg;
    return null;
  }

  String? _validatePos(String? s) {
    final v = double.tryParse((s ?? '').trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) return AppLocalizations.of(context).labelInvalidPos;
    return null;
  }

  Future<void> _pickMicro() async {
    final l10n = AppLocalizations.of(context);
    final options = _vm.availableMicros({for (final m in _micros) m.nutrientId});
    var filter = '';
    final picked = await showAppModalSheet<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = normalizeSearchAscii(filter);
          final shown = [
            for (final d in options)
              if (q.isEmpty || normalizeSearchAscii(d.nameVi).contains(q)) d,
          ];
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.65,
            child: Column(
              children: [
                Text(l10n.labelPickNutrient, style: Theme.of(ctx).textTheme.titleMedium),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LucideIcons.search),
                      hintText: l10n.labelSearchNutrient,
                    ),
                    onChanged: (v) => setSheet(() => filter = v),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final d in shown)
                        ListTile(
                          minTileHeight: 48,
                          title: Text(d.nameVi),
                          subtitle: d.group == 'mineral' ? Text(l10n.labelMineralHint) : null,
                          onTap: () => Navigator.pop(ctx, d.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _micros.add(_MicroFormRow(picked, defaultUnit: _vm.defaultUnit(picked))));
    }
  }

  Future<void> _submit() async {
    final vm = _vm;
    if (vm.save.running) return;
    if (!_formKey.currentState!.validate()) return;
    final failedText = AppLocalizations.of(context).saveFailedSnack;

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
                  ? (_parseOpt(row.secondaryFolicAcid) ?? 0)
                  : null,
            ),
      ],
    );

    final warnings = vm.unitWarnings(draft);
    if (warnings.isNotEmpty) {
      setState(() => _flaggedNutrients = LabelFoodViewModel.flaggedRows(warnings));
      final proceed = await _confirmUnitWarnings(warnings);
      if (proceed != true || !mounted) return;
    }

    await vm.save.execute((draft: draft, saveForReuse: vm.saveForReuse));
    if (!mounted) return;
    final fb = switch (vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
    };
    if (fb.failed) {
      await presentFoodFeedback(context, feedback: fb, pack: vm.pack);
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    Navigator.of(context).pop(fb);
  }

  Future<bool?> _confirmUnitWarnings(List<UnitPlausibilityWarning> warnings) {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.labelCheckUnits),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final w in warnings)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(l10n.labelWarningLine(w.nutrientNameVi, fmt(w.displayAmount), unitLabel(w.displayUnit))),
              ),
            const SizedBox(height: 8),
            Text(l10n.labelWarningBody),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.labelRecheck)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.labelSaveAnyway)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesScope(
    hasChanges: () => _hasUnsavedChanges,
    busy: () => _vm.save.running,
    child: ListenableBuilder(listenable: _changes, builder: (context, _) => _build(context)),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final title = vm.isToday ? l10n.labelTitle : l10n.labelTitleDay(vm.day.day, vm.day.month);
    final saving = vm.save.running;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: InputDecoration(labelText: l10n.labelName),
                    validator: (s) => (s == null || s.trim().isEmpty) ? l10n.labelNameRequired : null,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<Meal>(
                    segments: enabledMealSegments(AppLocalizations.of(context), vm.dayTimes, alwaysInclude: vm.meal),
                    selected: {vm.meal},
                    onSelectionChanged: (s) => vm.setMeal(s.first),
                  ),
                  const SizedBox(height: 16),
                  Text(l10n.labelBasis, style: t.titleSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _basisQty,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(),
                          validator: _validatePos,
                          onChanged: (v) {
                            if (!_usedManuallyEdited) _usedQty.text = v;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _basisUnit,
                          decoration: const InputDecoration(),
                          items: [
                            for (final u in LabelFoodViewModel.basisUnits) DropdownMenuItem(value: u, child: Text(u)),
                          ],
                          onChanged: (u) {
                            if (u != null) setState(() => _basisUnit = u);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _usedQty,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: l10n.labelUsed, suffixText: _basisUnit),
                    validator: _validatePos,
                    onChanged: (_) => _usedManuallyEdited = true,
                  ),
                  const SizedBox(height: 16),
                  _numField(_energy, l10n.labelEnergy, unit: 'kcal'),
                  _numField(_protein, l10n.labelProtein, unit: 'g'),
                  _numField(_fat, l10n.labelFat, unit: 'g'),
                  _numField(_carb, l10n.labelCarb, unit: 'g'),
                  _numField(_fiber, l10n.labelFiber, unit: 'g'),
                  _numField(_totalSugar, l10n.labelTotalSugar, unit: 'g'),
                  _numField(_addedSugar, l10n.labelAddedSugar, unit: 'g', helper: l10n.labelAddedSugarHelp),
                  _numField(_sodium, l10n.labelSodium, unit: 'mg'),
                  const SizedBox(height: 16),
                  Text(l10n.labelOtherMicros, style: t.titleSmall),
                  const SizedBox(height: 8),
                  for (var i = 0; i < _micros.length; i++) _buildMicroCard(l10n, i, _micros[i]),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _pickMicro,
                      icon: const Icon(LucideIcons.plus),
                      label: Text(l10n.labelAddMicro),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vm.saveForReuse,
                    onChanged: (v) => vm.setSaveForReuse(v ?? false),
                    title: Text(l10n.labelSaveForReuse),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: saving ? null : _submit,
                    child: saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(l10n.saveAction),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Đơn vị ở đuôi ô (luôn thấy, kể cả chữ 200%), nhãn ngắn; lời dẫn xuống dòng đủ (kiểm giao diện 03/12/2026: nhãn
  /// một dòng mất "(g)", lời dẫn dừng ở "(nhập …").
  Widget _numField(TextEditingController ctrl, String label, {required String unit, String? helper}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, suffixText: unit, helperText: helper, helperMaxLines: 10),
      validator: _validateNonNeg,
    ),
  );

  Widget _buildMicroCard(AppLocalizations l10n, int index, _MicroFormRow row) {
    final def = _vm.pack.nutrients[row.nutrientId]!;
    final isMineral = def.group == 'mineral';
    final isFlagged = _flaggedNutrients.contains(row.nutrientId);
    final cs = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isMineral ? l10n.labelMineralName(def.nameVi) : def.nameVi,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      _micros.removeAt(index).dispose();
                    });
                  },
                  icon: const Icon(LucideIcons.x),
                  tooltip: l10n.labelRemoveRow,
                ),
              ],
            ),
            if (row.nutrientId == 'folate') ...[
              const SizedBox(height: 6),
              DropdownButtonFormField<LabelFolateMode>(
                isExpanded: true,
                initialValue: row.folateMode ?? LabelFolateMode.folateGeneral,
                decoration: InputDecoration(labelText: l10n.labelFolateMode),
                items: [
                  DropdownMenuItem(value: LabelFolateMode.folicAcidOnly, child: Text(l10n.labelFolicAcid)),
                  DropdownMenuItem(value: LabelFolateMode.folateWithFolicAcid, child: Text(l10n.labelFolateWithFolic)),
                  DropdownMenuItem(value: LabelFolateMode.folateGeneral, child: Text(l10n.labelFolate)),
                ],
                onChanged: (m) {
                  if (m == null) return;
                  setState(() {
                    row.folateMode = m;
                    if (m == LabelFolateMode.folicAcidOnly) {
                      row.unit = LabelUnit.ug;
                      row.form = NutrientForm.folicAcid;
                    } else if (m == LabelFolateMode.folateWithFolicAcid) {
                      row.unit = LabelUnit.ugDfe;
                      row.form = NutrientForm.unknown;
                    } else {
                      row.unit = LabelUnit.ug;
                      row.form = NutrientForm.unknown;
                    }
                  });
                },
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: l10n.labelAmount,
                      errorText: isFlagged ? l10n.labelCheckMgUg : null,
                    ),
                    validator: _validateNonNeg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _unitSelector(l10n, row)),
              ],
            ),
            if (row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateWithFolicAcid) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: row.secondaryFolicAcid,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: l10n.labelFolicPart),
                validator: _validateNonNeg,
              ),
            ],
            if (_needsFormDropdown(row)) ...[const SizedBox(height: 8), _formSelector(l10n, row)],
            if (isMineral)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.labelMineralHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _unitSelector(AppLocalizations l10n, _MicroFormRow row) {
    const ug = DropdownMenuItem(value: LabelUnit.ug, child: Text('µg'));
    const mg = DropdownMenuItem(value: LabelUnit.mg, child: Text('mg'));
    const iu = DropdownMenuItem(value: LabelUnit.iu, child: Text('IU'));
    final ugDfe = DropdownMenuItem(value: LabelUnit.ugDfe, child: Text(l10n.labelUgConverted));
    final items = <DropdownMenuItem<LabelUnit>>[];
    if (row.nutrientId == 'vitA' || row.nutrientId == 'vitD') {
      items.addAll(const [ug, iu]);
    } else if (row.nutrientId == 'vitE') {
      items.addAll(const [mg, iu]);
    } else if (row.nutrientId == 'folate') {
      if (row.folateMode == LabelFolateMode.folicAcidOnly) {
        items.add(ug);
      } else if (row.folateMode == LabelFolateMode.folateWithFolicAcid) {
        items.add(ugDfe);
      } else {
        items.addAll([DropdownMenuItem(value: LabelUnit.ug, child: Text(l10n.labelUgActual)), ugDfe]);
      }
    } else if (_vm.defaultUnit(row.nutrientId) == LabelUnit.ug) {
      items.addAll(const [ug, mg]);
    } else {
      items.addAll(const [mg, ug]);
    }
    final allowed = _vm.convertibleUnits(row.nutrientId, [for (final i in items) i.value!]);
    items.removeWhere((i) => !allowed.contains(i.value));
    return DropdownButtonFormField<LabelUnit>(
      isExpanded: true,
      key: ValueKey('unit-${row.nutrientId}-${row.folateMode}-${row.unit}'),
      initialValue: items.any((i) => i.value == row.unit) ? row.unit : items.first.value,
      decoration: const InputDecoration(),
      items: items,
      onChanged: (u) {
        if (u != null) {
          setState(() {
            row.unit = u;
            if (row.nutrientId == 'vitE' && u == LabelUnit.iu && row.form == NutrientForm.syntheticMass) {
              row.form = NutrientForm.synthetic2r;
            }
          });
        }
      },
    );
  }

  bool _needsFormDropdown(_MicroFormRow row) =>
      row.nutrientId == 'vitA' ||
      row.nutrientId == 'vitE' ||
      (row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateGeneral);

  Widget _formSelector(AppLocalizations l10n, _MicroFormRow row) {
    DropdownMenuItem<String> item(String value, String label) => DropdownMenuItem(value: value, child: Text(label));
    final items = <DropdownMenuItem<String>>[];
    if (row.nutrientId == 'vitA') {
      items.addAll([
        item(NutrientForm.unknown, l10n.labelFormUnknown),
        item(NutrientForm.retinol, l10n.labelRetinol),
        item(NutrientForm.betaCarotene, l10n.labelBetaCarotene),
      ]);
    } else if (row.nutrientId == 'vitE') {
      if (row.unit == LabelUnit.iu) {
        items.addAll([
          item(NutrientForm.unknown, l10n.labelFormUnknown),
          item(NutrientForm.natural2r, l10n.labelNatural),
          item(NutrientForm.synthetic2r, l10n.labelSynthetic),
        ]);
      } else {
        items.addAll([
          item(NutrientForm.unknown, l10n.labelFormUnknown),
          item(NutrientForm.natural2r, l10n.labelNatural),
          item(NutrientForm.synthetic2r, l10n.labelSyntheticPotency),
          item(NutrientForm.syntheticMass, l10n.labelSyntheticMass),
        ]);
      }
    } else if (row.nutrientId == 'folate' && row.folateMode == LabelFolateMode.folateGeneral) {
      items.addAll([
        item(NutrientForm.unknown, l10n.labelSourceUnknown),
        item(NutrientForm.folicAcid, l10n.labelSaysFolicAcid),
      ]);
    }

    return DropdownButtonFormField<String>(
      isExpanded: true,
      key: ValueKey('form-${row.nutrientId}-${row.folateMode}-${row.unit}-${row.form}'),
      initialValue: items.any((i) => i.value == row.form) ? row.form : items.first.value,
      decoration: InputDecoration(labelText: l10n.labelForm),
      items: items,
      onChanged: (v) {
        if (v != null) setState(() => row.form = v);
      },
    );
  }
}
