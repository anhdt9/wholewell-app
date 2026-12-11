import 'dart:io';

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

/// Thanh tab nổi và nút tròn (thiết kế floating-nav, duyệt 09/12/2026).
Future<AppBootstrap> _state() async {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

const _labels = ['Hôm nay', 'Bổ sung', 'Tôi'];

Finder _item(String label) => find.descendant(of: find.byType(FloatingTabBar), matching: find.text(label));

Future<void> _pumpBar(
  WidgetTester tester, {
  required double textScale,
  int selected = 0,
  ValueChanged<int>? onSelected,
}) async {
  usePhoneViewport(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildWholeWellTheme(Brightness.light),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          floatingActionButton: FloatingTabAction(icon: AppIcons.add, tooltip: 'Ghi', onPressed: () {}),
          bottomNavigationBar: FloatingTabBar(
            selectedIndex: selected,
            onSelected: onSelected ?? (_) {},
            items: const [
              FloatingTabItem(icon: AppIcons.tabToday, selectedIcon: AppIcons.tabTodaySelected, label: 'Hôm nay'),
              FloatingTabItem(
                icon: AppIcons.tabSupplements,
                selectedIcon: AppIcons.tabSupplementsSelected,
                label: 'Bổ sung',
              ),
              FloatingTabItem(icon: AppIcons.tabMe, selectedIcon: AppIcons.tabMeSelected, label: 'Tôi'),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets(
      '360 dp, chữ ${(scale * 100).round()}%: thanh vừa đủ ở giữa, ba mục chia đều, không tràn, mục cao ≥ 48 dp',
      (tester) async {
        await _pumpBar(tester, textScale: scale);
        expect(tester.takeException(), isNull);
        final pill = tester.getRect(
          find.descendant(of: find.byType(FloatingTabBar), matching: find.byType(Material)).first,
        );
        // Rộng vừa đủ ba mục, nằm giữa (chủ dự án duyệt 11/12/2026).
        expect(pill.width, 2 * 4 + 3 * FloatingTabBar.itemWidth);
        expect(pill.center.dx, 180);
        final widths = <double>{};
        for (final label in _labels) {
          expect(_item(label), findsOneWidget);
          final item = tester.getRect(find.ancestor(of: _item(label), matching: find.byType(InkWell)).first);
          expect(item.height, greaterThanOrEqualTo(48), reason: label);
          widths.add(item.width.roundToDouble());
        }
        expect(widths, hasLength(1), reason: 'các mục rộng bằng nhau');
        // Nút tròn 56 dp ở góc phải, nằm trên thanh.
        final action = tester.getRect(find.byType(FloatingActionButton));
        expect(action.size, const Size(56, 56));
        expect(action.right, 360 - 16);
        expect(action.bottom, lessThanOrEqualTo(pill.top));
      },
    );
  }

  testWidgets('mọi mục có biểu tượng trên chữ, cả ở chữ 200%', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await _pumpBar(tester, textScale: scale);
      // Mục đang chọn (Hôm nay) tô đặc, mục khác nét thường.
      for (final (icon, label) in [
        (AppIcons.tabTodaySelected, 'Hôm nay'),
        (AppIcons.tabSupplements, 'Bổ sung'),
        (AppIcons.tabMe, 'Tôi'),
      ]) {
        expect(tester.getRect(find.byIcon(icon)).bottom, lessThanOrEqualTo(tester.getRect(_item(label)).top));
      }
    }
  });

  testWidgets('chạm mục gọi onSelected; nhấn giữ nút tròn hiện lời nhắc', (tester) async {
    final picked = <int>[];
    await _pumpBar(tester, textScale: 1, onSelected: picked.add);
    await tester.tap(_item('Tôi'));
    await tester.tap(_item('Bổ sung'));
    expect(picked, [2, 1]);
    await tester.longPress(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Ghi'), findsOneWidget);
  });

  testWidgets('màn chính: nút tròn đổi theo tab, ẩn ở tab Tôi; danh sách chừa đáy cho thanh', (tester) async {
    usePhoneViewport(tester);
    final state = await _state();
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ghi'), findsOneWidget);

    await tester.tap(_item('Tôi'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).selectedIndex, 2);
    // Đáy danh sách Tôi chừa cả thanh (64) và khoảng cách tới vùng cử chỉ (12).
    final list = tester.widget<ListView>(
      find.descendant(of: find.byType(MeScreen), matching: find.byType(ListView)).first,
    );
    expect((list.padding! as EdgeInsets).bottom, greaterThanOrEqualTo(FloatingTabBar.height + 12 + 16));

    await tester.tap(_item('Hôm nay'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ghi'), findsOneWidget);
    expect(tester.takeException(), isNull);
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

    await tester.tap(_item('Tôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hiển thị'));
    await tester.pumpAndSettle();
    expect(find.text('Nút tròn ghi món, thêm sản phẩm. Đặt bên trái nếu bạn thuận tay trái.'), findsOneWidget);
    await tester.ensureVisible(find.text('Bên trái'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bên trái'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();

    await tester.tap(_item('Hôm nay'));
    await tester.pumpAndSettle();
    expect(fab().left, moreOrLessEquals(16), reason: 'Hôm nay: bên trái');
    await tester.tap(_item('Bổ sung'));
    await tester.pumpAndSettle();
    expect(fab().left, moreOrLessEquals(16), reason: 'Bổ sung: bên trái');
    expect(tester.takeException(), isNull);
  });

  testWidgets('chạm mục: không gợn sóng, không lớp nhấn; có tiêu điểm bàn phím thì vẫn tô (chủ dự án 10/12/2026)', (
    tester,
  ) async {
    await _pumpBar(tester, textScale: 1);
    for (final label in _labels) {
      final ink = tester.widget<InkWell>(find.ancestor(of: _item(label), matching: find.byType(InkWell)).first);
      expect(ink.splashFactory, same(NoSplash.splashFactory), reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.pressed})?.a, 0, reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.hovered})?.a, 0, reason: label);
      expect(ink.overlayColor?.resolve({WidgetState.focused})?.a, greaterThan(0), reason: label);
    }
  });
}
