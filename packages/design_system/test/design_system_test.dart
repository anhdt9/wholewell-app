import 'dart:io';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Màu gốc thử, không phải màu của app nào (package phải đứng độc lập).
const testPalette = DsPalette(
  seed: Color(0xFF00695C),
  series2: Color(0xFF1565C0),
  series3: Color(0xFFEF6C00),
  positive: Color(0xFF2E7D32),
  warning: Color(0xFFB26A00),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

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
  group('theme', () {
    test('một hạt sinh ColorScheme, màu riêng sinh theo từng chế độ', () {
      for (final b in Brightness.values) {
        final t = _theme(b);
        expect(t.brightness, b);
        expect(t.colorScheme.primary, ColorScheme.fromSeed(seedColor: testPalette.seed, brightness: b).primary);
        expect(t.extension<DsColors>()!.warning, testPalette.colors(b).warning);
      }
    });

    test('không ghi đè hình dạng, kích thước, kiểu chữ của thành phần (theo mặc định Material 3)', () {
      final t = _theme();
      expect(t.appBarTheme.titleTextStyle, isNull);
      expect(t.cardTheme.shape, isNull);
      expect(t.filledButtonTheme.style, isNull);
      expect(t.outlinedButtonTheme.style, isNull);
      expect(t.chipTheme.shape, isNull);
      expect(t.bottomSheetTheme.shape, isNull);
      expect(t.navigationBarTheme.indicatorColor, isNull);
      expect(t.inputDecorationTheme.filled, isFalse);
    });

    testWidgets('tiêu đề màn theo titleLarge 22, tiêu đề nhóm titleMedium 16, tên dòng bodyLarge 16 (E1)', (
      tester,
    ) async {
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
      double size(String s) => tester.renderObject<RenderParagraph>(find.text(s)).text.style!.fontSize!;
      expect(size('Tiêu đề'), 22);
      expect(size('Nhóm'), 16);
      expect(size('Tên dòng'), 16);
      expect(size('Dòng phụ'), 14);
    });

    testWidgets('tiêu đề nhóm: cỡ 16, đậm vừa, màu chính; khác màu tên dòng và dòng phụ', (tester) async {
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
        expect(style.color, theme.colorScheme.primary, reason: '$b');
        expect(style.color, isNot(theme.colorScheme.onSurface), reason: '$b');
        expect(style.color, isNot(theme.colorScheme.onSurfaceVariant), reason: '$b');
        expect(style.fontSize, 16, reason: '$b');
        expect(style.fontWeight, FontWeight.w500, reason: '$b');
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
                  trailing: const Icon(Icons.chevron_right),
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
      expect(width - tester.getRect(find.byIcon(Icons.chevron_right)).right, 16);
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
                    return NoticeCard(
                      tone: tone,
                      message: 'Một câu.',
                      actions: [OutlinedButton(onPressed: () {}, child: const Text('Mở'))],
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
        }
      }
    });

    test('tương phản: màu riêng đạt 4,5:1 trên nền và chữ trên nền tô, ở sáng và tối', () {
      for (final b in Brightness.values) {
        final t = _theme(b);
        final cs = t.colorScheme;
        final ds = t.extension<DsColors>()!;
        for (final r in [ds.series2, ds.series3, ds.positive, ds.warning]) {
          expect(_contrast(r.color, cs.surface), greaterThanOrEqualTo(4.5), reason: '$b trên nền');
          // Đồ họa trên đường ray thanh: 3:1.
          expect(_contrast(r.color, cs.surfaceContainerHighest), greaterThanOrEqualTo(3), reason: '$b trên ray');
          expect(_contrast(r.onColor, r.color), greaterThanOrEqualTo(4.5), reason: '$b chữ trên màu');
          expect(_contrast(r.onContainer, r.container), greaterThanOrEqualTo(4.5), reason: '$b chữ trên nền tô');
        }
        expect(_contrast(cs.error, ds.warning.container), greaterThanOrEqualTo(4.5), reason: '$b đỏ trên nền cảnh báo');
        expect(_contrast(cs.onSurfaceVariant, cs.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(cs.onSecondaryContainer, cs.secondaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(cs.error, cs.secondaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(cs.primary, cs.surfaceContainerHighest), greaterThanOrEqualTo(3));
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
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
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
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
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
          floatingActionButton: ExtendedFab(extension: extension, icon: Icons.add, label: 'Ghi', onPressed: () {}),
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

  test('lib/ không import gì riêng của app (chỉ Flutter, material_ui, Material Symbols và tệp trong package)', () {
    const allowed = {'package:flutter/', 'package:material_ui/', 'package:material_symbols_icons/', 'dart:'};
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
