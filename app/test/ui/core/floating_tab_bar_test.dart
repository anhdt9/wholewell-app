import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show buildWholeWellTheme;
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
          bottomNavigationBar: FloatingTabBar(
            selectedIndex: selected,
            onSelected: onSelected ?? (_) {},
            items: const [
              FloatingTabItem(icon: Icons.today, label: 'Hôm nay'),
              FloatingTabItem(icon: Icons.medication, label: 'Bổ sung'),
              FloatingTabItem(icon: Icons.person, label: 'Tôi'),
            ],
            action: FloatingTabAction(icon: Icons.add, tooltip: 'Ghi', onPressed: () {}),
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
    testWidgets('360 dp, chữ ${(scale * 100).round()}%: đủ ba mục, không tràn, mục cao ≥ 48 dp', (tester) async {
      await _pumpBar(tester, textScale: scale);
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(FloatingTabBar));
      for (final label in _labels) {
        expect(_item(label), findsOneWidget);
        final item = tester.getRect(find.ancestor(of: _item(label), matching: find.byType(InkWell)).first);
        expect(item.height, greaterThanOrEqualTo(48), reason: label);
        expect(item.right, lessThanOrEqualTo(bar.right - FloatingTabBar.height), reason: '$label không đè nút tròn');
      }
      // Nút tròn sát mép phải 16 dp, cao 64 dp.
      final action = tester.getRect(find.byType(FloatingActionButton));
      expect(action.size, const Size(64, 64));
      expect(action.right, 360 - 16);
    });
  }

  testWidgets('chữ 100%: mục đang chọn có biểu tượng; chữ 200%: bỏ biểu tượng cho vừa', (tester) async {
    await _pumpBar(tester, textScale: 1);
    expect(find.byIcon(Icons.today), findsOneWidget);
    expect(find.byIcon(Icons.medication), findsNothing, reason: 'mục chưa chọn chỉ có chữ');
    await _pumpBar(tester, textScale: 2);
    expect(find.byIcon(Icons.today), findsNothing);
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
    // Thanh không xê dịch khi nút ẩn: vẫn cách mép trái 16.
    final pill = find.descendant(of: find.byType(FloatingTabBar), matching: find.byType(Material)).first;
    expect(tester.getRect(pill).left, 16);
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
}
