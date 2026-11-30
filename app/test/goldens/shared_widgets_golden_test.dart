// Golden mẫu cho hạ tầng golden (PR 0c). PR 3b thêm golden cho design_system (sáng/tối, 200%).
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import '../helpers/golden.dart';

Widget _frame(Widget child, Brightness brightness) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: appLocale,
  supportedLocales: appSupportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  theme: buildWholeWellTheme(brightness),
  home: Scaffold(
    body: Center(
      child: RepaintBoundary(key: const ValueKey('golden'), child: child),
    ),
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    goldenTest('EnergyArcGauge ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _frame(const EnergyArcGauge(consumedKcal: 1150, targetKcal: 2000, hideCaloriesOverride: false), brightness),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('golden')),
        matchesGoldenFile('energy_arc_gauge_${brightness.name}.png'),
      );
    });

    // Vượt mục tiêu 150%: vòng thứ hai tông cảnh báo, dòng "Hơn mục tiêu" (today-warnings-and-energy, mục 3).
    goldenTest('EnergyArcGauge vượt mục tiêu ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _frame(const EnergyArcGauge(consumedKcal: 3000, targetKcal: 2000, hideCaloriesOverride: false), brightness),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('golden')),
        matchesGoldenFile('energy_arc_gauge_over_${brightness.name}.png'),
      );
    });

    // Thanh chồng tỷ lệ năng lượng: đạm đặc, béo sọc, carb chấm (mục 4).
    goldenTest('MacroShareBar ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(400, 120);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _frame(
          Builder(
            builder: (context) {
              final ww = context.wwColors;
              return SizedBox(
                width: 320,
                child: MacroShareBar(
                  segments: [
                    ShareSegment(fraction: 0.21, color: ww.macroProtein, pattern: BarPattern.solid),
                    ShareSegment(fraction: 0.31, color: ww.macroFat, pattern: BarPattern.stripes),
                    ShareSegment(fraction: 0.48, color: ww.macroCarb, pattern: BarPattern.dots),
                  ],
                  semanticsLabel: 'Năng lượng đến từ: đạm 21%, béo 31%, carb 48%',
                ),
              );
            },
          ),
          brightness,
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('golden')),
        matchesGoldenFile('macro_share_bar_${brightness.name}.png'),
      );
    });
  }
}
