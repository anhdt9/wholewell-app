import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'text_styles.dart';
import 'tokens.dart';

/// Mở bảng đáy (thiết kế dai-tu-giao-dien, K4): cao theo nội dung, lúc mở tối đa nửa màn; cuộn nội dung dài, kéo hay
/// chạm tay kéo thì mở hết màn (khi đó có ✕, cùng hàng tiêu đề). Nội dung cuộn trong bảng; [header] (thường là
/// [SheetTitle]) ghim trên (màn thấp thì cuộn cùng nội dung), [actions] ghim ở đáy bảng. Màn thấp (xoay ngang) hoặc bàn
/// phím mở thì bảng mở hết chỗ còn lại, trên bàn phím.
/// [initiallyExpanded]: mở sẵn ở dạng hết màn (có ✕) thay vì nửa màn, cho bảng có danh sách dài mà mọi mục cần thấy ngay.
/// [enableDrag] false: vuốt cả bảng xuống không đóng, cho bảng có ô nhập cần hỏi trước khi đóng (`PopScope` không chặn
/// được cách đóng này); tay kéo, ✕, chạm ngoài và Quay lại vẫn đóng, đi qua `PopScope`.
Future<T?> showDsBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  WidgetBuilder? header,
  WidgetBuilder? actions,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
  bool initiallyExpanded = false,
  bool enableDrag = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  enableDrag: enableDrag,
  builder: (context) => _AdaptiveSheet(
    builder: builder,
    header: header,
    actions: actions,
    padding: padding,
    initiallyExpanded: initiallyExpanded,
  ),
);

/// Tiêu đề bảng đáy: 17/24 đậm 600, lề 16, cách nội dung 8.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
    child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
  );
}

/// Câu dẫn, ghi chú trong bảng đáy: 13/18 chữ phụ, lề 16, cách các dòng trên dưới 8. Đặt trong nội dung cuộn, không
/// trong tiêu đề ghim: chữ lớn thì câu dài chiếm hết nửa màn.
class SheetMessage extends StatelessWidget {
  const SheetMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      child: Text(text, style: context.secondaryText),
    );
  }
}

/// Nút ghim đáy bảng: nút chính trải ngang, nút chữ phụ (khi có) ở giữa bên dưới, cách 8.
class SheetActions extends StatelessWidget {
  const SheetActions({super.key, required this.primary, this.secondary});

  final Widget primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      primary,
      if (secondary != null) ...[const SizedBox(height: AppSpacing.sm), Center(child: secondary)],
    ],
  );
}

/// Hai nút ngang nhau ở đáy bảng, việc chính bên phải; chữ từ 130% thì xếp dọc, việc chính ở trên.
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, required this.first, required this.second});

  /// Việc phụ (nút viền).
  final Widget first;

  /// Việc chính.
  final Widget second;

  @override
  Widget build(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) >= 1.3
      ? Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [second, first],
        )
      : Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        );
}

class _AdaptiveSheet extends StatefulWidget {
  const _AdaptiveSheet({
    required this.builder,
    required this.header,
    required this.actions,
    required this.padding,
    required this.initiallyExpanded,
  });

  final WidgetBuilder builder;
  final WidgetBuilder? header;
  final WidgetBuilder? actions;
  final EdgeInsetsGeometry padding;
  final bool initiallyExpanded;

  @override
  State<_AdaptiveSheet> createState() => _AdaptiveSheetState();
}

class _AdaptiveSheetState extends State<_AdaptiveSheet> {
  final _scroll = ScrollController();
  late bool _full = widget.initiallyExpanded;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Màn thấp hơn mức này (xoay ngang) thì mở hết chỗ ngay: nửa màn không đủ cho tay kéo và nút ghim.
  static const _shortScreen = 480.0;

  /// Bảng thấp hơn mức này thì tiêu đề cuộn cùng nội dung, nhường chỗ cho nội dung.
  static const _pinHeaderFrom = 400.0;

  bool get _overflows => _scroll.hasClients && _scroll.position.maxScrollExtent > 0;

  void _expand() {
    if (!_full && _overflows) setState(() => _full = true);
  }

  void _collapseOrClose() {
    if (_full) {
      setState(() => _full = false);
    } else {
      Navigator.maybePop(context);
    }
  }

  /// Chạm tay kéo: đổi giữa nửa màn và hết màn; nội dung vừa một nửa màn thì đóng bảng.
  void _toggle() {
    if (!_full && _overflows) {
      setState(() => _full = true);
    } else {
      _collapseOrClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final available = media.size.height - media.padding.top - keyboard;
    final cap = _full || keyboard > 0 || available < _shortScreen ? available : available * 0.5;
    final header = widget.header;
    final actions = widget.actions;
    final pinHeader = header != null && cap >= _pinHeaderFrom;
    final pinned = pinHeader ? Builder(builder: header) : null;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: _full ? cap : 0, maxHeight: cap),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DragHandle(onTap: _toggle, onDragUp: _expand, onDragDown: _collapseOrClose),
              if (_full)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nút ✕ 36 cao hơn dòng tiêu đề 24: tiêu đề lùi xuống để hai bên cùng một dòng.
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: (AppSize.iconButton - 24) / 2),
                        child: pinned,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: AppSpacing.lg - AppSize.iconButtonInset),
                      child: IconButton(
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        icon: const Icon(AppIcons.close),
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    ),
                  ],
                )
              else
                ?pinned,
              Flexible(
                fit: _full ? FlexFit.tight : FlexFit.loose,
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (n) {
                    if (n.direction == ScrollDirection.reverse) _expand();
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (header != null && !pinHeader) Builder(builder: header),
                        Padding(
                          padding: widget.padding,
                          child: Builder(builder: widget.builder),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Nút ghim đáy; cao quá thì tự cuộn, không đẩy tràn bảng.
              if (actions != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: cap * 0.6),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
                    child: Builder(builder: actions),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tay kéo 32 × 4 dp cách đỉnh bảng 8, trong vùng chạm cao 32 dp: chạm để mở hết hoặc thu, kéo lên mở hết, kéo xuống thu
/// hoặc đóng.
class _DragHandle extends StatelessWidget {
  const _DragHandle({required this.onTap, required this.onDragUp, required this.onDragDown});

  final VoidCallback onTap;
  final VoidCallback onDragUp;
  final VoidCallback onDragDown;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < 0) {
          onDragUp();
        } else if (v > 0) {
          onDragDown();
        }
      },
      child: SizedBox(
        height: AppSize.minTarget,
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.only(top: AppSpacing.sm),
            width: AppSpacing.xxl,
            height: AppSpacing.xs,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              borderRadius: AppRadius.pillRadius,
            ),
          ),
        ),
      ),
    ),
  );
}
