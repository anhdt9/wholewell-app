/// Màn Quét mã vạch / Chụp ảnh nhãn để thêm sản phẩm mới (chuyển sang MVVM ở PR 6.7c).
library;

import 'dart:async';

import 'package:dsld_library/dsld_library.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../routing/app_router.dart';
import '../state/app_scope.dart';
import '../state/app_state.dart';
import '../state/dsld_ingredient_mapper.dart';
import 'common/common_widgets.dart';
import 'common/legacy_product_info_screen.dart';
import 'common/legacy_view_models.dart';
import 'confirm_ingredients_screen.dart';
import 'supplements/widgets/dsld_search_screen.dart';

class ScanProductScreen extends StatefulWidget {
  const ScanProductScreen({super.key});

  /// Lời hướng dẫn dưới khung camera (thiết kế label-scan-inventory, màn 2).
  static const scanHint = 'Đưa mã vạch sản phẩm vào khung để tìm sản phẩm đã lưu hoặc trong thư viện nhãn.';

  /// Camera báo mã nhiều lần mỗi giây khi mã còn trong khung. Chỉ nhận mã khi
  /// màn quét đang ở trên cùng, không bận, chưa giữ mã nào, và không phải mã vừa mở
  /// (để bấm quay lại mà máy còn hướng vào mã thì không mở lại).
  /// Trả về mã đã cắt khoảng trắng, hoặc null nếu bỏ qua.
  static String? acceptLiveCode({
    required String? code,
    required bool routeIsCurrent,
    required bool busy,
    required String? heldBarcode,
    required String? lastHandledCode,
  }) {
    if (!routeIsCurrent || busy || heldBarcode != null) return null;
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == lastHandledCode) return null;
    return trimmed;
  }

  @override
  State<ScanProductScreen> createState() => _ScanProductScreenState();
}

class _ScanProductScreenState extends State<ScanProductScreen> {
  final List<String> _imagePaths = [];
  String? _barcode;
  String? _statusMsg;
  bool _busy = false;
  bool _cameraDenied = false;
  bool _scannerPaused = false;
  String? _lastLiveCode;

  Future<void> _handleBarcode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final state = AppScope.of(context);
      final found = await state.diary.findProductByBarcode(trimmed);
      if (!mounted) return;
      if (found != null) {
        setState(() => _busy = false);
        AppFeedback.showSnack(context, 'Đã tìm thấy sản phẩm đã lưu.');
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        await router.push<void>(AppRoutes.product(found.id));
        return;
      }

      final dsld = state.dsldLibrary;
      if (dsld != null) {
        final matches = await dsld.findByBarcode(trimmed);
        if (!mounted) return;
        if (matches.length == 1) {
          setState(() => _busy = false);
          _openDsldProduct(matches.first);
          return;
        }
        if (matches.length > 1) {
          setState(() => _busy = false);
          final picked = await _pickDsldVersion(trimmed, matches);
          if (picked != null && mounted) {
            _openDsldProduct(picked);
          }
          return;
        }
      }

