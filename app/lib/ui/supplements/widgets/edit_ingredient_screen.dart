/// Sửa dòng, Thêm dòng thành phần (hộp thoại toàn màn hình, K3): chất, lượng, đơn vị theo nhãn, dạng hợp chất
/// (vitamin E, vitamin A). Nút "Xác nhận" trả dòng đã sửa (đã xác nhận); đóng trả null.
library;

import '../../../domain/number_input.dart';

import 'package:flutter/services.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/supplement_label_parser.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import 'label_row_image.dart';

class EditIngredientScreen extends StatefulWidget {
  const EditIngredientScreen({
    super.key,
    required this.viewModel,
    required this.initial,
    this.isNew = false,
    this.labelNote,
    this.labelImages,
    this.onDelete,
  });

  final ConfirmIngredientsViewModel viewModel;
  final EditableIngredient initial;

  /// Câu nói nhãn ghi gì, ở đầu bảng, khi nhãn không ghi lượng của chất (đặc tả dong-nhan-khong-ghi-luong).
  final String? labelNote;

  /// Ảnh nhãn của màn Xác nhận, cho dải ảnh hàng của [initial] (nếu có vùng).
  final LabelImageCache? labelImages;

  /// Dòng mới thêm (tiêu đề "Thêm dòng").
  final bool isNew;

  /// "Xóa dòng" ở cuối bảng, rồi bảng đóng; null thì không có (màn Xác nhận có nút xóa ở từng dòng).
  final VoidCallback? onDelete;

  @override
  State<EditIngredientScreen> createState() => _EditIngredientScreenState();
}

class _EditIngredientScreenState extends State<EditIngredientScreen> {
  /// Giá trị danh sách cho "Chất khác" và "Nguyên tố".
  static const _freeValue = '__free__';
  static const _elementalValue = '__elemental__';

  String? _nutrientId;
  bool _isFree = false;
  late final TextEditingController _freeName;
  late final TextEditingController _amountCtrl;

  /// Chữ dạng in trên nhãn ("as …", trong ngoặc): chỉ để xem, không đổi cách tính.
  late final TextEditingController _labelForm;
  LabelUnit? _unit;
  late String _form;
  late bool _isCompound;

  /// Lỗi chỉ hiện sau khi bấm Xác nhận; sửa ô thì hết.
  String? _nutrientError;
  String? _freeNameError;
  String? _amountError;
  String? _unitError;

  late final List<Object?> _initialValues;

  List<Object?> get _values => [
    _nutrientId,
    _isFree,
    _freeName.text,
    _amountCtrl.text,
    _unit,
    _form,
    _isCompound,
    _labelForm.text,
  ];

  @override
  void initState() {
    super.initState();
    _nutrientId = widget.initial.nutrientId;
    _isFree = widget.initial.nutrientId == null && (widget.initial.freeName?.isNotEmpty ?? false);
    _freeName = TextEditingController(text: widget.initial.freeName ?? '');
    _amountCtrl = TextEditingController(text: _exact(widget.initial.labelAmount));
    _labelForm = TextEditingController(text: widget.initial.labelForm ?? '');
    _form = widget.initial.form;
    _isCompound = widget.initial.isCompound;
    final unit = widget.initial.labelUnit;
    // Đơn vị không hợp với chất thì để trống cho người dùng chọn, không tự đổi sang đơn vị khác.
    _unit = unit != null && _allowedUnits.contains(unit) ? unit : null;
    _initialValues = _values;
  }

  @override
  void dispose() {
    _freeName.dispose();
    _amountCtrl.dispose();
    _labelForm.dispose();
    super.dispose();
  }

  /// Lượng đúng như đã đọc (không làm tròn), số nguyên thì bỏ phần thập phân.
  static String _exact(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v'.replaceAll('.', ',');
  }

  List<LabelUnit> get _allowedUnits => widget.viewModel.allowedUnitsFor(_nutrientId, isFree: _isFree, form: _form);

