import 'dart:io';

import 'package:clock/clock.dart';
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

  testWidgets('HomeScreen: tab Hôm nay, Bổ sung có vầng phủ cả màn, đậm gấp đôi, đứng yên khi cuộn; đổi màu khi xem '
      'ngày cũ; tắt ở tab Tôi', (tester) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testHomeScreen(state));
    await tester.pumpAndSettle();

    AmbientTopGlow glow() => tester.widget<AmbientTopGlow>(find.byType(AmbientTopGlow));
    final element = tester.element(find.byType(AmbientTopGlow));
    final ds = element.dsColors;
    Color? barColor() => tester.widget<AppBar>(find.byType(AppBar)).backgroundColor;
    Finder gradientLayer() => find.descendant(
      of: find.byType(AmbientTopGlow),
      matching: find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
      ),
    );

    // Tab Hôm nay ở đỉnh: vầng màu thương hiệu phủ cả màn, gấp đôi, thanh trên trong suốt.
    expect((glow().color, glow().fill, glow().intensity, glow().opacity), (ds.brand.color, true, 2.0, 1.0));
    expect(tester.getSize(gradientLayer()).height, tester.getSize(find.byType(AmbientTopGlow)).height);
    expect(barColor(), Colors.transparent);

    // Cuộn xuống: vầng vẫn đầy; thanh trên có nền liền màu với vầng.
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(gradientLayer(), findsOneWidget);
    expect(glow().opacity, 1.0);
    expect(barColor(), AmbientTopGlow.topTint(element, ds.brand.color, intensity: 2));

    // Về đỉnh rồi xem hôm qua: màu vầng chuyển tông trung tính sectionTitle.
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(barColor(), Colors.transparent);
    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expect(glow().color, ds.sectionTitle);

    // Tab Bổ sung: tông xanh dương series2, 0,8 độ đậm của Hôm nay, vẫn phủ cả màn; tab Tôi: nền phẳng.
    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    expect((glow().color, glow().opacity, glow().fill), (ds.series2.color, 0.8, true));
    expect(gradientLayer(), findsOneWidget);
    expect(barColor(), Colors.transparent);
    await tester.tap(tabItem('Tôi'));
    await tester.pumpAndSettle();
    expect(glow().opacity, 0.0);
    expect(gradientLayer(), findsNothing);
    expect(barColor(), isNull);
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
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
  });
}