      setState(() {
        _busy = false;
        _barcode = trimmed;
        _statusMsg = 'Chưa thấy trong thư viện nhãn. Hãy chụp bảng thành phần hoặc nhập tay.';
      });
    } on Object {
      if (mounted) {
        setState(() {
          _lastLiveCode = null; // cho camera thử lại mã này
          _statusMsg = 'Chưa tra được mã vạch. Thử lại.';
        });
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Future<DsldProductDetail?> _pickDsldVersion(String barcode, List<DsldProductDetail> matches) {
    return showModalBottomSheet<DsldProductDetail>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chọn phiên bản nhãn', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Mã $barcode có ${matches.length} bản ghi:'),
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
                child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDsldProduct(DsldProductDetail detail) {
    final state = AppScope.of(context);
    final mapped = DsldIngredientMapper.mapProduct(detail, state.pack);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConfirmIngredientsScreen(
          initialLines: mapped.ingredients,
          scannedBarcode: mapped.barcode,
          fromDsld: true,
          onConfirmed: (ctx, drafts) async {
            await Navigator.of(ctx).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => LegacyProductInfoScreen(
                  initialIngredients: drafts,
                  initialBarcode: mapped.barcode,
                  initialName: mapped.displayName,
                  initialUnitsPerServing: mapped.suggestedUnitsPerServing,
                  initialCountUnit: mapped.suggestedCountUnit,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openDsldSearch() async {
    final vm = legacyDsldSearchViewModel(AppScope.of(context));
    final DsldProductDetail? detail;
    try {
      detail = await Navigator.of(
        context,
      ).push<DsldProductDetail>(MaterialPageRoute<DsldProductDetail>(builder: (_) => DsldSearchScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
    if (detail != null && mounted) {
      _openDsldProduct(detail);
    }
  }

  Future<void> _scanOnce() async {
    final code = await AppScope.of(context).barcodeService.scanOnce();
    if (code != null && mounted) await _handleBarcode(code);
  }

  Future<void> _addImage({required bool fromCamera}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _scannerPaused = true;
      _statusMsg = null;
    });
    try {
      // Nhả camera của khung quét mã vạch trước khi mở DocumentScanner / ImagePicker.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
      final state = AppScope.of(context);
      final picked = fromCamera
          ? await state.ocrEngine.captureLabelImage()
          : await state.ocrEngine.pickLabelImageFromGallery();
      if (!mounted) return;
      if (picked.permissionDenied) {
        setState(() {
          _busy = false;
          _scannerPaused = false;
          _cameraDenied = fromCamera;
          _statusMsg = 'Chưa có quyền máy ảnh. Bạn có thể mở cài đặt, chọn ảnh từ thư viện hoặc nhập tay.';
        });
        return;
      }
      if (picked.paths.isEmpty) {
        setState(() {
          _busy = false;
          _scannerPaused = false;
        });
        return;
      }

      if (!fromCamera && _barcode == null) {
        final detected = await state.barcodeService.detectFromImages(picked.paths);
        if (!mounted) return;
        if (detected != null) {
          setState(() {
            _busy = false;
            _scannerPaused = false;
            _cameraDenied = false;
            _imagePaths.addAll(picked.paths);
          });
          await _handleBarcode(detected);
          return;
        }
      }

      setState(() {
        _busy = false;
        _scannerPaused = false;
        _cameraDenied = false;
        _imagePaths.addAll(picked.paths);
        _statusMsg =
            'Đã thêm ${picked.paths.length} ảnh (tổng ${_imagePaths.length}). Có thể chụp thêm mặt khác rồi bấm Đọc thông tin.';
      });
    } on Object {
      if (mounted) {
        setState(() {
          _statusMsg = 'Chưa chọn hoặc chụp được ảnh. Thử lại.';
        });
      }
    } finally {
      if (mounted && (_busy || _scannerPaused)) {
        setState(() {
          _busy = false;
          _scannerPaused = false;
        });
      }
    }
  }

  Future<void> _analyzeImages() async {
    if (_busy || _imagePaths.isEmpty) return;
    setState(() {
      _busy = true;
      _statusMsg = 'Đang đọc chữ trên ${_imagePaths.length} ảnh...';
    });
    try {
      final state = AppScope.of(context);
      final ocr = await state.ocrEngine.recognizeLabelFromImages(_imagePaths);
      if (!mounted) return;
      if (ocr.errorMessage != null && ocr.lines.isEmpty) {
        setState(() {
          _busy = false;
          _statusMsg = ocr.errorMessage;
        });
        return;
      }
      // Bộ đọc chữ luôn chạy; gợi ý của AI (nếu có) được đối chiếu với chữ trên ảnh.
      final parsed = SupplementLabelParser.parsePackage(ocr.lines);
      final aiJson = await state.ocrEngine.extractLabelJsonWithOnDeviceAi(ocr.lines);
      final ai = aiJson == null ? null : SupplementLabelParser.parseAiJson(aiJson, ocr.lines);
      final pkg = ai == null ? parsed : SupplementLabelParser.crossCheckAi(ai, parsed, ocr.lines);
      if (!mounted) return;
      setState(() => _busy = false);
      _openConfirm([for (final p in pkg.ingredients) EditableIngredient.fromParsed(p)], pkg: pkg);
    } on Object {
      if (mounted) {
        setState(() {
          _statusMsg = 'Không đọc được chữ từ ảnh. Thử lại hoặc nhập tay.';
        });
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  void _openConfirm(List<EditableIngredient> initial, {ParsedLabelPackage? pkg}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConfirmIngredientsScreen(
          initialLines: initial,
          rawOcrLines: pkg?.rawLines ?? const [],
          scannedBarcode: _barcode,
          showAiNote: pkg?.fromOnDeviceAi ?? false,
          onConfirmed: (ctx, drafts) async {
            await Navigator.of(ctx).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => LegacyProductInfoScreen(
                  initialIngredients: drafts,
                  initialBarcode: _barcode,
                  initialName: pkg?.suggestedProductName,
                  initialBoxRemaining: pkg?.suggestedBoxRemaining,
                  initialUnitsPerServing: pkg?.suggestedUnitsPerServing,
                  initialCountUnit: pkg?.suggestedCountUnit,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final barcode = state.barcodeService;
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm sản phẩm')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (barcode.hasScanButton)
            OutlinedButton.icon(
              onPressed: _busy ? null : _scanOnce,
              icon: const Icon(LucideIcons.scanBarcode),
              label: const Text('Quét mã vạch'),
            )
          else if (barcode.hasLivePreview && !_scannerPaused) ...[
            SizedBox(
              height: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: barcode.buildLivePreview(
                  onCode: (raw) {
                    final code = ScanProductScreen.acceptLiveCode(
                      code: raw,
                      routeIsCurrent: ModalRoute.of(context)?.isCurrent ?? true,
                      busy: _busy,
                      heldBarcode: _barcode,
                      lastHandledCode: _lastLiveCode,
                    );
                    if (code == null) return;
                    _lastLiveCode = code;
                    unawaited(_handleBarcode(code));
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(ScanProductScreen.scanHint, textAlign: TextAlign.center),
          ] else
            const SizedBox(
              height: 110,
              child: SurfaceCard(
                color: Colors.transparent,
                child: Center(child: Text(ScanProductScreen.scanHint, textAlign: TextAlign.center)),
              ),
            ),
          const SizedBox(height: 12),
          if (state.dsldLibraryPreparing) ...[
            const Text('Đang chuẩn bị thư viện nhãn (lần đầu)...'),
            const SizedBox(height: 6),
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
          ] else if (state.dsldLibraryBroken) ...[
            const Text('Thư viện nhãn tạm thời không khả dụng, vẫn dùng được chụp nhãn.'),
            const SizedBox(height: 12),
          ],
          if (_barcode != null)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Mã vạch đã quét: $_barcode')),
          if (_imagePaths.isNotEmpty) ...[
            Text('Ảnh đã chọn (${_imagePaths.length})', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            for (var i = 0; i < _imagePaths.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.image),
                title: Text('Ảnh ${i + 1}'),
                trailing: IconButton(
                  tooltip: 'Xóa ảnh',
                  icon: const Icon(LucideIcons.x),
                  onPressed: _busy ? null : () => setState(() => _imagePaths.removeAt(i)),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (_statusMsg != null) ...[
            Text(
              _statusMsg!,
              style: _cameraDenied
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : Theme.of(context).textTheme.bodyMedium,
            ),
            if (_cameraDenied) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => AppScope.of(context).ocrEngine.openAppSettings(),
                icon: const Icon(LucideIcons.settings),
                label: const Text('Mở cài đặt'),
              ),
            ],
            const SizedBox(height: 12),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_imagePaths.isNotEmpty) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _analyzeImages,
              icon: const Icon(LucideIcons.scanText),
              label: Text('Đọc thông tin từ ${_imagePaths.length} ảnh'),
            ),
            const SizedBox(height: 8),
          ],
          if (state.dsldLibrary != null) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _openDsldSearch,
              icon: const Icon(LucideIcons.search),
              label: const Text('Tìm theo tên sản phẩm'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _addImage(fromCamera: true),
            icon: const Icon(LucideIcons.camera),
            label: Text(_imagePaths.isEmpty ? 'Chụp ảnh nhãn (tên, thành phần)' : 'Chụp thêm ảnh khác'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _addImage(fromCamera: false),
            icon: const Icon(LucideIcons.image),
            label: Text(_imagePaths.isEmpty ? 'Chọn ảnh từ thư viện' : 'Chọn thêm ảnh từ thư viện'),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : () => _openConfirm(const []), child: const Text('Nhập tay từng dòng')),
        ],
      ),
    );
  }
}
