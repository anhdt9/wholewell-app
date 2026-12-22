/// Màn chưa đạt hướng dẫn trợ năng của Flutter (docs/refactor-plan.md, mục 3.6).
///
/// **Danh sách chỉ được giảm.** Sửa xong một màn thì xóa dòng của nó và giảm
/// `maxA11yExceptions`; test kiểm toán chặn việc thêm.
library;

import 'dart:async' show FutureOr;
import 'dart:ui' show SemanticsAction, Size, Tristate;

import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

/// Vùng chạm tối thiểu của app: 32 dp (thiết kế dai-tu-giao-dien, chủ dự án quyết 10/12/2026), thay 48 dp của
/// Android. Vẫn trên mức 24 dp của WCAG 2.2 AA (tiêu chí 2.5.8).
const AccessibilityGuideline appTapTargetGuideline = MinimumTapTargetGuideline(
  size: Size(32, 32),
  link: 'https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html',
);

/// Nút đang bật (cờ button, không tắt) phải có thao tác chạm cho trình đọc màn hình. `excludeSemantics` ở lớp ngoài bỏ
/// luôn thao tác chạm của widget con (InkWell, IconButton), nên lớp đó phải gắn lại `onTap`; thiếu thì TalkBack đọc được
/// tên nút mà không bấm được (kiểm toán S24 22/12/2026, mục 8). Ô nhập không xét (như hướng dẫn nhãn của Flutter):
/// `DropdownMenu` là ô nhập chỉ đọc có cờ button, mở bằng thao tác mở rộng.
class ButtonTapGuideline extends AccessibilityGuideline {
  const ButtonTapGuideline();

  @override
  String get description => 'Nút đang bật phải có thao tác chạm cho trình đọc màn hình';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var result = const Evaluation.pass();
    for (final view in tester.binding.renderViews) {
      result += _traverse(view.owner!.semanticsOwner!.rootSemanticsNode!);
    }
    return result;
  }

  Evaluation _traverse(SemanticsNode node) {
    var result = const Evaluation.pass();
    node.visitChildren((child) {
      result += _traverse(child);
      return true;
    });
    final flags = node.flagsCollection;
    if (node.isMergedIntoParent || node.isInvisible || flags.isHidden || flags.isTextField || !flags.isButton) {
      return result;
    }
    if (flags.isEnabled == Tristate.isFalse) return result;
    if (!node.getSemanticsData().hasAction(SemanticsAction.tap)) {
      result += Evaluation.fail('$node: nút "${node.label}" chưa có thao tác chạm (trình đọc màn hình không bấm được)');
    }
    return result;
  }
}

enum A11yGuideline {
  tapTarget,
  labeledTapTarget,
  textContrast,
  buttonTap;

  AccessibilityGuideline get guideline => switch (this) {
    A11yGuideline.tapTarget => appTapTargetGuideline,
    A11yGuideline.labeledTapTarget => labeledTapTargetGuideline,
    A11yGuideline.textContrast => textContrastGuideline,
    A11yGuideline.buttonTap => const ButtonTapGuideline(),
  };
}

/// Tên màn (kiểu widget) → các hướng dẫn chưa đạt.
/// Lập ngày 29/11/2026 (PR 0c) bằng `A11Y_DISCOVER`; xem `expectA11yGuidelines`.
const Map<String, Set<A11yGuideline>> a11yExceptions = {};

/// Tổng số cặp (màn, hướng dẫn) được miễn. Chỉ được giảm.
const maxA11yExceptions = 0;
