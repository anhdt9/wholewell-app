/// Dải ảnh hàng trên nhãn dưới mỗi dòng đọc từ ảnh, chạm thì mở ảnh nhãn phóng to vào hàng đó (thiết kế
/// label-reading-accuracy, "Ảnh hàng trên nhãn"). Ảnh chỉ trong bộ nhớ tới khi rời màn Xác nhận.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/confirm_ingredients_view_model.dart' show LabelRowRegion;

/// Ảnh nhãn đã giải mã, dùng chung cho mọi dải ảnh của màn Xác nhận và bảng Sửa dòng. Chủ (màn Xác nhận) gọi
/// [dispose] khi rời màn.
class LabelImageCache {
  LabelImageCache(this._bytes);

  final List<Uint8List> _bytes;
  final Map<int, Future<ui.Image?>> _decoded = {};
  final List<ui.Image> _images = [];
  bool _disposed = false;

  bool get isEmpty => _bytes.isEmpty;

  /// Ảnh thứ [index]; null khi không có hay không giải mã được (dòng vẫn hiện, không có dải ảnh).
  Future<ui.Image?> image(int index) => _decoded.putIfAbsent(index, () => _decode(index));

  Future<ui.Image?> _decode(int index) async {
    if (index < 0 || index >= _bytes.length) return null;
    try {
      final codec = await ui.instantiateImageCodec(_bytes[index]);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (_disposed) {
        frame.image.dispose();
        return null;
      }
      _images.add(frame.image);
      return frame.image;
    } on Object {
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    for (final i in _images) {
      i.dispose();
    }
    _images.clear();
  }
}

/// Lề quanh hộp của hàng (theo chiều cao hàng), để không cắt mất đuôi chữ.
EdgeInsets _pad(LabelRowRegion r) {
  final h = r.box.height;
  return EdgeInsets.symmetric(horizontal: 0.3 * h, vertical: 0.12 * h);
}

/// Dải ảnh của hàng [region]: cao khoảng [height], giữ tỷ lệ, dài hơn bề ngang thì thu nhỏ cho vừa. Không có ảnh thì
/// không chiếm chỗ.
class LabelRowStrip extends StatefulWidget {
  const LabelRowStrip({super.key, required this.cache, required this.region, required this.text});

  final LabelImageCache cache;
  final LabelRowRegion region;

  /// Chữ của hàng, cho trình đọc màn hình.
  final String text;

  /// Chiều cao dải ảnh.
  static const double height = 32;

