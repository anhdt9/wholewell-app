/// Biểu tượng tròn đầu dòng của các thẻ trên Hôm nay và bảng cảnh báo (đặc tả next-dose-card).
library;

import 'package:material_ui/material_ui.dart';

import '../../common/common_widgets.dart';

/// Bề rộng biểu tượng tròn.
const double tileAvatarSize = 40;

/// Khoảng cách chữ tới mép trái thẻ trong dòng có biểu tượng tròn (lề 16, biểu tượng 40, khoảng `AppSize.rowGap` của dòng danh sách).
const double tileAvatarTextInset = AppSpacing.lg + tileAvatarSize + AppSize.rowGap;

class TileAvatar extends StatelessWidget {
  const TileAvatar({super.key, required this.icon, required this.color, this.background});

  final IconData icon;
  final Color color;

  /// Nền vòng tròn; mặc định `surfaceContainerHighest`.
  final Color? background;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: tileAvatarSize / 2,
    backgroundColor: background ?? Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Icon(icon, size: 20, color: color),
  );
}
