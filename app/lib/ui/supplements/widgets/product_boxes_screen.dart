/// Màn Quản lý hộp của một sản phẩm: số còn lại, hạn dùng; thêm, sửa, xóa hộp.
library;

import 'package:material_ui/material_ui.dart';
import 'package:journal_db/models.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/product_boxes_view_model.dart';

class ProductBoxesScreen extends StatelessWidget {
  const ProductBoxesScreen({super.key, required this.viewModel});

  final ProductBoxesViewModel viewModel;

  Future<void> _editBox(BuildContext context, Product product, [StockBox? box]) => showDialog<void>(
    context: context,
    builder: (_) => _BoxDialog(viewModel: viewModel, product: product, box: box),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final vm = viewModel;
        final product = vm.product;
        final unit = product == null ? '' : l10n.countUnit(product.countUnit);
        final valid = vm.validBoxes;
        final expired = vm.expiredBoxes;
        return Scaffold(
          appBar: AppBar(title: Text(product == null ? '' : l10n.boxesTitle(product.name))),
          body: !vm.loaded || product == null
              ? const Center(child: CircularProgressIndicator())
              : vm.boxes.isEmpty
              ? Center(child: Text(l10n.boxesEmpty))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (valid.isNotEmpty) ...[
                      Text(l10n.boxesValid, style: Theme.of(context).textTheme.titleSmall),
                      for (final b in valid)
                        ListTile(
                          title: Text(l10n.stockRemaining(fmt(b.remaining), unit)),
                          subtitle: Text(
                            b.expiryMonth == null ? l10n.boxNoExpiry : l10n.boxExpiry(fmtExpiryMonth(b.expiryMonth!)),
                          ),
                          trailing: const Icon(LucideIcons.chevronRight),
                          onTap: () => _editBox(context, product, b),
                        ),
                    ],
                    if (expired.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(l10n.boxesExpired, style: Theme.of(context).textTheme.titleSmall),
                      for (final b in expired)
                        ListTile(
                          title: Text(l10n.stockRemaining(fmt(b.remaining), unit)),
                          subtitle: Text(l10n.boxExpiry(fmtExpiryMonth(b.expiryMonth!))),
                          trailing: const Icon(LucideIcons.chevronRight),
                          onTap: () => _editBox(context, product, b),
                        ),
                    ],
                  ],
                ),
          floatingActionButton: product == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _editBox(context, product),
                  icon: const Icon(LucideIcons.plus),
                  label: Text(l10n.boxAdd),
                ),
        );
      },
    );
  }
}

/// Hộp thoại Thêm hộp / Sửa hộp; giữ ô nhập tới khi hộp thoại rời cây.
class _BoxDialog extends StatefulWidget {
  const _BoxDialog({required this.viewModel, required this.product, this.box});

  final ProductBoxesViewModel viewModel;
  final Product product;
  final StockBox? box;

  @override
  State<_BoxDialog> createState() => _BoxDialogState();
}

class _BoxDialogState extends State<_BoxDialog> {
  late final _remCtrl = TextEditingController(text: widget.box == null ? '' : fmt(widget.box!.remaining));
  late final _expCtrl = TextEditingController(
    text: widget.box?.expiryMonth == null ? '' : fmtExpiryMonth(widget.box!.expiryMonth!),
  );
  String? _err;
  bool _saving = false;

  @override
  void dispose() {
    _remCtrl.dispose();
    _expCtrl.dispose();
    super.dispose();
  }

  Future<void> _delete(AppLocalizations l10n, StockBox box) async {
    final vm = widget.viewModel;
    setState(() => _saving = true);
    await vm.deleteBox.execute(box.id);
    if (!mounted) return;
    if (vm.deleteBox.completed) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _err = l10n.boxDeleteFailed;
      });
    }
  }

  Future<void> _save(AppLocalizations l10n) async {
    final vm = widget.viewModel;
    final rem = double.tryParse(_remCtrl.text.trim().replaceAll(',', '.'));
    if (rem == null || !rem.isFinite || rem < 0) {
      setState(() => _err = l10n.boxRemainingNegative);
      return;
    }
    final parsed = parseExpiryMmYyyy(_expCtrl.text);
    if (!parsed.ok) {
      setState(() => _err = l10n.expiryInvalid);
      return;
    }
    setState(() {
      _saving = true;
      _err = null;
    });
    await vm.saveBox.execute((box: widget.box, remaining: rem, expiryMonth: parsed.yyyyMm));
    if (!mounted) return;
    if (vm.saveBox.completed) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _err = l10n.boxSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final box = widget.box;
    final error = Theme.of(context).colorScheme.error;
    // Nội dung cuộn khi màn thấp (xoay ngang, bàn phím mở; kiểm giao diện 03/12/2026).
    return AlertDialog(
      scrollable: true,
      title: Text(box == null ? l10n.boxAdd : l10n.boxEdit),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _remCtrl,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.boxRemainingUnit(l10n.countUnit(widget.product.countUnit))),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _expCtrl,
            enabled: !_saving,
            keyboardType: TextInputType.number,
            inputFormatters: const [ExpiryMonthInputFormatter()],
            decoration: InputDecoration(labelText: l10n.boxExpiryOptional, hintText: l10n.expiryHint),
          ),
          if (_err != null) ...[const SizedBox(height: 8), Text(_err!, style: TextStyle(color: error))],
        ],
      ),
      actions: [
        if (box != null)
          TextButton(
            onPressed: _saving ? null : () => _delete(l10n, box),
            child: Text(l10n.deleteAction, style: TextStyle(color: error)),
          ),
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(l10n.cancelAction)),
        FilledButton(onPressed: _saving ? null : () => _save(l10n), child: Text(l10n.saveAction)),
      ],
    );
  }
}
