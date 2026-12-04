// Ngày trên thanh ngày có ▾ (docs/design/ui-dong-bo.md, "Nhận ra chỗ bấm được"): ở màn 360 dp, chữ 100%, ngày dài nhất
// vẫn đọc trọn. Đo bằng phông thật của app nên để riêng một tệp: phông nạp rồi thì giữ cho mọi test sau trong tệp.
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

  testWidgets('thanh ngày: ▾ cạnh ngày; 360 dp, chữ 100%: ngày dài nhất vẫn đọc trọn', (tester) async {
    // "Hôm qua, 24/10" là nhãn rộng nhất trong năm.
    await withClock(Clock.fixed(DateTime(2026, 10, 25, 8)), () async {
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

      void expectWhole(String label) {
        final text = find.descendant(of: find.byType(AppBar), matching: find.text(label));
        expect(text, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      }

      expect(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Symbols.arrow_drop_down)), findsOneWidget);
      expectWhole('Hôm nay, 25/10');
      await tester.tap(find.byTooltip('Ngày trước'));
      await tester.pumpAndSettle();
      expectWhole('Hôm qua, 24/10');
      expect(tester.takeException(), isNull);
    });
  });
}
