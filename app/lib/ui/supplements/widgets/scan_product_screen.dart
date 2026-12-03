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
  Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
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

  /// Chụp hoặc chọn ảnh; ảnh có mã vạch thì xử lý kết quả tra, xong mới bật lại khung quét (rà soát P1-3).
  Future<void> _addImage({required bool fromCamera}) async {
    await _handleLookup(await _vm.addImage(fromCamera: fromCamera));
    if (mounted) _vm.resumeScanner();
  }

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
                      trailing: const Icon(Symbols.chevron_right),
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
    bool servingNeedsInput = false,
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
                servingNeedsInput: servingNeedsInput,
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
      servingNeedsInput: mapped.servingNeedsInput,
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

  /// Trạng thái là lỗi (chữ màu lỗi trong thẻ kết quả).
  bool get _statusIsError => switch (_vm.status) {
    ScanStatus.lookupFailed ||
    ScanStatus.cameraDenied ||
    ScanStatus.pickFailed ||
    ScanStatus.ocrError ||
    ScanStatus.readFailed => true,
    _ => false,
  };

  /// Thẻ kết quả quét (đặc tả scan-screen-layout): mã không có, câu báo, đang xử lý, nút Quét mã khác. null khi không
  /// có gì để báo.
  Widget? _resultCard(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    final busy = vm.busy;
    final code = vm.barcode;
    final notFound = code != null && vm.status == ScanStatus.notInLibrary;
    final status = notFound ? null : _statusText(l10n);
    if (code == null && status == null && !busy) return null;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final grey = t.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.sm, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    _statusIsError ? Symbols.error : Symbols.info,
                    size: 20,
                    color: _statusIsError ? cs.error : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (code != null) Text(l10n.scanNotInLibraryCode(code), style: t.bodyMedium),
                      if (notFound) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(l10n.scanNotInLibraryHint, style: grey),
                      ],
                      if (status != null) ...[
                        if (code != null) const SizedBox(height: AppSpacing.xs),
                        Text(status, style: _statusIsError ? t.bodyMedium?.copyWith(color: cs.error) : t.bodyMedium),
                      ],
                      if (busy)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          child: LinearProgressIndicator(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Wrap: cỡ chữ lớn thì nút xuống dòng thay vì tràn.
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              if (vm.cameraDenied)
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: vm.openAppSettings,
                  icon: const Icon(Symbols.settings),
                  label: Text(l10n.openSettingsAction),
                ),
              // Mã không có trong dữ liệu: quét lại ngay mã khác (đặc tả ui-batch-3, mục A).
              if (code != null && vm.imagePaths.isEmpty)
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: busy
                      ? null
                      : () async {
                          vm.rescan();
                          if (vm.hasScanButton) await _handleLookup(await vm.scanOnce());
                        },
                  icon: const Icon(Symbols.refresh),
                  label: Text(l10n.scanRescan),
                ),
            ],
          ),
          if (!vm.cameraDenied && (code == null || vm.imagePaths.isNotEmpty)) const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final busy = vm.busy;
    final images = vm.imagePaths;
    final livePreview = widget.livePreview;
    // Phụ thuộc trạng thái route: màn khác mở lên trên hay đóng đi thì dựng lại.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final hintStyle = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final result = _resultCard(context, l10n);

    Widget option(IconData icon, String label, VoidCallback onTap) => ListTile(
      minTileHeight: 56,
      enabled: !busy,
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Symbols.chevron_right),
      onTap: onTap,
    );

    final options = <Widget>[
      if (vm.dsldAvailable) option(Symbols.search, l10n.scanSearchByName, _openDsldSearch),
      option(
        Symbols.photo_camera,
        images.isEmpty ? l10n.scanCapture : l10n.scanCaptureMore,
        () => _addImage(fromCamera: true),
      ),
      option(
        Symbols.image,
        images.isEmpty ? l10n.scanPickGallery : l10n.scanPickGalleryMore,
        () => _addImage(fromCamera: false),
      ),
      option(Symbols.edit_document, l10n.scanManual, _manual),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supplementsAddProduct)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // 1. Quét mã vạch.
          if (vm.hasScanButton)
            OutlinedButton.icon(
              onPressed: busy ? null : () async => _handleLookup(await vm.scanOnce()),
              icon: const Icon(Symbols.barcode_scanner),
              label: Text(l10n.scanBarcodeButton),
            )
          // Màn khác (kết quả tra mã, Nhập tay, hộp thoại) che màn này thì bỏ khung quét để tắt camera (rà soát 03/12,
          // T5); quay lại thì camera chạy lại.
          else if (livePreview != null && vm.hasLivePreview && !vm.scannerPaused && onTop)
            SizedBox(
              height: 180,
              child: ClipRRect(
                borderRadius: AppRadius.mediumRadius,
                child: livePreview(
                  onCode: (raw) {
                    final code = vm.takeLiveCode(raw, routeIsCurrent: ModalRoute.of(context)?.isCurrent ?? true);
                    if (code != null) unawaited(vm.lookupBarcode(code).then(_handleLookup));
                  },
                  onError: (context, error) => _LivePreviewErrorView(error: error, onOpenSettings: vm.openAppSettings),
                  overlay: (context, torch) => _ScanOverlay(torch: torch),
                ),
              ),
            )
          else if (livePreview != null && vm.hasLivePreview)
            // Camera tạm dừng (đang chọn ảnh, đang tra mã): giữ đúng chiều cao khung quét, không nhảy bố cục (rà soát
            // P2-4).
            SizedBox(
              height: 180,
              child: SurfaceCard(
                color: Colors.transparent,
                child: Center(child: Icon(Symbols.barcode_scanner, size: 32, color: hintStyle?.color)),
              ),
            )
          else
            SizedBox(
              height: 110,
              child: SurfaceCard(
                color: Colors.transparent,
                child: Center(
                  child: Text(l10n.scanHint, textAlign: TextAlign.center, style: hintStyle),
                ),
              ),
            ),
          if (!vm.hasScanButton && livePreview != null && vm.hasLivePreview) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.scanHint, textAlign: TextAlign.center, style: hintStyle),
          ],
          // 2. Kết quả quét.
          if (result != null) ...[const SizedBox(height: AppSpacing.lg), result],
          // Ảnh đã chọn và nút chính đọc ảnh.
          if (images.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.scanImagesTitle(images.length), style: t.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            for (var i = 0; i < images.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Symbols.image),
                title: Text(l10n.scanImageItem(i + 1)),
                trailing: IconButton(
                  tooltip: l10n.scanRemoveImage,
                  icon: const Icon(Symbols.close),
                  onPressed: busy ? null : () => vm.removeImage(i),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: busy ? null : _analyzeImages,
              icon: const Icon(Symbols.document_scanner),
              label: Text(l10n.scanAnalyze(images.length)),
            ),
          ],
          // 3. Cách khác: một thẻ danh sách (đặc tả scan-screen-layout).
          const SizedBox(height: AppSpacing.xl),
          if (vm.dsldPreparing) ...[
            Text(l10n.dsldPreparing, style: hintStyle),
            const SizedBox(height: AppSpacing.xs),
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.md),
          ] else if (vm.dsldBroken) ...[
            Text(l10n.dsldUnavailable, style: hintStyle),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(l10n.scanOtherWays, style: t.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: AppSpacing.lg,
                      endIndent: AppSpacing.lg,
                      color: ww.scheme.outlineVariant,
                    ),
                  options[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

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
                icon: const Icon(Symbols.settings),
                label: Text(l10n.openSettingsAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Khung ngắm (ngoài khung tối đi) và nút đèn pin trên khung camera (đặc tả audit-ux-2026-12, mục E).
class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay({required this.torch});

  final LiveScannerTorch torch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const IgnorePointer(child: CustomPaint(painter: _ScanFramePainter())),
        ListenableBuilder(
          listenable: torch,
          builder: (context, _) {
            if (!torch.available) return const SizedBox.shrink();
            final on = torch.on;
            return Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Semantics(
                  container: true,
                  button: true,
                  label: on ? l10n.scanTorchOff : l10n.scanTorchOn,
                  excludeSemantics: true,
                  child: IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: on ? Colors.white : Colors.black54,
                      foregroundColor: on ? Colors.black87 : Colors.white,
                    ),
                    onPressed: () => unawaited(torch.toggle()),
                    icon: Icon(on ? Symbols.flashlight_on : Symbols.flashlight_off),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(liveScanFrame(size), const Radius.circular(12));
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(frame);
    canvas
      ..drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.4))
      ..drawRRect(
        frame,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_ScanFramePainter oldDelegate) => false;
}
