// Nút Quay lại.
// (Tách từ `audit_ux_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/onboarding_flow.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import '../helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

int _tab(WidgetTester tester) => tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).selectedIndex;

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('B. Nút Quay lại', () {
    testWidgets('màn chính: Quay lại ở tab khác thì về Hôm nay', (tester) async {
      final state = await _readyState(pack);
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      for (final tab in ['Bổ sung', 'Tôi']) {
        await tester.tap(tabItem(tab));
        await tester.pumpAndSettle();
        expect(_tab(tester), isNot(0));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_tab(tester), 0, reason: tab);
        expect(find.byType(HomeScreen), findsOneWidget);
      }
    });

    testWidgets('onboarding: Quay lại ở bước Điều kiện thì về Chào mừng', (tester) async {
      final state = testApp(pack: pack, repo: memoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await pumpApp(tester, state, OnboardingFlow(viewModel: testOnboardingViewModel(state)));
      final start = find.text('Bắt đầu');
      await tester.scrollUntilVisible(start, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.text('1/3'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('1/3'), findsNothing);
      expect(find.text('Bắt đầu', skipOffstage: false), findsOneWidget);
    });

    testWidgets('form đã sửa: hỏi "Bỏ thay đổi?"; Ở lại giữ dữ liệu, Bỏ thay đổi thì đóng; chưa sửa thì đóng ngay', (
      tester,
    ) async {
      final state = await _readyState(pack);
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ghi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Món ăn').last);
      await tester.pumpAndSettle();
      Future<void> openLabel() async {
        await tester.tap(find.text('Nhập theo nhãn'));
        await tester.pumpAndSettle();
      }

      await openLabel();
      final nameField = find.byType(TextFormField).first;
      expect(nameField, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsNothing, reason: 'chưa sửa thì đóng ngay');
      expect(find.byType(TextFormField), findsNothing);

      await openLabel();
      await tester.enterText(find.byType(TextFormField).first, 'Bánh quy');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('Bánh quy'), findsOneWidget);

      await closeDialog(tester);
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget, reason: 'nút ✕ trên thanh tiêu đề cũng hỏi');
      await tester.tap(find.text('Bỏ thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Bánh quy'), findsNothing);
      expect((await state.dayData()).foods, isEmpty);
    });
  });
}
