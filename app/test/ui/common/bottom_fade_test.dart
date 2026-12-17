// Dải mờ trên nút ghim đáy không phủ lên thông báo nhỏ (thử trên S24 17/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import '../../helpers/pump_app.dart';

void main() {
  Finder fade() => find.byWidgetPredicate(
    (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
  );

  testWidgets('dải mờ nằm trong thân màn, sát trên nút ghim; thanh nút không vẽ lên thông báo nhỏ', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: BottomFade(
          child: Builder(
            builder: (context) =>
                TextButton(onPressed: () => AppFeedback.showSnack(context, 'Đã lưu lịch.'), child: const Text('Lưu')),
          ),
        ),
        bottomNavigationBar: BottomActions(
          children: [FilledButton(onPressed: () {}, child: const Text('Ghi lần uống'))],
        ),
      ),
    );
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu lịch.'), findsOneWidget);

    // Scaffold vẽ thanh nút sau thông báo nhỏ: trong thanh không được có phần nào tràn lên trên.
    expect(find.descendant(of: find.byType(BottomActions), matching: fade()), findsNothing);
    final rect = tester.getRect(fade());
    expect(rect.bottom, tester.getRect(find.byType(BottomActions)).top);
    expect(rect.height, AppSpacing.xl);
  });

  testWidgets('chưa có nút ghim thì không có dải mờ', (tester) async {
    await pumpScreen(tester, const Scaffold(body: BottomFade(visible: false, child: SizedBox())));
    expect(fade(), findsNothing);
  });
}
