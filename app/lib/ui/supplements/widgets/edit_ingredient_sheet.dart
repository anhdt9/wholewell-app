/// Bảng sửa một dòng thành phần: chất, lượng, đơn vị theo nhãn, dạng hợp chất (vitamin E, vitamin A).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/confirm_ingredients_view_model.dart';

/// Bảng sửa một dòng thành phần; trả dòng đã sửa (đã xác nhận) hoặc null khi đóng.
class EditIngredientSheet extends StatefulWidget {
  const EditIngredientSheet({super.key, required this.viewModel, required this.initial});

  final ConfirmIngredientsViewModel viewModel;
  final EditableIngredient initial;

  @override
  State<EditIngredientSheet> createState() => _EditIngredientSheetState();
}

class _EditIngredientSheetState extends State<EditIngredientSheet> {
  String? _nutrientId;
  bool _isFree = false;
  late TextEditingController _freeName;
  late TextEditingController _amountCtrl;
  LabelUnit? _unit;
  late String _form;
  late bool _isCompound;
  String? _amountError;
  String? _unitError;

  @override
  void initState() {
    super.initState();
    _nutrientId = widget.initial.nutrientId;
    _isFree = widget.initial.nutrientId == null && (widget.initial.freeName?.isNotEmpty ?? false);
    _freeName = TextEditingController(text: widget.initial.freeName ?? '');
    _amountCtrl = TextEditingController(
      text: widget.initial.labelAmount == null ? '' : '${widget.initial.labelAmount}',
    );
    final unit = widget.initial.labelUnit;
    // Đơn vị không hợp với chất thì để trống cho người dùng chọn, không tự đổi sang đơn vị khác.
    _unit = unit != null && _allowedUnitsFor(_nutrientId, _isFree).contains(unit) ? unit : null;
    _form = widget.initial.form;
    _isCompound = widget.initial.isCompound;
  }

