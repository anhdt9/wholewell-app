/// Màn Thêm sản phẩm: quét mã vạch, tìm theo tên trong thư viện nhãn, chụp hoặc chọn ảnh nhãn, nhập tay.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import '../view_models/scan_product_view_model.dart';
import 'confirm_ingredients_screen.dart';
import 'dsld_search_screen.dart';
import 'product_info_screen.dart';

/// Khung camera quét trực tiếp; route lấy từ `BarcodeService` (widget không gọi service).
typedef LivePreviewBuilder = Widget Function({
  required ValueChanged<String?> onCode,
  required Widget Function(BuildContext context, LivePreviewError error) onError,
});

class ScanProductScreen extends StatefulWidget {
  const ScanProductScreen({super.key, required this.viewModel, this.livePreview});

  final ScanProductViewModel viewModel;

  /// null khi máy không có khung camera quét trực tiếp.
  final LivePreviewBuilder? livePreview;

  @override
  State<ScanProductScreen> createState() => _ScanProductScreenState();
}

class _ScanProductScreenState extends State<ScanProductScreen> {
  ScanProductViewModel get _vm => widget.viewModel;

  Future<void> _handleLookup(BarcodeLookup? lookup) async {
    if (!mounted || lookup == null) return;
    switch (lookup) {
      case SavedProductFound(:final product):
        AppFeedback.showSnack(context, AppLocalizations.of(context).scanFoundSaved);
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        await router.push<void>(AppRoutes.product(product.id));
      case DsldMatchesFound(:final matches):
        final picked = matches.length == 1 ? matches.single : await _pickDsldVersion(matches);
        if (picked != null && mounted) await _openDsldProduct(picked);
      case BarcodeNotFound():
        break;
    }
  }

