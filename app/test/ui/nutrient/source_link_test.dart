// Nguồn số liệu: chạm đường dẫn mở trang web.
// (Tách từ `small_fixes_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/web_link_service.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';

import '../../helpers/pump_app.dart';

void main() {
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
