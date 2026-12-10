// Thanh trên của Hôm nay (rà mật độ 09/12/2026, D2, phương án A): tên ngày ở lề trái, cụm "‹ ngày ▾ ›" sát ô cuối bên
// phải (chủ dự án 10/12/2026), ô cuối là chuông hoặc » về hôm nay. Ở màn 360 dp, chữ 100%, tên ngày dài nhất và ngày dài
// nhất vẫn đọc trọn; ở 320 dp tên ngày nhỏ một bậc chứ không mất. Đo bằng phông thật của app nên để riêng một tệp: phông
// nạp rồi thì giữ cho mọi test sau trong tệp.
import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppIcons, AppSize;

import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<AppBootstrap> pumpToday(WidgetTester tester, {double? textScale, Size size = const Size(360, 800)}) async {
    usePhoneViewport(tester, size: size);
    final state = testApp(repo: InMemoryJournalRepository());
    addTearDown(state.dispose);
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: false);
    await state.saveOnboardingBodyProfile(
      const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
    );
    await pumpWholeWellApp(tester, state, textScale: textScale);
    await tester.pumpAndSettle();
    return state;
  }

  Finder inBar(Finder f) => find.descendant(of: find.byType(AppBar), matching: f);

  void expectWhole(WidgetTester tester, String label) {
    final text = inBar(find.text(label));
    expect(text, findsOneWidget, reason: label);
    final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)));
    expect(paragraph.didExceedMaxLines, isFalse, reason: label);
  }

  double? titleFontSize(WidgetTester tester, String label) => tester
      .renderObject<RenderParagraph>(find.descendant(of: inBar(find.text(label)), matching: find.byType(RichText)))
      .text
      .style
      ?.fontSize;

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

      expect(inBar(find.byIcon(AppIcons.dropDown)), findsOneWidget);
      expectWhole(tester, 'Hôm nay');
      expectWhole(tester, '27/10');
      // Tên ngày sát lề trái 16 dp, trước cụm ngày.
      final title = tester.getRect(inBar(find.text('Hôm nay')));
      expect(title.left, moreOrLessEquals(16, epsilon: 0.5));
      final prev = tester.getRect(find.byTooltip('Ngày trước'));
      final next = tester.getRect(find.byTooltip('Ngày sau'));
      final date = tester.getRect(inBar(find.byType(TextButton)));
      final label = tester.getRect(inBar(find.text('27/10')));
      // Vùng chạm của ‹ › bằng phần nhìn thấy (36 dp). Chữ ngày sát hai mũi tên (chủ dự án 10/12/2026): ‹ chạm đầu chữ
      // ngày, › bắt đầu 4 dp trước mép phải nút ngày (ngay sau ▾).
      expect(prev.size, const Size.square(AppSize.iconButton));
      expect(next.size, const Size.square(AppSize.iconButton));
      // Hai mũi tên cùng cỡ biểu tượng của thanh trên.
      for (final icon in [AppIcons.chevronLeft, AppIcons.chevronRight]) {
        expect(tester.getSize(inBar(find.byIcon(icon))), const Size.square(AppSize.barIcon), reason: '$icon');
      }
      expect(label.left, moreOrLessEquals(date.left, epsilon: 0.5));
      expect(prev.right, moreOrLessEquals(label.left, epsilon: 0.5));
      expect(next.left, moreOrLessEquals(date.right - 4, epsilon: 0.5));
      expect(date.width - 4, greaterThanOrEqualTo(AppSize.iconButton), reason: 'phần nút ngày không bị › đè');
      // Cụm ngày sát ô cuối 36 dp, ô cuối cách mép phải 9 để biểu tượng 22 thẳng lề 16 (ô cuối luôn chừa, kể cả khi trống).
      expect(next.right, moreOrLessEquals(360 - 9 - 36, epsilon: 0.5));
      expect(prev.left, greaterThan(title.right));
      // Tiêu đề cỡ thường của trang tab (22 sp, khung K1 của thiết kế dai-tu-giao-dien) khi đủ chỗ.
      expect(
        titleFontSize(tester, 'Hôm nay'),
        Theme.of(tester.element(find.byType(AppBar))).textTheme.headlineSmall!.fontSize,
      );

      await prevDay(tester);
      expectWhole(tester, 'Hôm qua');
      expectWhole(tester, '26/10');
      await prevDay(tester);
      expectWhole(tester, 'Chủ Nhật');
      expectWhole(tester, '25/10');
      await prevDay(tester);
      expectWhole(tester, 'Thứ Bảy');
      expectWhole(tester, '24/10');
      // Xem ngày khác: » về hôm nay ở ô cuối, sát ngay bên phải › theo phần nhìn thấy (chủ dự án 10/12/2026).
      expect(
        tester.getRect(find.byTooltip('Về hôm nay')).left,
        moreOrLessEquals(tester.getRect(find.byTooltip('Ngày sau')).right, epsilon: 0.5),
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

  testWidgets('chữ lớn: tên ngày hiện trọn hoặc ẩn hẳn, không co thành "…"; nút ngày vẫn đọc đủ ngày', (tester) async {
    // 9/12 (một chữ số) và 10/12 (hai chữ số, cụm ngày rộng hơn): chủ dự án chọn ẩn tên ngày khi không vừa (10/12/2026).
    for (final now in [DateTime(2026, 12, 9, 8), DateTime(2026, 12, 10, 8)]) {
      for (final (scale, width) in [(1.3, 360.0), (2.0, 360.0), (2.0, 320.0)]) {
        await withClock(Clock.fixed(now), () async {
          final semantics = tester.ensureSemantics();
          await pumpToday(tester, textScale: scale, size: Size(width, 800));
          final why = '${now.day}/12, chữ ${(scale * 100).round()}%, $width dp';
          final title = inBar(find.text('Hôm nay'));
          if (title.evaluate().isNotEmpty) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: title, matching: find.byType(RichText)),
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: why);
          }
          expect(inBar(find.textContaining('…')), findsNothing, reason: why);
          expect(find.bySemanticsLabel('Hôm nay, ${now.day}/12'), findsOneWidget, reason: why);
          expect(tester.takeException(), isNull, reason: why);
          semantics.dispose();
        });
      }
    }
  });

  // Chủ dự án 10/12/2026: ở 320 dp mất chữ "Hôm nay". 27/10/2026 là thứ ba: lùi hai, ba ngày là chủ nhật, thứ bảy.
  for (final (scale, needsSmaller) in [(1.0, false), (1.15, true)]) {
    testWidgets('320 dp, chữ ${(scale * 100).round()}%: tên ngày hiện trọn, kể cả tên thứ dài nhất'
        '${needsSmaller ? ' (tên không vừa cỡ thường thì nhỏ một bậc)' : ''}', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 10, 27, 8)), () async {
        await pumpToday(tester, textScale: scale, size: const Size(320, 800));
        final textTheme = Theme.of(tester.element(find.byType(AppBar))).textTheme;
        final sizes = <String, double?>{};
        for (final name in ['Hôm nay', 'Hôm qua', 'Chủ Nhật', 'Thứ Bảy']) {
          expectWhole(tester, name);
          sizes[name] = titleFontSize(tester, name);
          await prevDay(tester);
        }
        final normal = textTheme.headlineSmall!.fontSize;
        final smaller = textTheme.titleMedium!.fontSize;
        if (needsSmaller) {
          expect(sizes.values, everyElement(anyOf(normal, smaller)), reason: '$sizes');
          expect(sizes['Chủ Nhật'], smaller, reason: '$sizes');
        } else {
          expect(sizes.values, everyElement(normal), reason: '$sizes');
        }
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('màn rất hẹp, chữ 200%, ngày hai chữ số: không còn chỗ thì không có tên ngày', (tester) async {
    // Thanh trên giới hạn cỡ chữ tiêu đề (khoảng 134%), nên 320 dp chữ 200% vẫn vừa "Hôm nay" cỡ nhỏ; 280 dp thì không.
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 8)), () async {
      await pumpToday(tester, textScale: 2, size: const Size(280, 800));
      expect(inBar(find.text('Hôm nay')), findsNothing);
      expect(inBar(find.text('10/12')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // Tiêu đề Nhật ký ghi ngày như thanh trên của Hôm nay (chủ dự án yêu cầu 10/12/2026). 1/12/2026 là thứ ba: 29/11 là chủ
  // nhật, 28/11 là thứ bảy (hai tên thứ dài nhất, ngày hai chữ số).
  testWidgets('Nhật ký, 320 dp, chữ 100%: tiêu đề ghi hôm nay, hôm qua, thứ và ngày, không bị cắt', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 1, 8)), () async {
      final state = await pumpToday(tester, size: const Size(320, 800));
      await openDiaryDay(tester);
      for (final (day, title) in [
        (DateTime(2026, 12, 1), 'Nhật ký, hôm nay 1/12'),
        (DateTime(2026, 11, 30), 'Nhật ký, hôm qua 30/11'),
        (DateTime(2026, 11, 29), 'Nhật ký, chủ nhật 29/11'),
        (DateTime(2026, 11, 28), 'Nhật ký, thứ bảy 28/11'),
        (DateTime(2025, 11, 28), 'Nhật ký, 28/11/2025'),
      ]) {
        state.viewedDay.setDay(day);
        await tester.pumpAndSettle();
        expectWhole(tester, title);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
