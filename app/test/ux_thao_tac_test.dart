// Rút ngắn thao tác (đặc tả ux-thao-tac-2026-12-18): đánh dấu bù cả một ngày, nút chính "Đặt lịch" khi chưa có lịch,
// mở thẳng biểu mẫu Thêm hộp, điền sẵn số phút buổi tập, số viên của hộp đầu từ thư viện nhãn, đánh dấu lần quá giờ
// ngay trên thẻ Lần uống ở Hôm nay.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show Profile, Sex, WorkoutEntry;
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show RadioRow;
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';
import 'package:wholewell/ui/schedule/view_models/unmarked_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/unmarked_doses_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_boxes_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_boxes_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../testing/fakes/fake_activity_repository.dart';
import '../testing/fakes/fake_dsld_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ bảy 05/12/2026 19:30.
final _now = DateTime(2026, 12, 5, 19, 30);
const _day = '2026-12-04';
const _day2 = '2026-12-03';

const _a = Product(4, 'Sản phẩm A', CountUnit.tablet, 1);
const _b = Product(5, 'Sản phẩm B', CountUnit.capsule, 1);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 40,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

void main() {
  group('mục 1: đánh dấu bù cả một ngày', () {
    testWidgets(
      'ngày có từ 2 lần: "Đã uống cả 3" ghi mọi lần đúng giờ lịch trong một lần gọi; ngày 1 lần thì không có nút',
      (tester) async {
        await withClock(Clock.fixed(_now), () async {
          const s8 = Schedule(1, 4, 8 * 60, 1, '2026-11-01', null);
          const s12 = Schedule(2, 5, 12 * 60, 1, '2026-11-01', null);
          const s20 = Schedule(3, 4, 20 * 60, 1, '2026-11-01', null);
          final schedules = FakeScheduleRepository()
            ..setUnmarked(const [
              (schedule: s8, day: _day),
              (schedule: s12, day: _day),
              (schedule: s20, day: _day),
              (schedule: s8, day: '2026-12-03'),
            ]);
          final doses = FakeSupplementDoseRepository();
          final vm = UnmarkedDosesViewModel(
            schedules: schedules,
            supplements: FakeSupplementRepository((products: [_summary(_a), _summary(_b)], ingredients: const {})),
            journalDay: FakeJournalDayRepository(),
            doses: doses,
            pack: testPack,
          );
          addTearDown(vm.dispose);
          await pumpScreen(tester, UnmarkedDosesScreen(viewModel: vm));
          expect(find.text('Đã uống cả 3'), findsOneWidget);
          expect(find.textContaining('Đã uống cả'), findsOneWidget, reason: 'ngày 03/12 chỉ có một lần');
          expect(find.bySemanticsLabel('Đánh dấu đã uống cả 3 lần của Hôm qua, thứ sáu 04/12'), findsOneWidget);

          await tester.tap(find.text('Đã uống cả 3'));
          await tester.pumpAndSettle();
          expect(doses.calls, ['takeAll:1,2,3:giờ lịch:ask']);
          expect(find.text('Đã ghi 3 lần uống'), findsOneWidget);
          expect(find.text('Hoàn tác'), findsOneWidget);
        });
      },
    );

    test('CSDL thật: mỗi lần ghi đúng giờ lịch của nó, trừ kho, đánh dấu; Hoàn tác gỡ cả nhóm, trả kho', () async {
      final app = testApp();
      final j = app.journal;
      final pid = await j.addProduct('Sản phẩm A', CountUnit.tablet, 1);
      await j.addBox(pid, 40);
      for (final t in [8 * 60, 12 * 60, 20 * 60]) {
        await j.addSchedule(pid, t, 1, validFrom: '2026-11-01');
      }
      final items = [for (final s in await j.schedulesOn(_day)) (schedule: s, day: _day)];
      final res = await app.supplementDoseRepository.recordScheduledDoses(
        items: items,
        at: DateTime(2026, 12, 4, 8),
        atScheduleTime: true,
      );
      final feedback = ((res as Ok<DoseLogOutcome?>).value! as DoseLogged).feedback;
      final doses = await j.dosesOn(_day);
      expect([for (final d in doses) (d.at.hour, d.at.minute)]..sort((x, y) => x.$1 - y.$1), [
        (8, 0),
        (12, 0),
        (20, 0),
      ]);
      expect((await j.occurrencesOn(_day)).length, 3);
      expect((await j.listProducts()).single.validRemaining, 37);

      await app.journalDayRepository.deleteDoses(feedback.savedDoseIds);
      expect(await j.dosesOn(_day), isEmpty);
      expect(await j.occurrencesOn(_day), isEmpty);
      expect((await j.listProducts()).single.validRemaining, 40);
    });

    testWidgets('trợ năng: chạm Semantics vào nút "Đã uống cả 3" ghi cả 3 lần', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        const s8 = Schedule(1, 4, 8 * 60, 1, '2026-11-01', null);
        const s12 = Schedule(2, 5, 12 * 60, 1, '2026-11-01', null);
        const s20 = Schedule(3, 4, 20 * 60, 1, '2026-11-01', null);
        final schedules = FakeScheduleRepository()
          ..setUnmarked(const [(schedule: s8, day: _day), (schedule: s12, day: _day), (schedule: s20, day: _day)]);
        final doses = FakeSupplementDoseRepository();
        final vm = UnmarkedDosesViewModel(
          schedules: schedules,
          supplements: FakeSupplementRepository((products: [_summary(_a), _summary(_b)], ingredients: const {})),
          journalDay: FakeJournalDayRepository(),
          doses: doses,
          pack: testPack,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, UnmarkedDosesScreen(viewModel: vm));
        final handle = tester.ensureSemantics();
        await tester.pump();
        tester.semantics.tap(find.semantics.byLabel('Đánh dấu đã uống cả 3 lần của Hôm qua, thứ sáu 04/12'));
        await tester.pumpAndSettle();
        handle.dispose();
        expect(doses.calls, ['takeAll:1,2,3:giờ lịch:ask']);
        expect(find.text('Đã ghi 3 lần uống'), findsOneWidget);
      });
    });

    testWidgets('đang ghi một dòng của ngày A: nút ngày của ngày B vẫn bật; chạm vào thì bỏ qua', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1200));
      await withClock(Clock.fixed(_now), () async {
        const s8 = Schedule(1, 4, 8 * 60, 1, '2026-11-01', null);
        const s12 = Schedule(2, 5, 12 * 60, 1, '2026-11-01', null);
        const s20 = Schedule(3, 4, 20 * 60, 1, '2026-11-01', null);
        final schedules = FakeScheduleRepository()
          ..setUnmarked(const [
            (schedule: s8, day: _day),
            (schedule: s12, day: _day),
            (schedule: s8, day: _day2),
            (schedule: s20, day: _day2),
          ]);
        final gate = Completer<void>();
        final doses = FakeSupplementDoseRepository()..gate = gate.future;
        final vm = UnmarkedDosesViewModel(
          schedules: schedules,
          supplements: FakeSupplementRepository((products: [_summary(_a), _summary(_b)], ingredients: const {})),
          journalDay: FakeJournalDayRepository(),
          doses: doses,
          pack: testPack,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, UnmarkedDosesScreen(viewModel: vm));

        final dayABulk = find.descendant(of: find.byKey(const ValueKey(_day)), matching: find.byType(FilledButton));
        final dayBBulk = find.descendant(of: find.byKey(const ValueKey(_day2)), matching: find.byType(FilledButton));
        final rowA1 = find.byKey(const ValueKey((1, _day)));
        await tester.tap(find.descendant(of: rowA1, matching: find.widgetWithText(FilledButton, 'Đã uống')));
        await tester.pump();

        expect(tester.widget<FilledButton>(dayABulk).onPressed, isNotNull);
        expect(tester.widget<FilledButton>(dayBBulk).onPressed, isNotNull);
        expect(find.descendant(of: rowA1, matching: find.byType(CircularProgressIndicator)), findsOneWidget);

        await tester.tap(dayBBulk);
        await tester.tap(dayABulk);
        await tester.pump();
        expect(doses.calls, ['take:1:$_day:08:00:ask']);

        gate.complete();
        await tester.pumpAndSettle();
      });
    });

    testWidgets('đang ghi cả ngày A: chỉ nút ngày A quay; các dòng của A tắt nhưng không quay; ngày B không đổi', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 1200));
      await withClock(Clock.fixed(_now), () async {
        const s8 = Schedule(1, 4, 8 * 60, 1, '2026-11-01', null);
        const s12 = Schedule(2, 5, 12 * 60, 1, '2026-11-01', null);
        const s20 = Schedule(3, 4, 20 * 60, 1, '2026-11-01', null);
        final schedules = FakeScheduleRepository()
          ..setUnmarked(const [
            (schedule: s8, day: _day),
            (schedule: s12, day: _day),
            (schedule: s8, day: _day2),
            (schedule: s20, day: _day2),
          ]);
        final gate = Completer<void>();
        final doses = FakeSupplementDoseRepository()..gate = gate.future;
        final vm = UnmarkedDosesViewModel(
          schedules: schedules,
          supplements: FakeSupplementRepository((products: [_summary(_a), _summary(_b)], ingredients: const {})),
          journalDay: FakeJournalDayRepository(),
          doses: doses,
          pack: testPack,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, UnmarkedDosesScreen(viewModel: vm));

        final dayAKey = find.byKey(const ValueKey(_day));
        final dayABulk = find.descendant(of: dayAKey, matching: find.byType(FilledButton));
        final dayBBulk = find.descendant(of: find.byKey(const ValueKey(_day2)), matching: find.byType(FilledButton));
        await tester.tap(dayABulk);
        await tester.pump();

        expect(tester.widget<FilledButton>(dayABulk).onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.descendant(of: dayAKey, matching: find.byType(CircularProgressIndicator)), findsOneWidget);

        for (final id in [1, 2]) {
          final row = find.byKey(ValueKey((id, _day)));
          expect(find.descendant(of: row, matching: find.byType(CircularProgressIndicator)), findsNothing);
          for (final b in tester.widgetList<FilledButton>(
            find.descendant(of: row, matching: find.byType(FilledButton)),
          )) {
            expect(b.onPressed, isNull);
          }
          for (final b in tester.widgetList<OutlinedButton>(
            find.descendant(of: row, matching: find.byType(OutlinedButton)),
          )) {
            expect(b.onPressed, isNull);
          }
        }

        expect(tester.widget<FilledButton>(dayBBulk).onPressed, isNotNull);
        final rowB1 = find.byKey(const ValueKey((1, _day2)));
        for (final b in tester.widgetList<FilledButton>(
          find.descendant(of: rowB1, matching: find.byType(FilledButton)),
        )) {
          expect(b.onPressed, isNotNull);
        }

        await tester.tap(dayBBulk);
        await tester.tap(find.descendant(of: rowB1, matching: find.widgetWithText(FilledButton, 'Đã uống')));
        await tester.pump();
        expect(doses.calls, ['takeAll:1,2:giờ lịch:ask']);

        gate.complete();
        await tester.pumpAndSettle();
      });
    });
  });

  group('mục 3: Chi tiết sản phẩm', () {
    Future<void> pumpDetail(WidgetTester tester, List<Schedule> schedules) async {
      final supplements = FakeSupplementRepository((products: [_summary(_a)], ingredients: const {}))
        ..setDetail(const ProductDetail(product: _a, ingredients: [], boxes: []));
      final today = dayKey(clock.now());
      final vm = ProductDetailViewModel(
        productId: _a.id,
        supplements: supplements,
        schedules: FakeScheduleRepository()
          ..setDay(today, (schedules: schedules, occurrences: const []))
          ..setFrom(today, schedules),
        settings: FakeSettingsRepository(SettingsData.empty),
        dsld: FakeDsldRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    }

    testWidgets('chưa có lịch: nút chính "Đặt lịch", "Ghi lần uống" là nút phụ', (tester) async {
      await pumpDetail(tester, const []);
      expect(find.widgetWithText(FilledButton, 'Đặt lịch'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Ghi lần uống'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Ghi lần uống'), findsNothing);
    });

    testWidgets('có lịch: nút chính "Ghi lần uống" như trước', (tester) async {
      await pumpDetail(tester, const [Schedule(1, 4, 8 * 60, 1, '2026-11-01', null)]);
      expect(find.widgetWithText(FilledButton, 'Ghi lần uống'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đặt lịch'), findsNothing);
    });
  });

  group('mục 4: Thêm hộp', () {
    test('đường dẫn mở thẳng biểu mẫu thuộc nhánh màn chính', () {
      expect(AppRoutes.productBoxAdd(4), '/product/4/add-box');
      expect(isHomeLocation(AppRoutes.productBoxAdd(4)), isTrue);
    });

    testWidgets('màn Thêm hộp mở thẳng biểu mẫu; Lưu thì đóng, thấy "Đã thêm hộp."', (tester) async {
      final supplements = FakeSupplementRepository((products: [_summary(_a)], ingredients: const {}))
        ..setDetail(const ProductDetail(product: _a, ingredients: [], boxes: []));
      final vm = ProductBoxesViewModel(supplements: supplements, productId: _a.id);
      addTearDown(vm.dispose);
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push<void>(MaterialPageRoute(builder: (_) => ProductBoxAddScreen(viewModel: vm))),
              child: const Text('Mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm hộp'), findsOneWidget);
      expect(find.text('Sản phẩm A'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '60');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductBoxAddScreen), findsNothing);
      expect(find.text('Đã thêm hộp.'), findsOneWidget);
      expect(supplements.calls.last, 'addBox:4:60.0:null');
    });
  });

  group('mục 5: điền sẵn số phút buổi tập', () {
    testWidgets('chọn hoạt động đã ghi: số phút lần trước; đã gõ thì giữ; chưa ghi lần nào thì giữ 30', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 6000));
      final acts = testPack.activities.values.toList();
      final walk = acts.first;
      final run = acts[1];
      final repo = FakeJournalDayRepository()..lastMinutes = {walk.code: 45};
      final vm = WorkoutLogViewModel(
        journalDay: repo,
        activities: FakeActivityRepository(),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 5)),
        settings: FakeSettingsRepository(
          const SettingsData(profile: Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 68)),
        ),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      final minutes = find.widgetWithText(TextField, 'Thời lượng');
      String text() => tester.widget<TextField>(minutes).controller!.text;
      expect(text(), '30');

      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == run.code));
      await tester.pumpAndSettle();
      expect(text(), '30', reason: 'chưa ghi lần nào');

      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == walk.code));
      await tester.pumpAndSettle();
      expect(text(), '45');

      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == run.code));
      await tester.pumpAndSettle();
      expect(text(), '30', reason: 'chưa tự gõ thì đổi sang hoạt động chưa ghi đưa về 30');

      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == walk.code));
      await tester.pumpAndSettle();
      expect(text(), '45');

      await tester.enterText(minutes, '20');
      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == run.code));
      await tester.pumpAndSettle();
      await tester.tap(find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == walk.code));
      await tester.pumpAndSettle();
      expect(text(), '20', reason: 'đã gõ thì không ghi đè');
    });

    test('CSDL thật: số phút của lần ghi gần nhất theo giờ bắt đầu', () async {
      final j = testApp().journal;
      expect(await j.lastWorkoutMinutes('17190'), isNull);
      await j.addWorkout(DateTime(2026, 12, 3, 6), const WorkoutEntry(activityCode: '17190', minutes: 40));
      await j.addWorkout(DateTime(2026, 12, 1, 6), const WorkoutEntry(activityCode: '17190', minutes: 25));
      await j.addWorkout(DateTime(2026, 12, 4, 6), const WorkoutEntry(activityCode: '17200', minutes: 60));
      expect(await j.lastWorkoutMinutes('17190'), 40);
      expect(await j.lastWorkoutMinutes('17200'), 60);
    });
  });

  group('mục 6: số viên của hộp đầu từ thư viện nhãn', () {
    test('chỉ điền khi đơn vị là viên như đơn vị đếm gợi ý, hay trùng hẳn', () {
      double? box(double? q, String? u, CountUnit c) => DsldIngredientMapper.boxCountFromNetContents(q, u, c);
      expect(box(60, 'Tablet(s)', CountUnit.tablet), 60);
      expect(box(90, 'Vegetarian Capsule(s)', CountUnit.capsule), 90);
      expect(box(120, 'Softgel(s)', CountUnit.capsule), 120, reason: 'viên nang mềm và viên nang đều là viên');
      expect(box(30, 'Pack(s)', CountUnit.sachet), 30);
      expect(box(30, 'Pack(s)', CountUnit.tablet), isNull);
      expect(box(8, 'fl. Oz.', CountUnit.ml), isNull);
      expect(box(1, 'lbs', CountUnit.g), isNull);
      expect(box(300, 'g', CountUnit.g), isNull, reason: 'khối lượng không phải số đơn vị đếm của hộp');
      expect(box(60, 'ct', CountUnit.tablet), isNull);
      expect(box(null, null, CountUnit.tablet), isNull);
      expect(box(0, 'Tablet(s)', CountUnit.tablet), isNull);
    });

    test('ánh xạ sản phẩm: gợi ý số còn lại của hộp đầu', () {
      DsldMappedProduct map(double? qty, String? unit) => DsldIngredientMapper.mapProduct(
        DsldProductDetail(
          dsldId: 1,
          barcode: '123',
          productName: 'Kẽm 15',
          brandName: 'Hãng A',
          servingSize: '1 Tablet(s)',
          supplementForm: 'Tablet',
          suggestedUse: '',
          otherIngredients: '',
          facts: const [],
          netQuantity: qty,
          netUnit: unit,
        ),
        testPack,
      );
      expect(map(60, 'Tablet(s)').suggestedBoxRemaining, 60);
      expect(map(30, 'mL').suggestedBoxRemaining, isNull);
      expect(map(null, null).suggestedBoxRemaining, isNull);
    });
  });
}
