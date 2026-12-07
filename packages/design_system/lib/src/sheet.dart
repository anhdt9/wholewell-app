import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Mở bảng đáy modal theo Material 3: cao theo nội dung, lúc mở tối đa nửa màn; cuộn nội dung dài, kéo hay chạm tay kéo
/// thì mở hết màn (khi đó có ✕). Nội dung cuộn trong bảng; [header] ghim trên (màn thấp thì cuộn cùng nội dung),
/// [actions] ghim ở đáy bảng. Màn thấp (xoay ngang) hoặc bàn phím mở thì bảng mở hết chỗ còn lại, trên bàn phím.
/// [showScrollbar]: nội dung dài hơn bảng thì luôn hiện thanh cuộn (không chờ chạm), để thấy còn mục bên dưới.
Future<T?> showDsBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  WidgetBuilder? header,
  WidgetBuilder? actions,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
  bool showScrollbar = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  builder: (context) => _AdaptiveSheet(
    builder: builder,
    header: header,
    actions: actions,
    padding: padding,
    showScrollbar: showScrollbar,
  ),
);

class _AdaptiveSheet extends StatefulWidget {
  const _AdaptiveSheet({
    required this.builder,
    required this.header,
    required this.actions,
    required this.padding,
    required this.showScrollbar,
  });

  final WidgetBuilder builder;
  final WidgetBuilder? header;
  final WidgetBuilder? actions;
  final EdgeInsetsGeometry padding;
  final bool showScrollbar;

  @override
  State<_AdaptiveSheet> createState() => _AdaptiveSheetState();
}

class _AdaptiveSheetState extends State<_AdaptiveSheet> {
  final _scroll = ScrollController();
  bool _full = false;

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
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                      icon: const Icon(Symbols.close),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ),
                ),
              if (pinHeader) Builder(builder: header),
              Flexible(
                fit: _full ? FlexFit.tight : FlexFit.loose,
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (n) {
                    if (n.direction == ScrollDirection.reverse) _expand();
                    return false;
                  },
                  child: Scrollbar(
                    controller: _scroll,
                    thumbVisibility: widget.showScrollbar,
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

/// Tay kéo 32 × 4 dp trong vùng chạm 48 dp: chạm để mở hết hoặc thu, kéo lên mở hết, kéo xuống thu hoặc đóng.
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
        height: 48,
        child: Center(
          child: Container(
            width: 32,
            height: 4,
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
