// Một chất vượt giới hạn an toàn bày một cách ở mọi chỗ (docs/specs/ul-card-unify.md, docs/design/ul-card-unify.md):
// dòng trong khung tóm tắt và thẻ chi tiết; phần vượt đỏ; phạm vi nối vào dòng (khung) hay dòng riêng (thẻ); chữ 200% ở
// 360 dp không tràn, lượng xuống dưới tên.
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';
import 'package:wholewell/ui/common/warnings_box.dart';

import '../../helpers/pump_app.dart';

const _zinc = UlFlag('zinc', UlFlagKind.daily, 60, 40, UlScope.total);
const _magnesium = UlFlag('magnesium', UlFlagKind.daily, 500, 350, UlScope.supplement);

Future<void> _pump(WidgetTester tester, Widget child, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(360, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpScreen(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

/// Phần chữ có [text] trong dòng giới hạn (TextSpan con).
TextSpan _span(WidgetTester tester, String limitLine, String text) {
  final rich = tester.widget<Text>(find.text(limitLine)).textSpan! as TextSpan;
  return rich.children!.whereType<TextSpan>().singleWhere((s) => s.text == text);
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('khung tóm tắt, chữ ${scale}x: tên, lượng đỏ, giới hạn và mức vượt, phạm vi nối vào dòng', (
      tester,
    ) async {
      final taps = <String>[];
      await _pump(
        tester,
        WarningsBox(
          title: 'Lịch hôm nay vượt giới hạn an toàn',
          danger: true,
          children: [
            for (final f in [_magnesium, _zinc])
              UlFlagRow(flag: f, pack: testPack, tapHint: 'Xem cảnh báo lịch', onTap: () => taps.add(f.nutrientId)),
          ],
        ),
        textScale: scale,
      );
      const zincLine = 'Giới hạn 40 mg/ngày · vượt 20 mg (50%)';
      const mgLine = 'Giới hạn 350 mg/ngày · vượt 150 mg (43%) · chỉ tính từ thuốc, thực phẩm bổ sung';
      expect(find.text(zincLine), findsOneWidget);
      expect(find.text(mgLine), findsOneWidget);
      expect(find.byIcon(AppIcons.close), findsNothing, reason: 'không có onClose thì không có ✕');
      final context = tester.element(find.byType(WarningsBox));
      final red = context.dsColors.danger.text;
      expect(tester.widget<Text>(find.text('60 mg')).style?.color, red);
      expect(_span(tester, zincLine, 'vượt 20 mg (50%)').style?.color, red);
      expect(_span(tester, zincLine, 'Giới hạn 40 mg/ngày · ').style?.color, isNull, reason: 'phần đầu màu thường');
      expect(
        find.bySemanticsLabel('Kẽm, 60 mg, giới hạn 40 mg mỗi ngày, vượt 20 mg, 50%. Xem cảnh báo lịch'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Magie, 500 mg, giới hạn 350 mg mỗi ngày, vượt 150 mg, 43%, chỉ tính từ thuốc, thực phẩm bổ sung. '
          'Xem cảnh báo lịch',
        ),
        findsOneWidget,
      );
      final nameY = tester.getCenter(find.text('Kẽm')).dy;
      final amountY = tester.getCenter(find.text('60 mg')).dy;
      if (scale > 1) {
        expect(amountY, greaterThan(nameY), reason: 'chữ to: lượng xuống dưới tên');
      } else {
        expect(amountY, moreOrLessEquals(nameY, epsilon: 1));
      }
      for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
        expect(p.didExceedMaxLines, isFalse);
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Kẽm'));
      expect(taps, ['zinc']);
    });

    testWidgets('thẻ chi tiết, chữ ${scale}x: tiêu đề tên, lượng đỏ; dòng giới hạn; phạm vi dòng riêng; trước, sau', (
      tester,
    ) async {
      await _pump(
        tester,
        Column(
          children: [
            UlFlagCard(
              flag: _magnesium,
              pack: testPack,
              before: const [Text('Vào: thứ hai')],
              after: const [Text('Hỏi bác sĩ hoặc dược sĩ nếu cần.')],
            ),
            UlFlagCard(flag: _zinc, pack: testPack, onTap: () {}),
          ],
        ),
        textScale: scale,
      );
      const mgLine = 'Giới hạn 350 mg/ngày · vượt 150 mg (43%)';
      expect(find.text(mgLine), findsOneWidget);
      expect(find.text('Chỉ tính từ thuốc, thực phẩm bổ sung'), findsOneWidget);
      final order = [
        'Vào: thứ hai',
        mgLine,
        'Chỉ tính từ thuốc, thực phẩm bổ sung',
        'Hỏi bác sĩ hoặc dược sĩ nếu cần.',
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getTopLeft(find.text(order[i])).dy, greaterThan(tester.getTopLeft(find.text(order[i - 1])).dy));
      }
      final red = tester.element(find.byType(UlFlagCard).first).dsColors.danger.text;
      expect(tester.widget<Text>(find.text('500 mg')).style?.color, red);
      expect(_span(tester, mgLine, 'vượt 150 mg (43%)').style?.color, red);
      expect(find.byIcon(AppIcons.chevronRight), findsOneWidget, reason: 'chỉ thẻ chạm được có mũi tên');
      expect(find.text('Giới hạn 40 mg/ngày · vượt 20 mg (50%)'), findsOneWidget);
      expect(find.textContaining('Chỉ tính', findRichText: true), findsOneWidget, reason: 'kẽm tính mọi nguồn');
      for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
        expect(p.didExceedMaxLines, isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
