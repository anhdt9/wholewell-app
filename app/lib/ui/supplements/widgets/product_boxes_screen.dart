/// Màn Hộp của một sản phẩm (K2): số còn lại, hạn dùng; thêm, sửa, xóa hộp trong hộp thoại toàn màn hình (K3).
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/product_boxes_view_model.dart';
import '../../core/system_bar_padding.dart';
import '../../core/push_once.dart';

class ProductBoxesScreen extends StatefulWidget {
  const ProductBoxesScreen({super.key, required this.viewModel});

  final ProductBoxesViewModel viewModel;

  @override
  State<ProductBoxesScreen> createState() => _ProductBoxesScreenState();
}

class _ProductBoxesScreenState extends State<ProductBoxesScreen> {
  final _fab = FabExtension();

  ProductBoxesViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _fab.dispose();
    super.dispose();
  }

  Future<void> _openBox(Product product, [StockBox? box]) =>
      context.pushScreenOnce<void>((_) => _BoxForm(viewModel: _vm, product: product, box: box));

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final product = vm.product;
    final ready = vm.loaded && product != null;

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.boxesTitle)),
      body: !ready
          ? vm.failed || vm.missing
                ? ErrorState(message: l10n.boxesLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry)
                : const DelayedProgress()
          : vm.boxes.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.sm),
                ObjectHeader(product.name),
                Expanded(
                  child: EmptyState(
                    icon: AppDuotone.stock,
                    tone: context.dsColors.series2,
                    message: l10n.boxesEmpty,
                    actionLabel: l10n.boxAdd,
                    onAction: () => _openBox(product),
                  ),
                ),
              ],
            )
          : NotificationListener<ScrollNotification>(
              onNotification: _fab.handle,
              child: ListView(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.fabClearance,
                ).withSystemBottom(context),
                children: [
                  ObjectHeader(product.name),
                  if (vm.validBoxes.isNotEmpty) ...[
                    SectionHeader.aboveCard(l10n.boxesValid),
                    Gutter(child: GroupCard(children: [for (final b in vm.validBoxes) _boxTile(l10n, product, b)])),
                  ],
                  if (vm.expiredBoxes.isNotEmpty) ...[
                    SectionHeader.aboveCard(l10n.boxesExpired),
                    Gutter(
                      child: GroupCard(
                        children: [for (final b in vm.expiredBoxes) _boxTile(l10n, product, b, expired: true)],
                      ),
                    ),
                  ],
                ],
              ),
            ),
      floatingActionButton: ready && vm.boxes.isNotEmpty
          ? ExtendedFab(extension: _fab, icon: AppIcons.add, label: l10n.boxAdd, onPressed: () => _openBox(product))
          : null,
    );
  }

  Widget _boxTile(AppLocalizations l10n, Product product, StockBox b, {bool expired = false}) => ListRow(
    leading: IconBadge(AppDuotone.stock, tone: expired ? context.dsColors.danger : context.dsColors.series2),
    title: l10n.stockRemaining(fmt(b.remaining), l10n.countUnit(product.countUnit)),
    subtitle: b.expiryMonth == null ? l10n.boxNoExpiry : l10n.boxExpiry(fmtExpiryMonth(b.expiryMonth!)),
    trailing: const Chevron(),
    onTap: () => _openBox(product, b),
  );
}

/// Thêm hộp mở thẳng từ nơi khác (nút "Thêm hộp" sau khi ghi; đặc tả ux-thao-tac-2026-12-18, mục 4): đợi đọc xong sản
/// phẩm rồi hiện biểu mẫu; Lưu hay đóng đều về lại màn trước.
class ProductBoxAddScreen extends StatelessWidget {
  const ProductBoxAddScreen({super.key, required this.viewModel});

  final ProductBoxesViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final product = viewModel.product;
      if (viewModel.loaded && product != null) return _BoxForm(viewModel: viewModel, product: product);
      final l10n = AppLocalizations.of(context);
      return Scaffold(
        appBar: DsAppBar(title: Text(l10n.boxAdd)),
        body: viewModel.failed || viewModel.missing
            ? ErrorState(message: l10n.boxesLoadFailed, actionLabel: l10n.retryAction, onAction: viewModel.retry)
            : const DelayedProgress(),
      );
    },
  );
}

