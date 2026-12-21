// Đặt lịch uống (PR 6.6a): EditScheduleViewModel và màn, dùng bản giả repository. Bảng cảnh báo vượt giới hạn với
// dữ liệu thật nằm ở test/schedule_reminders_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show ActivityLevel, Profile, Sex;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 29, 10);
final _today = dayKey(_now);

const _product = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

({EditScheduleViewModel vm, FakeScheduleRepository schedules}) _make({
  Schedule? existing,
  SettingsData settings = SettingsData.empty,
  String? day,
  List<Schedule> today = const [],
  List<Occurrence> occurrences = const [],
  List<Schedule>? upcoming,
  SupplementCatalog catalog = emptySupplementCatalog,
}) {
  final schedules = FakeScheduleRepository()..setDay(day ?? _today, (schedules: today, occurrences: occurrences));
  if (upcoming != null) schedules.setFrom(day ?? _today, upcoming);
  final vm = EditScheduleViewModel(
    schedules: schedules,
    supplements: FakeSupplementRepository(catalog),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    product: _product,
    existing: existing,
  );
  addTearDown(vm.dispose);
  return (vm: vm, schedules: schedules);
}

/// Mở màn Đặt/Sửa lịch từ một màn nền, để màn đóng được sau khi lưu hay xóa.
Future<void> _openScreen(WidgetTester tester, EditScheduleViewModel vm) async {
  await pumpScreen(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditScheduleScreen(viewModel: vm))),
          child: const Text('Mở'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở'));
  await tester.pumpAndSettle();
}

/// Lịch 21:00 đang sửa đã uống hôm nay (ngày thật, cho test màn).
EditScheduleViewModel _takenToday() {
  final day = dayKey(clock.now());
  const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
  return _make(existing: ex, day: day, today: [ex], occurrences: [Occurrence(9, day, OccurrenceStatus.taken, null)]).vm;
}

