// Thanh trên của Hôm nay (rà mật độ 09/12/2026, D2, phương án A): tên ngày ở lề trái, cụm "‹ ngày ▾ ›" giữa màn, ô cuối
// là chuông hoặc » về hôm nay. Ở màn 360 dp, chữ 100%, tên ngày dài nhất và ngày dài nhất vẫn đọc trọn. Đo bằng phông
// thật của app nên để riêng một tệp: phông nạp rồi thì giữ cho mọi test sau trong tệp.
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show Symbols;

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpToday(WidgetTester tester) async {
    usePhoneViewport(tester);
    final state = testApp(repo: InMemoryJournalRepository());
    addTearDown(state.dispose);
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: false);
    await state.saveOnboardingBodyProfile(
      const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
    );
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
  }

  Finder inBar(Finder f) => find.descendant(of: find.byType(AppBar), matching: f);

  void expectWhole(WidgetTester tester, String label) {
    final text = inBar(find.text(label));
    expect(text, findsOneWidget, reason: label);
    final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)));
    expect(paragraph.didExceedMaxLines, isFalse, reason: label);
  }

  Future<void> prevDay(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
  }

  testWidgets('tên ngày bên trái, ‹ ngày ▾ › sát nhau; 360 dp, chữ 100%: tên thứ dài nhất vẫn đọc trọn', (
    tester,
  ) async {
    // 27/10/2026 là thứ ba: lùi hai ngày là chủ nhật, ba ngày là thứ bảy (hai tên thứ rộng nhất).
    await withClock(Clock.fixed(DateTime(2026, 10, 27, 8)), () async {
      await pumpToday(tester);

      expect(inBar(find.byIcon(Symbols.arrow_drop_down)), findsOneWidget);
      expectWhole(tester, 'Hôm nay');
      expectWhole(tester, '27/10');
      // Tên ngày sát lề trái 16 dp, trước cụm ngày; ‹ và › sát hai bên nút ngày.
      final title = tester.getRect(inBar(find.text('Hôm nay')));
      expect(title.left, moreOrLessEquals(16, epsilon: 0.5));
      // Tooltip bọc phần nhìn thấy 40 dp của nút biểu tượng; ô chạm 48 dp rộng hơn 4 dp mỗi bên.
      final prev = tester.getRect(find.byTooltip('Ngày trước')).inflate(4);
      final date = tester.getRect(inBar(find.byType(TextButton)));
      final next = tester.getRect(find.byTooltip('Ngày sau')).inflate(4);
      expect(date.left, moreOrLessEquals(prev.right, epsilon: 0.5));
      expect(next.left, moreOrLessEquals(date.right, epsilon: 0.5));
      // Cụm ngày ở giữa màn; màn hẹp thì dời sang phải vừa đủ để cách tên ngày 4 dp.
      final groupWidth = next.right - prev.left;
      expect(prev.left, moreOrLessEquals(math.max((360 - groupWidth) / 2, title.right + 4), epsilon: 0.5));

      await prevDay(tester);
      expectWhole(tester, 'Hôm qua');
      expectWhole(tester, '26/10');
      await prevDay(tester);
      expectWhole(tester, 'Chủ Nhật');
      expectWhole(tester, '25/10');
      await prevDay(tester);
      expectWhole(tester, 'Thứ Bảy');
      expectWhole(tester, '24/10');
      // Xem ngày khác: » về hôm nay ở ô cuối, bên phải ›.
      expect(
        tester.getRect(find.byTooltip('Về hôm nay')).left,
        greaterThan(tester.getRect(find.byTooltip('Ngày sau')).right),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('ngày của năm trước: tiêu đề ghi năm, cụm giữa chỉ ngày, tháng; trình đọc màn hình đọc đủ năm', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2027, 1, 2, 8)), () async {
      final semantics = tester.ensureSemantics();
      await pumpToday(tester);
      await prevDay(tester);
      expectWhole(tester, 'Hôm qua');
      expectWhole(tester, '1/1');
      await prevDay(tester);
      expectWhole(tester, '2026');
      expectWhole(tester, '31/12');
      expect(find.bySemanticsLabel('31/12/2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });
}
