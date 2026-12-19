import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    locale: appLocale,
    supportedLocales: appSupportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    theme: buildWholeWellTheme(brightness),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('PR 2 Shared Widgets', () {
    testWidgets('TwoSegmentProgressBar hiển thị Semantics, vượt mốc và overLimit ở Light & Dark', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TwoSegmentProgressBar(
                  foodAmount: 40,
                  supplementAmount: 20,
                  targetAmount: 100,
                  semanticsLabel: 'Vitamin C, 60 trên 100 mg',
                ),
                SizedBox(height: 12),
                TwoSegmentProgressBar(
                  foodAmount: 80,
                  supplementAmount: 60,
                  targetAmount: 100,
                  overLimit: true,
                  semanticsLabel: 'Magie, vượt giới hạn',
                ),
                SizedBox(height: 12),
                TwoSegmentProgressBar(foodAmount: 0, supplementAmount: 0, targetAmount: 0),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Vitamin C, 60 trên 100 mg'), findsOneWidget);
      expect(find.bySemanticsLabel('Magie, vượt giới hạn'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      await tester.pumpWidget(
        _wrap(
          const Padding(
            padding: EdgeInsets.all(16),
            child: TwoSegmentProgressBar(foodAmount: 50, supplementAmount: 50, targetAmount: 80, overLimit: true),
          ),
          brightness: Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TwoSegmentProgressBar), findsOneWidget);
    });

    testWidgets('EnergyArcGauge hiển thị số tabular, tôn trọng hideCaloriesOverride', (tester) async {
      await tester.pumpWidget(
        _wrap(const EnergyArcGauge(consumedKcal: 1150, targetKcal: 2000, hideCaloriesOverride: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('1150'), findsOneWidget);
      expect(find.text('/ 2000 kcal'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(const EnergyArcGauge(consumedKcal: 1150, targetKcal: 2000, hideCaloriesOverride: true)),
      );
      await tester.pumpAndSettle();

      expect(find.text('1150'), findsNothing);
      expect(find.text('/ 2000 kcal'), findsNothing);
    });

    testWidgets('TargetRangeBar xử lý dưới / trong / trên khoảng và Semantics', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TargetRangeBar(percent: 8, minPercent: 10, maxPercent: 35),
                SizedBox(height: 8),
                TargetRangeBar(percent: 25, minPercent: 10, maxPercent: 35, semanticsLabel: 'Đạm 25%'),
                SizedBox(height: 8),
                TargetRangeBar(percent: 72, minPercent: 45, maxPercent: 65),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Đạm 25%'), findsOneWidget);
      expect(find.bySemanticsLabel('8%, khoảng khuyến nghị 10 đến 35%'), findsOneWidget);
    });

    testWidgets('EmptyState và ErrorState hiển thị tiêu đề, mô tả và nút hành động', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyState(title: 'Chưa có dữ liệu', message: 'Thêm món đầu tiên để bắt đầu.'),
              ErrorState(
                title: 'Không đọc được',
                message: 'Kiểm tra lại kết nối hoặc thử lại.',
                onAction: () => retried = true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa có dữ liệu'), findsOneWidget);
      expect(find.text('Thêm món đầu tiên để bắt đầu.'), findsOneWidget);
      expect(find.text('Không đọc được'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Thử lại'));
      await tester.pumpAndSettle();
      expect(retried, isTrue);
    });
  });

  testWidgets('EnergyArcGauge vượt mục tiêu: có dòng "Hơn mục tiêu", tới mục tiêu thì không', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(const EnergyArcGauge(consumedKcal: 3000, targetKcal: 2000, hideCaloriesOverride: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hơn mục tiêu 1000 kcal'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Năng lượng 3000 trên 2000 kilocalo, hơn mục tiêu 1000 kilocalo')),
      findsOneWidget,
    );
    semantics.dispose();

    await tester.pumpWidget(
      _wrap(const EnergyArcGauge(consumedKcal: 2000, targetKcal: 2000, hideCaloriesOverride: false)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Hơn mục tiêu'), findsNothing);

    await tester.pumpWidget(
      _wrap(const EnergyArcGauge(consumedKcal: 3000, targetKcal: 2000, hideCaloriesOverride: true)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Hơn mục tiêu'), findsNothing);
  });

  testWidgets('Lưu ý lịch: xem trước 1 mục, Xem thêm / Thu gọn; 1 mục thì không có nút; Đã hiểu gọi lại', (
    tester,
  ) async {
    var acknowledged = 0;
    Widget note(List<ScheduleNoteItem> items) =>
        _wrap(CollapsibleScheduleNote(items: items, onAcknowledge: () => acknowledged++));
    const a = ScheduleNoteItem(message: 'Câu A', detail: 'Canxi lúc 07:00');
    const b = ScheduleNoteItem(message: 'Câu B', detail: 'Sắt lúc 19:15');
    await tester.pumpWidget(note(const [a, b]));
    expect(find.text('Câu A'), findsOneWidget);
    expect(find.text('Canxi lúc 07:00'), findsOneWidget);
    expect(find.text('Câu B'), findsNothing);
    await tester.tap(find.text('Xem thêm 1 lưu ý'));
    await tester.pumpAndSettle();
    expect(find.text('Câu B'), findsOneWidget);
    await tester.tap(find.text('Thu gọn'));
    await tester.pumpAndSettle();
    expect(find.text('Câu B'), findsNothing);
    await tester.tap(find.text('Đã hiểu'));
    expect(acknowledged, 1);

    await tester.pumpWidget(note(const [a]));
    expect(find.textContaining('Xem thêm'), findsNothing);
  });

  testWidgets('MacroShareBar giữ ngay tỷ lệ đầu và trượt mượt khi cập nhật tỷ lệ mới', (tester) async {
    Widget bar(double p, double f, double c, {bool disableAnimations = false}) => _wrap(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: SizedBox(
          width: 300,
          child: MacroShareBar(
            segments: [
              ShareSegment(fraction: p, color: Colors.green, pattern: BarPattern.solid),
              ShareSegment(fraction: f, color: Colors.orange, pattern: BarPattern.stripes),
              ShareSegment(fraction: c, color: Colors.blue, pattern: BarPattern.dots),
            ],
            semanticsLabel: 'Tỷ lệ đa lượng',
          ),
        ),
      ),
    );

    await tester.pumpWidget(bar(0.2, 0.3, 0.5));
    expect(find.byType(AnimatedNumericValues), findsOneWidget);
    expect(find.bySemanticsLabel('Tỷ lệ đa lượng'), findsOneWidget);

    await tester.pumpWidget(bar(0.4, 0.3, 0.3));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    await tester.pumpWidget(bar(0.5, 0.25, 0.25, disableAnimations: true));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('EnergyArcGauge giữ ngay số đầu, đếm số kcal khớp khi đổi và tôn trọng disableAnimations', (
    tester,
  ) async {
    Widget gaugeAt(double kcal, {bool disableAnimations = false}) => MaterialApp(
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      theme: buildWholeWellTheme(Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: EnergyArcGauge(consumedKcal: kcal, targetKcal: 2000, hideCaloriesOverride: false)),
      ),
    );

    await tester.pumpWidget(gaugeAt(500));
    expect(find.text('500'), findsOneWidget, reason: 'dựng lần đầu hiện ngay giá trị thật, không chạy từ 0');

    await tester.pumpWidget(gaugeAt(900));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('500'), findsNothing);
    expect(find.text('900'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('900'), findsOneWidget);

    await tester.pumpWidget(gaugeAt(1250, disableAnimations: true));
    await tester.pump();
    expect(find.text('1250'), findsOneWidget);
  });

  test('ARB không còn chữ "bột đường" (đổi thành Carb)', () {
    final arb = File('lib/l10n/app_vi.arb').readAsStringSync().toLowerCase();
    expect(arb.contains('bột đường'), isFalse);
    expect(File('assets/reference_pack.json').readAsStringSync().toLowerCase().contains('bột đường'), isFalse);
  });
}
