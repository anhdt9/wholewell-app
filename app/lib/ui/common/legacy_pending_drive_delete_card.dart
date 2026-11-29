import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../backup/widgets/pending_drive_delete_card.dart';

/// Thẻ chờ xóa Drive cho màn chưa chuyển sang MVVM (Hôm nay, Chào mừng, Quyền riêng tư): thao tác qua `AppState`.
/// Xóa ở PR 6.9 cùng `AppState`.
Widget legacyPendingDriveDeleteCard(AppState state) => PendingDriveDeleteCard(
  needsReauth: state.drivePendingDeleteNeedsReauth,
  onRetry: () => state.resolvePendingDriveDelete(interactiveSignIn: true),
  onDismiss: () => state.resolvePendingDriveDelete(interactiveSignIn: false),
);
