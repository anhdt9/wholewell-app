import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction;

import 'package:design_system/design_system.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:material_ui/material_ui.dart';

/// Bảng màu thử, không phải màu của app nào (package phải đứng độc lập).
DsTone _tone(int color, int text, int on, int container) => DsTone(
  color: Color(color),
  text: Color(text),
  onColor: Color(on),
  container: Color(container),
  onContainer: Color(text),
);

final testPalette = DsPalette(
  light: DsColors(
    canvas: const Color(0xFFF2F2F2),
    card: const Color(0xFFFFFFFF),
    raised: const Color(0xFFFFFFFF),
    selected: const Color(0xFFDDEEFF),
    track: const Color(0xFFEEEEEE),
    borderSubtle: const Color(0x14000000),
    fieldBorder: const Color(0xFF555555),
    textPrimary: const Color(0xFF111111),
    textSecondary: const Color(0xFF555555),
    sectionTitle: const Color(0xFF445566),
    snackBackground: const Color(0xFF222222),
    snackForeground: const Color(0xFFEEEEEE),
    snackAction: const Color(0xFF88CCFF),
    brand: _tone(0xFF1565C0, 0xFF0D47A1, 0xFFFFFFFF, 0xFFE8F0FB),
    series2: _tone(0xFF6A1B9A, 0xFF4A148C, 0xFFFFFFFF, 0xFFF3EAF8),
    series3: _tone(0xFFEF6C00, 0xFFA84300, 0xFFFFFFFF, 0xFFFDF0E6),
    series4: _tone(0xFF00838F, 0xFF005F66, 0xFFFFFFFF, 0xFFE6F3F4),
    series5: _tone(0xFFC2185B, 0xFF880E4F, 0xFFFFFFFF, 0xFFF9E8EF),
    positive: _tone(0xFF2E7D32, 0xFF1B5E20, 0xFFFFFFFF, 0xFFEAF2EA),
    warning: _tone(0xFFB26A00, 0xFF8A5200, 0xFFFFFFFF, 0xFFF8F0E6),
    danger: _tone(0xFFC62828, 0xFFB71C1C, 0xFFFFFFFF, 0xFFFAEAEA),
  ),
  dark: DsColors(
    canvas: const Color(0xFF101010),
    card: const Color(0xFF1A1A1A),
    raised: const Color(0xFF242424),
    selected: const Color(0xFF1E3A5A),
    track: const Color(0xFF2C2C2C),
    borderSubtle: const Color(0x14FFFFFF),
    fieldBorder: const Color(0xFF9A9A9A),
    textPrimary: const Color(0xFFF0F0F0),
    textSecondary: const Color(0xFF9A9A9A),
    sectionTitle: const Color(0xFF9AAABB),
    snackBackground: const Color(0xFFF0F0F0),
    snackForeground: const Color(0xFF111111),
    snackAction: const Color(0xFF0D47A1),
    brand: _tone(0xFF90CAF9, 0xFF90CAF9, 0xFF101010, 0xFF22303D),
    series2: _tone(0xFFCE93D8, 0xFFCE93D8, 0xFF101010, 0xFF332838),
    series3: _tone(0xFFFFB74D, 0xFFFFB74D, 0xFF101010, 0xFF3A3124),
    series4: _tone(0xFF80DEEA, 0xFF80DEEA, 0xFF101010, 0xFF22363A),
    series5: _tone(0xFFF48FB1, 0xFFF48FB1, 0xFF101010, 0xFF3A2830),
    positive: _tone(0xFFA5D6A7, 0xFFA5D6A7, 0xFF101010, 0xFF283528),
    warning: _tone(0xFFFFCC80, 0xFFFFCC80, 0xFF101010, 0xFF3A3324),
    danger: _tone(0xFFEF9A9A, 0xFFEF9A9A, 0xFF101010, 0xFF3A2626),
  ),
);

/// Vùng chạm tối thiểu của bộ thành phần: 32 dp (thiết kế dai-tu-giao-dien), thay 48 dp của Android.
const _tapTarget = MinimumTapTargetGuideline(
  size: Size(32, 32),
  link: 'https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html',
);

ThemeData _theme([Brightness b = Brightness.light]) => buildAppTheme(brightness: b, palette: testPalette);

Widget _sample() => const SingleChildScrollView(
  padding: EdgeInsets.all(AppSpacing.lg),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      NoticeCard(title: 'Thông tin', message: 'Một câu.'),
      NoticeCard(tone: NoticeTone.warning, title: 'Cảnh báo', message: 'Một câu.'),
      NoticeCard(tone: NoticeTone.error, title: 'Lỗi', message: 'Một câu.'),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          StatusTag('ước tính'),
          StatusTag('Sắp hết', tone: NoticeTone.warning),
        ],
      ),
      SectionHeader('Nhóm'),
      SizedBox(height: AppSpacing.md),
      TwoSegmentProgressBar(foodAmount: 40, supplementAmount: 30, targetAmount: 100),
      SizedBox(height: AppSpacing.md),
      TwoSegmentProgressBar(foodAmount: 80, supplementAmount: 60, targetAmount: 100, overLimit: true),
      EmptyState(title: 'Trống', message: 'Chưa có dữ liệu.'),
      ErrorState(message: 'Không đọc được.', actionLabel: 'Thử lại'),
    ],
  ),
);

Widget _app(Brightness b, double textScale) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: _theme(b),
  home: MediaQuery(
    data: MediaQueryData(size: const Size(360, 1200), textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: RepaintBoundary(key: const ValueKey('golden'), child: _sample()),
    ),
  ),
);

Future<void> _pumpHome(WidgetTester tester, Widget Function(BuildContext) body) => tester.pumpWidget(
  MaterialApp(
    theme: _theme(),
    home: Scaffold(body: Builder(builder: body)),
  ),
);

