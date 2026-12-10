/// Màn chưa đạt hướng dẫn trợ năng của Flutter (docs/refactor-plan.md, mục 3.6).
///
/// **Danh sách chỉ được giảm.** Sửa xong một màn thì xóa dòng của nó và giảm
/// `maxA11yExceptions`; test kiểm toán chặn việc thêm.
library;

import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';

/// Vùng chạm tối thiểu của app: 32 dp (thiết kế dai-tu-giao-dien, chủ dự án quyết 10/12/2026), thay 48 dp của
/// Android. Vẫn trên mức 24 dp của WCAG 2.2 AA (tiêu chí 2.5.8).
const AccessibilityGuideline appTapTargetGuideline = MinimumTapTargetGuideline(
  size: Size(32, 32),
  link: 'https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html',
);

enum A11yGuideline {
  tapTarget,
  labeledTapTarget,
  textContrast;

  AccessibilityGuideline get guideline => switch (this) {
    A11yGuideline.tapTarget => appTapTargetGuideline,
    A11yGuideline.labeledTapTarget => labeledTapTargetGuideline,
    A11yGuideline.textContrast => textContrastGuideline,
  };
}

/// Tên màn (kiểu widget) → các hướng dẫn chưa đạt.
/// Lập ngày 29/11/2026 (PR 0c) bằng `A11Y_DISCOVER`; xem `expectA11yGuidelines`.
const Map<String, Set<A11yGuideline>> a11yExceptions = {};

/// Tổng số cặp (màn, hướng dẫn) được miễn. Chỉ được giảm.
const maxA11yExceptions = 0;
