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

  testWidgets('HomeScreen: vầng sáng đầu tab Hôm nay ẩn dần khi cuộn, đổi màu khi xem ngày cũ và tắt ở tab khác', (
    tester,
  ) async {
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testHomeScreen(state));
    await tester.pumpAndSettle();

    AmbientTopGlow glow() => tester.widget<AmbientTopGlow>(find.byType(AmbientTopGlow));
    final ds = tester.element(find.byType(AmbientTopGlow)).dsColors;

    // Tab Hôm nay đang ở đỉnh danh sách: vầng sáng đầy đủ, màu thương hiệu, AppBar trong suốt.
    expect(glow().color, ds.brand.color);
    expect(glow().opacityListenable!.value, 1.0);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);

    // Đảo hướng trước khi vầng tắt hẳn. Nền phải bám đúng vị trí cuộn, không chạy theo bộ đếm giờ.
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (final offset in [60.0, 90.0, 30.0, 0.0]) {
      scroll.jumpTo(offset);
      await tester.pumpAndSettle();
      expect(glow().opacityListenable!.value, closeTo(1 - offset / 120, 0.001));
      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, offset == 0 ? Colors.transparent : null);
    }

    // Cuộn xuống quá 120 dp: vầng mờ dần về 0, nền dưới hoàn toàn phẳng.
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(glow().opacityListenable!.value, 0.0);

    // Cuộn về đỉnh rồi chuyển sang ngày hôm qua: màu vầng chuyển tông trung tính sectionTitle.
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(glow().opacityListenable!.value, 1.0);
    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expect(glow().color, ds.sectionTitle);

    // Sang tab Bổ sung: vầng sáng dịu tông xanh dương series2; sang tab Tôi: tắt vầng sáng trên nền phẳng.
    Finder gradientLayer() => find.descendant(
      of: find.byType(AmbientTopGlow),
      matching: find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
      ),
    );
    expect(gradientLayer(), findsOneWidget);
    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    expect(glow().color, ds.series2.color);
    expect(glow().opacity, 0.8);
    expect(glow().opacityListenable!.value, 1.0);
    expect(gradientLayer(), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
    await tester.tap(tabItem('Tôi'));
    await tester.pumpAndSettle();
    expect(glow().opacity, 0.0);
    expect(gradientLayer(), findsNothing);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, isNull);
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
