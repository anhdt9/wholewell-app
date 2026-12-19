import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'icons.dart';
import 'tokens.dart';

/// Trạng thái mở rộng của nút nổi theo hướng cuộn: cuộn xuống thu thành nút tròn, cuộn lên mở lại.
class FabExtension extends ValueNotifier<bool> {
  FabExtension() : super(true);

  /// Dùng làm `onNotification` của `NotificationListener<ScrollNotification>` bọc thân màn.
  bool handle(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse) value = false;
      if (n.direction == ScrollDirection.forward) value = true;
    } else if (n is ScrollEndNotification && n.metrics.pixels <= n.metrics.minScrollExtent) {
      value = true;
    }
    return false;
  }
}

/// Nút nổi mở rộng thu gọn theo [extension].
class ExtendedFab extends StatelessWidget {
  const ExtendedFab({
    super.key,
    required this.extension,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.heroTag,
  });

  final ValueListenable<bool> extension;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: extension,
    builder: (context, extended, _) => FloatingActionButton.extended(
      heroTag: heroTag,
      isExtended: extended,
      tooltip: extended ? null : label,
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    ),
  );
}

/// Ô tìm (khung K7): thanh tìm, chạm thì mở màn tìm toàn màn hình (←, ô gõ, ✕ xóa chữ). [results] dựng thân màn
/// tìm; tự nghe dữ liệu của mình để cập nhật khi kết quả về.
class SearchViewBar extends StatelessWidget {
  const SearchViewBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.results,
    required this.onQueryChanged,
    this.onOpen,
    this.onClose,
    this.trailing,
  });

  final SearchController controller;
  final String hint;

  /// Nút cạnh thanh tìm, bên phải (vd. micro nói tên món). Nằm ngoài thanh để trình đọc màn hình đọc riêng.
  final Widget? trailing;
  final String clearTooltip;
  final WidgetBuilder results;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final bar = _anchor();
    final trailing = this.trailing;
    if (trailing == null) return bar;
    return Row(
      children: [
        Expanded(child: bar),
        const SizedBox(width: AppSpacing.xs),
        trailing,
      ],
    );
  }

  Widget _anchor() => SearchAnchor(
    searchController: controller,
    isFullScreen: true,
    // Thanh tìm tự nhận chạm; không bọc thêm vùng chạm không tên.
    enableTapHandling: false,
    viewHintText: hint,
    viewOnChanged: onQueryChanged,
    viewOnOpen: onOpen,
    viewOnClose: onClose,
    // Nút quay lại mặc định của màn tìm thu vùng chạm còn 40 dp.
    viewLeading: const BackButton(),
    viewTrailing: [_ClearQueryButton(controller: controller, tooltip: clearTooltip, onCleared: onQueryChanged)],
    // Thanh tìm chỉ mở màn tìm: trình đọc màn hình đọc như một nút có tên.
    builder: (context, c) => ValueListenableBuilder<TextEditingValue>(
      valueListenable: c,
      builder: (context, value, _) => Semantics(
        button: true,
        label: value.text.isEmpty ? hint : '$hint: ${value.text}',
        onTap: c.openView,
        excludeSemantics: true,
        child: SearchBar(
          controller: c,
          hintText: hint,
          leading: Icon(AppIcons.search, size: 18, color: context.dsColors.textSecondary),
          onTap: c.openView,
          onChanged: (text) {
            c.openView();
            onQueryChanged(text);
          },
        ),
      ),
    ),
    suggestionsBuilder: (_, _) => const [],
    viewBuilder: (_) => Builder(builder: results),
  );
}

/// Ô tìm tại chỗ (đặc tả bot-thao-tac-thua): gõ ngay trên màn đang làm, màn tự thay danh sách bằng kết quả. Cùng
/// dáng thanh tìm: kính lúp đầu ô, ✕ [clearTooltip] khi có chữ, nút [trailing] (vd. micro) trong ô ở mép phải. Vùng
/// chạm của ✕ và [trailing] là 48 dp, phần thừa ra ngoài ô không làm ô cao thêm. Chỉ dựng lại khi ô chuyển giữa trống
/// và có chữ, để gõ không làm chậm khung hình.
class InlineSearchField extends StatefulWidget {
  const InlineSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.onChanged,
    this.focusNode,
    this.trailing,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;

  /// Gọi khi gõ và khi bấm ✕ (với chữ trống).
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final Widget? trailing;
  final bool autofocus;

