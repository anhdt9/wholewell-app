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

  /// Nút trong thanh tìm, ở mép phải (vd. micro nói tên món; thiết kế voice-input, đổi 19/12/2026). Vùng chạm 48 dp,
  /// cùng màu chữ phụ với kính lúp; chữ trong thanh không chạy dưới nút. Trình đọc màn hình đọc nút riêng với thanh, chạm
  /// nút không mở màn tìm.
  final Widget? trailing;
  final String clearTooltip;
  final WidgetBuilder results;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    if (trailing == null) return _anchor(endPadding: null);
    // Vùng chạm 48 dp cao hơn thanh 44 dp: nút tràn đều lên trên và xuống dưới, không cắt.
    const overflow = (kMinInteractiveDimension - AppSize.field) / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _anchor(endPadding: kMinInteractiveDimension),
        PositionedDirectional(
          end: 0,
          top: -overflow,
          bottom: -overflow,
          // Giữ cỡ biểu tượng của theme; màu giống kính lúp, vùng chạm 48 dp (thiết kế voice-input).
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                foregroundColor: context.dsColors.textSecondary,
                minimumSize: const Size.square(kMinInteractiveDimension),
              ).merge(IconButtonTheme.of(context).style),
            ),
            child: trailing,
          ),
        ),
      ],
    );
  }

  /// [endPadding] khác null: chừa chỗ cho nút trong thanh ở mép phải.
  Widget _anchor({required double? endPadding}) => SearchAnchor(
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
          padding: endPadding == null
              ? null
              : WidgetStatePropertyAll(EdgeInsetsDirectional.only(start: AppSpacing.md, end: endPadding)),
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
