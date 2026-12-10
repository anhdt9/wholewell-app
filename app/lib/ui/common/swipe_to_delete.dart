/// Dòng vuốt sang trái để xóa ngay, không hỏi (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác), kèm thao tác trợ năng "Xóa"
/// thay cho vuốt. Dùng ở Nhật ký ngày, "Đã ghi hôm nay" và mục "Vừa ghi" của Ghi món (đặc tả food-multi-log).
library;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';

class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({super.key, required this.dismissKey, required this.onDelete, required this.child});

  /// Khóa của dòng. Xóa hỏng thì bên gọi đổi khóa để dòng hiện lại là phần tử mới (Flutter không cho dòng đã vuốt ở lại
  /// trong cây).
  final Key dismissKey;

  /// Xóa mục (vuốt xong hoặc thao tác trợ năng "Xóa").
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return Dismissible(
      key: dismissKey,
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: cs.error,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(l10n.swipeDeleteLabel, style: TextStyle(color: cs.onError)),
              const SizedBox(width: AppSpacing.sm),
              Icon(AppIcons.delete, color: cs.onError),
            ],
          ),
        ),
      ),
      onDismissed: (_) => onDelete(),
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: l10n.swipeDeleteLabel): onDelete},
        child: child,
      ),
    );
  }
}
