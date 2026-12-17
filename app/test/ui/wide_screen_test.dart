// Màn rộng (docs/specs/wide-screen.md): máy tính bảng, xoay ngang thì app nằm giữa, rộng 600 dp; điện thoại không đổi.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../helpers/pump_app.dart';

Future<AppBootstrap> _ready() async {
  final state = testApp(repo: memoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  for (final (name, size, left) in [
    ('máy tính bảng xoay ngang', const Size(1280, 800), 340.0),
    ('máy tính bảng dọc', const Size(800, 1280), 100.0),
    ('điện thoại xoay ngang', const Size(800, 360), 100.0),
    ('điện thoại', const Size(412, 900), 0.0),
  ]) {
    testWidgets('$name (${size.width.round()}×${size.height.round()}): Hôm nay rộng tối đa 600 dp, nằm giữa, không '
        'tràn; mở tab Bổ sung và Tôi được', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 12, 17, 9)), () async {
        usePhoneViewport(tester, size: size);
        final state = await _ready();
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byType(Scaffold).first);
        expect(rect.width, size.width > 600 ? 600 : size.width);
        expect(rect.left, left);
        for (final tab in ['Bổ sung', 'Tôi']) {
          await tester.tap(tabItem(tab));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab);
        }
      });
    });
  }
}
