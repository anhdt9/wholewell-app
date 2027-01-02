import 'dart:io';

import 'package:design_system/design_system.dart' show AnchoredListView;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppIcons, buildWholeWellTheme;
import 'package:wholewell/ui/me/widgets/me_screen.dart';

import '../../helpers/golden.dart' show loadAppFonts;
import '../../helpers/pump_app.dart';

/// Thanh tab nổi và nút tròn (thiết kế floating-nav; đổi 12/12/2026: nút cùng hàng và cao bằng thanh, cách thanh 3 dp,
/// thanh ở chính giữa màn (màn hẹp thì lùi vừa đủ), chỉ mục đang chọn có chữ, cuộn xuống thì ẩn).
Future<AppBootstrap> _state() async {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

const _labels = ['Hôm nay', 'Bổ sung', 'Tôi'];

const _items = [
  FloatingTabItem(icon: AppIcons.tabToday, selectedIcon: AppIcons.tabTodaySelected, label: 'Hôm nay'),
  FloatingTabItem(icon: AppIcons.tabSupplements, selectedIcon: AppIcons.tabSupplementsSelected, label: 'Bổ sung'),
  FloatingTabItem(icon: AppIcons.tabMe, selectedIcon: AppIcons.tabMeSelected, label: 'Tôi'),
];

/// Ô chạm của một mục (InkWell bọc biểu tượng, chữ).
Finder _cell(String label) => find
    .descendant(
      of: find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
      ),
      matching: find.byType(InkWell),
    )
    .first;

Rect _bar(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(FloatingTabBar),
    matching: find.byWidgetPredicate((w) => w is Material && w.shape is StadiumBorder),
  ),
);

