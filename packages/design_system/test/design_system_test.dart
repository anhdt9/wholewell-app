import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Bảng màu thử, không phải màu của app nào (package phải đứng độc lập).
const testPalette = DsPalette(
  light: DsColors(
    scaffoldBackground: Color(0xFFFAFAFA),
    cardSurface: Color(0xFFFFFFFF),
    subtleSurface: Color(0xFFEEEEEE),
    outlineSubtle: Color(0xFFDDDDDD),
    series1: Color(0xFF00695C),
    series2: Color(0xFF1565C0),
    series3: Color(0xFFEF6C00),
    positive: Color(0xFF2E7D32),
    muted: Color(0xFF757575),
    warningContainer: Color(0xFFFFF3E0),
    onWarningContainer: Color(0xFF5D4037),
    warningBorder: Color(0xFFFFB74D),
    danger: Color(0xFFD32F2F),
  ),
  dark: DsColors(
    scaffoldBackground: Color(0xFF121212),
    cardSurface: Color(0xFF1E1E1E),
    subtleSurface: Color(0xFF2A2A2A),
    outlineSubtle: Color(0xFF333333),
    series1: Color(0xFF4DB6AC),
    series2: Color(0xFF64B5F6),
    series3: Color(0xFFFFB74D),
    positive: Color(0xFF81C784),
    muted: Color(0xFF9E9E9E),
    warningContainer: Color(0xFF3E2723),
    onWarningContainer: Color(0xFFFFE0B2),
    warningBorder: Color(0xFF8D6E63),
    danger: Color(0xFFD32F2F),
  ),
  seedLight: Color(0xFF00695C),
  seedDark: Color(0xFF4DB6AC),
);

Widget _sample() => const SingleChildScrollView(
  padding: EdgeInsets.all(AppSpacing.lg),
  child: Column(
    children: [
      SurfaceCard(child: Text('SurfaceCard')),
      SizedBox(height: AppSpacing.md),
      TwoSegmentProgressBar(foodAmount: 40, supplementAmount: 30, targetAmount: 100),
      SizedBox(height: AppSpacing.md),
      TwoSegmentProgressBar(foodAmount: 80, supplementAmount: 60, targetAmount: 100, overLimit: true),
      SizedBox(height: AppSpacing.md),
      TargetRangeBar(percent: 25, minPercent: 20, maxPercent: 35),
      SizedBox(height: AppSpacing.md),
      TargetRangeBar(percent: 50, minPercent: 20, maxPercent: 35),
      EmptyState(title: 'Trống', message: 'Chưa có dữ liệu.'),
      ErrorState(message: 'Không đọc được.', actionLabel: 'Thử lại'),
    ],
  ),
);

Widget _app(Brightness b, double textScale) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildAppTheme(brightness: b, palette: testPalette),
  home: MediaQuery(
    data: MediaQueryData(size: const Size(360, 900), textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: RepaintBoundary(key: const ValueKey('golden'), child: _sample()),
    ),
  ),
);

void main() {
  test('buildAppTheme gắn DsColors của đúng chế độ sáng/tối', () {
    for (final b in Brightness.values) {
      final t = buildAppTheme(brightness: b, palette: testPalette);
      expect(t.extension<DsColors>(), same(testPalette.of(b)));
      expect(t.scaffoldBackgroundColor, testPalette.of(b).scaffoldBackground);
      expect(t.brightness, b);
    }
  });

  testWidgets('dsColors báo lỗi rõ khi theme không có DsColors', (tester) async {
    late Object error;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            try {
              ctx.dsColors;
            } on StateError catch (e) {
              error = e;
            }
            return const SizedBox();
          },
        ),
      ),
    );
    expect(error, isA<StateError>());
  });

  testWidgets('TwoSegmentProgressBar cao thêm chỗ cho vạch mốc nhô ra mỗi bên (ui-fixes-batch-1, mục 2)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness: Brightness.light, palette: testPalette),
        home: const Scaffold(
          body: Column(
            children: [
              TwoSegmentProgressBar(foodAmount: 277, supplementAmount: 2000, targetAmount: 90, overLimit: true),
            ],
          ),
        ),
      ),
    );
    expect(TwoSegmentProgressBar.markerOverhang, 3);
    expect(tester.getSize(find.byType(TwoSegmentProgressBar)).height, 8 + 2 * TwoSegmentProgressBar.markerOverhang);
    expect(tester.takeException(), isNull);
  });

  testWidgets('widget dựng được ở sáng/tối, cỡ chữ 200% mà không tràn', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final b in Brightness.values) {
      await tester.pumpWidget(_app(b, 2));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
  });

  group('golden', () {
    for (final b in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          '${b.name} ${scale}x',
          (tester) async {
            tester.view.physicalSize = const Size(360, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(_app(b, scale));
            await tester.pump(const Duration(milliseconds: 100));
            await expectLater(
              find.byKey(const ValueKey('golden')),
              matchesGoldenFile('goldens/widgets_${b.name}_${scale.toInt()}x.png'),
            );
          },
          tags: ['golden'],
          skip: !Platform.isLinux,
        );
      }
    }
  });

  test('lib/ không import gì riêng của app (chỉ Flutter, material_ui, lucide và tệp trong package)', () {
    const allowed = {'package:flutter/', 'package:material_ui/', 'package:lucide_icons_flutter/', 'dart:'};
    final directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      for (final m in directive.allMatches(f.readAsStringSync())) {
        final uri = m[1]!;
        if (uri.contains(':') && !allowed.any(uri.startsWith)) bad.add('${f.path}: $uri');
      }
    }
    expect(bad, isEmpty);
  });
}
