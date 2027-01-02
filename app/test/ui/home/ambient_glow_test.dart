import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/onboarding/widgets/welcome_view.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('HomeScreen: ba tab cùng nền phẳng, kể cả khi cuộn và xem ngày cũ; giờ, pin của máy màu tối', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testHomeScreen(state));
    await tester.pumpAndSettle();

    void expectFlat(String where) {
      expect(find.byType(AmbientTopGlow), findsNothing, reason: where);
      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, isNull, reason: where);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark, reason: where);
    }

    expectFlat('Hôm nay');
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    expectFlat('Hôm nay, đã cuộn');
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expectFlat('hôm qua');
    for (final tab in ['Bổ sung', 'Tôi']) {
      await tester.tap(tabItem(tab));
      await tester.pumpAndSettle();
      expectFlat(tab);
    }
  });

  testWidgets('WelcomeView: có vầng sáng đầu trang và AppBar trong suốt ở đỉnh', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: appLocale,
        supportedLocales: appSupportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: buildWholeWellTheme(Brightness.dark),
        home: WelcomeView(onStart: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AmbientTopGlow), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor!.a, 0);
  });
}