  @override
  void dispose() {
    _freeName.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  List<LabelUnit> _allowedUnitsFor(String? nid, bool isFree) => widget.viewModel.allowedUnitsFor(nid, isFree: isFree);

  String _unitDisplay(LabelUnit u) => switch (u) {
    LabelUnit.mg => 'mg',
    LabelUnit.ug => 'µg',
    LabelUnit.iu => 'IU',
    LabelUnit.g => 'g',
    LabelUnit.ugDfe => 'µg DFE',
    LabelUnit.ugRae => 'µg RAE',
    LabelUnit.mgNe => 'mg NE',
  };

  void _dropUnitIfNotAllowed() {
    final unit = _unit;
    if (unit != null && !_allowedUnitsFor(_nutrientId, _isFree).contains(unit)) {
      _unit = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nutrients = widget.viewModel.pack.nutrients.values
        .where((d) => (d.group != 'macro' || d.id == 'fiber') && d.id != 'retinol')
        .toList();
    final compounds = _nutrientId == null ? null : widget.viewModel.pack.compounds[_nutrientId!];
    final compoundMeta = _nutrientId == null ? null : widget.viewModel.pack.compoundMeta[_nutrientId!];
    final allowedUnits = _allowedUnitsFor(_nutrientId, _isFree);
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
            child: Text(l10n.editLineTitle, style: t.titleMedium),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final warning in [
                    if (widget.initial.needsCheck) l10n.editLineNotOnImage,
                    if (widget.initial.groupsDiffer) l10n.editLineGroupsDiffer,
                    if (widget.viewModel.hasDuplicate(widget.initial)) l10n.editLineDuplicateNutrient,
                    if (widget.initial.ambiguousAmount) l10n.editLineAmbiguousNumber,
                  ]) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: ww.warningContainer,
                        borderRadius: AppRadius.controlRadius,
                        border: Border.all(color: ww.warningBorder),
                      ),
                      child: Text('⚠ $warning', style: t.bodySmall?.copyWith(color: ww.onWarningContainer)),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _isFree ? '__free__' : _nutrientId,
                    decoration: InputDecoration(labelText: l10n.nutrientLabel),
                    items: [
                      for (final d in nutrients)
                        DropdownMenuItem(
                          value: d.id,
                          child: Text(d.nameVi, overflow: TextOverflow.ellipsis),
                        ),
                      DropdownMenuItem(
                        value: addedSugarId,
                        child: Text(l10n.addedSugarName, overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: '__free__',
                        child: Text(l10n.otherNutrientOption, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        if (v == '__free__') {
                          _isFree = true;
                          _nutrientId = null;
                          _isCompound = false;
                          _form = NutrientForm.unknown;
                        } else {
                          _isFree = false;
                          _nutrientId = v;
                          _form = NutrientForm.unknown;
                          _isCompound = false;
                        }
                        _dropUnitIfNotAllowed();
                      });
                    },
                  ),
                  if (_isFree) ...[
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _freeName,
                      decoration: InputDecoration(labelText: l10n.freeNameLabel),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _amountCtrl,
                          style: tabularNumberStyle(null),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: l10n.amountPerServingLabel,
                            errorText: _amountError,
                            errorMaxLines: 3,
                          ),
                          onChanged: (_) {
                            if (_amountError != null) setState(() => _amountError = null);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 2,
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: l10n.unitFieldLabel,
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            errorText: _unitError,
                            errorMaxLines: 3,
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<LabelUnit>(
                              value: _unit,
                              isExpanded: true,
                              isDense: true,
                              hint: Text(l10n.unitHint),
                              items: [
                                for (final u in allowedUnits) DropdownMenuItem(value: u, child: Text(_unitDisplay(u))),
                              ],
                              onChanged: (u) {
                                if (u != null) {
                                  setState(() {
                                    _unit = u;
                                    _unitError = null;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!_isFree && compounds != null && compounds.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: !_isCompound
                          ? '__elemental__'
                          : (compounds.containsKey(_form) ? _form : NutrientForm.unknown),
                      decoration: InputDecoration(labelText: l10n.formOnLabel),
                      items: [
                        DropdownMenuItem(value: '__elemental__', child: Text(l10n.elementalOption)),
                        for (final fid in compounds.keys)
                          DropdownMenuItem(
                            value: fid,
                            child: Text(compoundMeta?[fid]?.nameVi ?? fid, overflow: TextOverflow.ellipsis),
                          ),
                        DropdownMenuItem(value: NutrientForm.unknown, child: Text(l10n.unknownFormCautious)),
                      ],
                      onChanged: (v) {
                        setState(() {
                          if (v == '__elemental__' || v == null) {
                            _isCompound = false;
                            _form = NutrientForm.unknown;
                          } else {
                            _isCompound = true;
                            _form = v;
                          }
                        });
                      },
                    ),
                  ],
                  if (!_isFree && _nutrientId == 'vitE') ...[
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _form == NutrientForm.natural2r || _form == NutrientForm.synthetic2r
                          ? _form
                          : NutrientForm.unknown,
                      decoration: InputDecoration(labelText: l10n.vitEFormLabel),
                      items: [
                        DropdownMenuItem(value: NutrientForm.natural2r, child: Text(l10n.vitENatural)),
                        DropdownMenuItem(value: NutrientForm.synthetic2r, child: Text(l10n.vitESynthetic)),
                        DropdownMenuItem(value: NutrientForm.unknown, child: Text(l10n.ingredientUnknownForm)),
                      ],
                      onChanged: (v) => setState(() => _form = v ?? NutrientForm.unknown),
                    ),
                  ],
                  if (!_isFree && _nutrientId == 'vitA') ...[
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _form == NutrientForm.retinol || _form == NutrientForm.betaCarotene
                          ? _form
                          : NutrientForm.unknown,
                      decoration: InputDecoration(labelText: l10n.vitAFormLabel),
                      items: [
                        DropdownMenuItem(value: NutrientForm.retinol, child: Text(l10n.vitARetinol)),
                        DropdownMenuItem(value: NutrientForm.betaCarotene, child: Text(l10n.vitABetaCarotene)),
                        DropdownMenuItem(value: NutrientForm.unknown, child: Text(l10n.ingredientUnknownForm)),
                      ],
                      onChanged: (v) => setState(() => _form = v ?? NutrientForm.unknown),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: _submitLine, child: Text(l10n.confirmLineAction)),
            ),
          ),
        ],
      ),
    );
  }

  void _submitLine() {
    final l10n = AppLocalizations.of(context);
    final amt = double.tryParse(_amountCtrl.text.trim().replaceAll(',', '.'));
    final amountOk = amt != null && amt.isFinite && amt > 0;
    final unit = _unit;
    setState(() {
      _amountError = amountOk ? null : l10n.amountPositiveError;
      _unitError = unit == null ? l10n.unitRequiredError : null;
    });
    if (!amountOk || unit == null) return;
    if (!_isFree && _nutrientId == null) return;
    if (_isFree && _freeName.text.trim().isEmpty) return;
    if (!_isFree) {
      final ok = widget.viewModel.unitCompatible(
        nutrientId: _nutrientId,
        form: _form,
        amount: amt,
        unit: unit,
        isCompound: _isCompound,
      );
      if (!ok) {
        AppFeedback.showSnack(context, l10n.unitIncompatibleSnack);
        return;
      }
    }
    Navigator.pop(
      context,
      EditableIngredient(
        nutrientId: _isFree ? null : _nutrientId,
        freeName: _isFree ? _freeName.text.trim() : null,
        form: _form,
        labelAmount: amt,
        labelUnit: unit,
        isCompound: _isCompound,
        origin: widget.initial.origin,
        confirmed: true,
        // Người dùng đã xem câu cảnh báo dòng trùng trong bảng này và xác nhận riêng dòng.
        duplicateReviewed: true,
        // Lượng axit folic kèm dòng folate chỉ còn đúng khi chất, đơn vị và lượng không đổi.
        folicAcidUg:
            !_isFree &&
                _nutrientId == widget.initial.nutrientId &&
                unit == widget.initial.labelUnit &&
                amt == widget.initial.labelAmount
            ? widget.initial.folicAcidUg
            : null,
      ),
    );
  }
}
