/// Đệm đáy cho danh sách cuộn ở màn không có thanh dưới (rà soát Flutter best practices 08/12/2026, mục 4.3).
///
/// Android 15 trở lên vẽ app tràn xuống dưới thanh điều hướng của hệ thống. Danh sách chỉ tự chừa phần này khi để
/// `padding` null; đặt `padding` riêng thì mục cuối (và phần đệm cho nút nổi) nằm dưới thanh 3 nút.
library;

import 'package:material_ui/material_ui.dart';

extension SystemBarPadding on EdgeInsets {
  /// Như đệm này, đáy cộng thêm phần thanh điều hướng của hệ thống (0 khi bàn phím đang mở hoặc phần trên đã chừa).
  EdgeInsets withSystemBottom(BuildContext context) => copyWith(bottom: bottom + MediaQuery.paddingOf(context).bottom);
}
