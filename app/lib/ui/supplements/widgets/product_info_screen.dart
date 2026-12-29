/// Sản phẩm mới, Sửa sản phẩm (hộp thoại toàn màn hình, K3): tên, mã vạch, đơn vị đếm, số đơn vị mỗi khẩu phần, hộp
/// đang mở (khi thêm mới).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/product_info_view_model.dart';
import 'brand_suggest_field.dart';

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
    _unitsPerServing = TextEditingController(
      text: ups != null
          ? editableNumber(ups)
          : _vm.servingNeedsInput
          ? ''
          : '1',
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

  /// Viên nén, viên nang, viên nang mềm cùng là "viên": đổi qua lại giữ số đã điền.
  static const _pillUnits = {CountUnit.tablet, CountUnit.capsule, CountUnit.softgel};

  void _selectCountUnit(CountUnit v) => setState(() {
    final sameKind = v == _countUnit || (_pillUnits.contains(v) && _pillUnits.contains(_countUnit));
    if (!sameKind) {
      if (_autoUnitsPerServing != null && _unitsPerServing.text == _autoUnitsPerServing) _unitsPerServing.clear();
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
    _boxRemaining.text,
    _boxExpiry.text,
    _countUnit,
  ];

  /// Đóng khi thêm mới thì về lại Xác nhận thành phần (thành phần còn nguyên), nên chỉ hỏi khi đã sửa ở màn này.
  bool get _hasUnsavedChanges => !listEquals(_formSnapshot(), _initialForm);

  @override
  void dispose() {
    _vm.removeListener(_onViewModel);
    _name.dispose();
    _barcode.dispose();
    _unitsPerServing.dispose();
    _boxRemaining.dispose();
    _boxExpiry.dispose();
    super.dispose();
  }

  /// Chữ phụ dưới ô số đơn vị mỗi khẩu phần: giải thích khi đổi số của sản phẩm đang dùng, gợi ý thìa khi nhãn không
  /// ghi số gam.
  String? _servingHelper(AppLocalizations l10n) {
    final changed = _vm.servingChange(_unitsPerServing.text);
    if (changed != null) return l10n.productServingChangeNote(fmt(changed), l10n.countUnit(_countUnit));
    return _vm.servingNeedsInput ? l10n.productServingUnclearHint : null;
  }

  void _clearError(ProductInfoError e) {
    if (_invalid == e) setState(() => _invalid = null);
  }

  String? _errorFor(AppLocalizations l10n, ProductInfoError e) {
    if (_invalid != e) return null;
    return switch (e) {
      ProductInfoError.nameRequired => l10n.productNameRequired,
      ProductInfoError.servingsInvalid => l10n.productServingsInvalid,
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
            Gutter(
              top: AppSpacing.md,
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
              child: TextField(
                controller: _unitsPerServing,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  _clearError(ProductInfoError.servingsInvalid);
                  // Chữ phụ giải thích theo số đang gõ.
                  if (_vm.isEdit) setState(() {});
                },
                decoration: InputDecoration(
                  // Nhãn dài xuống dòng thay vì bị cắt ở chữ lớn (kiểm giao diện 03/12/2026).
                  label: Text(l10n.productUnitsPerServingLabel, maxLines: 3),
                  helperText: _servingHelper(l10n),
                  // Chữ giải thích khi đổi khẩu phần dài hơn mức chung của theme ở chữ 200%.
                  helperMaxLines: 20,
                  errorText: _errorFor(l10n, ProductInfoError.servingsInvalid),
                ),
              ),
            ),
            if (!_vm.isEdit) ...[SectionHeader(l10n.productOpenBoxTitle), Gutter(child: _boxFields(l10n, large))],
          ],
        ),
      ),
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
