// Thẻ Nước: dấu tích khi đã uống từ 90% mức tham chiếu.
// (Tách từ `small_fixes_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppIcons;
import 'package:wholewell/ui/today/widgets/water_card.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('thẻ Nước: dấu tích xanh khi đã uống từ 90% mức tham chiếu', () {
    Future<void> pumpWater(WidgetTester tester, double ml) => pumpScreen(
      tester,
      Scaffold(
        body: WaterCard(totalMl: ml, hasEntries: ml > 0, isToday: true, onOpen: () {}, referenceLiters: 3.7),
      ),
    );

    test('ngưỡng 90%: 3,33 L của 3,7 L', () {
      expect(nearReference(3330, 3.7), isTrue);
      expect(nearReference(3329, 3.7), isFalse);
      expect(nearReference(5000, 0), isFalse);
    });

    testWidgets('dưới 90%: không dấu tích, chữ màu phụ', (tester) async {
      await pumpWater(tester, 950);
      expect(find.byIcon(AppIcons.checkCircleFill), findsNothing);
      expect(find.bySemanticsLabel('Đã uống từ 90% mức tham chiếu'), findsNothing);
    });

    testWidgets('từ 90%: dấu tích xanh ở đầu dòng tham chiếu, cả khi đã vượt mức', (tester) async {
      for (final ml in [3330.0, 4500.0]) {
        await pumpWater(tester, ml);
        expect(find.byIcon(AppIcons.checkCircleFill), findsOneWidget, reason: '$ml ml');
        expect(find.bySemanticsLabel(RegExp('Đã uống từ 90% mức tham chiếu')), findsOneWidget);
        expect(find.textContaining('Tham chiếu 3,7'), findsOneWidget);
      }
    });
  });
}
