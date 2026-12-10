import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Một việc trong [RowMenuButton].
class RowMenuItem {
  const RowMenuItem({required this.label, required this.onPressed, this.icon, this.destructive = false});

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  /// Xóa: chữ màu nguy hiểm.
  final bool destructive;
}

/// Nút ba chấm ở đuôi dòng (`ListRow.trailing`), mở menu các việc của dòng đó. Nút 36 quanh biểu tượng 24: đặt
/// `ListRow.trailingOverhang` bằng [AppSize.iconButtonInset] để ba chấm thẳng cột với mũi tên của dòng khác.
class RowMenuButton extends StatelessWidget {
  const RowMenuButton({super.key, required this.tooltip, required this.items});

  final String tooltip;
  final List<RowMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return MenuAnchor(
      menuChildren: [
        for (final it in items)
          MenuItemButton(
            leadingIcon: it.icon == null ? null : Icon(it.icon, color: it.destructive ? ds.danger.text : null),
            onPressed: it.onPressed,
            child: Text(it.label, style: it.destructive ? TextStyle(color: ds.danger.text) : null),
          ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: tooltip,
        icon: const Icon(Symbols.more_vert),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
