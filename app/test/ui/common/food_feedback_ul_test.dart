// Bảng sau khi ghi và thẻ xem trước bày chất vượt giới hạn như mọi chỗ khác (đặc tả ul-card-unify, mục E, F): mỗi
// chất một thẻ, cờ trung bình trùng ngày không hiện thêm thẻ (thử trên S24 16/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';

import '../../helpers/pump_app.dart';

const _daily = UlFlag('magnesium', UlFlagKind.daily, 500, 350, UlScope.supplement);
UlFlag _avg(double amount, int days) =>
    UlFlag('magnesium', UlFlagKind.sevenDayAverage, amount, 350, UlScope.supplement, days);

void main() {
  group('feedbackUlCards', () {
    test('trung bình 1 ngày trùng số với ngày: một thẻ, không kèm trung bình', () {
      final cards = feedbackUlCards([_daily, _avg(500, 1)]);
      expect(cards, hasLength(1));
      expect(cards.single.flag, same(_daily));
      expect(cards.single.average, isNull);
    });

    test('trung bình từ 2 ngày: một thẻ theo ngày, kèm trung bình', () {
      final avg = _avg(420, 3);
      final cards = feedbackUlCards([_daily, avg]);
      expect(cards, hasLength(1));
      expect(cards.single.average, same(avg));
    });

    test('chỉ trung bình vượt: thẻ theo trung bình', () {
      final avg = _avg(400, 7);
      final cards = feedbackUlCards([avg]);
      expect(cards.single.flag, same(avg));
      expect(cards.single.average, isNull);
    });
  });

  testWidgets('bảng sau khi ghi: tiêu đề, một thẻ mỗi chất, giới hạn có đơn vị, không thẻ trung bình trùng', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => presentFoodFeedback(
              context,
              feedback: FoodLogFeedback(
                summary: const LoggedSummary('Test Magie 500'),
                newUlFlags: [_daily, _avg(500, 1)],
              ),
              pack: testPack,
            ),
            child: const Text('ghi'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ghi'));
    await tester.pumpAndSettle();

    expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);
    expect(find.text('Magie'), findsOneWidget);
    expect(find.text('500 mg'), findsOneWidget);
    expect(find.text('Giới hạn 350 mg/ngày · vượt 150 mg (43%)', findRichText: true), findsOneWidget);
    expect(find.textContaining('trung bình'), findsNothing);
    expect(find.textContaining('Giới hạn: '), findsNothing, reason: 'kiểu cũ thiếu đơn vị');
  });

  testWidgets('bảng sau khi ghi: trung bình nhiều ngày cũng vượt thì thêm một dòng trong cùng thẻ', (tester) async {
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => presentFoodFeedback(
              context,
              feedback: FoodLogFeedback(
                summary: const LoggedSummary('Test Magie 500'),
                newUlFlags: [_daily, _avg(420, 3)],
              ),
              pack: testPack,
            ),
            child: const Text('ghi'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ghi'));
    await tester.pumpAndSettle();
    expect(find.text('Magie'), findsOneWidget);
    expect(find.text('Trung bình 3 ngày qua cũng vượt: 420 mg'), findsOneWidget);
  });
}