  @override
  State<InlineSearchField> createState() => _InlineSearchFieldState();
}

class _InlineSearchFieldState extends State<InlineSearchField> {
  late bool _hasText = widget.controller.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(InlineSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
      _hasText = widget.controller.text.isNotEmpty;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final next = widget.controller.text.isNotEmpty;
    if (next != _hasText) setState(() => _hasText = next);
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final trailing = widget.trailing;
    final buttons = <Widget>[
      if (_hasText) IconButton(tooltip: widget.clearTooltip, icon: const Icon(AppIcons.close), onPressed: _clear),
      ?trailing,
    ];
    // SearchBar đặt cùng lề cho cả hàng và ô gõ: chừa chỗ cho các nút bằng một khoảng trống cuối hàng.
    final reserved = buttons.length * kMinInteractiveDimension - 2 * AppSpacing.md;
    final bar = SearchBar(
      controller: widget.controller,
      focusNode: widget.focusNode,
      autoFocus: widget.autofocus,
      hintText: widget.hint,
      textInputAction: TextInputAction.search,
      leading: Icon(AppIcons.search, size: 18, color: context.dsColors.textSecondary),
      trailing: [if (buttons.isNotEmpty) SizedBox(width: reserved)],
      onChanged: widget.onChanged,
    );
    if (buttons.isEmpty) return bar;
    const overflow = (kMinInteractiveDimension - AppSize.field) / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        bar,
        PositionedDirectional(
          end: 0,
          top: -overflow,
          bottom: -overflow,
          // Thuộc vùng chạm của ô gõ: chạm ✕ hay micro bằng bút không làm mất bàn phím.
          child: TextFieldTapRegion(
            child: IconButtonTheme(
              data: IconButtonThemeData(
                style: IconButton.styleFrom(
                  foregroundColor: context.dsColors.textSecondary,
                  minimumSize: const Size.square(kMinInteractiveDimension),
                ).merge(IconButtonTheme.of(context).style),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
            ),
          ),
        ),
      ],
    );
  }
}

/// Mở màn tìm toàn màn hình (K7) từ một nút để chọn một mục trong danh sách có sẵn: ←, ô gõ tự bật bàn phím, ✕ xóa
/// chữ; mỗi lần mở bắt đầu với ô trống. [anchor] dựng nút mở; [results] dựng các dòng theo chữ đang gõ, chọn xong
/// thì gọi `close`.
class SearchViewButton extends StatefulWidget {
  const SearchViewButton({
    super.key,
    required this.hint,
    required this.clearTooltip,
    required this.anchor,
    required this.results,
  });

  final String hint;
  final String clearTooltip;
  final Widget Function(BuildContext context, VoidCallback open) anchor;
  final List<Widget> Function(BuildContext context, String query, VoidCallback close) results;

  @override
  State<SearchViewButton> createState() => _SearchViewButtonState();
}

class _SearchViewButtonState extends State<SearchViewButton> {
  final _controller = SearchController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    _controller
      ..clear()
      ..openView();
  }

  @override
  Widget build(BuildContext context) => SearchAnchor(
    searchController: _controller,
    isFullScreen: true,
    enableTapHandling: false,
    viewHintText: widget.hint,
    viewLeading: const BackButton(),
    viewTrailing: [_ClearQueryButton(controller: _controller, tooltip: widget.clearTooltip)],
    builder: (context, _) => widget.anchor(context, _open),
    suggestionsBuilder: (context, c) => widget.results(context, c.text, () => c.closeView(null)),
  );
}

/// ✕ xóa chữ trong màn tìm; ô trống thì ẩn. Thuộc vùng chạm của ô gõ để bàn phím giữ nguyên cả khi chạm bằng bút
/// (mặc định Flutter bỏ focus khi bút hay chuột chạm ngoài ô gõ).
class _ClearQueryButton extends StatelessWidget {
  const _ClearQueryButton({required this.controller, required this.tooltip, this.onCleared});

  final TextEditingController controller;
  final String tooltip;
  final ValueChanged<String>? onCleared;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) => value.text.isEmpty
        ? const SizedBox.shrink()
        : TextFieldTapRegion(
            child: IconButton(
              tooltip: tooltip,
              icon: const Icon(AppIcons.close),
              onPressed: () {
                controller.clear();
                onCleared?.call('');
              },
            ),
          ),
  );
}