  static String _unitDisplay(LabelUnit u) => switch (u) {
    LabelUnit.mg => 'mg',
    LabelUnit.ug => 'µg',
    LabelUnit.iu => 'IU',
    LabelUnit.g => 'g',
    LabelUnit.ugDfe => 'µg DFE',
    LabelUnit.ugRae => 'µg RAE',
    LabelUnit.mgNe => 'mg NE',
  };

  bool _changed() {
    final now = _values;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _initialValues[i]) return true;
    }
    return false;
  }

  void _pickNutrient(String value) {
    setState(() {
      _isFree = value == _freeValue;
      _nutrientId = _isFree ? null : value;
      _form = NutrientForm.unknown;
      _isCompound = false;
      _nutrientError = null;
      final unit = _unit;
      if (unit != null && !_allowedUnits.contains(unit)) _unit = null;
    });
  }

  /// Khối lượng beta-caroten ghi mg, µg; vitamin A ghi µg RAE, IU: đổi cách tính mà đơn vị không còn hợp thì để trống,
  /// hợp với đơn vị trên nhãn thì về đơn vị đó.
  void _pickVitAForm(String form) {
    setState(() {
      _form = form;
      final allowed = _allowedUnits;
      if (allowed.contains(_unit)) return;
      final label = widget.initial.labelUnit;
      _unit = allowed.contains(label) ? label : null;
      if (_unit != null) _unitError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final nutrients = vm.pack.nutrients.values.where(
      (d) => (d.group != 'macro' || d.id == 'fiber') && d.id != 'retinol',
    );
    final compounds = _nutrientId == null ? null : vm.pack.compounds[_nutrientId!];
    final compoundMeta = _nutrientId == null ? null : vm.pack.compoundMeta[_nutrientId!];
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    // Có tỷ lệ hợp chất, hoặc chất mà nhãn hay ghi tên hợp chất (bo, vanadi): chọn được nguyên tố hay chưa rõ dạng.
    final hasFormChoice =
        (compounds != null && compounds.isNotEmpty) ||
        SupplementLabelParser.compoundNameNutrients.contains(_nutrientId);
    final warnings = [
      if (widget.initial.groupsDiffer) l10n.editLineGroupsDiffer,
      // Theo chất đang chọn: đổi sang chất đã có dòng khác cũng phải thấy trước khi xác nhận.
      if (vm.hasDuplicateOf(_nutrientId, _form, except: widget.initial)) l10n.editLineDuplicateNutrient,
      if (widget.initial.ambiguousAmount) l10n.editLineAmbiguousNumber,
      if (widget.initial.lostDecimal) l10n.editLineLostDecimal,
      if (widget.initial.rowUncertain) l10n.editLineRowUnclear,
      if (widget.initial.nutrientId case final id? when vm.compoundNameUnclear(widget.initial))
        l10n.editLineCompoundName(l10n.ingredientNutrientName(vm.pack, id).toLowerCase()),
      if (vm.largeAmountWarning(widget.initial)) l10n.largeAmountWarning,
      if (widget.initial.readByPercent case final p?)
        l10n.editLineReadByPercent(fmt(p), fmt(widget.initial.labelAmount!), unitLabel(widget.initial.labelUnit!.name)),
      if (vm.percentMismatch(widget.initial) case final m?)
        l10n.editLinePercentMismatch(fmt(m.percent), fmt(m.implied), unitLabel(widget.initial.labelUnit!.name)),
    ];

    final amount = TextField(
      controller: _amountCtrl,
      style: tabularNumberStyle(null),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(label: Text(l10n.amountPerServingLabel, maxLines: 2), errorText: _amountError),
      onChanged: (_) => setState(() => _amountError = null),
    );
    final unit = DsDropdown<LabelUnit>(
      label: l10n.unitFieldLabel,
      value: _unit,
      entries: [for (final u in _allowedUnits) (value: u, label: _unitDisplay(u))],
      errorText: _unitError,
      onSelected: (u) => setState(() {
        _unit = u;
        _unitError = null;
      }),
    );

    return FormDialog(
      title: widget.isNew ? l10n.editLineNewTitle : l10n.editLineTitle,
      confirmLabel: l10n.confirmLineAction,
      onConfirm: _submit,
      hasChanges: _changed,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.labelNote case final note?)
              Gutter(
                bottom: AppSpacing.md,
                child: NoticeCard(message: note),
              ),
            for (final w in warnings)
              Gutter(
                bottom: AppSpacing.md,
                child: NoticeCard(tone: NoticeTone.warning, message: w),
              ),
            if ((widget.labelImages, widget.initial.labelRegion) case (final images?, final region?))
              Gutter(
                bottom: AppSpacing.md,
                child: LabelRowStrip(cache: images, region: region, text: widget.initial.labelRowText ?? ''),
              ),
            Gutter(
              child: DsDropdown<String>(
                label: l10n.nutrientLabel,
                value: _isFree ? _freeValue : _nutrientId,
                entries: [
                  for (final d in nutrients) (value: d.id, label: d.nameVi),
                  (value: addedSugarId, label: l10n.addedSugarName),
                  (value: _freeValue, label: l10n.otherNutrientOption),
                ],
                errorText: _nutrientError,
                onSelected: _pickNutrient,
              ),
            ),
            if (_isFree)
              Gutter(
                top: AppSpacing.md,
                child: TextField(
                  controller: _freeName,
                  decoration: InputDecoration(labelText: l10n.freeNameLabel, errorText: _freeNameError),
                  onChanged: (_) => setState(() => _freeNameError = null),
                ),
              ),
            Gutter(
              top: AppSpacing.md,
              child: large
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        amount,
                        const SizedBox(height: AppSpacing.md),
                        unit,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: amount),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(flex: 2, child: unit),
                      ],
                    ),
            ),
            Gutter(
              top: AppSpacing.md,
              child: TextField(
                controller: _labelForm,
                maxLines: null,
                inputFormatters: [LengthLimitingTextInputFormatter(labelFormMaxLength)],
                decoration: InputDecoration(
                  label: Text(l10n.labelFormFieldLabel, maxLines: 2),
                  helperText: l10n.labelFormFieldHelper,
                  helperMaxLines: 3,
                  suffixIcon: _labelForm.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.labelFormClear,
                          icon: const Icon(AppIcons.close),
                          onPressed: () => setState(_labelForm.clear),
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (!_isFree && hasFormChoice)
              Gutter(
                top: AppSpacing.md,
                child: DsDropdown<String>(
                  label: l10n.formOnLabel,
                  value: !_isCompound
                      ? _elementalValue
                      : ((compounds?.containsKey(_form) ?? false) ? _form : NutrientForm.unknown),
                  entries: [
                    (value: _elementalValue, label: l10n.elementalOption),
                    for (final fid in compounds?.keys ?? const <String>[])
                      (value: fid, label: compoundMeta?[fid]?.nameVi ?? fid),
                    (value: NutrientForm.unknown, label: l10n.unknownFormCautious),
                  ],
                  onSelected: (v) => setState(() {
                    _isCompound = v != _elementalValue;
                    _form = _isCompound ? v : NutrientForm.unknown;
                  }),
                ),
              ),
            if (!_isFree && _nutrientId == 'vitE')
              Gutter(
                top: AppSpacing.md,
                child: DsDropdown<String>(
                  label: l10n.vitEFormLabel,
                  value: _form == NutrientForm.natural2r || _form == NutrientForm.synthetic2r
                      ? _form
                      : NutrientForm.unknown,
                  entries: [
                    (value: NutrientForm.natural2r, label: l10n.vitENatural),
                    (value: NutrientForm.synthetic2r, label: l10n.vitESynthetic),
                    (value: NutrientForm.unknown, label: l10n.ingredientUnknownForm),
                  ],
                  onSelected: (v) => setState(() => _form = v),
                ),
              ),
            // Dạng folate (chủ dự án duyệt 17/12/2026): giới hạn an toàn chỉ áp cho axit folic; chưa rõ thì tính thận
            // trọng như toàn bộ là axit folic.
            if (!_isFree && _nutrientId == 'folate')
              Gutter(
                top: AppSpacing.md,
                child: DsDropdown<String>(
                  label: l10n.folateFormLabel,
                  value: _form == NutrientForm.folicAcid || _form == NutrientForm.naturalFolate
                      ? _form
                      : NutrientForm.unknown,
                  entries: [
                    (value: NutrientForm.folicAcid, label: l10n.folateFolicAcid),
                    (value: NutrientForm.naturalFolate, label: l10n.folateNatural),
                    (value: NutrientForm.unknown, label: l10n.unknownFormCautious),
                  ],
                  onSelected: (v) => setState(() => _form = v),
                ),
              ),
            if (!_isFree &&
                _nutrientId == 'folate' &&
                widget.viewModel.methylfolateByMass(labelForm: _labelForm.text, form: _form, unit: _unit))
              Gutter(
                top: AppSpacing.xs,
                child: Text(l10n.folateMethylByMassNote, style: context.noteText),
              ),
            if (!_isFree && _nutrientId == 'vitA')
              Gutter(
                top: AppSpacing.md,
                child: DsDropdown<String>(
                  label: l10n.vitAFormLabel,
                  value: switch (_form) {
                    NutrientForm.retinol || NutrientForm.betaCarotene || NutrientForm.betaCaroteneMass => _form,
                    _ => NutrientForm.unknown,
                  },
                  entries: [
                    (value: NutrientForm.retinol, label: l10n.vitARetinol),
                    (value: NutrientForm.betaCarotene, label: l10n.vitABetaCarotene),
                    (value: NutrientForm.betaCaroteneMass, label: l10n.vitABetaCaroteneMass),
                    (value: NutrientForm.unknown, label: l10n.ingredientUnknownForm),
                  ],
                  onSelected: _pickVitAForm,
                ),
              ),
            if (widget.onDelete case final onDelete?)
              Gutter(
                top: AppSpacing.lg,
                child: GroupCard(
                  children: [
                    DestructiveTile(
                      label: l10n.removeLineTooltip,
                      onPressed: () {
                        onDelete();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final amt = parseNumberInput(_amountCtrl.text);
    final amountOk = amt != null && amt.isFinite && amt > 0;
    final unit = _unit;
    final nutrientMissing = !_isFree && _nutrientId == null;
    final freeNameMissing = _isFree && _freeName.text.trim().isEmpty;
    final incompatible =
        amountOk &&
        unit != null &&
        !_isFree &&
        !nutrientMissing &&
        !widget.viewModel.unitCompatible(
          nutrientId: _nutrientId,
          form: _form,
          amount: amt,
          unit: unit,
          isCompound: _isCompound,
        );
    setState(() {
      _nutrientError = nutrientMissing ? l10n.nutrientRequiredError : null;
      _freeNameError = freeNameMissing ? l10n.freeNameRequiredError : null;
      _amountError = amountOk ? null : l10n.amountPositiveError;
      _unitError = unit == null ? l10n.unitRequiredError : (incompatible ? l10n.unitIncompatibleError : null);
    });
    if (!amountOk || unit == null || nutrientMissing || freeNameMissing || incompatible) {
      revealFirstError(context);
      return;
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
        labelRegion: widget.initial.labelRegion,
        labelRowText: widget.initial.labelRowText,
        // Người dùng đã xem câu cảnh báo dòng trùng trong màn này và xác nhận riêng dòng.
        duplicateReviewed: true,
        // Lượng axit folic kèm dòng folate chỉ còn đúng khi chất, đơn vị, lượng và dạng không đổi (chọn dạng khác thì
        // dạng người dùng chọn quyết định).
        labelForm: _labelForm.text.trim().isEmpty ? null : _labelForm.text.trim(),
        folicAcidUg:
            !_isFree &&
                _nutrientId == widget.initial.nutrientId &&
                unit == widget.initial.labelUnit &&
                amt == widget.initial.labelAmount &&
                _form == widget.initial.form
            ? widget.initial.folicAcidUg
            : null,
      ),
    );
  }
}