void main() {
  test('giờ mặc định là bữa chính đầu tiên đang bật; lịch đang sửa giữ giờ cũ', () {
    withClock(Clock.fixed(_now), () {
      expect(_make().vm.timeOfDay, const DayTimesSettings().breakfast);
      const noBreakfast = SettingsData(dayTimes: DayTimesSettings(hasBreakfast: false));
      expect(_make(settings: noBreakfast).vm.timeOfDay, const DayTimesSettings().lunch);
      const none = SettingsData(dayTimes: DayTimesSettings(hasBreakfast: false, hasLunch: false, hasDinner: false));
      expect(_make(settings: none).vm.timeOfDay, 10 * 60);
      const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
      expect(_make(existing: ex).vm.timeOfDay, 21 * 60);
    });
  });

  test('giờ mặc định bỏ qua bữa đã có lịch của sản phẩm; bữa nào cũng có thì bữa đầu (rà soát UX 04/12, mục 26)', () {
    withClock(Clock.fixed(_now), () {
      const meals = DayTimesSettings();
      Schedule at(int id, int productId, int minutes) => Schedule(id, productId, minutes, 1, '2026-11-01', null);

      expect(_make(today: [at(1, 4, meals.breakfast)]).vm.timeOfDay, meals.lunch);
      expect(_make(today: [at(1, 5, meals.breakfast)]).vm.timeOfDay, meals.breakfast, reason: 'sản phẩm khác');
      expect(
        _make(today: [at(1, 4, meals.breakfast), at(2, 4, meals.lunch), at(3, 4, meals.dinner)]).vm.timeOfDay,
        meals.breakfast,
      );

      // Bữa sáng còn đến hết hôm nay, bữa trưa bắt đầu từ ngày mai: đề xuất bữa tối.
      final ending = Schedule(1, 4, meals.breakfast, 1, '2026-11-01', nextDay(_today));
      final pending = Schedule(2, 4, meals.lunch, 1, nextDay(_today), null);
      expect(_make(today: [ending], upcoming: [ending, pending]).vm.timeOfDay, meals.dinner);

      // Lịch xuất hiện sau khi mở màn (vd. vừa lưu) không đổi giờ đang đề xuất.
      final opened = _make();
      opened.schedules.setDay(_today, (schedules: [at(1, 4, meals.breakfast)], occurrences: const []));
      expect(opened.vm.timeOfDay, meals.breakfast);
    });
  });

  test('lưu lịch mới từ hôm nay; sửa lịch cũ; kết thúc lịch; lỗi ghi trả lỗi', () async {
    await withClock(Clock.fixed(_now), () async {
      final added = _make();
      added.vm.setTimeOfDay(8 * 60);
      await added.vm.save.execute(1.5);
      expect(added.schedules.calls, ['add:4:480:1.5:$_today']);

      const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
      final edited = _make(existing: ex);
      await edited.vm.save.execute(1);
      await edited.vm.end.execute();
      expect(edited.schedules.calls, ['update:9:1260:1.0:$_today:w127:timed:remind:endnone', 'end:9:$_today']);

      edited.schedules.nextWriteError = const StorageException('đầy');
      await edited.vm.save.execute(1);
      expect(edited.vm.save.error, isTrue);
    });
  });

  test('chỉ báo áp dụng từ ngày mai khi hôm nay đã đánh dấu lịch; lịch chưa bắt đầu xóa là mất ngay', () async {
    await withClock(Clock.fixed(_now), () async {
      const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
      final fresh = _make(existing: ex, today: [ex]).vm;
      await fresh.save.execute(1);
      expect(fresh.appliesFromTomorrow, isFalse);
      await fresh.end.execute();
      expect(fresh.appliesFromTomorrow, isFalse);

      final taken = _make(
        existing: ex,
        today: [ex],
        occurrences: [Occurrence(9, _today, OccurrenceStatus.skipped, null)],
      ).vm;
      await taken.save.execute(1);
      expect(taken.appliesFromTomorrow, isTrue);
      await taken.end.execute();
      expect(taken.appliesFromTomorrow, isTrue);

      final next = Schedule(10, 4, 9 * 60, 1, nextDay(_today), null);
      final pending = _make(existing: next, upcoming: [next]).vm;
      await pending.save.execute(1);
      expect(pending.appliesFromTomorrow, isTrue);
      await pending.end.execute();
      expect(pending.appliesFromTomorrow, isFalse);
    });
  });

  test('xem trước theo ngày: lịch đã đánh dấu chỉ đổi từ ngày mai; sửa lịch chưa bắt đầu không tính trùng', () {
    withClock(Clock.fixed(_now), () {
      final tomorrow = nextDay(_today);
      Map<String, List<(int, int)>> rows(EditScheduleViewModel vm) => {
        for (final e in vm.previews(1).entries) e.key: [for (final s in e.value) (s.id, s.timeOfDay)],
      };
      const current = Schedule(9, 4, 480, 1, '2026-11-01', null);

      // Toàn lịch mỗi ngày, không lịch nào bắt đầu hay kết thúc sau ngày áp dụng: chỉ cần xét ngày áp dụng (lịch theo
      // thứ thì đủ 7 thứ, xem nhóm "lịch khác bắt đầu xa hơn 7 ngày").
      Map<String, List<(int, int)>> fromDay(String from, List<(int, int)> list) => {from: list};

      final added = _make(today: [current]).vm..setTimeOfDay(1260);
      expect(rows(added), fromDay(_today, [(9, 480), (-1, 1260)]));

      final taken = _make(
        existing: current,
        today: [current],
        occurrences: [Occurrence(9, _today, OccurrenceStatus.taken, null)],
      ).vm..setTimeOfDay(540);
      expect(rows(taken), fromDay(tomorrow, [(9, 540)]));

      // 08:00 đã đổi thành 09:00 từ ngày mai; sửa tiếp dòng 09:00 không cộng thêm dòng cũ hay chính nó.
      final old = Schedule(9, 4, 480, 1, '2026-11-01', tomorrow);
      final next = Schedule(10, 4, 540, 1, tomorrow, null);
      expect(rows(_make(existing: next, today: [old], upcoming: [old, next]).vm), fromDay(tomorrow, [(10, 540)]));

      // Lịch mới bắt đầu sau 3 ngày: xem trước từ ngày bắt đầu, lịch hết hạn trước đó không tính (rà soát dinh dưỡng
      // thể thao 11/12/2026, mục 5).
      final start = nextDay(nextDay(nextDay(_today)));
      final ending = Schedule(11, 4, 480, 1, '2026-11-01', start);
      final later = _make(today: [ending], upcoming: [ending]).vm
        ..setStartDay(start)
        ..setTimeOfDay(1260);
      expect(rows(later), fromDay(start, [(-1, 1260)]));
    });
  });

  test('giới hạn an toàn xét cả ngày mai: thay đổi chờ áp dụng làm vượt thì cảnh báo ngay khi thêm lịch', () {
    withClock(Clock.fixed(_now), () {
      final tomorrow = nextDay(_today);
      // Kẽm 15 mg mỗi viên: hôm nay 1 viên, từ ngày mai 2 viên; thêm 1 viên thì ngày mai 45 mg (giới hạn 40 mg).
      final old = Schedule(1, 4, 480, 1, '2026-11-01', tomorrow);
      final next = Schedule(2, 4, 480, 2, tomorrow, null);
      final vm = _make(
        today: [old],
        upcoming: [old, next],
        settings: const SettingsData(
          profile: Profile(
            ageYears: 30,
            sex: Sex.male,
            heightCm: 170,
            weightKg: 65,
            activityLevel: ActivityLevel.active,
          ),
        ),
        catalog: (
          products: [summarizeProduct(product: _product, boxes: const [], recentDoses14Days: const [], now: _now)],
          ingredients: const {
            4: [
              ProductIngredient(
                id: 1,
                productId: 4,
                nutrientId: 'zinc',
                freeName: null,
                form: 'unknown',
                amountPerServing: 15,
                unit: 'mg',
                labelAmount: 15,
                labelUnit: 'mg',
                isCompound: false,
                origin: IngredientOrigin.manual,
                confirmed: true,
              ),
            ],
          },
        ),
      ).vm;
      expect([for (final f in vm.ulFlags(1)) (f.nutrientId, f.amount)], [('zinc', 45.0)]);
    });
  });

  group('lịch khác bắt đầu xa hơn 7 ngày (rà soát luồng 21/12, mục 1)', () {
    ProductIngredient zinc(int product, double mg) => ProductIngredient(
      id: product,
      productId: product,
      nutrientId: 'zinc',
      freeName: null,
      form: 'unknown',
      amountPerServing: mg,
      unit: 'mg',
      labelAmount: mg,
      labelUnit: 'mg',
      isCompound: false,
      origin: IngredientOrigin.manual,
      confirmed: true,
    );
    const other = Product(5, 'Kẽm 30', CountUnit.tablet, 1);
    // Hôm nay 29/11. Sản phẩm khác 30 mg kẽm mỗi ngày từ thứ ba 08/12; thêm 15 mg thì từ 08/12 là 45 mg (giới hạn 40).
    const later = Schedule(1, 5, 480, 1, '2026-12-08', null);
    EditScheduleViewModel make() => _make(
      upcoming: const [later],
      settings: const SettingsData(
        profile: Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
      ),
      catalog: (
        products: [
          summarizeProduct(product: _product, boxes: const [], recentDoses14Days: const [], now: _now),
          summarizeProduct(product: other, boxes: const [], recentDoses14Days: const [], now: _now),
        ],
        ingredients: {
          4: [zinc(4, 15)],
          5: [zinc(5, 30)],
        },
      ),
    ).vm;

    test('lịch mới từ hôm nay vẫn báo vượt vào ngày lịch kia bắt đầu', () {
      withClock(Clock.fixed(_now), () {
        final vm = make();
        expect([for (final f in vm.ulFlags(1)) (f.nutrientId, f.amount)], [('zinc', 45.0)]);
        expect(vm.previews(1).keys, containsAll([_today, '2026-12-08']));
      });
    });

    test('đặt lịch mới bắt đầu ngày nào cũng cho cùng cảnh báo', () {
      withClock(Clock.fixed(_now), () {
        final vm = make()..setStartDay('2026-12-08');
        expect([for (final f in vm.ulFlags(1)) f.nutrientId], ['zinc']);
      });
    });

    test('lịch mới kết thúc trước ngày lịch kia bắt đầu thì không báo', () {
      withClock(Clock.fixed(_now), () {
        final vm = make()..setEndDay('2026-12-07');
        expect(vm.ulFlags(1), isEmpty);
      });
    });

    test('lịch mới chỉ chủ nhật: xét chủ nhật đầu tiên sau khi lịch kia bắt đầu', () {
      withClock(Clock.fixed(_now), () {
        final vm = make()..setWeekly(true);
        for (var i = 0; i < 7; i++) {
          final on = vm.effectiveWeekdays & (1 << i) != 0 && vm.effectiveWeekdays != allWeekdays;
          if (on != (i == 6)) vm.toggleWeekday(i);
        }
        expect(vm.effectiveWeekdays, 1 << 6);
        expect([for (final f in vm.ulFlags(1)) f.nutrientId], ['zinc']);
        expect(vm.previews(1).keys, contains('2026-12-13'));
      });
    });
  });

  test('báo trùng giờ chỉ khi hai khoảng ngày có ngày cùng chạy (rà soát luồng 21/12/2026, mục 6)', () {
    withClock(Clock.fixed(_now), () {
      // Hôm nay 29/11. Lịch 08:00 mỗi ngày từ thứ ba 08/12.
      const later = Schedule(1, 4, 480, 1, '2026-12-08', null);
      final vm = _make(upcoming: const [later]).vm..setTimeOfDay(480);
      expect(vm.duplicate, later, reason: 'không ngày kết thúc: từ 08/12 uống hai lần');
      vm.setEndDay('2026-12-07');
      expect(vm.duplicate, isNull, reason: 'hết 07/12, trước khi lịch kia bắt đầu');
      vm.setEndDay('2026-12-08');
      expect(vm.duplicate, later);

      // Lịch thứ hai từ 08/12 đến hết 09/12 (thứ ba, thứ tư): giao nhau nhưng không có thứ hai nào.
      const monday = Schedule(2, 4, 480, 1, '2026-12-08', '2026-12-10', weekdays: 1);
      final other = _make(upcoming: const [monday]).vm..setTimeOfDay(480);
      expect(other.duplicate, isNull);
    });
  });

  test('cảnh báo khi lưu lịch chỉ gồm chất của sản phẩm đang lưu', () {
    withClock(Clock.fixed(_now), () {
      ProductIngredient ing(int product, String nutrient, double amount, String unit) => ProductIngredient(
        id: product,
        productId: product,
        nutrientId: nutrient,
        freeName: null,
        form: 'unknown',
        amountPerServing: amount,
        unit: unit,
        labelAmount: amount,
        labelUnit: unit,
        isCompound: false,
        origin: IngredientOrigin.manual,
        confirmed: true,
      );
      const other = Product(5, 'Vitamin D cao', CountUnit.tablet, 1);
      // Sản phẩm khác đã có lịch 150 µg vitamin D mỗi ngày (giới hạn 100 µg).
      const otherSchedule = Schedule(1, 5, 480, 1, '2026-11-01', null);
      final vm = _make(
        today: [otherSchedule],
        settings: const SettingsData(
          profile: Profile(
            ageYears: 30,
            sex: Sex.male,
            heightCm: 170,
            weightKg: 65,
            activityLevel: ActivityLevel.active,
          ),
        ),
        catalog: (
          products: [
            summarizeProduct(product: _product, boxes: const [], recentDoses14Days: const [], now: _now),
            summarizeProduct(product: other, boxes: const [], recentDoses14Days: const [], now: _now),
          ],
          ingredients: {
            4: [ing(4, 'zinc', 15, 'mg')],
            5: [ing(5, 'vitD', 150, 'ug')],
          },
        ),
      ).vm;
      expect(vm.ulFlags(1), isEmpty, reason: 'kẽm 15 mg chưa vượt; vitamin D không thuộc sản phẩm đang lưu');
      expect([for (final f in vm.ulFlags(3)) f.nutrientId], ['zinc']);
    });
  });

  testWidgets('màn: lặp theo thứ mà khoảng ngày không có thứ đó thì báo dưới Kết thúc, không lưu (rà soát 21/12)', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final made = _make();
      final vm = made.vm..setWeekly(true);
      for (var i = 0; i < 7; i++) {
        if (((vm.weekdays >> i) & 1 == 1) != (i == 0)) vm.toggleWeekday(i);
      }
      // Hôm nay chủ nhật 29/11, kết thúc cùng ngày, chỉ thứ hai.
      vm.setEndDay(_today);
      await _openScreen(tester, vm);
      const message = 'Không có thứ hai trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.';
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(made.schedules.calls, isEmpty);
      expect(find.byType(EditScheduleScreen), findsOneWidget);

      vm.toggleWeekday(6);
      await tester.pump();
      expect(find.text(message), findsNothing);
    });
  });

  testWidgets('màn: lịch đã đánh dấu hôm nay, lưu xong báo lịch mới áp dụng từ ngày mai', (tester) async {
    await _openScreen(tester, _takenToday());
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(EditScheduleScreen), findsNothing);
    expect(find.text('Lịch mới áp dụng từ ngày mai.'), findsOneWidget);
  });

  testWidgets('màn: lịch đã đánh dấu hôm nay, xóa xong báo lịch kết thúc từ ngày mai', (tester) async {
    await _openScreen(tester, _takenToday());
    await tester.tap(find.text('Xóa lịch này'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa lịch'));
    await tester.pumpAndSettle();
    expect(find.byType(EditScheduleScreen), findsNothing);
    expect(find.text('Lịch kết thúc từ ngày mai.'), findsOneWidget);
  });

  testWidgets('màn: lượng ≤ 0 báo lỗi dưới ô; lưu lỗi mở hộp thoại và ở lại', (tester) async {
    final (:vm, :schedules) = _make();
    await pumpScreen(tester, EditScheduleScreen(viewModel: vm));
    expect(find.text('Đặt lịch'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '0');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Lượng phải lớn hơn 0.'), findsOneWidget);

    schedules.nextWriteError = const StorageException('lỗi');
    await tester.enterText(find.byType(TextField).last, '1');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt lịch'), findsOneWidget);
  });
}