void _phone(WidgetTester tester, [Size size = const Size(360, 800)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // Mọi test của gói theo dõi rò rỉ: TextPainter, ChangeNotifier, controller tạo trong widget mà không hủy thì test hỏng.
  LeakTesting.enable();
  LeakTesting.settings = LeakTesting.settings.withIgnored(createdByTestHelpers: true);
  group('theme', () {
    test('emphasisStyle: độ đậm 600, giữ cỡ chữ và màu của kiểu gốc', () {
      const base = TextStyle(fontSize: 16, color: Color(0xFF112233));
      final e = emphasisStyle(base);
      expect(e.fontWeight, FontWeight.w600);
      expect(e.fontSize, 16);
      expect(e.color, const Color(0xFF112233));
      expect(emphasisStyle(null).fontSize, isNull);
    });

    test('ColorScheme dựng từ DsColors của từng chế độ, không phủ màu theo độ nổi', () {
      for (final b in Brightness.values) {
        final t = _theme(b);
        final ds = testPalette.colors(b);
        final cs = t.colorScheme;
        expect(t.brightness, b);
        expect(t.extension<DsColors>(), ds);
        expect(t.scaffoldBackgroundColor, ds.canvas);
        expect(cs.surface, ds.canvas);
        expect(cs.surfaceContainerLow, ds.card);
        expect(cs.surfaceContainerHigh, ds.raised);
        expect(cs.surfaceContainerHighest, ds.track);
        expect(cs.primary, ds.brand.text);
        expect(cs.secondaryContainer, ds.selected);
        expect(cs.onSecondaryContainer, ds.brand.text);
        expect(cs.error, ds.danger.text);
        expect(cs.errorContainer, ds.danger.container);
        expect(cs.onSurface, ds.textPrimary);
        expect(cs.onSurfaceVariant, ds.textSecondary);
        expect(cs.outline, ds.fieldBorder);
        expect(cs.outlineVariant, ds.borderSubtle);
        expect(cs.inverseSurface, ds.snackBackground);
        expect(cs.inversePrimary, ds.snackAction);
        expect(cs.surfaceTint.a, 0);
      }
    });

    test('thành phần theo token mật độ cao: vùng chạm không đệm lên 48, nút 40, ô nhập 44, thẻ bo 20', () {
      final t = _theme();
      expect(t.materialTapTargetSize, MaterialTapTargetSize.shrinkWrap);
      expect(t.appBarTheme.toolbarHeight, AppSize.appBar);
      expect(t.appBarTheme.scrolledUnderElevation, 0);
      expect((t.cardTheme.shape! as RoundedRectangleBorder).borderRadius, AppRadius.cardRadius);
      expect(t.cardTheme.elevation, 0);
      expect(t.filledButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.button);
      expect(t.outlinedButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.button);
      expect(t.textButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.textButton);
      expect(t.iconButtonTheme.style!.minimumSize!.resolve({}), const Size.square(AppSize.iconButton));
      final pad = t.inputDecorationTheme.contentPadding!.resolve(TextDirection.ltr);
      final line = t.textTheme.bodyLarge!.fontSize! * t.textTheme.bodyLarge!.height!;
      expect(pad.vertical + line, closeTo(AppSize.field, 0.01));
      expect(t.inputDecorationTheme.filled, isTrue);
      expect((t.dialogTheme.shape! as RoundedRectangleBorder).borderRadius, AppRadius.sheetRadius);
      expect(
        (t.bottomSheetTheme.shape! as RoundedRectangleBorder).borderRadius,
        const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      );
      expect((t.snackBarTheme.shape! as RoundedRectangleBorder).borderRadius, AppRadius.fieldRadius);
      expect(t.chipTheme.shape, isA<StadiumBorder>());
      expect(t.floatingActionButtonTheme.elevation, 0);
    });

    testWidgets('thang chữ: thanh 17, tiêu đề nhóm 13, tên dòng 15 đậm 500, dòng phụ 13', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('Tiêu đề')),
            body: const Column(
              children: [
                SectionHeader('Nhóm'),
                ListTile(title: Text('Tên dòng'), subtitle: Text('Dòng phụ')),
              ],
            ),
          ),
        ),
      );
      TextStyle style(String s) => tester.renderObject<RenderParagraph>(find.text(s)).text.style!;
      expect(style('Tiêu đề').fontSize, 17);
      expect(style('Nhóm').fontSize, 13);
      expect(style('Tên dòng').fontSize, 15);
      expect(style('Tên dòng').fontWeight, FontWeight.w500);
      expect(style('Dòng phụ').fontSize, 13);
      // Dòng hai hàng cao 56 (Material 3: 72).
      expect(tester.getSize(find.byType(ListTile)).height, 56);
    });

    testWidgets('tiêu đề nhóm: cỡ 13, đậm 600, màu tiêu đề nhóm; khác chữ chính và chữ phụ', (tester) async {
      for (final b in Brightness.values) {
        final theme = _theme(b);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(body: SectionHeader('Nhóm')),
          ),
        );
        await tester.pumpAndSettle();
        final style = tester.renderObject<RenderParagraph>(find.text('Nhóm')).text.style!;
        expect(style.color, testPalette.colors(b).sectionTitle, reason: '$b');
        expect(style.color, isNot(theme.colorScheme.onSurface), reason: '$b');
        expect(style.color, isNot(theme.colorScheme.onSurfaceVariant), reason: '$b');
        expect(style.fontSize, 13, reason: '$b');
        expect(style.fontWeight, FontWeight.w600, reason: '$b');
      }
    });

    testWidgets('dòng danh sách đệm hai đầu bằng nhau (16): biểu tượng đầu và mũi tên, công tắc cuối dòng', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home),
                  title: const Text('Một'),
                  trailing: const Icon(AppIcons.chevronRight),
                  onTap: () {},
                ),
                SwitchListTile(title: const Text('Hai'), value: true, onChanged: (_) {}),
              ],
            ),
          ),
        ),
      );
      final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(tester.getRect(find.byIcon(Icons.home)).left, 16);
      expect(width - tester.getRect(find.byIcon(AppIcons.chevronRight)).right, 16);
      final track = tester.getRect(find.byType(Switch));
      expect(width - track.right, lessThanOrEqualTo(16 + 2), reason: 'công tắc cũng cách mép phải 16 (vùng chạm 48)');
    });

    testWidgets('thẻ cảnh báo, lỗi: nút viền theo chữ của thẻ (chữ và viền)', (tester) async {
      for (final b in Brightness.values) {
        for (final tone in [NoticeTone.warning, NoticeTone.error]) {
          late Color fg;
          await tester.pumpWidget(
            MaterialApp(
              theme: _theme(b),
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    fg = noticeColors(context, tone).onContainer;
                    return ListView(
                      children: [
                        NoticeCard(
                          tone: tone,
                          message: 'Một câu.\nHai câu.',
                          actions: [OutlinedButton(onPressed: () {}, child: const Text('Mở'))],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.renderObject<RenderParagraph>(find.text('Mở')).text.style!.color, fg, reason: '$b $tone');
          final material = tester.widget<Material>(
            find.descendant(of: find.byType(OutlinedButton), matching: find.byType(Material)),
          );
          expect((material.shape! as OutlinedBorder).side.color, fg, reason: '$b $tone viền');
          // Nút nhỏ cao 32, cách chữ 8, cách mép phải và mép dưới của thẻ đủ đệm 12 (chủ dự án 10/12/2026).
          final card = tester.getRect(find.byType(NoticeCard));
          final button = tester.getRect(find.byType(OutlinedButton));
          expect(button.height, AppSize.smallButton, reason: '$b $tone');
          expect(button.top - tester.getRect(find.textContaining('Hai câu.')).bottom, AppSpacing.sm);
          expect(card.bottomRight - button.bottomRight, const Offset(AppSpacing.md, AppSpacing.md));
        }
      }
    });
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
    await _pumpHome(
      tester,
      (_) => const Column(
        children: [TwoSegmentProgressBar(foodAmount: 277, supplementAmount: 2000, targetAmount: 90, overLimit: true)],
      ),
    );
    expect(TwoSegmentProgressBar.markerOverhang, 3);
    expect(tester.getSize(find.byType(TwoSegmentProgressBar)).height, 8 + 2 * TwoSegmentProgressBar.markerOverhang);
    expect(tester.takeException(), isNull);
  });

  group('DailyBarChart (nutrient-history-30d)', () {
    List<DailyBar> bars() => [
      const DailyBar(primary: 5, secondary: 3, semanticsLabel: 'ngày 1'),
      const DailyBar(primary: null, semanticsLabel: 'ngày 2: không ghi'),
      const DailyBar(primary: 10, secondary: 45, flagged: true, semanticsLabel: 'ngày 3, vượt'),
      const DailyBar(primary: 0, semanticsLabel: 'ngày 4'),
    ];

    test('thang đo: theo vạch lớn nhất, nhiều nhất gấp 3; không có vạch thì theo cột cao nhất', () {
      expect(DailyBarChart.scaleMaxOf(bars(), 11, 40), 55 * 1.05);
      expect(DailyBarChart.scaleMaxOf([const DailyBar(primary: 500, semanticsLabel: '')], 11, 40), 120);
      expect(DailyBarChart.scaleMaxOf([const DailyBar(primary: 1, semanticsLabel: '')], 11, 40), 50);
      expect(DailyBarChart.scaleMaxOf(bars(), null, null), closeTo(55 * 1.1, 1e-9));
      expect(DailyBarChart.scaleMaxOf(const [], null, null), 1);
    });

    testWidgets('mỗi cột một nút cho trình đọc màn hình; chạm lệch vẫn chọn cột gần nhất', (tester) async {
      final semantics = tester.ensureSemantics();
      int? tapped;
      await _pumpHome(
        tester,
        (_) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: DailyBarChart(
              bars: bars(),
              targetValue: 11,
              limitValue: 40,
              selectedIndex: 2,
              onSelected: (i) => tapped = i,
              axisLabels: const {0: '1/12', 3: '4/12'},
              semanticsSummary: 'Biểu đồ 4 ngày',
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('ngày 2: không ghi'), findsOneWidget);
      expect(find.bySemanticsLabel('Biểu đồ 4 ngày'), findsOneWidget);
      expect(find.text('1/12'), findsOneWidget);
      final box = tester.getRect(find.byType(DailyBarChart));
      // Cột thứ 2 (chỉ số 1) chiếm 50–100 trong 200: chạm sát mép trái của nó.
      await tester.tapAt(Offset(box.left + 52, box.top + 20));
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('dựng ở sáng/tối, 30 cột trên 320 dp, chữ 200% không tràn', (tester) async {
      _phone(tester, const Size(320, 800));
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: _theme(b),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: DailyBarChart(
                  bars: [
                    for (var i = 0; i < 30; i++) DailyBar(primary: i.isEven ? null : i * 2.0, semanticsLabel: '$i'),
                  ],
                  targetValue: 20,
                  axisLabels: const {0: '11/11', 10: '21/11', 20: '1/12', 29: '10/12'},
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('FormNameText (dang-chat-hap-thu)', () {
    testWidgets('tên nổi bật đậm hơn, màu nhấn; tên thường giữ chữ nền; lượng ở cuối; trợ năng đọc nhãn riêng', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(
        tester,
        (_) => const FormNameText(
          names: [FormNameSpan('Pyridoxal 5-Phosphate', highlight: true), FormNameSpan('Pyridoxine HCl')],
          trailing: '75 mg',
          semanticsLabel: 'Pyridoxal 5-Phosphate, dạng hoạt động, Pyridoxine HCl, 75 miligam',
        ),
      );
      final p = tester.renderObject<RenderParagraph>(find.byType(RichText));
      final root = p.text as TextSpan;
      expect(root.toPlainText(), 'Pyridoxal 5-Phosphate · Pyridoxine HCl 75 mg');
      final all = <TextSpan>[];
      root.visitChildren((s) {
        if (s is TextSpan) all.add(s);
        return true;
      });
      final hi = all.firstWhere((s) => s.text == 'Pyridoxal 5-Phosphate');
      final plain = all.firstWhere((s) => s.text == 'Pyridoxine HCl');
      expect(hi.style?.fontWeight, FontWeight.w600);
      expect(hi.style?.color, testPalette.light.brand.text);
      expect(plain.style, isNull, reason: 'tên thường dùng kiểu chữ nền');
      expect(
        find.bySemanticsLabel('Pyridoxal 5-Phosphate, dạng hoạt động, Pyridoxine HCl, 75 miligam'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('màu nhấn đạt tương phản AA trên nền thẻ (sáng, tối)', (tester) async {
      double lum(Color c) {
        double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
        return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
      }

      for (final c in [testPalette.light, testPalette.dark]) {
        final a = lum(c.brand.text);
        final b = lum(c.card);
        final ratio = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5));
      }
    });

    testWidgets('tên dài cắt "…" sau maxLines dòng', (tester) async {
      _phone(tester, const Size(200, 400));
      await _pumpHome(
        tester,
        (_) => FormNameText(names: [FormNameSpan('L-5-Methyltetrahydrofolic acid, calcium salt ' * 4)], maxLines: 1),
      );
      final p = tester.renderObject<RenderParagraph>(find.byType(RichText));
      expect(p.didExceedMaxLines, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('BusyLabel', () {
    testWidgets('semanticsLabel: trình đọc màn hình đọc nhãn này cả lúc quay; chữ nhìn thấy giữ nguyên', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final busy in [false, true]) {
        await _pumpHome(
          tester,
          (_) => OutlinedButton(
            onPressed: () {},
            child: BusyLabel('Bỏ qua', busy: busy, semanticsLabel: 'Bỏ qua, Vitamin D3, 08:00'),
          ),
        );
        expect(find.text('Bỏ qua'), findsOneWidget);
        expect(find.bySemanticsLabel('Bỏ qua, Vitamin D3, 08:00'), findsOneWidget, reason: 'busy=$busy');
        expect(find.bySemanticsLabel('Bỏ qua'), findsNothing, reason: 'busy=$busy');
      }
      semantics.dispose();
    });
  });

  group('RangeProgressBar (activity-weekly)', () {
    test('thang đo tới 1,2 lần mức trên; vượt thang thì đầy, số lạ về 0', () {
      expect(RangeProgressBar.fractionOf(180, 300), closeTo(0.5, 1e-9));
      expect(RangeProgressBar.fractionOf(300, 300), closeTo(1 / 1.2, 1e-9));
      expect(RangeProgressBar.fractionOf(1000, 300), 1);
      expect(RangeProgressBar.fractionOf(-5, 300), 0);
      expect(RangeProgressBar.fractionOf(double.nan, 300), 0);
      expect(RangeProgressBar.fractionOf(10, 0), 0);
    });

    testWidgets('trình đọc màn hình đọc câu của thanh; nhãn số dưới vạch khi đủ chỗ', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(
        tester,
        (_) => const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: RangeProgressBar(
              value: 120,
              low: 150,
              high: 300,
              labels: ('0', '150', '300'),
              semanticsLabel: '120 phút, mức 150 đến 300',
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('120 phút, mức 150 đến 300'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
      // Nhãn "300" canh giữa vạch ở 300/360 của 300 dp.
      final x = tester.getCenter(find.text('300')).dx - tester.getTopLeft(find.byType(RangeProgressBar)).dx;
      expect(x, closeTo(250, 0.5));
      semantics.dispose();
    });

    // Rò rỉ (nếu có) báo ở tearDownAll nhờ LeakTesting.enable() đầu main.
    testWidgets('đo nhãn số không để lại TextPainter chưa hủy', (tester) async {
      await _pumpHome(
        tester,
        (_) => const SizedBox(
          width: 300,
          child: RangeProgressBar(value: 120, low: 150, high: 300, labels: ('0', '150', '300'), semanticsLabel: 'x'),
        ),
      );
      expect(find.text('150'), findsOneWidget);
    });

    testWidgets('chữ 200% trên thanh hẹp: không có nhãn, không tràn; sáng và tối', (tester) async {
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: _theme(b),
            home: const MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 120,
                    child: RangeProgressBar(
                      value: 999,
                      low: 150,
                      high: 300,
                      labels: ('0', '150', '300'),
                      semanticsLabel: 'x',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('150'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('widget dựng được ở sáng/tối, cỡ chữ 200% mà không tràn', (tester) async {
    _phone(tester, const Size(360, 1200));
    for (final b in Brightness.values) {
      await tester.pumpWidget(_app(b, 2));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('DelayedProgress: dưới 200 ms không hiện gì, sau đó hiện vòng quay', (tester) async {
    await _pumpHome(tester, (_) => const DelayedProgress());
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 199));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  group('bảng đáy', () {
    Future<void> open(WidgetTester tester, {required int rows, bool initiallyExpanded = false}) async {
      await _pumpHome(
        tester,
        (context) => TextButton(
          onPressed: () => showDsBottomSheet<void>(
            context: context,
            builder: (_) =>
                Column(children: [for (var i = 0; i < rows; i++) SizedBox(height: 56, child: Text('Dòng $i'))]),
            actions: (_) => FilledButton(onPressed: () {}, child: const Text('Đã hiểu')),
            initiallyExpanded: initiallyExpanded,
          ),
          child: const Text('Mở'),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
    }

    testWidgets('nội dung ngắn: bảng cao theo nội dung; chạm tay kéo thì đóng', (tester) async {
      _phone(tester);
      await open(tester, rows: 2);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThan(400));
      expect(find.byTooltip('Close'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Dismiss').last);
      await tester.pumpAndSettle();
      expect(find.text('Dòng 0'), findsNothing);
    });

    testWidgets('initiallyExpanded: mở sẵn hết màn có ✕; mặc định mở nửa màn', (tester) async {
      _phone(tester);
      await open(tester, rows: 30, initiallyExpanded: true);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, lessThan(1));
      expect(find.byTooltip('Close'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await open(tester, rows: 30);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, closeTo(400, 1));
      expect(find.byTooltip('Close'), findsNothing);
    });

    testWidgets('nội dung dài: mở nửa màn, nút chính ghim đáy; cuộn thì mở hết màn và có ✕', (tester) async {
      _phone(tester);
      await open(tester, rows: 30);
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, closeTo(400, 1));
      expect(find.text('Đã hiểu').hitTestable(), findsOneWidget);
      await tester.drag(find.text('Dòng 3'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, lessThan(1));
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.text('Đã hiểu').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Đã hiểu'), findsNothing);
    });

    testWidgets('màn thấp (xoay ngang), chữ 200%: mở hết chỗ, nút ghim bấm được, không tràn', (tester) async {
      _phone(tester, const Size(740, 360));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var pressed = 0;
      await _pumpHome(
        tester,
        (context) => TextButton(
          onPressed: () => showDsBottomSheet<void>(
            context: context,
            header: (_) => const Text('Đến giờ uống · 20:00'),
            builder: (_) =>
                Column(children: [for (var i = 0; i < 6; i++) SizedBox(height: 56, child: Text('Dòng $i'))]),
            actions: (_) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(onPressed: () => pressed++, child: const Text('Ghi')),
                TextButton(onPressed: () {}, child: const Text('Để sau')),
              ],
            ),
          ),
          child: const Text('Mở'),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Ghi'));
      expect(pressed, 1);
    });
  });

  testWidgets('danh sách thả: chọn mục; mục hay nhãn đổi từ ngoài thì ô theo đúng', (tester) async {
    _phone(tester);
    var value = 'mg';
    var longLabels = false;
    late StateSetter rebuild;
    await _pumpHome(
      tester,
      (context) => StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return DsDropdown<String>(
            label: 'Đơn vị',
            value: value,
            entries: [(value: 'mg', label: 'mg'), (value: 'ug', label: longLabels ? 'µg (lượng thực tế)' : 'µg')],
            onSelected: (v) => setState(() => value = v),
          );
        },
      ),
    );
    String shown() => tester.widget<EditableText>(find.byType(EditableText)).controller.text;
    expect(shown(), 'mg');
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('µg').last);
    await tester.pumpAndSettle();
    expect((value, shown()), ('ug', 'µg'));
    rebuild(() => longLabels = true);
    await tester.pumpAndSettle();
    expect(shown(), 'µg (lượng thực tế)');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(_tapTarget));
  });

  testWidgets('nút mở màn tìm: lọc theo chữ gõ, chọn thì đóng, mở lại ô trống', (tester) async {
    _phone(tester);
    const items = ['Vitamin C', 'Vitamin E', 'Kẽm'];
    String? picked;
    await _pumpHome(
      tester,
      (context) => SearchViewButton(
        hint: 'Tìm chất',
        clearTooltip: 'Xóa chữ',
        anchor: (context, open) => TextButton(onPressed: open, child: const Text('Thêm chất')),
        results: (context, query, close) => [
          for (final i in items)
            if (i.toLowerCase().contains(query.toLowerCase()))
              ListTile(
                title: Text(i),
                onTap: () {
                  close();
                  picked = i;
                },
              ),
        ],
      ),
    );
    await tester.tap(find.text('Thêm chất'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'vit');
    await tester.pumpAndSettle();
    expect(find.text('Kẽm'), findsNothing);
    expect(find.byTooltip('Xóa chữ'), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(_tapTarget));
    await tester.tap(find.text('Vitamin E'));
    await tester.pumpAndSettle();
    expect(picked, 'Vitamin E');
    expect(find.text('Vitamin C'), findsNothing);

    await tester.tap(find.text('Thêm chất'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm'), findsOneWidget);
    expect(find.byTooltip('Xóa chữ'), findsNothing);
  });

  testWidgets('màn tìm: ✕ xóa chữ rồi vẫn giữ bàn phím để gõ tiếp', (tester) async {
    _phone(tester);
    final controller = SearchController();
    addTearDown(controller.dispose);
    final queries = <String>[];
    await _pumpHome(
      tester,
      (context) => Column(
        children: [
          SearchViewBar(
            controller: controller,
            hint: 'Tìm món',
            clearTooltip: 'Xóa chữ',
            results: (_) => const SizedBox.shrink(),
            onQueryChanged: queries.add,
          ),
          SearchViewButton(
            hint: 'Tìm chất',
            clearTooltip: 'Xóa chữ',
            anchor: (context, open) => TextButton(onPressed: open, child: const Text('Thêm chất')),
            results: (context, query, close) => const [],
          ),
        ],
      ),
    );

    for (final opener in [find.byType(SearchBar), find.text('Thêm chất')]) {
      // Bút S Pen (và công cụ bơm sự kiện) không phải "chạm": mặc định Flutter bỏ focus khi chúng chạm ngoài ô gõ.
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus, PointerDeviceKind.unknown]) {
        await tester.tap(opener.first);
        await tester.pumpAndSettle();
        // Ô gõ của màn tìm nằm trên cùng.
        final field = find.byType(EditableText).last;
        await tester.enterText(field, 'com ga');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Xóa chữ'), kind: kind);
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(field).controller.text, '');
        expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue, reason: 'mất bàn phím: ${kind.name}');
        expect(tester.testTextInput.isVisible, isTrue);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
    }
    expect(queries.last, '');
  });

  testWidgets('thanh tìm có nút bên phải: nút riêng, bấm nút không mở màn tìm', (tester) async {
    _phone(tester);
    final handle = tester.ensureSemantics();
    final controller = SearchController();
    addTearDown(controller.dispose);
    var mic = 0;
    await _pumpHome(
      tester,
      (context) => SearchViewBar(
        controller: controller,
        hint: 'Tìm món',
        clearTooltip: 'Xóa chữ',
        results: (_) => const SizedBox.shrink(),
        onQueryChanged: (_) {},
        trailing: IconButton(tooltip: 'Nói tên món', onPressed: () => mic++, icon: const Icon(AppIcons.microphone)),
      ),
    );
    expect(
      tester.getCenter(find.byTooltip('Nói tên món')).dx,
      greaterThan(tester.getRect(find.byType(SearchBar)).right),
    );
    await tester.tap(find.byTooltip('Nói tên món'));
    await tester.pumpAndSettle();
    expect(mic, 1);
    expect(controller.isOpen, isFalse);
    expect(tester.getSemantics(find.byTooltip('Nói tên món')), isSemantics(tooltip: 'Nói tên món', isButton: true));
    await expectLater(tester, meetsGuideline(_tapTarget));
    handle.dispose();
  });

  testWidgets('ô tìm tại chỗ: gõ ngay trong ô, ✕ xóa chữ giữ bàn phím, nút micro trong ô, vùng chạm 48 dp', (
    tester,
  ) async {
    _phone(tester);
    final handle = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final queries = <String>[];
    var mic = 0;
    await _pumpHome(
      tester,
      (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: InlineSearchField(
          controller: controller,
          hint: 'Tìm món',
          clearTooltip: 'Xóa chữ',
          onChanged: queries.add,
          trailing: IconButton(tooltip: 'Nói tên món', onPressed: () => mic++, icon: const Icon(AppIcons.microphone)),
        ),
      ),
    );
    final bar = tester.getRect(find.byType(SearchBar));
    expect(bar.height, AppSize.field);
    expect(find.byTooltip('Xóa chữ'), findsNothing);
    // Micro nằm trong ô, sát mép phải; vùng chạm 48 dp.
    final micRect = tester.getRect(find.byTooltip('Nói tên món'));
    expect(micRect.right, moreOrLessEquals(bar.right));
    expect(micRect.size, const Size.square(48));
    expect(tester.getSemantics(find.byType(EditableText)), isSemantics(label: 'Tìm món', isTextField: true));

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
      await tester.tap(find.byType(SearchBar));
      await tester.enterText(find.byType(EditableText), 'com ga');
      await tester.pump();
      expect(queries.last, 'com ga');
      expect(find.byTooltip('Xóa chữ'), findsOneWidget);
      // Có chữ: ✕ đứng trước micro, ô không cao thêm.
      expect(tester.getRect(find.byTooltip('Xóa chữ')).right, lessThanOrEqualTo(micRect.left + 0.01));
      expect(tester.getRect(find.byType(SearchBar)).height, AppSize.field);
      await tester.tap(find.byTooltip('Xóa chữ'), kind: kind);
      await tester.pump();
      expect(controller.text, '');
      expect(queries.last, '');
      expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue, reason: kind.name);
      expect(find.byTooltip('Xóa chữ'), findsNothing);
    }

    await tester.tap(find.byTooltip('Nói tên món'));
    await tester.pump();
    expect(mic, 1);
    await expectLater(tester, meetsGuideline(_tapTarget));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('ô tìm tại chỗ không có nút: ô trống không chừa chỗ, gõ thì có ✕', (tester) async {
    _phone(tester);
    final controller = TextEditingController(text: 'bơi');
    addTearDown(controller.dispose);
    await _pumpHome(
      tester,
      (context) =>
          InlineSearchField(controller: controller, hint: 'Tìm hoạt động', clearTooltip: 'Xóa chữ', onChanged: (_) {}),
    );
    expect(find.byTooltip('Xóa chữ'), findsOneWidget);
    controller.clear();
    await tester.pump();
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('chọn ngày toàn màn hình: chọn trên lịch hoặc gõ rồi Lưu; ✕ trả null', (tester) async {
    _phone(tester);
    DateTime? picked;
    var returned = false;
    await _pumpHome(
      tester,
      (context) => TextButton(
        onPressed: () async {
          returned = false;
          picked = await showFullScreenDatePicker(
            context: context,
            initialDate: DateTime(2026, 12, 3),
            firstDate: DateTime(2020),
            lastDate: DateTime(2026, 12, 3),
            strings: const DatePickerStrings(
              title: 'Chọn ngày',
              confirm: 'Lưu',
              inputModeTooltip: 'Gõ ngày',
              calendarModeTooltip: 'Xem lịch',
            ),
          );
          returned = true;
        },
        child: const Text('Mở'),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(picked, DateTime(2026, 12));

    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Gõ ngày'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '13/13/2026');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(InputDatePickerFormField), findsOneWidget, reason: 'ngày sai: giữ màn, báo lỗi dưới ô');
    await tester.enterText(find.byType(TextField), '11/30/2026');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(picked, DateTime(2026, 11, 30));

    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(returned, isTrue);
    expect(picked, isNull);
  });

  testWidgets('nút nổi thu gọn khi cuộn xuống, mở lại khi cuộn lên', (tester) async {
    _phone(tester);
    final extension = FabExtension();
    addTearDown(extension.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: NotificationListener<ScrollNotification>(
            onNotification: extension.handle,
            child: ListView(children: [for (var i = 0; i < 40; i++) ListTile(title: Text('Dòng $i'))]),
          ),
          floatingActionButton: ExtendedFab(extension: extension, icon: AppIcons.add, label: 'Ghi', onPressed: () {}),
        ),
      ),
    );
    bool extended() => tester.widget<FloatingActionButton>(find.byType(FloatingActionButton)).isExtended;
    expect(extended(), isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(extended(), isFalse);
    expect(find.byTooltip('Ghi'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(extended(), isTrue);
  });

  group('thành phần dùng chung (thiết kế dai-tu-giao-dien)', () {
    Widget app(Widget body, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: _theme(b),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: SingleChildScrollView(child: body)),
        ),
      ),
    );

    Widget rows() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader.aboveCard('Nhóm'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: GroupCard(
            children: [
              ListRow(
                leading: const IconBadge(AppDuotone.profile),
                title: 'Hồ sơ',
                subtitle: 'Nam · 35 tuổi',
                trailing: const Icon(AppIcons.chevronRight),
                onTap: () {},
              ),
              ListRow(leading: const IconBadge(AppDuotone.wakeUp), title: 'Giờ trong ngày', onTap: () {}),
              const ListSubRow(title: 'Magie', value: '250 mg'),
            ],
          ),
        ),
        const SectionHeader('Trải ngang'),
        ListRow(title: 'Không đầu dòng', onTap: () {}),
      ],
    );

    testWidgets('dòng: một hàng có ô biểu tượng 48, hai hàng 56, không đầu dòng 40; dòng con 34', (tester) async {
      _phone(tester);
      await tester.pumpWidget(app(rows()));
      double h(String title) =>
          tester.getSize(find.ancestor(of: find.text(title), matching: find.byType(ListTile))).height;
      expect(h('Hồ sơ'), 56);
      expect(h('Giờ trong ngày'), 48);
      expect(h('Không đầu dòng'), 40);
      expect(tester.getSize(find.ancestor(of: find.text('Magie'), matching: find.byType(Padding)).first).height, 34);
    });

    testWidgets('thẻ nhóm: lề 16, dòng đệm 12, ô biểu tượng 32, chữ cách 12; tiêu đề nhóm lùi 12 thẳng ô biểu tượng', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(app(rows()));
      final card = tester.getRect(find.byType(GroupCard));
      expect(card.left, 16);
      final badge = tester.getRect(find.byType(IconBadge).first);
      expect(badge.size, const Size.square(AppSize.iconBadge));
      expect(badge.left - card.left, AppSpacing.md);
      expect(tester.getRect(find.text('Hồ sơ')).left - card.left, GroupCard.iconRowTextInset);
      expect(tester.getRect(find.text('Nhóm')).left, badge.left, reason: 'tiêu đề nhóm thẳng ô biểu tượng');
      expect(tester.getRect(find.text('Magie')).left - card.left, GroupCard.iconRowTextInset, reason: 'dòng con');
      // Trải ngang: đệm 16 như lề màn.
      expect(tester.getRect(find.text('Không đầu dòng')).left, AppSpacing.lg);
      expect(tester.getRect(find.text('Trải ngang')).left, AppSpacing.lg);
      // Vạch chia giữa các dòng, từ đầu chữ.
      final dividers = find.descendant(of: find.byType(GroupCard), matching: find.byType(Divider));
      expect(dividers, findsNWidgets(2));
      expect(tester.widget<Divider>(dividers.first).indent, GroupCard.iconRowTextInset);
    });

    testWidgets('dòng có thanh trượt nấc: cùng hàng với tên, kéo đổi từng nấc, thả tay mới báo xong', (tester) async {
      _phone(tester);
      final changed = <int>[];
      final ended = <int>[];
      var cancelled = 0;
      var index = 1;
      final scale = ValueNotifier(1.0);
      addTearDown(scale.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(Brightness.light),
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: scale,
              builder: (context, value, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(value)),
                child: child!,
              ),
              child: StatefulBuilder(
                builder: (context, setState) => ListView(
                  children: [
                    GroupCard(
                      children: [
                        StepSliderRow(
                          leading: const IconBadge(AppDuotone.textSize),
                          title: 'Cỡ chữ',
                          value: '$index',
                          count: 5,
                          index: index,
                          onChanged: (i) => setState(() => changed.add(index = i)),
                          onChangeEnd: ended.add,
                          onCancel: () => cancelled++,
                          labelOf: (i) => i == 4 ? '100' : '$i',
                          semanticsValue: (i) => 'nấc $i',
                        ),
                      ],
                    ),
                    const SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.semantics.byValue('nấc 1'), findsOne);
      const inset = AppSize.rowGap + 10;
      final title = find.text('Cỡ chữ');
      final rect = tester.getRect(find.byType(Slider));
      expect(rect.height, greaterThanOrEqualTo(AppSize.minTarget));
      expect(rect.center.dy, closeTo(tester.getCenter(title).dy, 1), reason: 'cùng hàng');
      expect(rect.left, closeTo(tester.getRect(title).right, 0.5));
      expect(tester.getSize(find.byType(StepSliderRow)).height, 48, reason: 'cao bằng dòng một hàng khác');
      final step = (rect.width - 2 * inset) / 4;
      final start = Offset(rect.left + inset + step, rect.center.dy);
      final gesture = await tester.startGesture(start);
      for (var i = 0; i < 3; i++) {
        await gesture.moveBy(Offset(step, 0));
        await tester.pump();
      }
      expect(changed.last, 4);
      expect(ended, isEmpty);
      expect(tester.getRect(find.byType(Slider)), rect, reason: 'giá trị dài ngắn không làm thanh đổi cỡ');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(ended, [4]);

      // Đặt tay lên thanh rồi cuộn trang: không tính là chọn.
      final scroll = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 200));
      await scroll.moveBy(const Offset(0, -30));
      await scroll.moveBy(const Offset(0, -30));
      await tester.pump();
      await scroll.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(Slider)).top, lessThan(rect.top), reason: 'trang đã cuộn');
      expect(ended, [4]);
      expect(cancelled, 1);

      // Chữ lớn, hết chỗ cạnh tên: thanh xuống hàng dưới, nút ở nấc đầu thẳng cột chữ.
      scale.value = 2.6;
      await tester.pumpAndSettle();
      final below = tester.getRect(find.byType(Slider));
      expect(below.top, greaterThanOrEqualTo(tester.getRect(title).bottom));
      expect(below.left + AppSize.rowGap, closeTo(tester.getRect(title).left, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('danh sách giữ dòng neo đứng yên khi cỡ chữ đổi, không cuộn quá đầu', (tester) async {
      _phone(tester);
      final anchor = GlobalKey();
      final scale = ValueNotifier(1.0);
      addTearDown(scale.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(Brightness.light),
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: scale,
              builder: (context, value, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(value)),
                child: child!,
              ),
              child: AnchoredListView(
                anchor: anchor,
                children: [
                  for (var i = 0; i < 30; i++) ListRow(key: i == 8 ? anchor : null, title: 'Dòng $i', subtitle: 'phụ'),
                ],
              ),
            ),
          ),
        ),
      );
      double top() => tester.getTopLeft(find.byKey(anchor)).dy;
      final before = top();
      for (final value in [2.0, 1.3, 1.0]) {
        scale.value = value;
        await tester.pump();
        expect(top(), closeTo(before, 0.5), reason: 'ngay khung hình đầu ở cỡ $value');
        await tester.pumpAndSettle();
        expect(top(), closeTo(before, 0.5));
      }
      expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels, closeTo(0, 0.5));
      scale.value = 0.85;
      await tester.pumpAndSettle();
      expect(top(), lessThan(before));
      expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nền xen kẽ: mục lẻ nền thẻ, mục chẵn nền nhạt; chữ phụ và rãnh vẫn thấy rõ; chạm được', (
      tester,
    ) async {
      _phone(tester);
      var tapped = 0;
      await tester.pumpWidget(
        app(
          GroupCard(
            children: [
              StripedRows(
                children: [
                  const SizedBox(key: ValueKey('a'), height: 40),
                  InkWell(
                    onTap: () => tapped++,
                    child: const SizedBox(height: 40, child: Text('B')),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ],
          ),
        ),
      );
      final ds = tester.element(find.byType(StripedRows)).dsColors;
      final boxes = tester.widgetList<ColoredBox>(
        find.descendant(of: find.byType(StripedRows), matching: find.byType(ColoredBox)),
      );
      expect([for (final b in boxes) b.color], [ds.card, ds.stripe, ds.card]);
      expect({ds.card, ds.stripe, ds.track, ds.selected}, hasLength(4));
      expect(boxes.first.key, const ValueKey<Key?>(ValueKey('a')));
      await tester.tap(find.text('B'));
      expect(tapped, 1);
    });

    testWidgets('nút chọn viên thuốc: cao 36, không ✓, đọc "đã chọn"; ô chỉ có biểu tượng có tên', (tester) async {
      _phone(tester);
      String? picked = 'a';
      late StateSetter rebuild;
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    PillSegmented<String>(
                      segments: const [
                        PillSegment(value: 'a', label: 'Hôm nay'),
                        PillSegment(value: 'b', label: '7 ngày'),
                      ],
                      selected: picked,
                      onChanged: (v) => setState(() => picked = v),
                    ),
                    PillSegmented<int>(
                      expand: false,
                      segments: const [
                        PillSegment(value: 0, icon: Icon(AppIcons.themeSystem), semanticLabel: 'Theo hệ thống'),
                        PillSegment(value: 1, icon: Icon(AppIcons.themeLight), semanticLabel: 'Sáng'),
                      ],
                      selected: null,
                      onChanged: (_) {},
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      expect(tester.getSize(find.byType(PillSegmented<String>)).height, AppSize.segmented);
      expect(find.byIcon(AppIcons.check), findsNothing);
      expect(tester.getSemantics(find.text('Hôm nay')), isSemantics(isSelected: true, isButton: true));
      await tester.tap(find.text('7 ngày'));
      await tester.pumpAndSettle();
      expect(picked, 'b');
      rebuild(() {});
      expect(find.bySemanticsLabel('Theo hệ thống'), findsOneWidget);
      await expectLater(tester, meetsGuideline(_tapTarget));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('ô có tên đọc riêng: trình đọc màn hình chạm được, chạy đúng một lần, đúng ô, cập nhật đã chọn '
        '(kiểm toán S24 22/12/2026, mục 8)', (tester) async {
      _phone(tester);
      int? picked = 0;
      final calls = <int>[];
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: PillSegmented<int>(
                expand: false,
                segments: const [
                  PillSegment(value: 0, icon: Icon(AppIcons.themeSystem), semanticLabel: 'Theo hệ thống'),
                  PillSegment(value: 1, icon: Icon(AppIcons.themeLight), semanticLabel: 'Sáng'),
                  PillSegment(value: 2, icon: Icon(AppIcons.themeDark), semanticLabel: 'Tối'),
                ],
                selected: picked,
                onChanged: (v) => setState(() {
                  calls.add(v);
                  picked = v;
                }),
              ),
            ),
          ),
        ),
      );
      final dark = find.semantics.byLabel('Tối');
      expect(dark.evaluate().single.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.semantics.tap(dark);
      await tester.pumpAndSettle();
      expect(calls, [2]);
      expect(tester.getSemantics(find.bySemanticsLabel('Tối')), isSemantics(isSelected: true, isButton: true));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Theo hệ thống')),
        isSemantics(isSelected: false, isButton: true),
      );
      handle.dispose();
    });

    testWidgets('thẻ lọc viên thuốc: cao 32, không ✓, chạm đổi chọn; nút nhỏ cao 32', (tester) async {
      _phone(tester);
      var on = false;
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PillChip(label: 'Sáng', selected: on, onSelected: (v) => setState(() => on = v)),
                  FilledButton.tonal(style: DsButtonStyles.small(context), onPressed: () {}, child: const Text('Ghi')),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(PillChip)).height, AppSize.smallButton);
      expect(find.byIcon(AppIcons.check), findsNothing);
      await tester.tap(find.text('Sáng'));
      await tester.pump();
      expect(on, isTrue);
      expect(tester.getSize(find.byType(FilledButton)).height, AppSize.smallButton);
    });

    testWidgets('thẻ lọc có biểu tượng: biểu tượng trước chữ, cỡ 16, cao vẫn 32, đọc nhãn thay', (tester) async {
      _phone(tester);
      var on = false;
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Align(
                alignment: Alignment.topLeft,
                child: PillChip(
                  label: 'Bố',
                  semanticLabel: 'Bố, có cảnh báo',
                  icon: const Icon(AppIcons.warning),
                  selected: on,
                  onSelected: (v) => setState(() => on = v),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(PillChip)).height, AppSize.smallButton);
      expect(tester.getSize(find.byIcon(AppIcons.warning)).width, PillChip.iconSize);
      expect(tester.getTopLeft(find.byIcon(AppIcons.warning)).dx, lessThan(tester.getTopLeft(find.text('Bố')).dx));
      expect(find.bySemanticsLabel('Bố, có cảnh báo'), findsOneWidget);
      await tester.tap(find.text('Bố'));
      await tester.pump();
      expect(on, isTrue);
    });

    testWidgets('thẻ lọc chỉ có biểu tượng (chữ rỗng): vuông 32, đọc nhãn thay, bấm được', (tester) async {
      _phone(tester);
      var taps = 0;
      await tester.pumpWidget(
        app(
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Align(
              alignment: Alignment.topLeft,
              child: PillChip(
                label: '',
                semanticLabel: 'Thêm người nhà',
                icon: const Icon(AppIcons.add),
                selected: false,
                onSelected: (_) => taps++,
              ),
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(PillChip));
      expect(size.height, AppSize.smallButton);
      expect(size.width, lessThanOrEqualTo(PillChip.iconSize + 2 * AppSpacing.md));
      expect(find.bySemanticsLabel('Thêm người nhà'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.add));
      expect(taps, 1);
    });

    testWidgets('cụm bước ngày: ‹ ngày ›, nút tắt khi không bước được, chạm ngày; không có ngày thì chỉ hai nút', (
      tester,
    ) async {
      _phone(tester);
      var prev = 0;
      var picks = 0;
      await tester.pumpWidget(
        app(
          Column(
            children: [
              SectionHeader.aboveCard(
                'Lịch sử uống',
                trailing: DayStepper(
                  previousTooltip: 'Ngày trước',
                  nextTooltip: 'Ngày sau',
                  onPrevious: () => prev++,
                  onNext: null,
                  label: 'Thứ hai 21/12',
                  onLabelTap: () => picks++,
                  compact: true,
                ),
              ),
              const SectionHeader(
                'Đóng góp',
                trailing: DayStepper(previousTooltip: 'Trước', nextTooltip: 'Sau', onPrevious: null, onNext: null),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byTooltip('Ngày trước'));
      await tester.tap(find.text('Thứ hai 21/12'));
      await tester.tap(find.byTooltip('Ngày sau'));
      expect((prev, picks), (1, 1));
      final next = tester.widget<IconButton>(
        find.ancestor(of: find.byTooltip('Ngày sau'), matching: find.byType(IconButton)),
      );
      expect(next.onPressed, isNull);
      expect(find.descendant(of: find.byType(DayStepper).last, matching: find.byType(TextButton)), findsNothing);
      expect(
        tester.getCenter(find.text('Lịch sử uống')).dy,
        moreOrLessEquals(tester.getCenter(find.text('Thứ hai 21/12')).dy, epsilon: 1),
      );
    });

    testWidgets('kiểu chữ phụ dùng chung: ghi chú 13 và chữ phụ 14, cùng màu chữ phụ', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      );
      final t = Theme.of(ctx).textTheme;
      final ds = ctx.dsColors;
      expect((ctx.noteText?.fontSize, ctx.noteText?.color), (t.bodySmall?.fontSize, ds.textSecondary));
      expect((ctx.secondaryText?.fontSize, ctx.secondaryText?.color), (t.bodyMedium?.fontSize, ds.textSecondary));
      expect(Theme.of(ctx).colorScheme.onSurfaceVariant, ds.textSecondary, reason: 'hai cách lấy màu cũ là một');
    });

    testWidgets('thẻ lọc có chấm báo: chấm đỏ sau chữ, cao 32, đọc nhãn thay', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        app(
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Align(
              alignment: Alignment.topLeft,
              child: PillChip(
                label: 'Bố',
                semanticLabel: 'Bố, lịch vượt giới hạn',
                dot: true,
                selected: true,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final dot = find.byKey(const ValueKey('pill-dot'));
      expect(tester.getSize(dot), const Size.square(PillChip.dotSize));
      expect(tester.getTopLeft(dot).dx, greaterThan(tester.getTopRight(find.text('Bố')).dx));
      expect(tester.getSize(find.byType(PillChip)).height, AppSize.smallButton);
      expect(find.bySemanticsLabel('Bố, lịch vượt giới hạn'), findsOneWidget);
    });

    testWidgets('dòng theo giờ: tên các dòng thẳng cột (kể cả giờ rỗng), giờ cùng hàng tên, chạm cả dòng là đổi, ô tắt '
        'không đổi', (tester) async {
      _phone(tester);
      var a = false;
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => GroupCard(
              dividerInset: GroupCard.textRowTextInset,
              children: [
                TimedCheckRow(
                  time: '07:00',
                  title: 'Canxi',
                  subtitle: '1 viên',
                  value: a,
                  onChanged: (v) => setState(() => a = v),
                ),
                const TimedCheckRow(
                  time: '21:00',
                  title: 'Magie',
                  subtitle: 'Chưa tới giờ',
                  value: false,
                  onChanged: null,
                ),
                TimedCheckRow(time: '', title: 'Kẽm', value: true, onChanged: (_) {}),
              ],
            ),
          ),
        ),
      );
      final x = tester.getTopLeft(find.text('Canxi')).dx;
      expect(tester.getTopLeft(find.text('Magie')).dx, x);
      expect(tester.getTopLeft(find.text('Kẽm')).dx, x);
      expect(tester.getTopLeft(find.text('07:00')).dy, tester.getTopLeft(find.text('Canxi')).dy);
      expect(tester.getTopLeft(find.text('1 viên')).dx, x);

      await tester.tap(find.text('Canxi'));
      await tester.tap(find.text('Magie'));
      await tester.pumpAndSettle();
      expect(a, isTrue);
      expect(tester.getSemantics(find.text('Canxi')), isSemantics(isChecked: true));
      await expectLater(tester, meetsGuideline(_tapTarget));
      handle.dispose();
    });

    testWidgets('dòng công tắc, ô chọn, nút radio: chạm cả dòng là đổi, đọc một nút có trạng thái', (tester) async {
      _phone(tester);
      var on = true;
      var checked = false;
      String? picked = 'a';
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => RadioGroup<String>(
              groupValue: picked,
              onChanged: (v) => setState(() => picked = v),
              child: GroupCard(
                children: [
                  SwitchRow(
                    title: 'Công tắc',
                    subtitle: 'Dòng phụ',
                    value: on,
                    onChanged: (v) => setState(() => on = v),
                  ),
                  CheckboxRow(
                    title: 'Đồng ý',
                    subtitle: checked ? null : 'Cần đánh dấu',
                    isError: !checked,
                    value: checked,
                    onChanged: (v) => setState(() => checked = v),
                  ),
                  const RadioRow(value: 'a', title: 'Mục A'),
                  const RadioRow(value: 'b', title: 'Mục B'),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSemantics(find.text('Công tắc')), isSemantics(isToggled: true, label: 'Công tắc\nDòng phụ'));
      final error = tester.renderObject<RenderParagraph>(find.text('Cần đánh dấu')).text.style!;
      expect(error.color, testPalette.light.danger.text);

      await tester.tap(find.text('Công tắc'));
      await tester.tap(find.text('Đồng ý'));
      await tester.tap(find.text('Mục B'));
      await tester.pumpAndSettle();
      expect((on, checked, picked), (false, true, 'b'));
      expect(tester.getSemantics(find.text('Công tắc')), isSemantics(isToggled: false));
      expect(tester.getSemantics(find.text('Đồng ý')), isSemantics(isChecked: true));
      await expectLater(tester, meetsGuideline(_tapTarget));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets(
      'ô chọn một có nút việc: nút riêng trong trợ năng, bấm nút không đổi chọn; chữ lớn thì nút xuống dưới',
      (tester) async {
        final handle = tester.ensureSemantics();
        var picked = 'a';
        var acted = 0;
        Widget card({double scale = 1}) => app(
          StatefulBuilder(
            builder: (context, setState) => RadioGroup<String>(
              groupValue: picked,
              onChanged: (v) => setState(() => picked = v!),
              child: GroupCard(
                children: [
                  const RadioRow(value: 'a', title: 'Mục A'),
                  RadioRow(
                    value: 'b',
                    title: 'Mục B',
                    subtitle: '45 phút',
                    action: FilledButton.tonal(onPressed: () => acted++, child: const Text('Ghi')),
                  ),
                ],
              ),
            ),
          ),
          scale: scale,
        );
        _phone(tester);
        await tester.pumpWidget(card());
        await tester.tap(find.text('Ghi'));
        await tester.pumpAndSettle();
        expect((picked, acted), ('a', 1));
        expect(
          tester.getSemantics(find.text('Mục B')),
          isSemantics(label: 'Mục B\n45 phút', isInMutuallyExclusiveGroup: true),
        );
        expect(tester.getSemantics(find.text('Ghi')), isSemantics(label: 'Ghi', isButton: true));
        // Cùng hàng với tên.
        expect(tester.getCenter(find.text('Ghi')).dx, greaterThan(tester.getCenter(find.text('Mục B')).dx));
        await tester.tap(find.text('Mục B'));
        await tester.pumpAndSettle();
        expect(picked, 'b');
        await expectLater(tester, meetsGuideline(_tapTarget));

        await tester.pumpWidget(card(scale: 2));
        expect(tester.getTopLeft(find.text('Ghi')).dy, greaterThan(tester.getBottomLeft(find.text('Mục B')).dy));
        handle.dispose();
      },
    );

    testWidgets('dòng con có dòng phụ và giá trị; chữ lớn thì giá trị xuống dưới tên; chạm được khi có onTap', (
      tester,
    ) async {
      var tapped = 0;
      Widget card() => GroupCard(
        children: [ListSubRow(title: 'Magie', subtitle: 'nhãn 250 mg', value: '250 mg', onTap: () => tapped++)],
      );
      _phone(tester);
      await tester.pumpWidget(app(card()));
      Rect r(String text) => tester.getRect(find.text(text));
      expect(r('250 mg').right, 360 - AppSpacing.md);
      expect(r('250 mg').center.dy, moreOrLessEquals(r('Magie').center.dy, epsilon: 0.5));
      expect(r('nhãn 250 mg').left, r('Magie').left);
      await tester.tap(find.text('nhãn 250 mg'));
      expect(tapped, 1);
      await tester.pumpWidget(app(card(), scale: 2));
      expect(r('250 mg').left, r('Magie').left);
      expect(r('250 mg').top, greaterThanOrEqualTo(r('Magie').bottom));
      expect(r('nhãn 250 mg').top, greaterThanOrEqualTo(r('250 mg').bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dòng gập mở có số, nhãn: số ở đuôi, chữ 200% thì xuống dưới tên', (tester) async {
      _phone(tester);
      Widget card({bool danger = false}) => GroupCard(
        children: [
          ExpandRow(
            title: 'Kẽm',
            value: '45 mg/ngày',
            danger: danger,
            tag: const StatusTag('Vượt', tone: NoticeTone.error),
            children: const [ListSubRow(title: 'Viên kẽm')],
          ),
        ],
      );
      Rect r(String text) => tester.getRect(find.text(text));
      Color? color() => tester.widget<Text>(find.text('45 mg/ngày')).style?.color;
      await tester.pumpWidget(app(card()));
      final ds = tester.element(find.byType(ExpandRow)).dsColors;
      expect(r('45 mg/ngày').right, lessThanOrEqualTo(tester.getRect(find.byIcon(AppIcons.chevronDown)).left));
      expect(r('45 mg/ngày').center.dy, closeTo(r('Kẽm').center.dy, 2));
      expect(color(), ds.textPrimary);
      await tester.pumpWidget(app(card(danger: true)));
      expect(color(), ds.danger.text);
      await tester.tap(find.text('Kẽm'));
      await tester.pumpAndSettle();
      expect(find.text('Viên kẽm'), findsOneWidget);

      await tester.pumpWidget(app(card(), scale: 2));
      expect(r('45 mg/ngày').left, r('Kẽm').left);
      expect(r('45 mg/ngày').top, greaterThanOrEqualTo(r('Kẽm').bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dòng gập mở: mũi tên thẳng cột mũi tên của dòng khác, chạm mở và gập, báo trạng thái', (tester) async {
      _phone(tester);
      final changes = <bool>[];
      await tester.pumpWidget(
        app(
          GroupCard(
            children: [
              ListRow(leading: const IconBadge(AppDuotone.edit), title: 'Sửa', trailing: const Chevron(), onTap: () {}),
              ExpandRow(
                leading: const IconBadge(AppDuotone.list),
                title: 'Thành phần',
                onExpansionChanged: changes.add,
                children: const [ListSubRow(title: 'Kẽm')],
              ),
            ],
          ),
        ),
      );
      final chevron = tester.getRect(find.byIcon(AppIcons.chevronRight));
      expect(tester.getRect(find.byIcon(AppIcons.chevronDown)).center.dx, chevron.center.dx);
      expect(tester.getRect(find.text('Thành phần')).left, tester.getRect(find.text('Sửa')).left);
      expect(find.text('Kẽm'), findsNothing);
      Color? headerFill() => ListTileTheme.of(
        tester.element(find.descendant(of: find.byType(ExpandRow), matching: find.byType(ListTile)).first),
      ).tileColor;
      final selected = tester.element(find.byType(ExpandRow)).dsColors.selected;
      final brandText = tester.element(find.byType(ExpandRow)).dsColors.brand.text;
      expect(headerFill(), isNot(selected), reason: 'đóng: không tô nền');
      expect(tester.widget<Text>(find.text('Thành phần')).style?.color, isNull);
      await tester.tap(find.text('Thành phần'));
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.chevronUp), findsOneWidget);
      expect(headerFill(), selected, reason: 'mở: dòng tên có nền chọn nhạt');
      expect(tester.widget<Text>(find.text('Thành phần')).style?.color, brandText, reason: 'mở: chữ tô màu nhấn');
      expect(tester.widget<Icon>(find.byIcon(AppIcons.chevronUp)).color, brandText);
      expect(
        ListTileTheme.of(tester.element(find.text('Kẽm'))).tileColor,
        const Color(0x00000000),
        reason: 'dòng con không tô',
      );
      expect(tester.getRect(find.text('Kẽm')).left, tester.getRect(find.text('Sửa')).left);
      await tester.tap(find.text('Thành phần'));
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      expect(find.text('Kẽm'), findsNothing);
    });

    testWidgets('đuôi dòng thẳng cột: mũi tên, nút ba chấm, công tắc, ô chọn ở đuôi, tiêu đề nhóm gập mở', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final picked = <String>[];
      var folded = false;
      await tester.pumpWidget(
        app(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader.aboveCard('Mỗi ngày', expanded: true, onTap: () => folded = true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: GroupCard(
                  children: [
                    ListRow(title: 'Mở', trailing: const Chevron(), onTap: () {}),
                    ListRow(
                      title: 'Menu',
                      trailingOverhang: AppSize.iconButtonInset,
                      trailing: RowMenuButton(
                        tooltip: 'Tùy chọn',
                        items: [
                          RowMenuItem(label: 'Đổi tên', onPressed: () => picked.add('rename')),
                          RowMenuItem(label: 'Xóa', destructive: true, onPressed: () => picked.add('delete')),
                        ],
                      ),
                    ),
                    SwitchRow(title: 'Công tắc', value: true, onChanged: (_) {}),
                    CheckboxRow(atEnd: true, title: 'Chưa biết', value: false, onChanged: (_) {}),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      final arrow = tester.getRect(find.byIcon(AppIcons.chevronRight));
      expect(tester.getRect(find.byIcon(AppIcons.chevronUp)).center.dx, arrow.center.dx);
      expect(tester.getRect(find.byIcon(AppIcons.more)).center.dx, arrow.center.dx);
      expect(tester.getRect(find.byType(Checkbox)).center.dx, arrow.center.dx);
      // Công tắc 52 sát đúng đệm cuối, như mép mũi tên.
      expect(tester.getSize(find.byType(DsSwitch)).width, 52);
      expect(tester.getRect(find.byType(DsSwitch)).right, arrow.right);

      await tester.tap(find.byTooltip('Tùy chọn'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MenuItemButton).first).height, AppSize.row);
      final delete = tester.renderObject<RenderParagraph>(find.text('Xóa')).text.style!;
      expect(delete.color, testPalette.light.danger.text);
      await tester.tap(find.text('Đổi tên'));
      await tester.pumpAndSettle();
      expect(picked, ['rename']);

      expect(tester.getSemantics(find.text('Mỗi ngày')), isSemantics(isExpanded: true));
      await tester.tap(find.text('Mỗi ngày'));
      expect(folded, isTrue);
      await expectLater(tester, meetsGuideline(_tapTarget));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('hàng nút nhỏ dưới tên dòng: cao 32, cách tên 4; chữ 200% đệm nút thu lại', (tester) async {
      Widget row(double scale) => app(
        GroupCard(
          children: [
            ListRow(
              title: 'Magie',
              subtitleWidget: RowActions(
                children: [
                  FilledButton.tonal(onPressed: () {}, child: const Text('Đã uống')),
                  OutlinedButton(onPressed: () {}, child: const Text('Bỏ qua')),
                ],
              ),
            ),
          ],
        ),
        scale: scale,
      );
      _phone(tester);
      await tester.pumpWidget(row(1));
      final filled = tester.getRect(find.byType(FilledButton));
      final outlined = tester.getRect(find.byType(OutlinedButton));
      expect((filled.height, outlined.height), (AppSize.smallButton, AppSize.smallButton));
      expect(filled.top - tester.getRect(find.text('Magie')).bottom, AppSpacing.xs);
      expect(outlined.left - filled.right, AppSpacing.sm);
      expect(tester.getRect(find.text('Đã uống')).left - filled.left, AppSpacing.md);
      await tester.pumpWidget(row(2));
      expect(tester.getRect(find.text('Đã uống')).left - tester.getRect(find.byType(FilledButton)).left, AppSpacing.sm);
    });

    testWidgets('hộp thoại: tiêu đề, thân, nút chữ; việc phá hủy đỏ; nút xuống hàng cách nhau 8', (tester) async {
      _phone(tester);
      bool? answer;
      await _pumpHome(
        tester,
        (context) => TextButton(
          onPressed: () async => answer = await showDsDialog<bool>(
            context: context,
            builder: (ctx) => DsDialog(
              title: 'Xóa sản phẩm?',
              message: 'Lần uống đã ghi vẫn giữ.',
              actions: [
                DsDialogAction('Giữ lại sản phẩm này', onPressed: () => Navigator.pop(ctx, false)),
                DsDialogAction('Xóa khỏi Kho', destructive: true, onPressed: () => Navigator.pop(ctx, true)),
              ],
            ),
          ),
          child: const Text('Mở'),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      final keep = tester.getRect(find.widgetWithText(TextButton, 'Giữ lại sản phẩm này'));
      final delete = tester.getRect(find.widgetWithText(TextButton, 'Xóa khỏi Kho'));
      expect(delete.top - keep.bottom, AppSpacing.sm);
      expect(
        tester.renderObject<RenderParagraph>(find.text('Xóa khỏi Kho')).text.style!.color,
        testPalette.light.danger.text,
      );
      await tester.tap(find.text('Xóa khỏi Kho'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    testWidgets('bảng đáy: tiêu đề, câu dẫn lề 16; mở hết màn thì ✕ cùng hàng tiêu đề, thẳng lề 16', (tester) async {
      _phone(tester);
      await _pumpHome(
        tester,
        (context) => TextButton(
          onPressed: () => showDsBottomSheet<void>(
            context: context,
            initiallyExpanded: true,
            padding: EdgeInsets.zero,
            header: (_) => const SheetTitle('Tạm dừng'),
            builder: (_) => const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [SheetMessage('Trong thời gian này không có lần uống.')],
            ),
            actions: (_) => SheetActions(
              primary: FilledButton(onPressed: () {}, child: const Text('Đồng ý')),
              secondary: TextButton(onPressed: () {}, child: const Text('Để sau')),
            ),
          ),
          child: const Text('Mở'),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      final title = tester.getRect(find.text('Tạm dừng'));
      final close = tester.getRect(find.byIcon(AppIcons.close));
      expect(title.left, AppSpacing.lg);
      expect(tester.getRect(find.text('Trong thời gian này không có lần uống.')).left, AppSpacing.lg);
      expect(close.center.dx, 360 - AppSpacing.lg - AppSize.chevron / 2, reason: 'thẳng cột mũi tên của các dòng');
      expect(close.center.dy, moreOrLessEquals(title.center.dy, epsilon: 0.5));
      final primary = tester.getRect(find.byType(FilledButton));
      expect(primary.width, 360 - 2 * AppSpacing.lg);
      expect(tester.getRect(find.widgetWithText(TextButton, 'Để sau')).top - primary.bottom, AppSpacing.sm);
    });

    testWidgets('hai nút đáy bảng: ngang nhau, chữ từ 130% thì xếp dọc, việc chính ở trên', (tester) async {
      _phone(tester);
      Rect rect(String text) => tester.getRect(
        find.ancestor(of: find.text(text), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)),
      );
      final pair = ButtonPair(
        first: OutlinedButton(onPressed: () {}, child: const Text('Nghe thử')),
        second: FilledButton(onPressed: () {}, child: const Text('Lưu')),
      );
      await _pumpHome(tester, (_) => pair);
      expect(rect('Nghe thử').width, rect('Lưu').width);
      expect(rect('Lưu').left - rect('Nghe thử').right, AppSpacing.sm);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(rect('Nghe thử').top - rect('Lưu').bottom, AppSpacing.sm);
      expect(rect('Nghe thử').width, rect('Lưu').width);
    });

    testWidgets('thẻ lưu ý chạm được: mũi tên cùng hàng tiêu đề, thân rộng hết thẻ, đọc là một nút', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      var opened = 0;
      await tester.pumpWidget(
        app(
          Align(
            alignment: Alignment.topCenter,
            child: NoticeCard(
              tone: NoticeTone.error,
              title: 'Vượt giới hạn',
              trailing: const Icon(AppIcons.chevronRight),
              onTap: () => opened++,
              children: const [SizedBox(key: ValueKey('body'), width: double.infinity, height: 10)],
            ),
          ),
        ),
      );
      final arrow = tester.getRect(find.byIcon(AppIcons.chevronRight));
      expect(arrow.center.dy, moreOrLessEquals(tester.getRect(find.text('Vượt giới hạn')).center.dy, epsilon: 1));
      expect(tester.getRect(find.byKey(const ValueKey('body'))).right, arrow.right);
      expect(tester.getSemantics(find.text('Vượt giới hạn')), isSemantics(isButton: true));
      await tester.tap(find.text('Vượt giới hạn'));
      expect(opened, 1);
      handle.dispose();
    });

    testWidgets('danh sách thả cao bằng ô nhập (44); nhận mục null khi T cho phép', (tester) async {
      _phone(tester);
      int? value = 3;
      await _pumpHome(
        tester,
        (context) => StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              const TextField(decoration: InputDecoration(labelText: 'Tên')),
              DsDropdown<int?>(
                label: 'Sao chép từ',
                value: value,
                entries: const [(value: null, label: 'Không sao chép'), (value: 3, label: 'Bộ cũ')],
                onSelected: (v) => setState(() => value = v),
              ),
            ],
          ),
        ),
      );
      final fields = find.byType(InputDecorator);
      expect(tester.getSize(fields.first).height, AppSize.field);
      expect(tester.getSize(fields.last).height, AppSize.field);
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Không sao chép').last);
      await tester.pumpAndSettle();
      expect(value, isNull);
    });

    testWidgets('thẻ nhóm dựng dần: các dòng liền nhau thành một thẻ như GroupCard, chỉ dựng dòng đang hiện', (
      tester,
    ) async {
      _phone(tester);
      final built = <int>{};
      final rows = [
        for (var i = 0; i < 60; i++)
          Builder(
            key: ValueKey(i),
            builder: (context) {
              built.add(i);
              return ListRow(leading: const IconBadge(AppDuotone.run), title: 'Dòng $i', onTap: () {});
            },
          ),
      ];
      Widget list(List<Widget> rows) => SizedBox(
        height: 600,
        child: ListView(padding: EdgeInsets.zero, children: GroupCardSlice.of(rows)),
      );
      await tester.pumpWidget(app(list(rows)));
      expect(built.length, lessThan(60), reason: 'dòng ngoài màn chưa dựng');
      Rect slice(int i) =>
          tester.getRect(find.ancestor(of: find.text('Dòng $i'), matching: find.byType(GroupCardSlice)));
      Material material(int i) =>
          tester.widget<Material>(find.ancestor(of: find.text('Dòng $i'), matching: find.byType(Material)).first);
      // Cùng số đo với thẻ nhóm thường: lề 16, dòng đệm 12 và cao 48, vạch chia 1 từ đầu chữ.
      expect(tester.getRect(find.byType(IconBadge).first).left, AppSpacing.lg + AppSpacing.md);
      expect(slice(0).height, 48);
      expect(slice(1).top, slice(0).bottom, reason: 'các dòng liền nhau');
      expect(slice(1).height, 49);
      expect(tester.widget<Divider>(find.byType(Divider).first).indent, GroupCard.iconRowTextInset);
      const round = Radius.circular(AppRadius.card);
      expect(material(0).borderRadius, const BorderRadius.vertical(top: round), reason: 'chỉ bo góc trên ở dòng đầu');
      expect(material(1).borderRadius, BorderRadius.zero);
      await tester.scrollUntilVisible(
        find.text('Dòng 59'),
        500,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)),
      );
      expect(material(59).borderRadius, const BorderRadius.vertical(bottom: round));

      // Một dòng: bo cả bốn góc, viền đủ.
      await tester.pumpWidget(app(list([rows.first])));
      expect(material(0).borderRadius, const BorderRadius.all(round));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tên đối tượng đầu thân và nhãn sau tên dòng; nhãn hết chỗ thì xuống dưới tên', (tester) async {
      Widget body(double width) => SizedBox(
        width: width,
        child: const Column(
          children: [
            ObjectHeader('Phở bò', tags: [StatusTag('ước tính')], subtitle: 'Beef noodle soup'),
            ListRow(title: 'Sữa chua', tags: [StatusTag('tự nhập')]),
          ],
        ),
      );
      _phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(Align(alignment: Alignment.topLeft, child: body(360))));
      Rect r(String text) => tester.getRect(find.text(text));
      expect(r('Phở bò').left, AppSpacing.lg);
      expect(r('Beef noodle soup').left, AppSpacing.lg);
      expect(tester.getSemantics(find.text('Phở bò')), isSemantics(isHeader: true));
      for (final (name, tag) in [('Phở bò', 'ước tính'), ('Sữa chua', 'tự nhập')]) {
        expect(r(tag).left, greaterThan(r(name).right), reason: '$tag sau $name');
        expect(r(tag).center.dy, moreOrLessEquals(r(name).center.dy, epsilon: 1), reason: name);
      }
      await tester.pumpWidget(app(Align(alignment: Alignment.topLeft, child: body(180))));
      expect(r('tự nhập').top, greaterThanOrEqualTo(r('Sữa chua').bottom - 1));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('đầu thẻ có nút biểu tượng: thẳng cột mũi tên của các dòng; thẻ lọc đọc nhãn riêng', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          Column(
            children: [
              AppCard(
                title: 'Vitamin A',
                trailingOverhang: AppSize.iconButtonInset,
                trailing: IconButton(tooltip: 'Xóa dòng', icon: const Icon(AppIcons.close), onPressed: () {}),
                child: const SizedBox(key: ValueKey('body'), width: double.infinity, height: 20),
              ),
              PillChip(label: '50', semanticLabel: '50 ml', selected: false, onSelected: (_) {}),
            ],
          ),
        ),
      );
      final card = tester.getRect(find.byType(AppCard));
      final body = tester.getRect(find.byKey(const ValueKey('body')));
      expect(tester.getRect(find.byIcon(AppIcons.close)).center.dx, body.right - AppSize.chevron / 2);
      expect((body.left - card.left, card.right - body.right, card.bottom - body.bottom), (12.0, 12.0, 12.0));
      expect(tester.getRect(find.text('Vitamin A')).left, body.left);
      expect(find.bySemanticsLabel('50 ml'), findsOneWidget);
      await expectLater(tester, meetsGuideline(_tapTarget));
      handle.dispose();
    });

    testWidgets('dòng nút chọn: đủ chỗ thì cạnh tên, cao 52; chật thì xuống dưới hết bề ngang, dòng phụ ghi giá trị', (
      tester,
    ) async {
      Widget row() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: GroupCard(
          children: [
            PickerRow<bool>(
              title: 'Đơn vị',
              segments: const [
                PillSegment(value: false, label: 'µg'),
                PillSegment(value: true, label: 'IU'),
              ],
              selected: true,
              onChanged: (_) {},
              selectedLabel: 'IU đang chọn',
            ),
          ],
        ),
      );
      _phone(tester);
      await tester.pumpWidget(app(row()));
      final beside = tester.getRect(find.byType(PillSegmented<bool>));
      expect(tester.getSize(find.byType(ListTile)).height, 52);
      expect(beside.right, 360 - 16 - 12);
      expect(find.text('IU đang chọn'), findsNothing);

      _phone(tester, const Size(200, 800));
      await tester.pumpWidget(app(row(), scale: 2));
      final below = tester.getRect(find.byType(PillSegmented<bool>));
      expect(below.top, greaterThanOrEqualTo(tester.getRect(find.text('Đơn vị')).bottom));
      expect(below.width, 200 - 2 * 16 - 2 * 12);
      expect(find.text('IU đang chọn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('thẻ nội dung đệm 12; ô biểu tượng 32 và 48; thẻ lưu ý nguy hiểm có viền đỏ', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  AppCard(
                    icon: IconBadge(AppDuotone.water, tone: context.dsColors.series4),
                    title: 'Nước uống',
                    child: const Text('830 ml'),
                  ),
                  const IconBadge(AppDuotone.empty, large: true),
                  const NoticeCard(tone: NoticeTone.error, title: 'Vượt', message: 'Một câu.'),
                ],
              ),
            ),
          ),
        ),
      );
      final card = tester.getRect(find.byType(AppCard));
      expect(tester.getRect(find.byType(IconBadge).first).topLeft - card.topLeft, const Offset(12, 12));
      expect(tester.getSize(find.byType(IconBadge).last), const Size.square(AppSize.iconBadgeLarge));
      final notice = tester.widget<Card>(find.descendant(of: find.byType(NoticeCard), matching: find.byType(Card)));
      final side = (notice.shape! as RoundedRectangleBorder).side;
      expect(side.color, _theme().colorScheme.error.withValues(alpha: 0.3));
    });

    testWidgets('thanh trên: nền không đổi; cuộn dọc dưới thanh thì có vạch 1 px ở đáy, cuộn ngang thì không', (
      tester,
    ) async {
      Future<void> pump(PreferredSizeWidget bar) => tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            appBar: bar,
            body: ListView(
              children: [
                SizedBox(
                  height: 60,
                  child: ListView(
                    key: const ValueKey('chips'),
                    scrollDirection: Axis.horizontal,
                    children: const [SizedBox(width: 2000)],
                  ),
                ),
                const SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      );
      _phone(tester);
      await pump(
        DsAppBar(
          title: const Text('Hộp'),
          actions: [IconButton(tooltip: 'Sắp xếp', icon: const Icon(AppIcons.sort), onPressed: () {})],
        ),
      );
      AppBar bar() => tester.widget<AppBar>(find.byType(AppBar));
      Color? background() => tester
          .widget<Material>(find.descendant(of: find.byType(AppBar), matching: find.byType(Material)).first)
          .color;
      expect(tester.getSize(find.byType(AppBar)).height, 52);
      expect(bar().shape, isNull);
      expect(background(), testPalette.light.canvas);
      // Nút ở thanh trên: ô 36, biểu tượng 22 thẳng lề 16.
      expect(tester.getSize(find.byType(IconButton)), const Size.square(AppSize.iconButton));
      expect(tester.getRect(find.byIcon(AppIcons.sort)).size, const Size.square(AppSize.barIcon));
      expect(tester.getRect(find.byIcon(AppIcons.sort)).right, 360 - 16);

      await tester.drag(find.byKey(const ValueKey('chips')), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(bar().shape, isNull, reason: 'cuộn ngang');
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect((bar().shape! as Border).bottom.color, testPalette.light.borderSubtle);
      expect(background(), testPalette.light.canvas);
      await tester.drag(find.byType(ListView).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(bar().shape, isNull, reason: 'về đầu trang');

      await pump(const DsAppBar.tab(title: Text('Tôi')));
      expect(tester.getSize(find.byType(AppBar)).height, 56);
      final title = tester.renderObject<RenderParagraph>(find.text('Tôi')).text.style!;
      expect((title.fontSize, title.fontWeight), (22, FontWeight.w700));
    });

    testWidgets(
      'biểu tượng hai tông: lớp nền 20% dưới lớp nét cùng màu; mũi tên đuôi dòng 16 chữ phụ; nút 36 hình 20',
      (tester) async {
        _phone(tester);
        await tester.pumpWidget(
          app(
            Builder(
              builder: (context) => Column(
                children: [
                  IconBadge(AppDuotone.water, tone: context.dsColors.series4),
                  const IconBadge(AppDuotone.empty, large: true),
                  const Chevron(),
                  const Chevron.expand(expanded: true),
                  const Chevron.expand(expanded: false),
                  IconButton(tooltip: 'Sửa', icon: const Icon(AppIcons.edit), onPressed: () {}),
                  const DelayedProgress(delay: Duration.zero),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));
        Icon layer(IconData data) => tester.widget<Icon>(find.byIcon(data));
        final water = testPalette.light.series4.text;
        expect(layer(AppDuotone.water.primary).color, water.withValues(alpha: DuotoneIcon.fillOpacity));
        expect(layer(AppDuotone.water.secondary).color, water);
        expect(tester.getSize(find.byIcon(AppDuotone.water.secondary)), const Size.square(18));
        expect(tester.getSize(find.byIcon(AppDuotone.empty.secondary)), const Size.square(24));
        for (final icon in [AppIcons.chevronRight, AppIcons.chevronUp, AppIcons.chevronDown]) {
          expect(tester.getSize(find.byIcon(icon)), const Size.square(AppSize.chevron));
          expect(layer(icon).color, testPalette.light.textSecondary);
        }
        expect(tester.getSize(find.byType(IconButton)), const Size.square(AppSize.iconButton));
        expect(tester.getSize(find.byIcon(AppIcons.edit)), const Size.square(AppSize.icon));
        expect(tester.getSize(find.byType(CircularProgressIndicator)), const Size.square(AppSize.spinner));
        // Hết vòng quay trước khi gỡ cây.
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('thẻ nhóm theo mức: nền, viền, vạch chia theo màu mức; vạch chia trong thẻ nội dung cách hai phần 12', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GroupCard(
                  tone: context.dsColors.danger,
                  dividerInset: GroupCard.textRowTextInset,
                  children: const [
                    ListRow(title: 'Kẽm'),
                    ListRow(title: 'Magie'),
                  ],
                ),
                const AppCard(
                  child: Column(
                    children: [
                      SizedBox(key: ValueKey('above'), height: 20),
                      CardDivider(),
                      SizedBox(key: ValueKey('below'), height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final danger = testPalette.light.danger;
      final line = danger.color.withValues(alpha: 0.3);
      final card = tester.widget<Material>(
        find.descendant(of: find.byType(GroupCard), matching: find.byType(Material)).first,
      );
      expect(card.color, danger.container);
      expect((card.shape! as RoundedRectangleBorder).side.color, line);
      final divider = tester.widget<Divider>(
        find.descendant(of: find.byType(GroupCard), matching: find.byType(Divider)),
      );
      expect((divider.color, divider.indent), (line, GroupCard.textRowTextInset));
      final above = tester.getRect(find.byKey(const ValueKey('above')));
      final below = tester.getRect(find.byKey(const ValueKey('below')));
      expect(below.top - above.bottom, 12 + 1 + 12);
    });

    testWidgets('số lớn kèm đơn vị; giữ chỗ cho số dài nhất thì phần bên cạnh đứng yên', (tester) async {
      _phone(tester);
      Widget body(String value) => Builder(
        builder: (context) {
          final longest = BigNumber.sizeOf(context, '8.888', unit: 'ml');
          return Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: longest.width, minHeight: longest.height),
                child: BigNumber(value, unit: 'ml'),
              ),
              const SizedBox(key: ValueKey('next'), width: 10, height: 10),
            ],
          );
        },
      );
      await tester.pumpWidget(app(body('50')));
      final number = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byType(BigNumber), matching: find.byType(RichText)),
      );
      final spans = <TextStyle>[];
      number.text.visitChildren((span) {
        if (span.style case final s?) spans.add(s);
        return true;
      });
      final t = _theme().textTheme;
      expect((spans.first.fontSize, spans.first.fontWeight), (t.displaySmall!.fontSize, FontWeight.w700));
      expect((spans.last.fontSize, spans.last.color), (t.bodyMedium!.fontSize, testPalette.light.textSecondary));
      final at = tester.getTopLeft(find.byKey(const ValueKey('next')));
      await tester.pumpWidget(app(body('1.250')));
      expect(tester.getTopLeft(find.byKey(const ValueKey('next'))), at);
      expect(tester.getSize(find.byType(BigNumber)).height, t.displaySmall!.fontSize! * t.displaySmall!.height!);
    });

    testWidgets('câu dưới tiêu đề nhóm thẳng chữ tiêu đề; chú giải cách 16, hết chỗ thì xuống hàng', (tester) async {
      _phone(tester, const Size(220, 800));
      Widget body(double width) => Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader.aboveCard('Nhóm'),
              const SectionNote('Chưa có gì.'),
              const Legend(
                items: [
                  LegendItem(color: Colors.green, text: 'Ăn'),
                  LegendItem(color: Colors.red, text: 'Uống', mark: LegendMark.dash),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(app(body(220)));
      Rect r(String text) => tester.getRect(find.text(text));
      Rect mark(int i) =>
          tester.getRect(find.descendant(of: find.byType(LegendItem).at(i), matching: find.byType(Container)).first);
      expect(r('Chưa có gì.').left, r('Nhóm').left);
      expect(mark(0).size, const Size(8, 8));
      expect(mark(1).size, const Size(14, 2));
      expect(r('Ăn').left - mark(0).right, 8);
      expect(mark(1).left - r('Ăn').right, 16);
      expect(r('Uống').center.dy, moreOrLessEquals(r('Ăn').center.dy, epsilon: 1));
      await tester.pumpWidget(app(body(90)));
      expect(r('Uống').top, greaterThanOrEqualTo(r('Ăn').bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('nút chọn theo chữ: chừa chỗ cho nhãn dài nhất nên đổi nhãn, đổi ô chọn không đổi bề rộng', (
      tester,
    ) async {
      _phone(tester);
      Widget picker(String label, {required bool selected}) => Align(
        alignment: Alignment.topLeft,
        child: PillSegmented<bool>(
          expand: false,
          segments: [
            PillSegment(value: false, label: label, reserve: const ['Hôm nay', 'Hôm qua']),
            const PillSegment(value: true, label: '7 ngày'),
          ],
          selected: selected,
          onChanged: (_) {},
        ),
      );
      await tester.pumpWidget(app(picker('Hôm nay', selected: false)));
      final width = tester.getSize(find.byType(PillSegmented<bool>)).width;
      expect(width, lessThan(360));
      for (final (label, selected) in [('Hôm qua', false), ('8/12', false), ('8/12', true)]) {
        await tester.pumpWidget(app(picker(label, selected: selected)));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(PillSegmented<bool>)).width, width, reason: '$label $selected');
      }
    });

    for (final b in Brightness.values) {
      for (final (width, scale) in [(320.0, 1.0), (360.0, 2.0)]) {
        testWidgets('$b, ${width.round()} dp, chữ ${(scale * 100).round()}%: không tràn, đạt trợ năng', (tester) async {
          _phone(tester, Size(width, 1600));
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            app(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  rows(),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: PillSegmented<bool>(
                      segments: const [
                        PillSegment(value: true, label: 'Có'),
                        PillSegment(value: false, label: 'Không'),
                      ],
                      selected: true,
                      onChanged: (_) {},
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final l in ['Sáng', 'Trưa', 'Tối', 'Phụ'])
                        PillChip(label: l, selected: l == 'Sáng', onSelected: (_) {}),
                    ],
                  ),
                ],
              ),
              b: b,
              scale: scale,
            ),
          );
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(_tapTarget));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });

  group('DayStatusGrid (dose-adherence)', () {
    const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    testWidgets('mỗi ô một nhãn trình đọc; chỉ ô có chạm là nút; ô trống không có nhãn', (tester) async {
      final handle = tester.ensureSemantics();
      final tapped = <int>[];
      await _pumpHome(
        tester,
        (_) => DayStatusGrid(
          columnLabels: labels,
          cells: [
            null,
            null,
            const DayStatusCell(kind: DayStatusKind.done, semanticsLabel: 'T4 2/12: đã uống'),
            const DayStatusCell(kind: DayStatusKind.skipped, semanticsLabel: 'T5 3/12: bỏ qua'),
            DayStatusCell(
              kind: DayStatusKind.open,
              semanticsLabel: 'T6 4/12: chưa đánh dấu, chạm để đánh dấu',
              onTap: () => tapped.add(4),
            ),
            const DayStatusCell(kind: DayStatusKind.notDue, semanticsLabel: 'T7 5/12: không đến hạn'),
            null,
          ],
        ),
      );
      expect(find.bySemanticsLabel('T4 2/12: đã uống'), findsOneWidget);
      expect(find.bySemanticsLabel('T7 5/12: không đến hạn'), findsOneWidget);
      final open = tester.getSemantics(find.bySemanticsLabel(RegExp('T6 4/12')));
      expect(open.flagsCollection.isButton, isTrue);
      expect(tester.getSemantics(find.bySemanticsLabel('T5 3/12: bỏ qua')).flagsCollection.isButton, isFalse);
      await tester.tap(find.bySemanticsLabel(RegExp('T6 4/12')));
      expect(tapped, [4]);
      await expectLater(tester, meetsGuideline(_tapTarget));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    for (final b in Brightness.values) {
      testWidgets('lưới 30 ngày và chú giải dựng được ở 320 dp, chữ 200%, ${b.name}', (tester) async {
        _phone(tester, const Size(320, 800));
        await tester.pumpWidget(
          MaterialApp(
            theme: _theme(b),
            home: MediaQuery(
              data: const MediaQueryData(size: Size(320, 800), textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: Column(
                  children: [
                    DayStatusGrid(
                      columnLabels: labels,
                      cells: [
                        for (var i = 0; i < 35; i++)
                          i < 2 || i > 31
                              ? null
                              : DayStatusCell(kind: DayStatusKind.values[i % 4], semanticsLabel: 'Ngày $i'),
                      ],
                    ),
                    const DayStatusLegend(labels: ['Đã uống', 'Bỏ qua', 'Chưa đánh dấu', 'Không đến hạn']),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(DayStatusMark), findsNWidgets(30 + 4));
      });
    }
  });

  group('ContentWidthLimit (wide-screen)', () {
    Future<MediaQueryData> pumpAt(WidgetTester tester, Size size, {EdgeInsets padding = EdgeInsets.zero}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(left: padding.left, top: padding.top, right: padding.right);
      addTearDown(tester.view.reset);
      late MediaQueryData inner;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ContentWidthLimit(child: child!),
          home: Builder(
            builder: (context) {
              inner = MediaQuery.of(context);
              return const Scaffold(body: SizedBox.expand(key: Key('body')));
            },
          ),
        ),
      );
      return inner;
    }

    testWidgets('điện thoại (≤ 600 dp): không đổi gì', (tester) async {
      final mq = await pumpAt(tester, const Size(412, 900));
      expect(mq.size, const Size(412, 900));
      expect(tester.getSize(find.byKey(const Key('body'))).width, 412);
    });

    testWidgets('máy tính bảng xoay ngang: app nằm giữa, rộng 600 dp; MediaQuery báo đúng bề ngang', (tester) async {
      final mq = await pumpAt(tester, const Size(1280, 800));
      expect(mq.size, const Size(600, 800));
      expect(tester.getRect(find.byKey(const Key('body'))), const Rect.fromLTWH(340, 0, 600, 800));
    });

    testWidgets('tính theo bề ngang thật đang có, không theo MediaQuery: chỗ hẹp thì không đổi', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 412,
              height: 800,
              child: ContentWidthLimit(child: SizedBox.expand(key: Key('body'))),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('body'))).width, 412);
    });

    testWidgets('điện thoại xoay ngang có tai thỏ: lề trái chỉ giữ phần còn đè lên vùng giữa', (tester) async {
      final mq = await pumpAt(tester, const Size(900, 400), padding: const EdgeInsets.only(left: 200, top: 24));
      expect(mq.size.width, 600);
      expect(mq.padding.left, 50, reason: 'lề hai bên 150 dp, tai thỏ 200 dp còn đè 50 dp');
      expect(mq.padding.right, 0);
      expect(mq.padding.top, 24);
    });
  });

  group('Nâng cấp sắc thái sinh động (giao-dien-sinh-dong)', () {
    testWidgets('AnimatedNumericValues giữ ngay giá trị đầu, trượt mượt khi đổi, tôn trọng disableAnimations', (
      tester,
    ) async {
      List<double>? latest;
      Widget buildAt(double a, double b, {bool disableAnimations = false}) => MaterialApp(
        theme: _theme(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Scaffold(
            body: AnimatedNumericValues(
              values: [a, b],
              builder: (_, v) {
                latest = v;
                return SizedBox(width: v[0] + v[1]);
              },
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildAt(10, 20));
      expect(latest, [10, 20], reason: 'lần dựng đầu không chạy từ 0');

      await tester.pumpWidget(buildAt(50, 100));
      await tester.pump(const Duration(milliseconds: 120));
      expect(latest![0], inExclusiveRange(10, 50));
      expect(latest![1], inExclusiveRange(20, 100));

      await tester.pumpAndSettle();
      expect(latest, [50, 100]);

      await tester.pumpWidget(buildAt(80, 140, disableAnimations: true));
      await tester.pump();
      expect(latest, [80, 140], reason: 'tắt hiệu ứng động thì nhảy tức thì');
    });

    testWidgets('TwoSegmentProgressBar và RangeProgressBar dựng ổn định và cập nhật mượt', (tester) async {
      Widget bars(double food, double act) => MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: Column(
            children: [
              TwoSegmentProgressBar(foodAmount: food, supplementAmount: 20, targetAmount: 100),
              RangeProgressBar(value: act, low: 150, high: 300, semanticsLabel: 'Vận động'),
            ],
          ),
        ),
      );

      await tester.pumpWidget(bars(30, 120));
      await tester.pumpWidget(bars(70, 240));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(TwoSegmentProgressBar), findsOneWidget);
      expect(find.byType(RangeProgressBar), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('AmbientTopGlow và AmbientScaffold ẩn/hiện vầng theo glowVisible và opacityListenable', (tester) async {
      final opacity = ValueNotifier<double>(1);
      addTearDown(opacity.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: AmbientScaffold(
            glowOpacityListenable: opacity,
            appBar: const DsAppBar.tab(title: Text('Hôm nay'), transparentWhenAtTop: true),
            body: ListView(children: const [SizedBox(height: 1200)]),
          ),
        ),
      );
      AppBar bar() => tester.widget<AppBar>(find.byType(AppBar));
      Color? barBg() => bar().backgroundColor;
      expect(barBg(), Colors.transparent);
      expect(
        find.descendant(
          of: find.byType(AmbientTopGlow),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
          ),
        ),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(barBg(), isNull, reason: 'cuộn xuống thì AppBar quay về nền đặc kèm viền');
      expect((bar().shape! as Border).bottom.color, testPalette.light.borderSubtle);

      opacity.value = 0;
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(AmbientTopGlow),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
          ),
        ),
        findsNothing,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const AmbientScaffold(
            glowVisible: false,
            appBar: DsAppBar.tab(title: Text('Tôi')),
            body: SizedBox.expand(),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AmbientTopGlow),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('EmptyState dựng cụm minh họa vector ẩn với Semantics và giữ đủ thành phần', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: EmptyState(title: 'Chưa có dữ liệu', message: 'Hãy thêm mục đầu tiên.'),
          ),
        ),
      );
      expect(find.byType(IconBadge), findsOneWidget);
      expect(find.descendant(of: find.byType(EmptyState), matching: find.byType(CustomPaint)), findsOneWidget);
      expect(find.text('Chưa có dữ liệu'), findsOneWidget);
      expect(find.text('Hãy thêm mục đầu tiên.'), findsOneWidget);
    });

    testWidgets('DsAppBar thường hỗ trợ transparentWhenAtTop khi ở đỉnh trang', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const AmbientScaffold(
            appBar: DsAppBar(title: Text('Chào mừng'), transparentWhenAtTop: true),
            body: SizedBox.expand(),
          ),
        ),
      );
      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
    });

    testWidgets('AmbientScaffold với fadeOnScroll tự mờ vầng sáng khi cuộn xuống', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: AmbientScaffold(
            fadeOnScroll: true,
            glowColor: testPalette.light.series2.color,
            glowOpacity: 0.8,
            appBar: const DsAppBar(title: Text('Bổ sung'), transparentWhenAtTop: true),
            body: ListView(children: const [SizedBox(height: 1200)]),
          ),
        ),
      );
      Finder glowBox() => find.descendant(
        of: find.byType(AmbientTopGlow),
        matching: find.byWidgetPredicate(
          (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
        ),
      );
      expect(glowBox(), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(glowBox(), findsNothing);
    });

    testWidgets(
      'vầng phủ cả màn (glowFill): cao bằng màn, đậm theo glowIntensity, đáy vẫn có sắc, cuộn không mờ; thanh '
      'trên khi cuộn có nền topTint',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final color = testPalette.light.brand.color;
        late BuildContext ctx;
        await tester.pumpWidget(
          MaterialApp(
            theme: _theme(),
            home: Builder(
              builder: (context) {
                ctx = context;
                return AmbientScaffold(
                  glowColor: color,
                  glowFill: true,
                  glowIntensity: 2,
                  appBar: DsAppBar(
                    title: const Text('Hôm nay'),
                    transparentWhenAtTop: true,
                    scrolledColor: AmbientTopGlow.topTint(context, color, intensity: 2),
                  ),
                  body: ListView(children: const [SizedBox(height: 2000)]),
                );
              },
            ),
          ),
        );
        final glow = find.descendant(
          of: find.byType(AmbientTopGlow),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
          ),
        );
        expect(tester.getSize(glow).height, 800);
        final gradient = (tester.widget<DecoratedBox>(glow).decoration as BoxDecoration).gradient! as RadialGradient;
        // Gấp đôi (0,14 × 2), chặn ở mức chữ tiêu đề nhóm và chữ phụ còn đạt 4,5:1.
        final peak = gradient.colors.first.a;
        expect(peak, greaterThan(0.14));
        expect(peak, lessThanOrEqualTo(0.28 + 1e-6));
        expect(peak, moreOrLessEquals(AmbientTopGlow.maxAlpha(ctx, color).clamp(0, 0.28), epsilon: 0.005));
        expect(gradient.colors.last.a, greaterThan(0), reason: 'đáy màn vẫn có sắc');

        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(glow, findsOneWidget, reason: 'cuộn không làm mờ vầng');
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          AmbientTopGlow.topTint(ctx, color, intensity: 2),
        );
      },
    );

    testWidgets('Chevron.expand xoay mượt khi đổi trạng thái và kết thúc đúng icon', (tester) async {
      Widget buildChevron(bool expanded, {bool disable = false}) => MaterialApp(
        theme: _theme(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disable),
          child: Scaffold(body: Chevron.expand(expanded: expanded)),
        ),
      );

      Finder chevronTransform() => find.descendant(of: find.byType(Chevron), matching: find.byType(Transform));

      await tester.pumpWidget(buildChevron(false));
      expect(find.byIcon(AppIcons.chevronDown), findsOneWidget);
      expect(chevronTransform(), findsNothing);

      await tester.pumpWidget(buildChevron(true));
      await tester.pump(const Duration(milliseconds: 80));
      expect(chevronTransform(), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.chevronUp), findsOneWidget);
      expect(chevronTransform(), findsNothing);

      await tester.pumpWidget(buildChevron(false, disable: true));
      await tester.pump();
      expect(find.byIcon(AppIcons.chevronDown), findsOneWidget);
      expect(chevronTransform(), findsNothing);
    });

    testWidgets('AnimatedExpand mở đóng mượt và tôn trọng disableAnimations', (tester) async {
      Widget buildExpand(bool expanded, {bool disable = false}) => MaterialApp(
        theme: _theme(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disable),
          child: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedExpand(
                  expanded: expanded,
                  child: const SizedBox(height: 80, child: Text('Nội dung con')),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildExpand(false));
      expect(find.text('Nội dung con'), findsNothing);
      expect(tester.getSize(find.byType(AnimatedExpand)).height, 0);

      await tester.pumpWidget(buildExpand(true));
      expect(find.text('Nội dung con'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 80));
      final midHeight = tester.getSize(find.byType(AnimatedExpand)).height;
      expect(midHeight, greaterThan(0));
      expect(midHeight, lessThan(80));

      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AnimatedExpand)).height, 80);

      await tester.pumpWidget(buildExpand(false));
      await tester.pump(const Duration(milliseconds: 80));
      final closingHeight = tester.getSize(find.byType(AnimatedExpand)).height;
      expect(closingHeight, greaterThan(0));
      expect(closingHeight, lessThan(80));
      await tester.pumpAndSettle();
      expect(find.text('Nội dung con'), findsNothing);

      await tester.pumpWidget(buildExpand(true));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AnimatedExpand)).height, 80);

      await tester.pumpWidget(buildExpand(false, disable: true));
      await tester.pump();
      expect(find.text('Nội dung con'), findsNothing);
      expect(tester.getSize(find.byType(AnimatedExpand)).height, 0);
    });

    testWidgets('SearchResultRow giữ chiều cao tối thiểu, hiện nhãn và nhận chạm cả ở chữ 200%', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: Column(
              children: [
                SearchResultRow(
                  title: 'Phở bò tái chín',
                  tagLabel: 'ước tính',
                  subtitle: 'Beef noodle soup · 1 tô (450 g)',
                  trailingText: '380 kcal',
                  tagBgColor: testPalette.light.brand.container,
                  onTap: () => tapped++,
                ),
                SearchResultRow(
                  title: 'Cơm trắng dài để kiểm tra xuống dòng khi chữ phóng to 200%',
                  tagLabel: 'ước tính',
                  stackTag: true,
                  subtitle: 'Cooked white rice',
                  tagBgColor: testPalette.light.brand.container,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ListTile), findsNothing);
      expect(tester.getSize(find.byType(SearchResultRow).first).height, greaterThanOrEqualTo(56));
      await tester.tap(find.text('Phở bò tái chín'));
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('golden', () {
    for (final b in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          '${b.name} ${scale}x',
          (tester) async {
            _phone(tester, const Size(360, 1200));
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

  test('lib/ không import gì riêng của app (chỉ Flutter, material_ui, gói biểu tượng và tệp trong package)', () {
    const allowed = {'package:flutter/', 'package:material_ui/', 'package:phosphoricons_flutter/', 'dart:'};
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
