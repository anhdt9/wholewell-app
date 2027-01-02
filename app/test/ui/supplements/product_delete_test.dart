// Xóa thẳng sản phẩm đang dùng (đặc tả product-delete, bổ sung 29/12/2026): dòng ở nhóm Quản lý, hộp thoại nói đủ lịch,
// lần uống của cả nhà, xóa xong về màn trước; lịch sử của người nhà vẫn thấy lần đã uống; các lỗi.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 12, 29, 9, 30);
const _today = '2026-12-29';
const _d3 = Product(7, 'Vitamin D3', CountUnit.softgel, 1);

const _firstPart = 'Xóa Vitamin D3 cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được.';
const _hint = 'Nếu còn muốn dùng lại, hãy chọn Lưu trữ sản phẩm.';

Future<AppBootstrap> _state() async {
  final state = testApp(repo: memoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

FakeSupplementRepository _repo() =>
    FakeSupplementRepository()
      ..setDetail(const ProductDetail(product: _d3, ingredients: [], boxes: [StockBox(1, 7, 20, null)]));

ProductDetailViewModel _vm(FakeSupplementRepository supplements) {
  final vm = ProductDetailViewModel(
    productId: 7,
    supplements: supplements,
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(SettingsData.empty),
    dsld: FakeDsldRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Kéo hết cỡ để dòng cuối không nằm dưới nút ghim đáy, rồi chạm.
Future<void> _tapDelete(WidgetTester tester) async {
  final list = find.descendant(of: find.byType(ProductDetailScreen), matching: find.byType(Scrollable)).first;
  // Danh sách dựng dần: lần kéo đầu có thể chưa tới cuối thật.
  for (var i = 0; i < 3; i++) {
    await tester.drag(list, const Offset(0, -5000));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Xóa hẳn sản phẩm'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'xóa thẳng sản phẩm cả nhà đang dùng: hỏi kèm số lịch, số lần uống, gợi ý lưu trữ; Hủy thì giữ; xóa xong về tab Bổ '
    'sung; Hôm nay hết lần uống của nó, nhật ký và lịch sử của người nhà vẫn có lần đã uống',
    (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final state = await _state();
        final journal = state.journal;
        final d3 = await journal.addProduct('Vitamin D3', CountUnit.tablet, 1);
        final zinc = await journal.addProduct('Kẽm 15', CountUnit.tablet, 1);
        await journal.addBox(d3, 20, expiryMonth: '2027-08');
        // Bật và thêm Mẹ từ hôm qua: lần 09:00 hôm nay được tự trừ.
        final mom = await withClock(Clock.fixed(DateTime(2026, 12, 28, 9)), () async {
          await journal.setHouseholdEnabled(true);
          return journal.addHouseholdMember(const HouseholdMemberInput(name: 'Mẹ', color: 1));
        });
        final own = await journal.addSchedule(d3, 480, 1, validFrom: '2026-12-20');
        await journal.addSchedule(zinc, 1200, 1, validFrom: '2026-12-20');
        await journal.forMember(mom).addSchedule(d3, 540, 1, validFrom: _today);
        await journal.recordDose(
          DoseInput(
            at: DateTime(2026, 12, 29, 8),
            productId: d3,
            kind: DoseKind.scheduled,
            servings: 1,
            packVersion: testPack.version,
            lines: const [],
            occurrence: OccurrenceRef(own, _today),
          ),
        );
        await journal.deductDueMemberDoses(_now, packVersion: testPack.version);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await tester.tap(tabItem('Bổ sung'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Vitamin D3').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Vitamin D3').last);
        await tester.pumpAndSettle();

        await _tapDelete(tester);
        expect(find.text('Lưu trữ sản phẩm'), findsOneWidget, reason: 'đang dùng thì có cả hai dòng');
        expect(
          find.text(
            '$_firstPart\n\n2 lịch uống đang chạy sẽ dừng, kể cả của người nhà.\n\n'
            '2 lần uống đã ghi vẫn được giữ với tên Vitamin D3, lượng chất không đổi.\n\n$_hint',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Hủy'));
        await tester.pumpAndSettle();
        expect((await journal.productById(d3)).archived, isFalse, reason: 'Hủy thì không đổi gì');

        await _tapDelete(tester);
        await tester.tap(find.text('Xóa hẳn'));
        await tester.pumpAndSettle();
        expect(find.text('Đã xóa hẳn Vitamin D3'), findsOneWidget);
        expect(find.byType(ProductDetailScreen), findsNothing);
        expect(find.text('Vitamin D3'), findsNothing, reason: 'không còn trong danh sách');
        expect(find.text('Kẽm 15'), findsWidgets);
        expect(find.textContaining('Đã lưu trữ ('), findsNothing);
        expect([for (final s in await journal.schedulesOn(_today)) s.productId], [zinc]);

        final router = GoRouter.of(tester.element(find.byType(FloatingTabBar)));
        unawaited(router.push(AppRoutes.household));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Sản phẩm đã xóa'), 200, scrollable: find.byType(Scrollable).last);
        expect(find.text('Vitamin D3'), findsOneWidget, reason: 'lần Mẹ đã uống vẫn xem được');
        expect(find.byKey(const ValueKey('member-day-toggle')), findsNothing, reason: 'chỉ để xem');
        router.pop();
        await tester.pumpAndSettle();

        await openDiaryDay(tester);
        expect(find.textContaining('Vitamin D3'), findsWidgets, reason: 'lần uống của mình vẫn trong nhật ký');
      });
    },
  );

  testWidgets('chỉ lịch của mình, chưa uống: không nhắc người nhà, không có câu lần uống; chưa có gì thì còn hai câu', (
    tester,
  ) async {
    final supplements = _repo()..deleteSummary = (doses: 0, schedules: 1, memberSchedules: 0);
    usePhoneViewport(tester, size: const Size(400, 1600));
    await pumpScreen(tester, ProductDetailScreen(viewModel: _vm(supplements)));
    await _tapDelete(tester);
    expect(find.text('$_firstPart\n\n1 lịch uống đang chạy sẽ dừng.\n\n$_hint'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();

    supplements.deleteSummary = (doses: 0, schedules: 0, memberSchedules: 0);
    await _tapDelete(tester);
    expect(find.text('$_firstPart\n\n$_hint'), findsOneWidget);
    expect(supplements.calls, isEmpty);
  });

  testWidgets('đọc số lịch, lần uống lỗi: báo nhỏ, không hỏi; ghi lỗi: "Chưa lưu được", màn giữ nguyên', (
    tester,
  ) async {
    final supplements = _repo()..deleteSummaryError = const StorageException('hỏng');
    final vm = _vm(supplements);
    usePhoneViewport(tester, size: const Size(400, 1600));
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    await _tapDelete(tester);
    expect(find.text('Chưa đọc được dữ liệu.'), findsOneWidget);
    expect(find.text('Xóa hẳn sản phẩm?'), findsNothing);

    supplements.deleteSummaryError = null;
    ScaffoldMessenger.of(tester.element(find.byType(ProductDetailScreen))).clearSnackBars();
    await tester.pumpAndSettle();
    await _tapDelete(tester);
    supplements.nextWriteError = const StorageException('đầy');
    await tester.tap(find.text('Xóa hẳn'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    expect(supplements.calls, isEmpty);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(vm.detail?.product.name, 'Vitamin D3');
    expect(find.text('Xóa hẳn sản phẩm'), findsOneWidget);
  });

  testWidgets('360 dp, chữ 200%: hộp thoại đủ bốn câu không tràn, hai nút bấm được', (tester) async {
    final supplements = _repo()..deleteSummary = (doses: 14, schedules: 2, memberSchedules: 1);
    usePhoneViewport(tester, size: const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpScreen(tester, ProductDetailScreen(viewModel: _vm(supplements)));
    await _tapDelete(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Hủy').hitTestable(), findsOneWidget);
    expect(find.text('Xóa hẳn').hitTestable(), findsOneWidget);
  });
}
