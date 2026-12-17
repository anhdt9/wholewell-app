// Thông báo nhỏ (đặc tả ui-dong-bo, C1): có "Hoàn tác"/"Sửa" thì tự đóng sau 3 giây (chủ dự án chọn 04/12/2026), ở lại
// khi trình đọc màn hình đang bật; "Thử lại" khi đọc lỗi ở lại; không nút thì tự đóng sau 4 giây; một lần một thông báo.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/delete_undo.dart';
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
    onUndo: () async => const Result.ok(null),
  );

  testWidgets('sau khi ghi món: có Hoàn tác và ✕, còn ở 2 giây, tự đóng sau 3 giây', (tester) async {
    await _show(tester, logged);
    expect(find.widgetWithText(SnackBarAction, 'Hoàn tác'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Đã ghi Phở bò'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('✕ đóng ngay, không chờ hết 3 giây', (tester) async {
    await _show(tester, logged);
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('trình đọc màn hình đang bật: thông báo có Hoàn tác ở lại tới khi đóng', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      accessibleNavigation: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _show(tester, logged);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi Phở bò'), findsOneWidget);
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('keepOpen ("Thử lại" khi đọc lỗi): ở lại tới khi bấm', (tester) async {
    var retried = 0;
    await _show(
      tester,
      (context) => AppFeedback.showSnack(
        context,
        'Chưa đọc được dữ liệu.',
        action: SnackBarAction(label: 'Thử lại', onPressed: () => retried++),
        keepOpen: true,
      ),
    );
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(retried, 1);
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

  testWidgets('ghi nước: Hoàn tác bấm được trong 3 giây, bấm xong thì đóng; không bấm thì tự đóng', (tester) async {
    var undone = 0;
    void water(BuildContext context) => showUndoWaterSnack(
      context,
      ml: 250,
      onUndo: () async {
        undone++;
        return const Result.ok(null);
      },
    );
    await _show(tester, water);
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Hiện'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(undone, 1);
  });

  testWidgets('Hoàn tác lỗi thì báo "Chưa hoàn tác được." (lần uống, món, nước)', (tester) async {
    Future<Result<Object?>> fails() async => Result.error(Exception('đĩa đầy'));
    for (final show in [
      (BuildContext context) => showUndoWaterSnack(context, ml: 250, onUndo: fails),
      (BuildContext context) => presentFoodFeedback(
        context,
        feedback: const FoodLogFeedback(summary: TextSummary('Đã ghi'), savedDoseId: 1),
        pack: testPack,
        onUndo: fails,
      ),
    ]) {
      await _show(tester, show);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa hoàn tác được.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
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
