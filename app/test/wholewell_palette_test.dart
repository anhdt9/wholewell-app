// Bảng màu WholeWell giữ nguyên 14 màu cũ sau khi chuyển theme sang design_system (PR 3b).
// Giá trị lấy từ app/lib/ui/design_system/tokens.dart trước PR 3b.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

void main() {
  testWidgets('wwColors light giữ đúng màu cũ', (tester) async {
    late WholeWellColors c;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWholeWellTheme(Brightness.light),
        home: Builder(
          builder: (ctx) {
            c = ctx.wwColors;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(c.scaffoldBackground, const Color(0xFFF7F9F8), reason: 'scaffoldBackground');
    expect(c.cardSurface, const Color(0xFFFFFFFF), reason: 'cardSurface');
    expect(c.subtleSurface, const Color(0xFFEFF3F1), reason: 'subtleSurface');
    expect(c.outlineSubtle, const Color(0xFFDCE3DF), reason: 'outlineSubtle');
    expect(c.foodSource, const Color(0xFF1B6B5C), reason: 'foodSource');
    expect(c.supplementSource, const Color(0xFF3B67B0), reason: 'supplementSource');
    expect(c.macroProtein, const Color(0xFF1B6B5C), reason: 'macroProtein');
    expect(c.macroFat, const Color(0xFFB07B27), reason: 'macroFat');
    expect(c.macroCarb, const Color(0xFF3B67B0), reason: 'macroCarb');
    expect(c.inRange, const Color(0xFF1F7A52), reason: 'inRange');
    expect(c.belowTarget, const Color(0xFF6F7C77), reason: 'belowTarget');
    expect(c.warningContainer, const Color(0xFFFFF4E0), reason: 'warningContainer');
    expect(c.onWarningContainer, const Color(0xFF5E3A00), reason: 'onWarningContainer');
    expect(c.warningBorder, const Color(0xFFE6B86A), reason: 'warningBorder');
  });

  testWidgets('wwColors dark giữ đúng màu cũ', (tester) async {
    late WholeWellColors c;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWholeWellTheme(Brightness.dark),
        home: Builder(
          builder: (ctx) {
            c = ctx.wwColors;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(c.scaffoldBackground, const Color(0xFF111413), reason: 'scaffoldBackground');
    expect(c.cardSurface, const Color(0xFF1A1F1D), reason: 'cardSurface');
    expect(c.subtleSurface, const Color(0xFF222825), reason: 'subtleSurface');
    expect(c.outlineSubtle, const Color(0xFF2D3532), reason: 'outlineSubtle');
    expect(c.foodSource, const Color(0xFF5FD4BE), reason: 'foodSource');
    expect(c.supplementSource, const Color(0xFF8AB4F8), reason: 'supplementSource');
    expect(c.macroProtein, const Color(0xFF5FD4BE), reason: 'macroProtein');
    expect(c.macroFat, const Color(0xFFE3B463), reason: 'macroFat');
    expect(c.macroCarb, const Color(0xFF8AB4F8), reason: 'macroCarb');
    expect(c.inRange, const Color(0xFF6CD49E), reason: 'inRange');
    expect(c.belowTarget, const Color(0xFF8E9B96), reason: 'belowTarget');
    expect(c.warningContainer, const Color(0xFF3A2B12), reason: 'warningContainer');
    expect(c.onWarningContainer, const Color(0xFFFFDCA8), reason: 'onWarningContainer');
    expect(c.warningBorder, const Color(0xFF8A6424), reason: 'warningBorder');
  });

  test('theme WholeWell vẫn dùng font BeVietnamPro và màu gốc cũ', () {
    expect(buildWholeWellTheme(Brightness.light).textTheme.bodyMedium?.fontFamily, 'BeVietnamPro');
    expect(WholeWellPalette.palette.seedLight, const Color(0xFF1B6B5C));
    expect(WholeWellPalette.palette.seedDark, const Color(0xFF5FD4BE));
  });
}