  @override
  State<LabelRowStrip> createState() => _LabelRowStripState();
}

class _LabelRowStripState extends State<LabelRowStrip> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LabelRowStrip old) {
    super.didUpdateWidget(old);
    if (old.cache != widget.cache || old.region.image != widget.region.image) _load();
  }

  void _load() {
    final region = widget.region;
    unawaited(
      widget.cache.image(region.image).then((img) {
        if (mounted && region == widget.region) setState(() => _image = img);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) return const SizedBox.shrink();
    final region = widget.region;
    final box = _pad(region).inflateRect(_rect(region));
    if (box.width <= 0 || box.height <= 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // Cao [LabelRowStrip.height], giữ tỷ lệ; dài hơn bề ngang thì thu nhỏ cho vừa.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: LabelRowStrip.height),
        child: AspectRatio(
          aspectRatio: box.width / box.height,
          // Nút riêng cho trình đọc màn hình, không gộp vào dòng chứa nó.
          child: Semantics(
            container: true,
            button: true,
            label: l10n.labelRowImageSemantics(widget.text),
            excludeSemantics: true,
            onTap: () => showLabelImageDialog(context, image: img, region: region),
            child: InkWell(
              borderRadius: AppRadius.smallRadius,
              onTap: () => showLabelImageDialog(context, image: img, region: region),
              child: ClipRRect(
                borderRadius: AppRadius.smallRadius,
                child: CustomPaint(
                  painter: _RotatedImagePainter(img, box, region.angle),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Rect _rect(LabelRowRegion r) => Rect.fromLTRB(r.box.left, r.box.top, r.box.right, r.box.bottom);

/// Vẽ phần [view] (tọa độ đã xoay ngược [angle]) của ảnh vào cả khung; [highlight] (cùng tọa độ) thì kẻ viền.
class _RotatedImagePainter extends CustomPainter {
  _RotatedImagePainter(this.image, this.view, this.angle, {this.highlight, this.highlightColor});

  final ui.Image image;
  final Rect view;
  final double angle;
  final Rect? highlight;
  final Color? highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / view.width, size.height / view.height)
      ..translate(-view.left, -view.top);
    final hl = highlight;
    canvas
      ..save()
      // Điểm p của ảnh nằm ở (p.x·cos + p.y·sin, −p.x·sin + p.y·cos) trong tọa độ đã xoay.
      ..rotate(-angle)
      ..drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium)
      ..restore();
    if (hl != null && highlightColor != null) {
      canvas.drawRect(
        hl,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2, hl.height * 0.08)
          ..color = highlightColor!,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RotatedImagePainter old) =>
      old.image != image || old.view != view || old.angle != angle || old.highlight != highlight;
}

/// Hộp thoại ảnh nhãn đầy đủ (đã xoay thẳng), phóng to sẵn vào hàng [region] và kẻ viền hàng đó; nút Đóng.
Future<void> showLabelImageDialog(BuildContext context, {required ui.Image image, required LabelRowRegion region}) {
  final l10n = AppLocalizations.of(context);
  return showDsDialog<void>(
    context: context,
    builder: (ctx) => DsDialog(
      title: l10n.labelImageTitle,
      content: _ZoomedLabelImage(image: image, region: region),
      actions: [DsDialogAction(l10n.closeAction, onPressed: () => Navigator.pop(ctx))],
    ),
  );
}

class _ZoomedLabelImage extends StatefulWidget {
  const _ZoomedLabelImage({required this.image, required this.region});

  final ui.Image image;
  final LabelRowRegion region;

  @override
  State<_ZoomedLabelImage> createState() => _ZoomedLabelImageState();
}

class _ZoomedLabelImageState extends State<_ZoomedLabelImage> {
  final _controller = TransformationController();
  Size? _viewport;
  double _rowScale = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Khung của cả ảnh sau khi xoay ngược góc của hàng.
  Rect get _bounds {
    final a = widget.region.angle;
    final cos = math.cos(a);
    final sin = math.sin(a);
    final w = widget.image.width.toDouble();
    final h = widget.image.height.toDouble();
    final pts = [
      Offset.zero,
      Offset(w, 0),
      Offset(w, h),
      Offset(0, h),
    ].map((p) => Offset(p.dx * cos + p.dy * sin, -p.dx * sin + p.dy * cos));
    return Rect.fromLTRB(
      pts.map((p) => p.dx).reduce(math.min),
      pts.map((p) => p.dy).reduce(math.min),
      pts.map((p) => p.dx).reduce(math.max),
      pts.map((p) => p.dy).reduce(math.max),
    );
  }

  /// Phóng to vào hàng: hàng (kèm lề) rộng hết khung, nhưng không cao quá một phần ba khung.
  void _zoomToRow(Size viewport, Rect bounds) {
    if (_viewport == viewport) return;
    _viewport = viewport;
    final row = _pad(widget.region).inflateRect(_rect(widget.region)).shift(-bounds.topLeft);
    final z = math.min(viewport.width / row.width, viewport.height / 3 / row.height);
    _rowScale = z;
    final dx = viewport.width / 2 - z * row.center.dx;
    final dy = viewport.height / 2 - z * row.center.dy;
    _controller.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(z, z, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final bounds = _bounds;
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.primary;
    // Hộp thoại đo bề rộng nội dung theo kích thước riêng của con (không dùng LayoutBuilder được): lấy bề ngang màn trừ
    // lề hộp thoại (40 mỗi bên) và đệm nội dung (24 mỗi bên).
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 2 * 40 - 2 * 24).clamp(200.0, 480.0);
    final viewport = Size(width, math.min(width * 1.2, screen.height * 0.5));
    _zoomToRow(viewport, bounds);
    final fit = math.min(viewport.width / bounds.width, viewport.height / bounds.height);
    return Semantics(
      image: true,
      label: l10n.labelImageTitle,
      child: ClipRRect(
        borderRadius: AppRadius.smallRadius,
        child: SizedBox.fromSize(
          size: viewport,
          child: InteractiveViewer(
            transformationController: _controller,
            constrained: false,
            minScale: fit,
            maxScale: math.max(fit, _rowScale) * 3,
            boundaryMargin: EdgeInsets.all(viewport.longestSide),
            child: CustomPaint(
              size: bounds.size,
              painter: _RotatedImagePainter(
                widget.image,
                bounds,
                widget.region.angle,
                highlight: _pad(widget.region).inflateRect(_rect(widget.region)),
                highlightColor: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
