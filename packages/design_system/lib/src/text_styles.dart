import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';

/// Kiểu chữ phụ dùng chung, màu chữ phụ [DsColors.textSecondary]: thay cho việc tự ghép cỡ chữ của theme với màu phụ ở
/// từng màn.
extension DsTextStyles on BuildContext {
  /// Chữ ghi chú nhỏ 13/18: câu giải thích dưới thẻ, chú thích, gợi ý.
  TextStyle? get noteText => Theme.of(this).textTheme.bodySmall?.copyWith(color: dsColors.textSecondary);

  /// Chữ phụ 14/20: câu giải thích trong thẻ, dòng phụ tự dựng.
  TextStyle? get secondaryText => Theme.of(this).textTheme.bodyMedium?.copyWith(color: dsColors.textSecondary);
}