/// Hộp thoại toàn màn hình Thêm hộp, Sửa hộp (K3).
class _BoxForm extends StatefulWidget {
  const _BoxForm({required this.viewModel, required this.product, this.box});

  final ProductBoxesViewModel viewModel;
  final Product product;
  final StockBox? box;

  @override
  State<_BoxForm> createState() => _BoxFormState();
}

class _BoxFormState extends State<_BoxForm> {
  late final _remaining = TextEditingController(text: widget.box == null ? '' : editableNumber(widget.box!.remaining));
  late final _expiry = TextEditingController(
    text: widget.box?.expiryMonth == null ? '' : fmtExpiryMonth(widget.box!.expiryMonth!),
  );

  /// Giá trị lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?").
  late final (String, String) _initial;

  bool _remainingError = false;
  bool _expiryError = false;

  ProductBoxesViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  bool get _busy => _vm.saveBox.running || _vm.deleteBox.running;

  @override
  void initState() {
    super.initState();
    _initial = (_remaining.text, _expiry.text);
  }

  @override
  void dispose() {
    _remaining.dispose();
    _expiry.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final rem = parseNumberInput(_remaining.text);
    final remOk = rem != null && rem.isFinite && rem >= 0;
    final parsed = parseExpiryMmYyyy(_expiry.text);
    setState(() {
      _remainingError = !remOk;
      _expiryError = !parsed.ok;
    });
    if (!remOk || !parsed.ok) return;
    await _vm.saveBox.execute((box: widget.box, remaining: rem, expiryMonth: parsed.yyyyMm));
    if (!mounted || _vm.saveBox.result == null) return;
    if (_vm.saveBox.completed) {
      final l10n = AppLocalizations.of(context);
      AppFeedback.showSnack(context, widget.box == null ? l10n.boxAddedSnack : l10n.changesSavedSnack);
      Navigator.of(context).pop();
    } else {
      _vm.saveBox.clearResult();
      await showSaveFailedDialog(context);
    }
  }

  /// Xóa hộp ngay, không hỏi; xóa được thì đóng bảng, màn Quản lý hộp hiện "Đã xóa hộp" kèm Hoàn tác (rà soát UX
  /// 04/12/2026, mục 4). Xóa hỏng thì ở lại và báo.
  Future<void> _delete(StockBox box) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _vm.deleteBox.execute(box.id);
    final result = _vm.deleteBox.result;
    if (!mounted || result == null) return;
    _vm.deleteBox.clearResult();
    if (result is Ok) {
      Navigator.of(context).pop();
      showDeleteResult(messenger, l10n, l10n.deletedBoxName, result);
    } else {
      AppFeedback.showSnack(context, l10n.boxDeleteFailed);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm.saveBox, _vm.deleteBox]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final box = widget.box;
      return FormDialog(
        title: box == null ? l10n.boxAdd : l10n.boxEdit,
        onConfirm: _save,
        busy: _busy,
        hasChanges: () => (_remaining.text, _expiry.text) != _initial,
        body: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
          children: [
            ObjectHeader(widget.product.name),
            Gutter(
              top: AppSpacing.lg,
              child: TextField(
                controller: _remaining,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.boxRemainingUnit(l10n.countUnit(widget.product.countUnit)),
                  errorText: _remainingError ? l10n.boxRemainingNegative : null,
                ),
                onChanged: (_) {
                  if (_remainingError) setState(() => _remainingError = false);
                },
              ),
            ),
            Gutter(
              top: AppSpacing.md,
              child: TextField(
                controller: _expiry,
                keyboardType: TextInputType.number,
                inputFormatters: const [ExpiryMonthInputFormatter()],
                decoration: InputDecoration(
                  labelText: l10n.boxExpiryOptional,
                  helperText: l10n.expiryHint,
                  errorText: _expiryError ? l10n.expiryInvalid : null,
                ),
                onChanged: (_) {
                  if (_expiryError) setState(() => _expiryError = false);
                },
              ),
            ),
            if (box != null) DestructiveCard(label: l10n.deleteAction, onPressed: () => _delete(box)),
          ],
        ),
      );
    },
  );
}
