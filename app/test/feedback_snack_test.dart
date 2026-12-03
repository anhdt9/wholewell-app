// Thông báo nhỏ theo Material 3 (đặc tả ui-dong-bo, C1): có nút (Hoàn tác) thì ở lại tới khi bấm, đóng (✕) hoặc có
// thông báo khác; không nút thì tự đóng sau 4 giây; một lần một thông báo.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

Future<void> _show(WidgetTester tester, void Function(BuildContext context) show) async {
  await pumpScreen(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(onPressed: () => show(context), child: const Text('Hiện')),
      ),
    ),
  );
  await tester.tap(find.text('Hiện'));
  await tester.pumpAndSettle();
  expect(find.byType(SnackBar), findsOneWidget);
}

Finder get _close => find.descendant(of: find.byType(SnackBar), matching: find.byType(IconButton));

void main() {
  // Bề rộng chữ thật: quyết định nút có phải xuống hàng không.
  setUpAll(loadAppFonts);

  void logged(BuildContext context) => presentFoodFeedback(
    context,
    feedback: const FoodLogFeedback(summary: TextSummary('Đã ghi Phở bò'), savedFoodId: 1),
    pack: testPack,
    onUndo: () {},
  );

  testWidgets('sau khi ghi món: có Hoàn tác và ✕, ở lại tới khi đóng', (tester) async {
    await _show(tester, logged);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi Phở bò'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Hoàn tác'), findsOneWidget);
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('360 dp: câu ngắn thì Hoàn tác và ✕ cùng hàng; chữ 200% mới xuống hàng', (tester) async {
    usePhoneViewport(tester);
    await _show(tester, logged);
    final message = tester.getRect(find.text('Đã ghi Phở bò'));
    expect((tester.getCenter(find.text('Hoàn tác')).dy - message.center.dy).abs(), lessThan(2));

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Hoàn tác')).dy, greaterThan(tester.getRect(find.text('Đã ghi Phở bò')).bottom));
  });

  testWidgets('ghi nước: Hoàn tác bấm được sau lâu, bấm xong thì đóng', (tester) async {
    var undone = 0;
    await _show(tester, (context) => showUndoWaterSnack(context, ml: 250, onUndo: () async => undone++));
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('không nút: tự đóng sau 4 giây; thông báo mới thay thông báo cũ', (tester) async {
    await _show(tester, logged);
    await tester.tap(find.text('Hiện'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    final context = tester.element(find.text('Hiện'));
    AppFeedback.showSnack(context, 'Chưa lưu được. Thử lại');
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Đã ghi Phở bò'), findsNothing);
    expect(_close, findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });
}
