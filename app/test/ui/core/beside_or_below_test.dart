// BesideOrBelow: hai phần cùng hàng khi vừa ở bề rộng tự nhiên, không thì phần sau xuống dưới, hết bề ngang (thiết kế
// nutrient-picker-inline).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/core/beside_or_below.dart';

const _leading = Key('leading');
const _trailing = Key('trailing');

Future<RenderBesideOrBelow> _pump(
  WidgetTester tester,
  double width, {
  TextDirection direction = TextDirection.ltr,
  VoidCallback? onTrailingTap,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: BesideOrBelow(
            leading: const SizedBox(key: _leading, width: 100, height: 20),
            trailing: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTrailingTap,
              child: const SizedBox(key: _trailing, width: 150, height: 48),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.renderObject<RenderBesideOrBelow>(find.byType(BesideOrBelow));
}

void main() {
  testWidgets('vừa đúng 100 + 8 + 150: cùng hàng, phần sau sát lề cuối, cả hai căn giữa dọc', (tester) async {
    final render = await _pump(tester, 258);
    expect(render.beside, isTrue);
    expect(render.size, const Size(258, 48));
    expect(tester.getRect(find.byKey(_leading)), const Rect.fromLTWH(0, 14, 100, 20));
    expect(tester.getRect(find.byKey(_trailing)), const Rect.fromLTWH(108, 0, 150, 48));
    expect(render.getMaxIntrinsicHeight(258), 48);
  });

  testWidgets('thiếu 1 dp: phần sau xuống dưới, cách 8, hết bề ngang', (tester) async {
    final render = await _pump(tester, 257);
    expect(render.beside, isFalse);
    expect(render.size, const Size(257, 76));
    expect(tester.getRect(find.byKey(_leading)), const Rect.fromLTWH(0, 0, 100, 20));
    expect(tester.getRect(find.byKey(_trailing)), const Rect.fromLTWH(0, 28, 257, 48));
    expect(render.getMaxIntrinsicHeight(257), 76);
  });

  testWidgets('phải sang trái: phần đầu sát lề phải, phần sau sát lề trái', (tester) async {
    await _pump(tester, 300, direction: TextDirection.rtl);
    expect(tester.getRect(find.byKey(_leading)), const Rect.fromLTWH(200, 14, 100, 20));
    expect(tester.getRect(find.byKey(_trailing)), const Rect.fromLTWH(0, 0, 150, 48));
  });

  testWidgets('chạm được phần sau ở cả hai bố cục', (tester) async {
    var taps = 0;
    for (final width in [300.0, 200.0]) {
      await _pump(tester, width, onTrailingTap: () => taps++);
      await tester.tap(find.byKey(_trailing));
    }
    expect(taps, 2);
  });
}