  Future<DsldProductDetail?> _pickDsldVersion(List<DsldProductDetail> matches) {
    final l10n = AppLocalizations.of(context);
    final barcode = matches.first.barcode;
    return showModalBottomSheet<DsldProductDetail>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.scanPickVersionTitle, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(l10n.scanPickVersionBody(barcode, matches.length)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = matches[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.productName),
                      subtitle: Text(
                        [
                          if (m.brandName.isNotEmpty) m.brandName,
                          if (m.servingSize.isNotEmpty) m.servingSize,
                        ].join(' · '),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight),
                      onTap: () => Navigator.pop(ctx, m),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.closeAction)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mở Xác nhận thành phần, xác nhận xong thì thay bằng Thông tin sản phẩm (sản phẩm mới).
  Future<void> _openConfirm(
    ConfirmIngredientsViewModel confirmVm, {
    String? barcode,
    String? name,
    double? boxRemaining,
    double? unitsPerServing,
    CountUnit? countUnit,
  }) async {
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmIngredientsScreen(
            viewModel: confirmVm,
            onConfirmed: (ctx, drafts) async {
              final infoVm = _vm.createProductInfo(
                drafts,
                barcode: barcode,
                name: name,
                boxRemaining: boxRemaining,
                unitsPerServing: unitsPerServing,
                countUnit: countUnit,
              );
              try {
                await Navigator.of(ctx)
                    .pushReplacement(MaterialPageRoute<void>(builder: (_) => ProductInfoScreen(viewModel: infoVm)));
              } finally {
                infoVm.dispose();
              }
            },
          ),
        ),
      );
    } finally {
      confirmVm.dispose();
    }
  }

  Future<void> _openDsldProduct(DsldProductDetail detail) {
    final mapped = _vm.mapDsld(detail);
    return _openConfirm(
      _vm.createConfirm(mapped.ingredients, fromDsld: true),
      barcode: mapped.barcode,
      name: mapped.displayName,
      unitsPerServing: mapped.suggestedUnitsPerServing,
      countUnit: mapped.suggestedCountUnit,
    );
  }

  Future<void> _openDsldSearch() async {
    final vm = _vm.createDsldSearch();
    final DsldProductDetail? detail;
    try {
      detail = await Navigator.of(
        context,
      ).push<DsldProductDetail>(MaterialPageRoute<DsldProductDetail>(builder: (_) => DsldSearchScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
    if (detail != null && mounted) await _openDsldProduct(detail);
  }

  Future<void> _analyzeImages() async {
    final pkg = await _vm.analyzeImages();
    if (pkg == null || !mounted) return;
    await _openConfirm(
      _vm.createConfirm(
        [for (final p in pkg.ingredients) EditableIngredient.fromParsed(p)],
        rawOcrLines: pkg.rawLines,
        showAiNote: pkg.fromOnDeviceAi,
      ),
      barcode: _vm.barcode,
      name: pkg.suggestedProductName,
      boxRemaining: pkg.suggestedBoxRemaining,
      unitsPerServing: pkg.suggestedUnitsPerServing,
      countUnit: pkg.suggestedCountUnit,
    );
  }

  Future<void> _manual() => _openConfirm(_vm.createConfirm(const []), barcode: _vm.barcode);

  String? _statusText(AppLocalizations l10n) => switch (_vm.status) {
    null => null,
    ScanStatus.notInLibrary => l10n.scanNotInLibrary,
    ScanStatus.lookupFailed => l10n.scanLookupFailed,
    ScanStatus.cameraDenied => l10n.scanCameraDenied,
    ScanStatus.imagesAdded => l10n.scanImagesAdded(_vm.addedCount, _vm.imagePaths.length),
    ScanStatus.pickFailed => l10n.scanPickFailed,
    ScanStatus.reading => l10n.scanReading(_vm.imagePaths.length),
    ScanStatus.ocrError => _vm.ocrError,
    ScanStatus.readFailed => l10n.scanReadFailed,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final busy = vm.busy;
    final images = vm.imagePaths;
    final status = _statusText(l10n);
    final livePreview = widget.livePreview;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.supplementsAddProduct)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (vm.hasScanButton)
            OutlinedButton.icon(
              onPressed: busy ? null : () async => _handleLookup(await vm.scanOnce()),
              icon: const Icon(LucideIcons.scanBarcode),
              label: Text(l10n.scanBarcodeButton),
            )
          else if (livePreview != null && vm.hasLivePreview && !vm.scannerPaused) ...[
            SizedBox(
              height: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: livePreview(
                  onCode: (raw) {
                    final code = vm.takeLiveCode(raw, routeIsCurrent: ModalRoute.of(context)?.isCurrent ?? true);
                    if (code != null) unawaited(vm.lookupBarcode(code).then(_handleLookup));
                  },
                  onError: (context, error) => _LivePreviewErrorView(error: error, onOpenSettings: vm.openAppSettings),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.scanHint, textAlign: TextAlign.center),
          ] else
            SizedBox(
              height: 110,
              child: SurfaceCard(
                color: Colors.transparent,
                child: Center(child: Text(l10n.scanHint, textAlign: TextAlign.center)),
              ),
            ),
          const SizedBox(height: 12),
          if (vm.dsldPreparing) ...[
            Text(l10n.dsldPreparing),
            const SizedBox(height: 6),
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
          ] else if (vm.dsldBroken) ...[
            Text(l10n.dsldUnavailable),
            const SizedBox(height: 12),
          ],
          if (vm.barcode != null) ...[
            Text(l10n.scanHeldBarcode(vm.barcode!)),
            // Mã không có trong dữ liệu: quét lại ngay mã khác (đặc tả ui-batch-3, mục A).
            if (images.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: busy
                      ? null
                      : () async {
                          vm.rescan();
                          if (vm.hasScanButton) await _handleLookup(await vm.scanOnce());
                        },
                  icon: const Icon(LucideIcons.refreshCw),
                  label: Text(l10n.scanRescan),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (images.isNotEmpty) ...[
            Text(l10n.scanImagesTitle(images.length), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            for (var i = 0; i < images.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.image),
                title: Text(l10n.scanImageItem(i + 1)),
                trailing: IconButton(
                  tooltip: l10n.scanRemoveImage,
                  icon: const Icon(LucideIcons.x),
                  onPressed: busy ? null : () => vm.removeImage(i),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (status != null) ...[
            Text(
              status,
              style: vm.cameraDenied
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : Theme.of(context).textTheme.bodyMedium,
            ),
            if (vm.cameraDenied) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: vm.openAppSettings,
                icon: const Icon(LucideIcons.settings),
                label: Text(l10n.openSettingsAction),
              ),
            ],
            const SizedBox(height: 12),
          ],
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (images.isNotEmpty) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(alignment: Alignment.centerLeft, padding: _actionPadding),
              onPressed: busy ? null : _analyzeImages,
              icon: const Icon(LucideIcons.scanText),
              label: Text(l10n.scanAnalyze(images.length)),
            ),
            const SizedBox(height: 8),
          ],
          if (vm.dsldAvailable) ...[
            OutlinedButton.icon(
              style: _outlinedLeft,
              onPressed: busy ? null : _openDsldSearch,
              icon: const Icon(LucideIcons.search),
              label: Text(l10n.scanSearchByName),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            style: _outlinedLeft,
            onPressed: busy ? null : () async => _handleLookup(await vm.addImage(fromCamera: true)),
            icon: const Icon(LucideIcons.camera),
            label: Text(images.isEmpty ? l10n.scanCapture : l10n.scanCaptureMore),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: _outlinedLeft,
            onPressed: busy ? null : () async => _handleLookup(await vm.addImage(fromCamera: false)),
            icon: const Icon(LucideIcons.image),
            label: Text(images.isEmpty ? l10n.scanPickGallery : l10n.scanPickGalleryMore),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: _actionPadding),
            onPressed: busy ? null : _manual,
            icon: const Icon(LucideIcons.filePenLine),
            label: Text(l10n.scanManual),
          ),
        ],
      ),
    );
  }
}

/// Các nút thao tác rộng hết màn: icon và chữ dồn trái với cùng lề trong, để icon các nút thẳng hàng.
const _actionPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
final _outlinedLeft = OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: _actionPadding);

/// Thay khung camera khi camera không chạy: chưa có quyền thì kèm nút mở cài đặt (thiết kế label-scan-inventory).
class _LivePreviewErrorView extends StatelessWidget {
  const _LivePreviewErrorView({required this.error, required this.onOpenSettings});

  final LivePreviewError error;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final denied = error == LivePreviewError.permissionDenied;
    return SurfaceCard(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              denied ? l10n.scanLiveCameraDenied : l10n.scanLiveCameraUnavailable,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            if (denied) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(LucideIcons.settings),
                label: Text(l10n.openSettingsAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
