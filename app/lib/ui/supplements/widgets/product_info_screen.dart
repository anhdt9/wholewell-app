/// Màn Thông tin sản phẩm: tên, mã vạch, đơn vị đếm, số đơn vị mỗi khẩu phần, hộp đang mở (khi thêm mới).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../labels.dart';
import '../view_models/product_info_view_model.dart';
import '../../core/unsaved_changes.dart';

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
  String? _error;
  bool _saving = false;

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
          ? fmt(ups)
          : _vm.servingNeedsInput
          ? ''
          : '1',
    );
    _countUnit = p?.countUnit ?? _vm.initialCountUnit ?? CountUnit.tablet;
    final box = _vm.initialBoxRemaining;
    if (p == null && box != null) _boxRemaining.text = fmt(box);
    _initialForm = _formSnapshot();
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

  bool get _hasUnsavedChanges => !listEquals(_formSnapshot(), _initialForm);

  @override
  void dispose() {
    _name.dispose();
    _barcode.dispose();
    _unitsPerServing.dispose();
    _boxRemaining.dispose();
    _boxExpiry.dispose();
    super.dispose();
  }

  String _errorText(AppLocalizations l10n, ProductInfoError e) => switch (e) {
    ProductInfoError.nameRequired => l10n.productNameRequired,
    ProductInfoError.servingsInvalid => l10n.productServingsInvalid,
    ProductInfoError.boxRemainingNegative => l10n.boxRemainingNegative,
    ProductInfoError.expiryInvalid => l10n.expiryInvalid,
  };

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final input = (
      name: _name.text,
      barcode: _barcode.text,
      countUnit: _countUnit,
      unitsPerServing: _unitsPerServing.text,
      boxRemaining: _boxRemaining.text,
      boxExpiry: _boxExpiry.text,
    );
    final invalid = _vm.validate(input);
    if (invalid != null) {
      setState(() => _error = _errorText(l10n, invalid));
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    // Sản phẩm mới mở Chi tiết qua go_router; khi sửa chỉ đóng màn.
    final router = _vm.isEdit ? null : GoRouter.of(context);
    await _vm.save.execute(input);
    if (!mounted) return;
    final result = _vm.save.result;
    if (result is! Ok<int?>) {
      setState(() {
        _saving = false;
        _error = l10n.productSaveFailed;
      });
      return;
    }
    final newId = result.value;
    final nav = Navigator.of(context);
    if (newId == null) {
      nav.pop(true);
      return;
    }
    nav.popUntil((r) => r.isFirst);
    await router?.push<void>(AppRoutes.product(newId));
  }

  @override
  Widget build(BuildContext context) =>
      UnsavedChangesScope(hasChanges: () => _hasUnsavedChanges, busy: () => _saving, child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_vm.isEdit ? l10n.productInfoEditTitle : l10n.productInfoTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.productNameLabel),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _barcode,
            decoration: InputDecoration(labelText: l10n.productBarcodeLabel),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<CountUnit>(
            // Chữ lớn: tên đơn vị cắt trong ô thay vì tràn ngang (kiểm giao diện 03/12/2026).
            isExpanded: true,
            initialValue: _countUnit,
            decoration: InputDecoration(labelText: l10n.productCountUnitLabel),
            items: [for (final u in CountUnit.values) DropdownMenuItem(value: u, child: Text(l10n.countUnit(u)))],
            onChanged: (v) {
              if (v != null) setState(() => _countUnit = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _unitsPerServing,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              // Nhãn dài xuống dòng thay vì bị cắt ở chữ lớn (kiểm giao diện 03/12/2026).
              label: Text(l10n.productUnitsPerServingLabel, maxLines: 3),
              helperText: _vm.servingNeedsInput ? l10n.productServingSpoonHint : null,
              helperMaxLines: 10,
            ),
          ),
          if (!_vm.isEdit) ...[
            const SizedBox(height: 20),
            Text(l10n.productOpenBoxTitle, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            // Hai ô cạnh nhau khi đủ chỗ; chữ lớn thì xếp dọc để nhãn không bị cắt (kiểm giao diện 03/12/2026).
            Builder(
              builder: (context) {
                final remaining = TextField(
                  controller: _boxRemaining,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(label: Text(l10n.boxRemainingLabel, maxLines: 2)),
                );
                final expiry = TextField(
                  controller: _boxExpiry,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [ExpiryMonthInputFormatter()],
                  decoration: InputDecoration(label: Text(l10n.boxExpiryLabel, maxLines: 2), hintText: l10n.expiryHint),
                );
                if (MediaQuery.textScalerOf(context).scale(1) >= 1.3) {
                  return Column(children: [remaining, const SizedBox(height: 12), expiry]);
                }
                return Row(
                  children: [
                    Expanded(child: remaining),
                    const SizedBox(width: 12),
                    Expanded(child: expiry),
                  ],
                );
              },
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.productSave)),
        ],
      ),
    );
  }
}
