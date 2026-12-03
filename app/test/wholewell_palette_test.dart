// Màu của WholeWell sinh từ một hạt teal theo Material 3 (đặc tả ui-dong-bo); giá trị theo bảng màu của thiết kế.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import 'helpers/contrast.dart';

void main() {
  const expected = {
    Brightness.light: (
      surface: Color(0xFFF5FBF7),
      primary: Color(0xFF076B5B),
      error: Color(0xFFBA1A1A),
      supplement: Color(0xFF425E91),
      fat: Color(0xFF805610),
      inRange: Color(0xFF266A4A),
      warning: Color(0xFF855317),
      warningContainer: Color(0xFFFFDCBD),
      onWarningContainer: Color(0xFF693C00),
    ),
    Brightness.dark: (
      surface: Color(0xFF0E1513),
      primary: Color(0xFF84D6C2),
      error: Color(0xFFFFB4AB),
      supplement: Color(0xFFACC7FF),
      fat: Color(0xFFF4BD6F),
      inRange: Color(0xFF91D5AD),
      warning: Color(0xFFFCB974),
      warningContainer: Color(0xFF693C00),
      onWarningContainer: Color(0xFFFFDCBD),
    ),
  };

  for (final MapEntry(key: brightness, value: c) in expected.entries) {
    testWidgets('màu $brightness theo bảng của thiết kế', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildWholeWellTheme(brightness),
          home: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox();
            },
          ),
        ),
      );
      final cs = Theme.of(context).colorScheme;
      final ww = context.wwColors;
      expect(cs.surface, c.surface, reason: 'surface');
      expect(cs.primary, c.primary, reason: 'primary');
      expect(cs.error, c.error, reason: 'error');
      expect(ww.foodSource, cs.primary, reason: 'thực phẩm theo màu chính');
      expect(ww.macroProtein, cs.primary, reason: 'đạm theo màu chính');
      expect(ww.supplementSource, c.supplement, reason: 'bổ sung');
      expect(ww.macroCarb, c.supplement, reason: 'carb');
      expect(ww.macroFat, c.fat, reason: 'béo');
      expect(ww.inRange, c.inRange, reason: 'trong khoảng');
      expect(ww.belowTarget, cs.onSurfaceVariant, reason: 'dưới mức');
      expect(ww.warning, c.warning, reason: 'cảnh báo');
      expect(ww.warningContainer, c.warningContainer, reason: 'nền cảnh báo');
      expect(ww.onWarningContainer, c.onWarningContainer, reason: 'chữ trên nền cảnh báo');
      expect(
        contrastRatio(cs.error, ww.warningContainer),
        greaterThanOrEqualTo(4.5),
        reason: 'số vượt trên nền cảnh báo',
      );
      expect(contrastRatio(ww.onWarning, ww.warning), greaterThanOrEqualTo(4.5), reason: 'chữ trên huy hiệu cảnh báo');
    });
  }

  test('theme dùng phông BeVietnamPro', () {
    expect(buildWholeWellTheme(Brightness.light).textTheme.bodyMedium?.fontFamily, 'BeVietnamPro');
  });
}
