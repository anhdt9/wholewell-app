import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/web_link_service.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppIcons;
import 'package:wholewell/ui/me/widgets/sources_screen.dart';
import 'package:wholewell/ui/today/widgets/water_card.dart';

import '../helpers/pump_app.dart';

/// Sửa nhỏ 09/12/2026 (thiết kế small-fixes-12-09): dấu tích nước, link nguồn chạm được.
void main() {
  group('thẻ Nước: dấu tích xanh khi đã uống từ 90% mức tham chiếu', () {
    Future<void> pumpWater(WidgetTester tester, double ml) => pumpScreen(
      tester,
      Scaffold(
        body: WaterCard(totalMl: ml, hasEntries: ml > 0, isToday: true, onOpenLog: () {}, referenceLiters: 3.7),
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

  group('Nguồn số liệu: chạm đường dẫn mở trang web', () {
    testWidgets('chạm mở bằng service; không mở được thì báo; nhấn giữ chép', (tester) async {
      final links = FakeWebLinkService();
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

      await pumpScreen(tester, SourcesScreen(pack: testPack, openUrl: links.open));
      final url = testPack.scheduleRules.first.url;
      // Chữ hiện có thêm chỗ ngắt dòng không thấy được; trình đọc màn hình vẫn đọc đúng đường dẫn gốc.
      final link = find.byWidgetPredicate((w) => w is Text && w.semanticsLabel == url).first;
      expect(
        find.ancestor(of: link, matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.link == true)),
        findsOneWidget,
      );

      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(links.opened, [url]);
      expect(find.text('Không mở được trang này.'), findsNothing);

      links.result = false;
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text('Không mở được trang này.'), findsOneWidget);

      await tester.longPress(link);
      await tester.pumpAndSettle();
      expect(copied, [url]);
      expect(find.text('Đã chép đường dẫn.'), findsOneWidget);
    });

    test('chỉ mở https', () async {
      final links = FakeWebLinkService();
      expect(await links.open('http://example.com'), isFalse);
      expect(await links.open('javascript:alert(1)'), isFalse);
      expect(await links.open('https://ods.od.nih.gov/'), isTrue);
    });
  });
}
