/// Màn Thêm sản phẩm (K2): tìm trong thư viện nhãn (màn tìm toàn màn hình, K7), quét mã vạch, chụp hoặc chọn ảnh
/// nhãn, nhập tay.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import '../view_models/dsld_search_view_model.dart';
import '../view_models/scan_product_view_model.dart';
import 'confirm_ingredients_screen.dart';
import 'dsld_search_results.dart';
import 'product_info_screen.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../core/unsaved_changes.dart';

/// Khung camera quét trực tiếp; route lấy từ `BarcodeService` (widget không gọi service).
typedef LivePreviewBuilder = Widget Function({
  required ValueChanged<String?> onCode,
  required Widget Function(BuildContext context, LivePreviewError error) onError,
  Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
});

/// Chiều cao khung camera trong thẻ quét (và của chỗ giữ khi camera tạm dừng).
const _livePreviewHeight = 208.0;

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

  /// Màn tìm thư viện nhãn mở từ ô tìm đầu màn.
  final _search = SearchController();
  late final DsldSearchViewModel _dsldSearch;

  /// Khung camera đã báo bị từ chối quyền: không dựng lại khung (mỗi khung mới lại xin quyền, hộp hỏi hiện lại sau mỗi
  /// lần chọn ảnh); chỉ thử lại khi người dùng mở Cài đặt rồi quay về app.
  bool _cameraDenied = false;
  bool _openedSettings = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _dsldSearch = _vm.createDsldSearch();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_openedSettings || !mounted) return;
        _openedSettings = false;
        setState(() => _cameraDenied = false);
        _vm.clearPermissionDenied();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    _dsldSearch.dispose();
    super.dispose();
  }

  void _openSettings() {
    _openedSettings = true;
    unawaited(_vm.openAppSettings());
  }

  /// Chụp hoặc chọn ảnh; ảnh có mã vạch thì xử lý kết quả tra, xong mới bật lại khung quét (rà soát P1-3).
  Future<void> _addImage({required bool fromCamera}) async {
    await _handleLookup(await _vm.addImage(fromCamera: fromCamera));
    if (mounted) _vm.resumeScanner();
  }

  Future<void> _handleLookup(BarcodeLookup? lookup) async {
    if (!mounted || lookup == null) return;
    switch (lookup) {
      case SavedProductFound(:final product):
        // Mã chỉ trùng sản phẩm đã lưu trữ: mở chi tiết để "Dùng lại", không nhập lại thành sản phẩm trùng.
        final l10n = AppLocalizations.of(context);
        AppFeedback.showSnack(context, product.archived ? l10n.scanFoundArchived : l10n.scanFoundSaved);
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

  /// Một mã có nhiều phiên bản nhãn: chọn trong bảng đáy (K4).
  Future<DsldProductDetail?> _pickDsldVersion(List<DsldProductDetail> matches) => showDsBottomSheet<DsldProductDetail>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    header: (ctx) => SheetTitle(AppLocalizations.of(ctx).scanPickVersionTitle),
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetMessage(AppLocalizations.of(ctx).scanPickVersionBody(matches.first.barcode, matches.length)),
        for (final m in matches)
          ListRow(
            title: m.productName,
            subtitle: [
              if (m.brandName.isNotEmpty) m.brandName,
              if (m.servingSize.isNotEmpty) m.servingSize,
            ].join(' · '),
            trailing: const Chevron(),
            onTap: () => Navigator.pop(ctx, m),
          ),
      ],
    ),
  );

  /// Mở Xác nhận thành phần, xác nhận xong thì mở Thông tin sản phẩm (sản phẩm mới) ở trên: đóng màn đó thì về lại danh
  /// sách đã xác nhận để sửa (rà soát luồng màn hình 17/12/2026, mục 2.2); lưu xong thì đóng cả luồng.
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
      await context.pushScreenOnce<void>(
        (_) => ConfirmIngredientsScreen(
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
              await ctx.pushScreenOnce<bool>((_) => ProductInfoScreen(viewModel: infoVm));
            } finally {
              infoVm.dispose();
            }
          },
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
      boxRemaining: mapped.suggestedBoxRemaining,
      unitsPerServing: mapped.suggestedUnitsPerServing,
      countUnit: mapped.suggestedCountUnit,
      servingNeedsInput: mapped.servingNeedsInput,
    );
  }

  /// Chọn một sản phẩm trong màn tìm: lấy chi tiết, đóng màn tìm rồi mở Xác nhận thành phần. Màn tìm đã đóng trong
  /// lúc đang lấy thì thôi.
  Future<void> _pickFromSearch(DsldProductSummary item) async {
    await _dsldSearch.pick.execute(item.dsldId);
    if (!mounted || !_search.isOpen) return;
    final detail = switch (_dsldSearch.pick.result) {
      Ok<DsldProductDetail?>(:final value) => value,
      _ => null,
    };
    if (detail == null) {
      // Đọc chi tiết lỗi hay sản phẩm không còn trong thư viện: báo, màn tìm vẫn mở.
      AppFeedback.showSnack(context, AppLocalizations.of(context).readFailedSnack);
      return;
    }
    _search.closeView(null);
    await _openDsldProduct(detail);
  }

  /// Màn tìm đóng: lần mở sau bắt đầu từ ô trống.
  void _onSearchClosed() {
    _search.clear();
    _dsldSearch.searchAsTyped('');
  }

  Future<void> _analyzeImages() async {
    final pkg = await _vm.analyzeImages();
    if (pkg == null || !mounted) return;
    await _openConfirm(
      _vm.createConfirm(
        [for (final p in pkg.ingredients) EditableIngredient.fromParsed(p, regions: _vm.rowRegions)],
        rawOcrLines: pkg.rawLines,
        unrecognized: pkg.unrecognized,
        rowRegions: _vm.rowRegions,
        labelImages: _vm.labelImages,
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
    ScanStatus.photosDenied => l10n.scanPhotosDenied,
    ScanStatus.imagesAdded => l10n.scanImagesAdded(_vm.addedCount, _vm.imagePaths.length),
    ScanStatus.pickFailed => l10n.scanPickFailed,
    // Từ hai ảnh: ảnh đang đọc trên tổng số (đặc tả label-read-progress).
    ScanStatus.reading =>
      _vm.readingTotal > 1 ? l10n.scanReadingImage(_vm.readingImage, _vm.readingTotal) : l10n.scanReadingOne,
    ScanStatus.ocrError => _vm.ocrError,
    ScanStatus.readFailed => l10n.scanReadFailed,
  };

  @override
  Widget build(BuildContext context) => UnsavedChangesScope(
    // Ảnh nhãn xóa khi rời màn: lỡ Quay lại thì hỏi trước.
    hasChanges: () => _vm.imagePaths.isNotEmpty,
    child: ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context)),
  );

  /// Trạng thái là lỗi (thẻ kết quả màu lỗi).
  bool get _statusIsError => switch (_vm.status) {
    ScanStatus.lookupFailed ||
    ScanStatus.cameraDenied ||
    ScanStatus.photosDenied ||
    ScanStatus.pickFailed ||
    ScanStatus.ocrError ||
    ScanStatus.readFailed => true,
    _ => false,
  };

  /// Thẻ kết quả quét (đặc tả scan-screen-layout): mã không có, câu báo, đang xử lý, nút Quét mã khác. null khi không
  /// có gì để báo.
  Widget? _resultCard(AppLocalizations l10n) {
    final vm = _vm;
    final busy = vm.busy;
    final code = vm.barcode;
    final notFound = code != null && vm.status == ScanStatus.notInLibrary;
    final status = notFound ? null : _statusText(l10n);
    if (code == null && status == null && !busy) return null;
    final lines = [if (code != null) l10n.scanNotInLibraryCode(code), if (notFound) l10n.scanNotInLibraryHint, ?status];
    // Thẻ lỗi (đỏ): nút viền, vì nút chữ trên nền tô trông như chữ thường (ui-dong-bo, "Nhận ra chỗ bấm được").
    Widget action(String label, VoidCallback? onPressed) => _statusIsError
        ? OutlinedButton(onPressed: onPressed, child: Text(label))
        : TextButton(onPressed: onPressed, child: Text(label));
    // Đọc nhiều ảnh: thanh đầy theo số ảnh đã xong; một ảnh hay đang tra mã: thanh chạy liên tục.
    final reading = vm.status == ScanStatus.reading && vm.readingTotal > 1;
    final progress = reading ? (vm.readingImage - 1) / vm.readingTotal : null;
    return NoticeCard(
      tone: _statusIsError ? NoticeTone.error : NoticeTone.info,
      // Dòng tiến độ tự đọc khi đổi ảnh (trình đọc màn hình đọc một lần mỗi ảnh).
      message: null,
      actions: [
        if (vm.permissionDenied) action(l10n.openSettingsAction, _openSettings),
        // Mã không có trong dữ liệu: quét lại ngay mã khác (đặc tả ui-batch-3, mục A).
        if (code != null && vm.imagePaths.isEmpty)
          action(
            l10n.scanRescan,
            busy
                ? null
                : () async {
                    vm.rescan();
                    if (vm.hasScanButton) await _handleLookup(await vm.scanOnce());
                  },
          ),
      ],
      children: [
        if (lines.firstOrNull case final first?)
          Semantics(liveRegion: vm.status == ScanStatus.reading, child: Text(first)),
        for (final line in lines.skip(1))
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(line),
          ),
        if (busy)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: LinearProgressIndicator(value: progress),
          ),
      ],
    );
  }

  /// Thư viện nhãn: ô tìm khi mở xong; đang chuẩn bị hoặc hỏng thì báo.
  Widget? _libraryEntry(AppLocalizations l10n) {
    final vm = _vm;
    if (vm.dsldAvailable) {
      return SearchViewBar(
        controller: _search,
        hint: l10n.dsldSearchHint,
        clearTooltip: l10n.searchClearTooltip,
        onQueryChanged: _dsldSearch.searchAsTyped,
        onClose: _onSearchClosed,
        results: (_) => DsldSearchResults(
          viewModel: _dsldSearch,
          onPick: _pickFromSearch,
          // Không thấy sản phẩm: đóng màn tìm và mở chụp luôn (rà soát UX 04/12/2026, mục 14).
          onScanLabel: () {
            _search.closeView(null);
            unawaited(_addImage(fromCamera: true));
          },
        ),
      );
    }
    if (vm.dsldPreparing) {
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.dsldPreparing,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xs),
          const LinearProgressIndicator(),
        ],
      );
    }
    if (vm.dsldBroken) return NoticeCard(tone: NoticeTone.warning, message: l10n.dsldUnavailable);
    return null;
  }

  /// Nút quét mã vạch, hoặc khung quét trực tiếp (tạm dừng thì giữ chỗ), hoặc câu gợi ý. Đã chọn ảnh thì nút quét
  /// nhường nút chính cho "Đọc ảnh".
  Widget _scanArea(AppLocalizations l10n) {
    final vm = _vm;
    final theme = Theme.of(context);
    final hintStyle = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final livePreview = widget.livePreview;
    // Phụ thuộc trạng thái route: màn khác mở lên trên hay đóng đi thì dựng lại.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (vm.hasScanButton) {
      final onPressed = vm.busy ? null : () async => _handleLookup(await vm.scanOnce());
      const icon = Icon(AppIcons.scanBarcode);
      final label = Text(l10n.scanBarcodeButton);
      return vm.imagePaths.isEmpty
          ? FilledButton.icon(onPressed: onPressed, icon: icon, label: label)
          : FilledButton.tonalIcon(onPressed: onPressed, icon: icon, label: label);
    }
    if (livePreview == null || !vm.hasLivePreview) {
      return AppCard(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 88),
          child: Center(
            child: Text(l10n.scanHint, textAlign: TextAlign.center, style: hintStyle),
          ),
        ),
      );
    }
    // Màn khác (kết quả tra mã, Nhập tay, hộp thoại, màn tìm) che màn này thì bỏ khung quét để tắt camera (rà soát
    // 03/12, T5); quay lại thì camera chạy lại. Camera tạm dừng (đang chọn ảnh, đang tra mã) cũng giữ đúng chiều cao
    // khung quét, không nhảy bố cục (rà soát P2-4).
    // Một thẻ: khung camera tràn hết bề rộng thẻ, câu gợi ý ở dưới (đặc tả ui-dong-bo, chủ dự án đổi 04/12/2026).
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _livePreviewHeight,
            child: _cameraDenied || vm.cameraDenied
                ? _LivePreviewErrorView(error: LivePreviewError.permissionDenied, onOpenSettings: _openSettings)
                : !vm.scannerPaused && onTop
                ? livePreview(
                    onCode: (raw) {
                      final code = vm.takeLiveCode(raw, routeIsCurrent: ModalRoute.of(context)?.isCurrent ?? true);
                      if (code != null) unawaited(vm.lookupBarcode(code).then(_handleLookup));
                    },
                    onError: (context, error) {
                      // Ghi lại để lần dựng sau không tạo khung mới (không setState: đang trong lúc dựng).
                      if (error == LivePreviewError.permissionDenied) _cameraDenied = true;
                      return _LivePreviewErrorView(error: error, onOpenSettings: _openSettings);
                    },
                    overlay: (context, torch) => _ScanOverlay(torch: torch),
                  )
                : ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Center(
                      child: Icon(AppIcons.scanBarcode, size: 32, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(l10n.scanHint, textAlign: TextAlign.center, style: hintStyle),
          ),
        ],
      ),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final busy = vm.busy;
    final images = vm.imagePaths;
    final library = _libraryEntry(l10n);
    final result = _resultCard(l10n);

    Widget option(DuotoneIconData icon, String label, VoidCallback onTap) => ListRow(
      enabled: !busy,
      leading: IconBadge(icon, tone: context.dsColors.series2),
      title: label,
      trailing: const Chevron(),
      onTap: onTap,
    );

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.supplementsAddProduct)),
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
        children: [
          // 1. Thư viện nhãn.
          if (library != null) Gutter(bottom: AppSpacing.md, child: library),
          // 2. Quét mã vạch và kết quả quét.
          Gutter(child: _scanArea(l10n)),
          if (result != null) Gutter(top: AppSpacing.md, child: result),
          // 3. Ảnh đã chọn và nút đọc ảnh.
          if (images.isNotEmpty) ...[
            SectionHeader.aboveCard(l10n.scanImagesTitle(images.length)),
            Gutter(
              child: GroupCard(
                children: [
                  for (var i = 0; i < images.length; i++)
                    ListRow(
                      leading: IconBadge(AppDuotone.photo, tone: context.dsColors.series2),
                      title: l10n.scanImageItem(i + 1),
                      trailing: IconButton(
                        tooltip: l10n.scanRemoveImage,
                        icon: const Icon(AppIcons.close),
                        onPressed: busy ? null : () => vm.removeImage(i),
                      ),
                    ),
                ],
              ),
            ),
            Gutter(
              top: AppSpacing.md,
              child: FilledButton.icon(
                onPressed: busy ? null : _analyzeImages,
                icon: const Icon(AppIcons.scanText),
                label: Text(l10n.scanAnalyze(images.length)),
              ),
            ),
          ],
          // 4. Cách khác.
          SectionHeader.aboveCard(l10n.scanOtherWays),
          Gutter(
            child: GroupCard(
              children: [
                option(
                  AppDuotone.camera,
                  images.isEmpty ? l10n.scanCapture : l10n.scanCaptureMore,
                  () => _addImage(fromCamera: true),
                ),
                option(
                  AppDuotone.photo,
                  images.isEmpty ? l10n.scanPickGallery : l10n.scanPickGalleryMore,
                  () => _addImage(fromCamera: false),
                ),
                option(AppDuotone.manualEntry, l10n.scanManual, _manual),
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
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                denied ? l10n.scanLiveCameraDenied : l10n.scanLiveCameraUnavailable,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
              ),
              if (denied)
                TextButton.icon(
                  onPressed: onOpenSettings,
                  icon: const Icon(AppIcons.settings),
                  label: Text(l10n.openSettingsAction),
                ),
            ],
          ),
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
                      backgroundColor: on ? AppCameraColors.light : AppCameraColors.control,
                      foregroundColor: on ? AppCameraColors.onLight : AppCameraColors.light,
                    ),
                    onPressed: () => unawaited(torch.toggle()),
                    icon: Icon(on ? AppIcons.torchOn : AppIcons.torchOff),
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
      ..drawPath(outside, Paint()..color = AppCameraColors.shade)
      ..drawRRect(
        frame,
        Paint()
          ..color = AppCameraColors.light
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_ScanFramePainter oldDelegate) => false;
}
