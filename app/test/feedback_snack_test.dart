// Thông báo nhỏ có nút (Hoàn tác, Sửa) sau khi ghi tự đóng sau 3 giây; trình đọc màn hình đang bật thì ở lại (chủ dự
// án quyết 03/12/2026). Flutter mặc định để thông báo có nút ở lại tới khi người dùng đóng.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';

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

void main() {
  void logged(BuildContext context) => presentFoodFeedback(
    context,
    feedback: const FoodLogFeedback(summary: TextSummary('Đã ghi Phở bò'), savedFoodId: 1),
    pack: testPack,
    onUndo: () {},
  );

  testWidgets('thông báo sau khi ghi món có Hoàn tác: còn ở 2 giây, tự đóng sau 3 giây', (tester) async {
    await _show(tester, logged);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Đã ghi Phở bò'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('thông báo ghi nước có Hoàn tác tự đóng sau 3 giây', (tester) async {
    await _show(tester, (context) => showUndoWaterSnack(context, ml: 250, onUndo: () async {}));
    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('trình đọc màn hình đang bật: thông báo có nút ở lại tới khi người dùng đóng', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      accessibleNavigation: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _show(tester, logged);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi Phở bò'), findsOneWidget);
  });
}
