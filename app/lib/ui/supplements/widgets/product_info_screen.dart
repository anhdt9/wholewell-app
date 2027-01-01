/// Sản phẩm mới, Sửa sản phẩm (hộp thoại toàn màn hình, K3): tên, mã vạch, đơn vị đếm, số đơn vị mà nhãn ghi lượng,
/// mỗi lần uống mấy đơn vị kèm lượng chất (thiết kế so-vien-thuc-uong), hộp đang mở (khi thêm mới). Khi sửa: chia "Theo
/// nhãn" (có cả thành phần) và "Bạn uống", một nút Lưu cho mọi thứ (thiết kế dung-nhu-nhan).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/dose_result.dart';
import '../../common/form_dialog.dart';
import '../../core/nutrient_units.dart';
import '../../core/push_once.dart';
import '../../labels.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import '../view_models/product_info_view_model.dart';
import 'brand_suggest_field.dart';
import 'edit_ingredient_screen.dart';
import 'ingredient_line_text.dart';

class ProductInfoScreen extends StatefulWidget {
  const ProductInfoScreen({super.key, required this.viewModel});

  final ProductInfoViewModel viewModel;

  @override
  State<ProductInfoScreen> createState() => _ProductInfoScreenState();
}

class _ProductInfoScreenState extends State<ProductInfoScreen> {
  late final TextEditingController _name;
  late final TextEditingController _barcode;
  late final TextEditingController _unitsPerServing;
  late final TextEditingController _usualUnits;
  final _labelFocus = FocusNode();

  /// Số trên nhãn đang là ô nhập: app chưa biết số này, hoặc người dùng chạm "Sửa".
  late bool _labelOpen;

  /// Người dùng đã tự nhập "Mỗi lần uống": giữ nguyên khi số trên nhãn đổi. Chưa nhập thì đi theo số trên nhãn và lưu là
  /// trống.
  late bool _usualTyped;
  final _boxRemaining = TextEditingController();
  final _boxExpiry = TextEditingController();
  late CountUnit _countUnit;
  bool _saving = false;

  /// Số app tự điền theo nhãn khi thêm mới (khẩu phần, số còn lại của hộp đầu), theo đơn vị đếm gợi ý; null khi không
  /// tự điền. Đổi sang đơn vị khác loại thì bỏ các số này nếu người dùng chưa sửa (rà soát code và luồng 18/12/2026,
  /// mục 4: 60 viên không thành 60 g).
  String? _autoUnitsPerServing;
  String? _autoBoxRemaining;

  /// Lỗi chỉ hiện sau khi bấm Lưu; sửa ô thì hết.
  ProductInfoError? _invalid;

  /// Ô của từng lỗi, để cuộn tới ô lỗi.
  final _fieldKeys = {for (final e in ProductInfoError.values) e: GlobalKey()};

  ProductInfoViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    final p = _vm.editing;
    _name = TextEditingController(text: p?.name ?? _vm.initialName ?? '');
    _barcode = TextEditingController(text: p?.barcode ?? _vm.initialBarcode ?? '');
    final ups = p?.unitsPerServing ?? _vm.initialUnitsPerServing;
    _unitsPerServing = TextEditingController(text: ups == null ? '' : editableNumber(ups));
    _labelOpen = ups == null;
    _usualTyped = p?.usualUnits != null;
    _usualUnits = TextEditingController(
      text: switch (p?.doseUnitsPrefill ?? ups) {
        final units? => editableNumber(units),
        null => '',
      },
    );
    _countUnit = p?.countUnit ?? _vm.initialCountUnit ?? CountUnit.tablet;
    final box = _vm.initialBoxRemaining;
    if (p == null && box != null) _boxRemaining.text = editableNumber(box);
    if (p == null) {
      if (_vm.initialUnitsPerServing != null) _autoUnitsPerServing = _unitsPerServing.text;
      if (box != null) _autoBoxRemaining = _boxRemaining.text;
    }
    _initialForm = _formSnapshot();
    // Biết sản phẩm đang dùng sau khi đọc xong: dựng lại để hiện chữ phụ giải thích (đặc tả product-serving-edit).
    _vm.addListener(_onViewModel);
  }

  void _selectCountUnit(CountUnit v) => setState(() {
    // Viên nén, viên nang, viên nang mềm cùng là "viên": đổi qua lại giữ số đã điền.
    final sameKind = v == _countUnit || (isPillUnit(v) && isPillUnit(_countUnit));
    // Từ viên sang g, ml hay ngược lại: hai số cũ không còn nghĩa, kể cả số đã nhập tay.
    final otherMeasure = isMeasuredUnit(v) != isMeasuredUnit(_countUnit);
    if (!sameKind) {
      if (otherMeasure || (_autoUnitsPerServing != null && _unitsPerServing.text == _autoUnitsPerServing)) {
        _unitsPerServing.clear();
        _labelOpen = true;
        if (otherMeasure) _usualTyped = false;
        if (!_usualTyped) _usualUnits.clear();
      }
      if (_autoBoxRemaining != null && _boxRemaining.text == _autoBoxRemaining) _boxRemaining.clear();
      _autoUnitsPerServing = null;
      _autoBoxRemaining = null;
    }
    _countUnit = v;
  });

  void _onViewModel() {
    if (mounted) setState(() {});
  }

  /// Giá trị form lúc mở, để hỏi "Bỏ thay đổi?" khi đã sửa (đặc tả audit-ux-2026-12, mục B).
  late final List<Object?> _initialForm;

  List<Object?> _formSnapshot() => [
    _name.text,
    _barcode.text,
    _unitsPerServing.text,
    _usualUnits.text,
    _boxRemaining.text,
    _boxExpiry.text,
    _countUnit,
  ];

  /// Đóng khi thêm mới thì về lại Xác nhận thành phần (thành phần còn nguyên), nên chỉ hỏi khi đã sửa ở màn này.
  bool get _hasUnsavedChanges => !listEquals(_formSnapshot(), _initialForm) || (_vm.lines?.linesChanged ?? false);

  @override
  void dispose() {
    _vm.removeListener(_onViewModel);
    _name.dispose();
    _barcode.dispose();
    _unitsPerServing.dispose();
    _usualUnits.dispose();
    _labelFocus.dispose();
    _boxRemaining.dispose();
    _boxExpiry.dispose();
    super.dispose();
  }

  /// Chữ phụ dưới ô số trên nhãn: số này không phải số người dùng uống; sửa số của sản phẩm đang dùng thì nói thêm lịch
  /// và lần đã uống giữ nguyên (đặc tả product-serving-edit).
  String _labelHelper(AppLocalizations l10n) => [
    isPillUnit(_countUnit) ? l10n.productLabelUnitsPillHelper : l10n.productLabelUnitsHelper,
    if (_vm.servingChange(_unitsPerServing.text) != null) l10n.productServingChangeNote(l10n.countUnit(_countUnit)),
  ].join(' ');

  /// "2 viên nang = 400 mg canxi, 5 µg vitamin D"; null khi số chưa hợp lệ hay không có chất nào biết lượng.
  String? _doseResult(AppLocalizations l10n) {
    final pack = _vm.pack;
    final dose = _vm.typedDose(unitsPerServing: _unitsPerServing.text, usualUnits: _usualUnits.text);
    if (pack == null || dose == null) return null;
    final result = doseResultText(l10n, NutrientUnits.of(context), pack, _vm.doseIngredients, dose.servings);
    return result == null ? null : l10n.productDoseResult(fmt(dose.units), l10n.countUnit(_countUnit), result);
  }

  void _openLabelField() {
    setState(() => _labelOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _labelFocus.requestFocus();
    });
  }

  void _clearError(ProductInfoError e) {
    if (_invalid == e) setState(() => _invalid = null);
  }

  String? _errorFor(AppLocalizations l10n, ProductInfoError e) {
    if (_invalid != e) return null;
    return switch (e) {
      ProductInfoError.nameRequired => l10n.productNameRequired,
      ProductInfoError.servingsInvalid || ProductInfoError.usualInvalid => l10n.productServingsInvalid,
      ProductInfoError.linesNeedReview => l10n.productLinesNeedReview(_vm.lines?.reviewCount ?? 0),
      ProductInfoError.boxRemainingNegative => l10n.boxRemainingNegative,
      ProductInfoError.expiryInvalid => l10n.expiryInvalid,
      ProductInfoError.boxRemainingMissing => l10n.boxRemainingMissing,
    };
  }

  void _reveal(ProductInfoError e) => WidgetsBinding.instance.addPostFrameCallback((_) {
    // Thiếu số còn lại báo ở ô số còn lại.
    final field = _fieldKeys[e == ProductInfoError.boxRemainingMissing ? ProductInfoError.boxRemainingNegative : e]!
        .currentContext;
    if (field != null) Scrollable.ensureVisible(field, alignment: 0.1, duration: Durations.medium2);
  });

  Future<void> _save() async {
    if (_saving) return;
    final input = (
      name: _name.text,
      barcode: _barcode.text,
      countUnit: _countUnit,
      unitsPerServing: _unitsPerServing.text,
      usualUnits: _usualTyped ? _usualUnits.text : '',
      boxRemaining: _boxRemaining.text,
      boxExpiry: _boxExpiry.text,
    );
    final invalid = _vm.validate(input);
    setState(() => _invalid = invalid);
    if (invalid != null) {
      _reveal(invalid);
      return;
    }
    setState(() => _saving = true);
    // Sản phẩm mới mở Chi tiết qua go_router; khi sửa chỉ đóng màn.
    final router = _vm.isEdit ? null : GoRouter.of(context);
    await _vm.save.execute(input);
    if (!mounted) return;
    final result = _vm.save.result;
    if (result is! Ok<int?>) {
      setState(() => _saving = false);
      await showSaveFailedDialog(context);
      return;
    }
    final newId = result.value;
    final nav = Navigator.of(context);
    if (newId == null) {
      AppFeedback.showSnack(context, AppLocalizations.of(context).changesSavedSnack);
      nav.pop(true);
      return;
    }
    nav.popUntil((r) => r.isFirst);
    await router?.push<void>(AppRoutes.product(newId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return FormDialog(
      title: _vm.isEdit ? l10n.productInfoEditTitle : l10n.productInfoTitle,
      onConfirm: _save,
      busy: _saving,
      hasChanges: () => _hasUnsavedChanges,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gutter(
              key: _fieldKeys[ProductInfoError.nameRequired],
              // Gõ phần đầu tên hãng thì gợi ý tên hãng từ thư viện DSLD (đặc tả brand-suggest).
              child: BrandSuggestField(
                controller: _name,
                viewModel: _vm,
                onChanged: (_) => _clearError(ProductInfoError.nameRequired),
                decoration: InputDecoration(
                  labelText: l10n.productNameLabel,
                  errorText: _errorFor(l10n, ProductInfoError.nameRequired),
                ),
              ),
            ),
            Gutter(
              top: AppSpacing.md,
              child: TextField(
                controller: _barcode,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.productBarcodeLabel),
              ),
            ),
            if (_vm.lines != null) SectionHeader(l10n.productLabelSection),
            Gutter(
              top: _vm.lines == null ? AppSpacing.md : AppSpacing.sm,
              child: DsDropdown<CountUnit>(
                label: l10n.productCountUnitLabel,
                value: _countUnit,
                entries: [for (final u in CountUnit.values) (value: u, label: l10n.countUnit(u))],
                onSelected: _selectCountUnit,
                helperText: switch (_vm.countUnitChange(_countUnit)) {
                  CountUnitChange.sameKind => l10n.productCountUnitChangeNote,
                  CountUnitChange.otherKind => l10n.productCountUnitKindChangeNote,
                  null => null,
                },
              ),
            ),
            Gutter(
              key: _fieldKeys[ProductInfoError.servingsInvalid],
              top: AppSpacing.md,
              child: _labelOpen ? _labelField(l10n, large) : _labelRow(l10n, large),
            ),
            if (_vm.lines case final lines?) ...[
              Gutter(
                key: _fieldKeys[ProductInfoError.linesNeedReview],
                top: AppSpacing.sm,
                child: _linesCard(l10n, lines),
              ),
              if (_errorFor(l10n, ProductInfoError.linesNeedReview) case final error?)
                Gutter(top: AppSpacing.sm, child: FieldErrorText(error)),
              if (lines.linesChanged && _vm.inUse)
                Gutter(
                  top: AppSpacing.sm,
                  child: Text(l10n.confirmEditIntro, style: context.noteText),
                ),
              SectionHeader(l10n.productUsageSection),
            ],
            Gutter(
              key: _fieldKeys[ProductInfoError.usualInvalid],
              top: _vm.lines == null ? AppSpacing.md : AppSpacing.sm,
              child: TextField(
                controller: _usualUnits,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                // Dòng kết quả đổi theo số đang gõ.
                onChanged: (_) => setState(() {
                  _usualTyped = true;
                  if (_invalid == ProductInfoError.usualInvalid) _invalid = null;
                }),
                decoration: InputDecoration(
                  labelText: l10n.productUsualUnitsLabel,
                  suffixText: l10n.countUnit(_countUnit),
                  helperText: _doseResult(l10n),
                  helperMaxLines: 8,
                  errorText: _errorFor(l10n, ProductInfoError.usualInvalid),
                ),
              ),
            ),
            if (!_vm.isEdit) ...[SectionHeader(l10n.productOpenBoxTitle), Gutter(child: _boxFields(l10n, large))],
          ],
        ),
      ),
    );
  }

  /// Các dòng thành phần: chạm một dòng để sửa hay xóa.
  Widget _linesCard(AppLocalizations l10n, ConfirmIngredientsViewModel lines) => GroupCard(
    dividerInset: GroupCard.textRowTextInset,
    children: [
      for (final (i, l) in lines.lines.indexed)
        ListRow(
          title: ingredientLineName(l10n, lines.pack, l),
          subtitleWidget: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ingredientLineDetail(l10n, lines, l) case final detail when detail.isNotEmpty) Text(detail),
              ?ingredientLineNote(l10n, lines, l),
            ],
          ),
          trailing: const Chevron(),
          onTap: () => _editLine(lines, i),
        ),
      ListRow(title: l10n.confirmAddLine, trailing: const Icon(AppIcons.add), onTap: () => _editLine(lines)),
    ],
  );

  Future<void> _editLine(ConfirmIngredientsViewModel lines, [int? index]) async {
    final edited = await context.pushScreenOnce<EditableIngredient>(
      (_) => EditIngredientScreen(
        viewModel: lines,
        initial: index == null ? EditableIngredient() : lines.lines[index],
        isNew: index == null,
        onDelete: index == null ? null : () => lines.removeLine(index),
      ),
    );
    if (edited != null) lines.saveLine(index, edited);
    if (mounted) _clearError(ProductInfoError.linesNeedReview);
  }

  /// "Nhãn ghi lượng cho 1 viên nang" kèm nút Sửa; chữ lớn thì nút xuống dưới.
  Widget _labelRow(AppLocalizations l10n, bool large) {
    final text = Text(
      l10n.productLabelUnitsLine(_unitsPerServing.text, l10n.countUnit(_countUnit)),
      style: Theme.of(context).textTheme.bodyMedium,
    );
    final edit = TextButton(onPressed: _openLabelField, child: Text(l10n.editAction));
    return large
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, edit])
        : Row(
            children: [
              Expanded(child: text),
              edit,
            ],
          );
  }

  /// Ô số trên nhãn. Chữ lớn thì câu hỏi dài hơn một dòng nên nằm trên ô, không đè lên số trong ô.
  Widget _labelField(AppLocalizations l10n, bool large) {
    final unit = l10n.countUnit(_countUnit);
    final question = isPillUnit(_countUnit) ? l10n.productLabelUnitsPillLabel : l10n.productLabelUnitsLabel(unit);
    final field = TextField(
      key: const ValueKey('label-units'),
      controller: _unitsPerServing,
      focusNode: _labelFocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      // Chữ phụ và dòng kết quả theo số đang gõ.
      onChanged: (v) => setState(() {
        if (_invalid == ProductInfoError.servingsInvalid) _invalid = null;
        if (!_usualTyped) _usualUnits.text = v;
      }),
      decoration: InputDecoration(
        labelText: large ? null : question,
        suffixText: unit,
        helperText: _labelHelper(l10n),
        // Chữ giải thích dài hơn mức chung của theme ở chữ 200%.
        helperMaxLines: 20,
        errorText: _errorFor(l10n, ProductInfoError.servingsInvalid),
      ),
    );
    if (!large) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        ExcludeSemantics(child: Text(question)),
        Semantics(label: question, child: field),
      ],
    );
  }

  /// Hai ô của hộp đang mở: cạnh nhau khi đủ chỗ; chữ lớn thì xếp dọc để nhãn không bị cắt (kiểm giao diện
  /// 03/12/2026).
  Widget _boxFields(AppLocalizations l10n, bool large) {
    final remaining = TextField(
      key: _fieldKeys[ProductInfoError.boxRemainingNegative],
      controller: _boxRemaining,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) {
        _clearError(ProductInfoError.boxRemainingNegative);
        _clearError(ProductInfoError.boxRemainingMissing);
      },
      decoration: InputDecoration(
        label: Text(l10n.boxRemainingLabel, maxLines: 2),
        errorText:
            _errorFor(l10n, ProductInfoError.boxRemainingNegative) ??
            _errorFor(l10n, ProductInfoError.boxRemainingMissing),
        errorMaxLines: 3,
      ),
    );
    final expiry = TextField(
      key: _fieldKeys[ProductInfoError.expiryInvalid],
      controller: _boxExpiry,
      keyboardType: TextInputType.number,
      inputFormatters: const [ExpiryMonthInputFormatter()],
      onChanged: (_) {
        _clearError(ProductInfoError.expiryInvalid);
        _clearError(ProductInfoError.boxRemainingMissing);
      },
      decoration: InputDecoration(
        label: Text(l10n.boxExpiryLabel, maxLines: 2),
        helperText: l10n.expiryHint,
        errorText: _errorFor(l10n, ProductInfoError.expiryInvalid),
        errorMaxLines: 3,
      ),
    );
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          remaining,
          const SizedBox(height: AppSpacing.md),
          expiry,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: remaining),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: expiry),
      ],
    );
  }
}