Future<void> _pumpBar(
  WidgetTester tester, {
  double width = 360,
  double textScale = 1,
  int selected = 0,
  bool withAction = true,
  bool actionOnStart = false,
  bool visible = true,
  ValueChanged<int>? onSelected,
}) async {
  usePhoneViewport(tester, size: Size(width, 800));
  await tester.pumpWidget(
    MaterialApp(
      theme: buildWholeWellTheme(Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800)).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          bottomNavigationBar: FloatingTabBar(
            selectedIndex: selected,
            onSelected: onSelected ?? (_) {},
            actionOnStart: actionOnStart,
            visible: visible,
            action: withAction ? FloatingTabAction(icon: AppIcons.add, tooltip: 'Ghi', onPressed: () {}) : null,
            items: _items,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        '${width.round()} dp, chữ ${(scale * 100).round()}%: thanh và nút một hàng, cùng cao 60 dp, không tràn',
        (tester) async {
          for (var selected = 0; selected < 3; selected++) {
            await _pumpBar(tester, width: width, textScale: scale, selected: selected);
            expect(tester.takeException(), isNull);
            final bar = _bar(tester);
            final action = tester.getRect(find.byType(FloatingActionButton));
            expect(action.size, const Size(60, 60));
            expect(bar.height, 60);
            expect(action.bottom, bar.bottom, reason: 'cùng hàng');
            expect(action.right, moreOrLessEquals(width - 16), reason: 'màn hẹp: thanh lùi để nút vừa lề 16 dp');
            expect(action.left - bar.right, moreOrLessEquals(FloatingTabBar.actionGap));
            expect(bar.left, greaterThanOrEqualTo(16));
            for (final label in _labels) {
              final cell = tester.getRect(_cell(label));
              expect(cell.width, greaterThanOrEqualTo(48), reason: label);
              expect(cell.height, greaterThanOrEqualTo(48), reason: label);
            }
          }
        },
      );
    }
  }

  testWidgets('chỉ mục đang chọn có chữ; mục khác chỉ biểu tượng, nhấn giữ hiện tên; trình đọc màn hình đọc đủ tên', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpBar(tester, selected: 1);
    final texts = find.descendant(of: find.byType(FloatingTabBar), matching: find.byType(Text));
    expect(tester.widgetList<Text>(texts).map((t) => t.data), ['Bổ sung']);
    expect(find.byIcon(AppIcons.tabSupplementsSelected), findsOneWidget);
    expect(find.byIcon(AppIcons.tabToday), findsOneWidget);
    expect(find.byIcon(AppIcons.tabMe), findsOneWidget);
    // Chữ nằm bên phải biểu tượng, cùng hàng.
    final icon = tester.getRect(find.byIcon(AppIcons.tabSupplementsSelected));
    final text = tester.getRect(find.text('Bổ sung'));
    expect(text.left, greaterThan(icon.right));
    expect((text.center.dy - icon.center.dy).abs(), lessThan(2));

    for (final label in _labels) {
      expect(
        tester.getSemantics(_cell(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          hasSelectedState: true,
          isSelected: label == 'Bổ sung',
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
        reason: label,
      );
    }
    await tester.longPress(tabItem('Tôi'));
    await tester.pumpAndSettle();
    expect(find.text('Tôi'), findsOneWidget, reason: 'lời nhắc khi nhấn giữ');
    semantics.dispose();
  });

  testWidgets('đổi mục: thanh không co giãn, chữ sang mục mới; tab không có nút thì thanh không xê dịch', (
    tester,
  ) async {
    await _pumpBar(tester);
    final first = _bar(tester);
    await _pumpBar(tester, selected: 2, withAction: false);
    expect(_bar(tester), first);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Tôi'), findsOneWidget);
    expect(find.text('Hôm nay'), findsNothing);
  });

  testWidgets('nút bên trái: đối xứng, màn hẹp thì nút sát lề 16 dp, cách thanh 3 dp', (tester) async {
    await _pumpBar(tester, actionOnStart: true);
    final action = tester.getRect(find.byType(FloatingActionButton));
    expect(action.left, moreOrLessEquals(16));
    expect(_bar(tester).left - action.right, moreOrLessEquals(3));
  });

  for (final width in [384.0, 412.0]) {
    testWidgets('${width.round()} dp: thanh ở chính giữa màn, nút sát thanh 3 dp ở cả hai bên; không nút thì giữ chỗ', (
      tester,
    ) async {
      for (final onStart in [false, true]) {
        for (var selected = 0; selected < 3; selected++) {
          await _pumpBar(tester, width: width, selected: selected, actionOnStart: onStart);
          final bar = _bar(tester);
          final action = tester.getRect(find.byType(FloatingActionButton));
          expect(bar.center.dx, moreOrLessEquals(width / 2), reason: 'onStart $onStart, mục $selected');
          final gap = onStart ? bar.left - action.right : action.left - bar.right;
          expect(gap, moreOrLessEquals(3));
          expect(action.left, greaterThanOrEqualTo(16));
          expect(action.right, lessThanOrEqualTo(width - 16));
          await _pumpBar(tester, width: width, selected: selected, actionOnStart: onStart, withAction: false);
          expect(_bar(tester), bar);
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('chạm mục gọi onSelected; nhấn giữ nút tròn hiện lời nhắc', (tester) async {
    final picked = <int>[];
    await _pumpBar(tester, onSelected: picked.add);
    await tester.tap(tabItem('Tôi'));
    await tester.tap(tabItem('Bổ sung'));
    expect(picked, [2, 1]);
    await tester.longPress(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Ghi'), findsOneWidget);
  });

  testWidgets('ẩn: cả hàng trượt khỏi màn, không chạm được; hiện lại thì về chỗ cũ', (tester) async {
    final picked = <int>[];
    await _pumpBar(tester, onSelected: picked.add);
    final shown = _bar(tester);
    await _pumpBar(tester, visible: false, onSelected: picked.add);
    expect(_bar(tester).top, greaterThanOrEqualTo(800));
    await tester.tapAt(shown.center);
    expect(picked, isEmpty);
    await _pumpBar(tester, onSelected: picked.add);
    expect(_bar(tester), shown);
  });

  testWidgets('chạm mục: không gợn sóng, không lớp nhấn; có tiêu điểm bàn phím thì vẫn tô (chủ dự án 10/12/2026)', (
    tester,
  ) async {
    await _pumpBar(tester);
    for (final label in _labels) {
      final ink = tester.widget<InkWell>(_cell(label));
      expect(ink.splashFactory, same(NoSplash.splashFactory), reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.pressed})?.a, 0, reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.hovered})?.a, 0, reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.focused})?.a, greaterThan(0), reason: label);
    }
  });

  group('màn chính', () {
    Future<AppBootstrap> pumpHome(WidgetTester tester, {Size size = const Size(360, 640)}) async {
      usePhoneViewport(tester, size: size);
      final state = await _state();
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      return state;
    }

    bool visible(WidgetTester tester) => tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).visible;

    Finder meList() => find.descendant(of: find.byType(MeScreen), matching: find.byType(Scrollable)).first;

    Future<void> openMe(WidgetTester tester) async {
      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
    }

    testWidgets('nút tròn đổi theo tab, ẩn ở tab Tôi, thanh không xê dịch; danh sách chừa đáy cho hàng', (
      tester,
    ) async {
      await pumpHome(tester, size: const Size(360, 800));
      expect(find.byTooltip('Ghi'), findsOneWidget);
      final bar = _bar(tester);
      await openMe(tester);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).selectedIndex, 2);
      expect(_bar(tester), bar);
      final list = tester.widget<AnchoredListView>(
        find.descendant(of: find.byType(MeScreen), matching: find.byType(AnchoredListView)).first,
      );
      expect((list.padding as EdgeInsets).bottom, greaterThanOrEqualTo(FloatingTabBar.height + 12 + 16));
      await tester.tap(tabItem('Hôm nay'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ghi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cuộn xuống thì ẩn, cuộn lên thì hiện; chạm tab đang mở và đổi tab đều hiện lại', (tester) async {
      await pumpHome(tester);
      await openMe(tester);
      final position = tester.state<ScrollableState>(meList()).position;
      expect(position.maxScrollExtent, greaterThan(0), reason: 'tab Tôi dài hơn màn 640 dp');

      await tester.drag(meList(), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      expect(_bar(tester).top, greaterThanOrEqualTo(640));

      await tester.drag(meList(), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue);

      await tester.drag(meList(), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).onSelected(2);
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue, reason: 'chạm tab đang mở: cuộn lên đầu và hiện');
      expect(position.pixels, 0);

      await tester.drag(meList(), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).onSelected(0);
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue, reason: 'đổi tab');
    });

    testWidgets('danh sách vừa một màn: kéo không ẩn', (tester) async {
      await pumpHome(tester, size: const Size(360, 2400));
      await openMe(tester);
      expect(tester.state<ScrollableState>(meList()).position.maxScrollExtent, 0);
      await tester.drag(meList(), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue);
    });

    testWidgets('trình đọc màn hình bật: không ẩn khi cuộn', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        accessibleNavigation: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pumpHome(tester);
      await openMe(tester);
      await tester.drag(meList(), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue);
    });
  });

  testWidgets('Tôi → Hiển thị: "Nút ghi" Bên trái đưa nút tròn sang trái ở Hôm nay và Bổ sung; mặc định bên phải', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final state = await _state();
    addTearDown(state.dispose);
    // Tab Bổ sung chỉ có nút tròn khi kho có sản phẩm.
    await state.createProductWithIngredientsAndBox(
      name: 'Kẽm',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
    );
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    Rect fab() => tester.getRect(find.byType(FloatingActionButton));
    expect(fab().right, moreOrLessEquals(width - 16), reason: 'mặc định bên phải');

    await tester.tap(tabItem('Tôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hiển thị'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Bên trái'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bên trái'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();

    await tester.tap(tabItem('Hôm nay'));
    await tester.pumpAndSettle();
    expect(fab().left, moreOrLessEquals(16), reason: 'Hôm nay: bên trái');
    expect(fab().bottom, _bar(tester).bottom, reason: 'cùng hàng với thanh');
    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    expect(fab().left, moreOrLessEquals(16), reason: 'Bổ sung: bên trái');
    expect(tester.takeException(), isNull);
  });
}
