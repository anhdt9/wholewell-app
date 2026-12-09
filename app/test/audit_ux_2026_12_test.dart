// Sửa trải nghiệm theo rà soát 03/12/2026 (docs/specs/audit-ux-2026-12.md): A ghi nhiều lần uống một lúc, B nút Quay
// lại, C lúc mở app. D (thư viện món hỏng): test/ui/food/add_food_test.dart; E (đèn pin, khung ngắm):
// test/ui/supplements/scan_and_confirm_test.dart.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/onboarding_flow.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_onboarding_repository.dart';
import 'helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

IngredientDraft _ing(String nutrient, double mg) => IngredientDraft(
  nutrientId: nutrient,
  form: 'unknown',
  amountPerServing: mg,
  unit: 'mg',
  labelAmount: mg,
  labelUnit: 'mg',
  origin: IngredientOrigin.manual,
  confirmed: true,
);

/// Sản phẩm [name] có lịch 08:00.
Future<void> _scheduled(AppBootstrap state, String name, IngredientDraft ing, {String? expiry}) async {
  final pid = await state.createProductWithIngredientsAndBox(
    name: name,
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: [ing],
    initialBoxRemaining: 10,
    initialBoxExpiryMonth: expiry,
  );
  await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
}

int _tab(WidgetTester tester) => tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).selectedIndex;

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  final at0810 = DateTime(2026, 12, 3, 8, 10);

  group('A. Ghi nhiều lần uống một lúc', () {
    testWidgets('"Đã uống cả 2": một thông báo "Đã ghi 2 lần uống", Hoàn tác gỡ cả hai', (tester) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Kẽm 15', _ing('zinc', 15));
        await _scheduled(state, 'Vitamin C', _ing('vitC', 100));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(2));
        final snack = find.byType(SnackBar);
        expect(snack, findsOneWidget);
        expect(find.descendant(of: snack, matching: find.text('Đã ghi 2 lần uống')), findsOneWidget);

        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);
      });
    });

    testWidgets('có sản phẩm chỉ còn hộp hết hạn: hỏi một lần trước khi ghi; đóng hộp thoại thì không ghi lần nào', (
      tester,
    ) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Kẽm 15', _ing('zinc', 15));
        await _scheduled(state, 'Vitamin C', _ing('vitC', 100), expiry: '2020-01');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
        expect((await state.dayData()).doses, isEmpty, reason: 'chưa ghi lần nào trước khi trả lời');
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Không trừ'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(2));
        expect(find.text('Trừ vào hộp đã hết hạn?'), findsNothing, reason: 'chỉ hỏi một lần');
      });
    });

    testWidgets('cả nhóm làm vượt giới hạn: một bảng cảnh báo, không có thông báo nhỏ; Hoàn tác lần ghi gỡ cả nhóm', (
      tester,
    ) async {
      await withClock(Clock.fixed(at0810), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        await _scheduled(state, 'Magie A', _ing('magnesium', 200));
        await _scheduled(state, 'Magie B', _ing('magnesium', 200));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Magie vượt giới hạn an toàn'), findsAtLeastNWidgets(1));
        expect(find.byType(SnackBar), findsNothing);
        expect((await state.dayData()).doses, hasLength(2));

        await tester.tap(find.text('Hoàn tác lần ghi'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);
      });
    });
  });

  group('B. Nút Quay lại', () {
    testWidgets('màn chính: Quay lại ở tab khác thì về Hôm nay', (tester) async {
      final state = await _readyState(pack);
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      for (final tab in ['Bổ sung', 'Tôi']) {
        await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text(tab)));
        await tester.pumpAndSettle();
        expect(_tab(tester), isNot(0));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_tab(tester), 0, reason: tab);
        expect(find.byType(HomeScreen), findsOneWidget);
      }
    });

    testWidgets('onboarding: Quay lại ở bước Điều kiện thì về Chào mừng', (tester) async {
      final state = testApp(pack: pack, repo: InMemoryJournalRepository());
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

  group('C. Lúc mở app', () {
    testWidgets('màn đang tải: 300 ms đầu không có vòng xoay', (tester) async {
      final vm = DataStatusViewModel(
        status: DataStatus.loading,
        onboarding: FakeOnboardingRepository(),
        backup: FakeBackupRepository(),
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, DataStatusScreen(viewModel: vm), settle: false);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    test('màn chờ Android dùng màu nền của app ở cả chế độ sáng và tối', () {
      const res = 'android/app/src/main/res';
      String color(String dir) =>
          RegExp(r'<color name="ww_background">#FF([0-9A-F]{6})</color>')
              .firstMatch(File('$res/$dir/colors.xml').readAsStringSync())!
              .group(1)!;
      expect(color('values'), 'F7F9F8');
      expect(color('values-night'), '111413');
      for (final f in ['drawable/launch_background.xml', 'drawable-v21/launch_background.xml']) {
        expect(File('$res/$f').readAsStringSync(), contains('@color/ww_background'), reason: f);
      }
      for (final dir in ['values', 'values-night', 'values-v31', 'values-night-v31']) {
        final styles = File('$res/$dir/styles.xml').readAsStringSync();
        expect(styles, contains('<item name="android:windowBackground">@color/ww_background</item>'), reason: dir);
      }
      for (final dir in ['values-v31', 'values-night-v31']) {
        expect(
          File('$res/$dir/styles.xml').readAsStringSync(),
          contains('<item name="android:windowSplashScreenBackground">@color/ww_background</item>'),
          reason: dir,
        );
      }
    });
  });
}
