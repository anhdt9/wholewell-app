import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Giới hạn bề ngang của cả app trên màn rộng (máy tính bảng, xoay ngang, màn gập mở; đặc tả wide-screen): rộng hơn
/// [maxWidth] thì app nằm giữa, bề ngang đúng [maxWidth], hai bên là nền trơn, giống chế độ hộp thư của Android. Các
/// màn thiết kế cho điện thoại (dưới 600 dp) nên không giãn ra.
///
/// Đặt ở `MaterialApp.builder`: mọi màn, hộp thoại, bảng dưới, thông báo nhỏ đều nằm trong vùng giữa. `MediaQuery`
/// bên trong báo đúng bề ngang mới; phần lề hệ thống trái, phải (tai thỏ khi xoay ngang) chỉ giữ phần còn đè lên vùng
/// giữa; bỏ vị trí bản lề vì tọa độ không còn khớp.
class ContentWidthLimit extends StatelessWidget {
  const ContentWidthLimit({super.key, required this.child, this.maxWidth = maxContentWidth});

  /// Mốc giữa màn hẹp và màn vừa của Material 3: các màn của app thiết kế cho bề ngang dưới mốc này.
  static const maxContentWidth = 600.0;

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Bề ngang thật đang có (không lấy `MediaQuery.size`, có thể khác khi app không chiếm cả cửa sổ).
      final width = constraints.maxWidth;
      if (!width.isFinite || width <= maxWidth) return child;
      final side = (width - maxWidth) / 2;
      final mq = MediaQuery.of(context);
      EdgeInsets inner(EdgeInsets e) =>
          e.copyWith(left: math.max(0, e.left - side), right: math.max(0, e.right - side));
      final data = mq.copyWith(
        size: Size(maxWidth, mq.size.height),
        padding: inner(mq.padding),
        viewPadding: inner(mq.viewPadding),
        viewInsets: inner(mq.viewInsets),
        systemGestureInsets: inner(mq.systemGestureInsets),
        displayFeatures: const [],
      );
      return ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: MediaQuery(data: data, child: child),
        ),
      );
    },
  );
}
