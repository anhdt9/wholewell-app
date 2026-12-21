// Tab Hôm nay và nút đổi ngày (PR 6.8d): ViewModel và màn, dùng bản giả repository. Luồng thật (nút nước nhanh, mở
// Chi tiết chất, nhắc tuổi, lần uống kế tiếp) nằm ở các test dùng `pumpWholeWellApp`.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart'
    show
        DriftJournalRepository,
        JournalStorageException,
        OnboardingStep,
        memoryJournalRepository,
        memoryJournalDatabase;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/nutrient_group_list.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 30, 9, 15);
const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);
const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

class _Fakes {
  _Fakes({SettingsData settings = const SettingsData(profile: _profile)}) : settings = FakeSettingsRepository(settings);

  final FakeSettingsRepository settings;
  final journal = FakeJournalDayRepository();
  final schedules = FakeScheduleRepository();
  final supplements = FakeSupplementRepository((
    products: [
      const ProductSummary(
        product: _zinc,
        validRemaining: 30,
        expiredRemaining: 0,
        nearestExpiryMonth: null,
        estimatedDaysLeft: null,
        isLowStock: false,
      ),
    ],
    ingredients: const <int, List<ProductIngredient>>{},
  ));
  final backup = FakeBackupRepository();
  final notifications = FakeNotificationService();
  final viewedDay = InMemoryViewedDayRepository(initialDay: _now);

  TodayViewModel vm() {
    final vm = TodayViewModel(
      viewedDay: viewedDay,
      journalDay: journal,
      settings: settings,
      schedules: schedules,
      supplements: supplements,
      doses: FakeSupplementDoseRepository(),
      backup: backup,
      notifications: notifications,
      pack: testPack,
    );
    addTearDown(vm.dispose);
    return vm;
  }
}

/// Lần đọc món kế tiếp lỗi.
class _FailingFoodsRepo extends DriftJournalRepository {
  _FailingFoodsRepo() : super(memoryJournalDatabase());

  bool failNext = false;
  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) async {
    if (failNext) {
      failNext = false;
      throw const JournalStorageException('SqliteException(5)');
    }
    return super.foodsBetween(fromDay, toDay);
  }
}

/// Đọc món chờ [gate] mở: dựng lúc ngày mới đang tải.
class _SlowFoodsRepo extends DriftJournalRepository {
  _SlowFoodsRepo() : super(memoryJournalDatabase());

  Completer<void>? gate;
  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) async {
    await gate?.future;
    return super.foodsBetween(fromDay, toDay);
  }
}

void main() {
  test('về hôm nay: đang xem ngày khác thì resetToToday về ngày hôm nay', () async {
    await withClock(Clock.fixed(_now), () async {
      final vm = _Fakes().vm();
      vm.setDay(DateTime(2026, 11, 28));
      expect(vm.viewingToday, isFalse);
      vm.resetToToday();
      expect((vm.viewingToday, vm.day), (true, DateTime(2026, 11, 30)));
    });
  });

  test('đổi ngày mà nước đọc xong sau cùng thì báo cả màn, không kẹt nội dung ngày cũ (rà soát UX 04/12)', () {
    final f = _Fakes();
    final yesterday = DateTime(2026, 11, 29);
    f.journal.loadingWaterDays.add(yesterday);
    final vm = f.vm();
    var changes = 0;
    vm
      ..addListener(() => changes++)
      ..setDay(yesterday);
    expect(vm.loaded, isFalse);
    final before = changes;
    f.journal.finishWaterLoading(yesterday);
    expect(vm.loaded, isTrue);
    expect(changes, before + 1);
  });

  test('lịch chỉ khi xem hôm nay: lần chưa đánh dấu, tên sản phẩm; báo cáo cần hồ sơ', () async {
    await withClock(Clock.fixed(_now), () async {
      final f = _Fakes();
      f.schedules.setDay('2026-11-30', (
        schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null), Schedule(2, 4, 1200, 1, '2026-11-01', null)],
        occurrences: const [Occurrence(1, '2026-11-30', OccurrenceStatus.skipped, null)],
      ));
      final vm = f.vm();
      expect([for (final s in vm.pendingSchedules) s.id], [2]);
      expect(vm.productOf(4)?.name, 'Kẽm 15');
      expect(vm.report, isNotNull);

      vm.setDay(DateTime(2026, 11, 29));
      expect(vm.todaySchedules, isEmpty);

      f.settings.data = SettingsData.empty;
      expect(vm.report, isNull);
    });
  });

  test(
    'nhóm vi chất: tên sản phẩm lấy từ kho, chỉ tính lại khi đổi lọc hay dữ liệu; natri cho thẻ Đường và muối',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final f = _Fakes();
        f.journal.setDay(
          _now,
          DayJournalData(
            foods: [
              FoodEntry(
                id: 1,
                at: DateTime(2026, 11, 30, 7),
                day: '2026-11-30',
                meal: Meal.breakfast,
                name: 'Phở bò',
                foodRef: 'usda:1',
                portionUnit: 'tô',
                portionQty: 1,
                labelBasisQty: null,
                labelBasisUnit: null,
                addedSugarKnown: true,
                packVersion: 'test',
                lines: const [
                  IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 3}),
                  IntakeLine(nutrientId: 'sodium', source: IntakeSource.food, amounts: {'sodium': 1200}),
                ],
              ),
            ],
            doses: [
              DoseEntry(
                id: 1,
                at: DateTime(2026, 11, 30, 8),
                day: '2026-11-30',
                productId: 4,
                name: null,
                kind: DoseKind.scheduled,
                servings: 1,
                packVersion: 'test',
                lines: const [
                  IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 15}),
                ],
                deductions: const [],
              ),
            ],
            workouts: const [],
            last7: const [],
            workouts7: const [],
          ),
        );
        final vm = f.vm();
        final all = vm.nutrientGroupsView(NutrientListFilter.all);
        expect(identical(all, vm.nutrientGroupsView(NutrientListFilter.all)), isTrue, reason: 'không tính lại');
        final zinc = all.groups.whereType<SingleNutrientGroupView>().singleWhere((g) => g.def.id == 'zinc');
        expect(
          [for (final s in zinc.sources) (s is SupplementNutrientSource ? s.name : 'món ăn', s.amount)],
          [('món ăn', 3.0), ('Kẽm 15', 15.0)],
        );

        final supp = vm.nutrientGroupsView(NutrientListFilter.withSupplement);
        expect([for (final g in supp.groups) g.def.id], ['zinc']);
        expect(supp.others, isEmpty);
      });
    },
  );

  test('trạng thái giao diện: thu gọn câu nhắc, ẩn "Bạn có biết" theo ngày, bỏ nhắc tuổi', () async {
    await withClock(Clock.fixed(_now), () async {
      final f = _Fakes(settings: const SettingsData(profile: _profile, ageBumpedNotice: 31));
      final vm = f.vm();
      expect(vm.ageBumpedNotice, 31);
      await vm.dismissAgeBumpedNotice();
      expect(vm.ageBumpedNotice, isNull);

      expect(vm.noticesCollapsed(const []), isFalse);
      await vm.dismissScheduleNotices(const []);
      expect(vm.noticesCollapsed(const []), isTrue);
      await vm.hideTipForToday();
      expect(f.settings.writes, ['ageBumped:dismiss', 'noticeSig:', 'hideTip:2026-11-30']);
    });
  });

  testWidgets('màn: ngày chưa ghi gì; thẻ chờ xóa Drive; thẻ Nước có nút +50 ml và Khác…', (tester) async {
    final f = _Fakes();
    // Xem đúng ngày hôm nay theo đồng hồ (nút ghi nước nhanh chỉ có khi xem hôm nay).
    f.viewedDay.setDay(clock.now());
    f.backup.setPendingDelete(active: true);
    final vm = f.vm();
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    expect(find.text('Đăng nhập để xóa'), findsOneWidget);
    expect(find.text('Chưa ghi'), findsOneWidget);
    expect(find.textContaining('+250'), findsNothing);
    expect(find.widgetWithText(FilledButton, '+50 ml'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Khác…'), findsOneWidget);
  });

  group('ghi nước nhanh (đặc tả water-quick-add)', () {
    test('chạm liên tiếp chạy lần lượt và gộp thành một lần; Hoàn tác trả lần gộp về như cũ', () async {
      await withClock(Clock.fixed(_now), () async {
        final f = _Fakes();
        final vm = f.vm();
        final results = await Future.wait([vm.quickAddWater(), vm.quickAddWater(), vm.quickAddWater()]);
        expect(f.journal.writes, ['water:quick:50.0@09:15', 'water:quick:50.0@09:15', 'water:quick:50.0@09:15']);
        expect(results.first, isA<Ok<WaterQuickAdd>>());
        final last = (results.last as Ok<WaterQuickAdd>).value;
        expect((last.ml, last.dayTotalMl), (50.0, 150.0));
        expect(vm.waterTotalMl, 150);

        await vm.undoQuickWater(last);
        expect(f.journal.writes.last, 'water:update:50:100.0@09:15', reason: 'trả lần gộp về 100 ml');

        final other = (await vm.quickAddWater(250)) as Ok<WaterQuickAdd>;
        expect(other.value.ml, 250);
        expect(f.journal.writes.last, 'water:quick:250.0@09:15');
      });
    });

    testWidgets('màn: +50 ml ghi ngay, báo tổng, Hoàn tác; chạm lại thì thông báo mới thay thông báo cũ', (
      tester,
    ) async {
      await withClock(Clock.fixed(_now), () async {
        final f = _Fakes();
        await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: f.vm())));
        final quick = find.widgetWithText(FilledButton, '+50 ml', skipOffstage: false);
        await tester.ensureVisible(quick);
        await tester.tap(quick);
        await tester.pumpAndSettle();
        expect(find.text('Đã thêm 50 ml · tổng 50 ml'), findsOneWidget);
        // Thẻ gợi ý "chưa ghi gì" (ở phần trên) mất khi đã có nước: danh sách đẩy lên, thẻ Nước có thể ra khỏi khung.
        expect(find.text('50 ml', skipOffstage: false), findsOneWidget, reason: 'tổng trên thẻ');

        await tester.ensureVisible(quick);
        await tester.pumpAndSettle();
        await tester.tap(quick);
        await tester.pumpAndSettle();
        expect(find.text('Đã thêm 50 ml · tổng 100 ml'), findsOneWidget);
        expect(find.text('Đã thêm 50 ml · tổng 50 ml'), findsNothing, reason: 'không chồng thông báo');
        expect(find.text('100 ml'), findsOneWidget);

        await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
        await tester.pumpAndSettle();
        expect(f.journal.writes.last, 'water:update:50:50.0@09:15');
      });
    });

    testWidgets('màn: Khác… mở bảng nhập; số sai báo lỗi, Thêm tắt; số đúng thì ghi', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final f = _Fakes();
        await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: f.vm())));
        final other = find.widgetWithText(OutlinedButton, 'Khác…');
        await tester.ensureVisible(other);
        await tester.tap(other);
        await tester.pumpAndSettle();
        expect(find.text('Thêm nước'), findsOneWidget);
        final add = find.widgetWithText(FilledButton, 'Thêm');
        expect(tester.widget<FilledButton>(add).onPressed, isNull, reason: 'ô trống');

        await tester.enterText(find.byType(TextField), '6000');
        await tester.pumpAndSettle();
        expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsOneWidget);
        expect(tester.widget<FilledButton>(add).onPressed, isNull);

        await tester.enterText(find.byType(TextField), '250');
        await tester.pumpAndSettle();
        expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsNothing);
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(find.text('Thêm nước'), findsNothing);
        expect(f.journal.writes, ['water:quick:250.0@09:15']);
        expect(find.text('Đã thêm 250 ml · tổng 250 ml'), findsOneWidget);
      });
    });

    testWidgets('màn: thẻ Nước: tên và mũi tên, rồi lượng và hai nút cách 30 dp, dòng tham chiếu dưới cùng', (
      tester,
    ) async {
      await withClock(Clock.fixed(_now), () async {
        // Phông của test rộng hơn phông thật: 360 dp và 412 dp kiểm bằng phông thật ở today_density_test.
        usePhoneViewport(tester, size: const Size(560, 800));
        final f = _Fakes();
        f.journal.setWater(_now, [WaterRecord(1, _now, 300)]);
        await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: f.vm())));
        final card = cardOf(find.text('Nước uống'));
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        final title = tester.getRect(find.text('Nước uống'));
        final chevron = tester.getRect(find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)));
        expect(chevron.center.dy, closeTo(title.center.dy, 1), reason: 'mũi tên cùng hàng tên');
        expect(chevron.right, closeTo(tester.getRect(card).right - 12, 0.5), reason: 'thẳng cột mũi tên thẻ khác');
        final total = tester.getRect(find.text('300 ml'));
        final quick = tester.getRect(find.widgetWithText(FilledButton, '+50 ml'));
        final other = tester.getRect(find.widgetWithText(OutlinedButton, 'Khác…'));
        final reference = tester.getRect(find.textContaining('Tham chiếu'));
        expect(total.top, greaterThanOrEqualTo(title.bottom), reason: 'lượng dưới chữ Nước uống');
        for (final button in [quick, other]) {
          expect(button.center.dy, closeTo(total.center.dy, 1), reason: 'nút cùng hàng với lượng');
          expect(button.left, greaterThan(total.right), reason: 'nút bên phải lượng');
        }
        expect(other.right, lessThan(chevron.left), reason: 'nút không dồn sát mép phải dưới mũi tên');
        expect(reference.top, greaterThanOrEqualTo(quick.bottom - 1), reason: 'tham chiếu dưới hàng chính');
        expect(reference.left, closeTo(title.left, 0.5), reason: 'tham chiếu thẳng lề chữ Nước uống');
      });
    });

    testWidgets('màn: xem ngày khác hôm nay thì không có nút ghi nhanh', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final f = _Fakes();
        f.viewedDay.setDay(_now.subtract(const Duration(days: 2)));
        await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: f.vm())));
        expect(find.widgetWithText(FilledButton, '+50 ml'), findsNothing);
        expect(find.text('Khác…'), findsNothing);
      });
    });

    testWidgets('màn: chữ 200% ở 360 dp, hàng nút ghi nhanh không tràn', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        usePhoneViewport(tester);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final f = _Fakes();
        await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: f.vm())));
        await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Khác…'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  });

  testWidgets('màn: chưa có hồ sơ thì trống', (tester) async {
    final vm = _Fakes(settings: SettingsData.empty).vm();
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)), settle: false);
    await tester.pump();
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets('đọc nhật ký lỗi: báo snack kèm Thử lại; đọc lại được thì hết lỗi', (tester) async {
    final repo = _FailingFoodsRepo();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    expect(vm.readFailed, isFalse);

    repo.failNext = true;
    await app.addWorkout(WorkoutEntry(activityCode: testPack.activities.keys.first, minutes: 20));
    await tester.pumpAndSettle();
    expect(vm.readFailed, isTrue);
    expect(find.text('Chưa đọc được dữ liệu.'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Thử lại'));
    await tester.pumpAndSettle();
    expect(vm.readFailed, isFalse);
  });

  testWidgets(
    'đổi sang hôm qua mà đọc lỗi: hiện lỗi kèm Thử lại, không còn nút ghi nhanh của hôm nay (rà soát 21/12)',
    (tester) async {
      final repo = _FailingFoodsRepo();
      await repo.saveProfile(_profile);
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);
      final app = testApp(repo: repo);
      addTearDown(app.dispose);
      final vm = testTodayViewModel(app);
      await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
      expect(find.widgetWithText(FilledButton, '+50 ml'), findsOneWidget);

      repo.failNext = true;
      final now = clock.now();
      vm.setDay(DateTime(now.year, now.month, now.day - 1));
      await tester.pumpAndSettle();
      expect(vm.loadFailed, isTrue);
      expect(find.widgetWithText(FilledButton, '+50 ml'), findsNothing, reason: 'nút của hôm nay ghi nhầm ngày');
      expect(find.widgetWithText(TextButton, 'Thử lại'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Thử lại'));
      await tester.pumpAndSettle();
      expect(vm.loadFailed, isFalse);
      expect(vm.viewingYesterday, isTrue);
      expect(find.widgetWithText(FilledButton, '+50 ml'), findsNothing);
    },
  );

  testWidgets('đổi ngày khi ngày mới chưa tải xong: giữ nội dung cũ nhưng khóa thao tác (rà soát 21/12)', (
    tester,
  ) async {
    final repo = _SlowFoodsRepo();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    final quick = find.widgetWithText(FilledButton, '+50 ml');
    expect(quick, findsOneWidget);

    final gate = repo.gate = Completer<void>();
    final now = clock.now();
    vm.setDay(DateTime(now.year, now.month, now.day - 1));
    await tester.pump();
    expect(vm.loaded, isFalse);
    expect(quick, findsOneWidget, reason: 'giữ nội dung cũ cho khỏi nhảy');
    expect(quick.hitTestable(), findsNothing, reason: 'nội dung của hôm nay không bấm được khi đang tải hôm qua');

    gate.complete();
    await tester.pumpAndSettle();
    expect(vm.loaded, isTrue);
    expect(quick, findsNothing);
  });

  testWidgets('ghi nước chỉ dựng lại thẻ Nước: màn không báo đổi, báo cáo không tính lại (PR 7)', (tester) async {
    final repo = memoryJournalRepository();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    expect(vm.hasWater, isFalse);

    // Kể cả lần nước đầu tiên của ngày: màn không còn thẻ phụ thuộc "ngày có nước" (chủ dự án bỏ thẻ "Chưa có mục nào
    // hôm nay" 09/12/2026).
    final report = vm.report;
    var screen = 0;
    var water = 0;
    vm.addListener(() => screen++);
    vm.waterChanges.addListener(() => water++);
    await app.addWater(app.atNow(), 100);
    await tester.pumpAndSettle();
    await app.addWater(app.atNow(), 200);
    await tester.pumpAndSettle();
    expect(screen, 0, reason: 'phần còn lại của màn không dựng lại');
    expect(water, greaterThan(0));
    expect(identical(vm.report, report), isTrue, reason: 'báo cáo ngày không tính lại');
    expect(find.text('300 ml'), findsOneWidget);
  });

  testWidgets('gọn màn Hôm nay: cờ trong ngày, thanh chồng, đường bổ sung gom bữa, thẻ Nước ở trên, không chú thích', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = memoryJournalRepository();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);

    const zinc = [
      IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 80}),
    ];
    final today = app.day;
    // Kẽm vượt theo trung bình 7 ngày (3 ngày trước), không vượt trong ngày: không có dòng ở Hôm nay.
    for (var k = 1; k <= 3; k++) {
      final d = today.subtract(Duration(days: k));
      await repo.recordDose(
        DoseInput(
          at: DateTime(d.year, d.month, d.day, 8),
          name: 'Kẽm',
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: app.pack.version,
          lines: zinc,
        ),
      );
    }
    await app.recordDose('Sắt', const [
      IntakeLine(nutrientId: 'iron', source: IntakeSource.supplement, amounts: {'iron': 60}),
    ]);
    for (final (meal, hour, sugar) in [(MealSlot.lunch, 12, 12.0), (MealSlot.dinner, 19, 15.0)]) {
      await app.addItem(
        IntakeItem(
          label: 'Trà sữa',
          source: IntakeSource.food,
          meal: meal,
          at: DateTime(today.year, today.month, today.day, hour),
          nutrients: {'energyKcal': 400, 'protein': 15, 'fat': 12, 'carbohydrate': 60, 'addedSugar': sugar},
        ),
      );
    }
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));

    expect(find.text('60\u00a0mg'), findsOneWidget, reason: 'thẻ vượt giới hạn: lượng sắt');
    expect(find.textContaining('Giới hạn 45\u00a0mg'), findsOneWidget);
    expect(
      find.text('kcal đã nạp'),
      findsOneWidget,
      reason: 'mục tiêu calo chỉ ghi một chỗ (rà soát UX 04/12, mục 23)',
    );
    expect(find.textContaining(RegExp(r'^/ \d+ kcal')), findsNothing);
    expect(find.textContaining('Kẽm:'), findsNothing);
    expect(find.textContaining('trung bình'), findsNothing);
    expect(find.text('Vượt 10 g mỗi bữa: bữa trưa 12 g, bữa tối 15 g'), findsOneWidget);
    expect(find.text('27 g hôm nay'), findsOneWidget, reason: 'thẻ Đường bổ sung không còn phần trăm');
    expect(find.textContaining('~'), findsNothing);
    expect(find.byType(MacroShareBar), findsOneWidget);
    expect(find.text('Năng lượng đến từ'), findsOneWidget);
    expect(find.textContaining('Carb'), findsWidgets);
    expect(find.textContaining('so với mức khuyến nghị hằng ngày'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Nước uống')).dy,
      lessThan(tester.getTopLeft(find.text('Năng lượng')).dy),
      reason: 'thẻ Nước ở trên thẻ Năng lượng',
    );
    expect(find.text('Magie'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(NutrientGroupList), matching: find.byType(GroupCard)),
      findsOneWidget,
      reason: 'cả danh sách vi chất trong một thẻ',
    );
  });

  testWidgets('thẻ vượt giới hạn: một chất vừa vượt gần nhất, đỏ; tính mọi nguồn không ghi phạm vi, magie có ghi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = memoryJournalRepository();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);
    final d = app.day;
    Future<void> dose(String name, int hour, String id, double amount) => repo.recordDose(
      DoseInput(
        at: DateTime(d.year, d.month, d.day, hour),
        name: name,
        kind: DoseKind.oneOff,
        servings: 1,
        packVersion: app.pack.version,
        lines: [
          IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount}),
        ],
      ),
    );
    await dose('Sắt', 1, 'iron', 60);
    await dose('Kẽm', 2, 'zinc', 80);
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));

    // Mục đầu khung "Cảnh báo hôm nay": bắt đầu bằng tên chất, không lặp tiêu đề và câu khuyên (rà M3 08/12/2026);
    // hai dòng, chạm cả mục (đặc tả today-compact, phần 1).
    final banner = find.byType(UlFlagRow).first;
    Finder inBanner(Finder f) => find.descendant(of: banner, matching: f);
    final box = cardOf(find.textContaining('Cảnh báo hôm nay ('));
    expect(inBanner(find.text('Kẽm')), findsOneWidget);
    expect(inBanner(find.text('80\u00a0mg')), findsOneWidget);
    expect(inBanner(find.textContaining('Giới hạn 40\u00a0mg')), findsOneWidget);
    expect(inBanner(find.text('Sắt')), findsNothing);
    expect(inBanner(find.textContaining('tính mọi nguồn')), findsNothing);
    final context = tester.element(banner);
    final danger = context.dsColors.danger;
    expect(tester.widget<GroupCard>(box).tone, danger, reason: 'cả khung mức nguy hiểm');
    expect(tester.widget<Text>(inBanner(find.text('80\u00a0mg'))).style?.color, danger.text, reason: 'lượng màu đỏ');
    expect(inBanner(find.text('Vượt giới hạn an toàn')), findsNothing, reason: 'không lặp tiêu đề');
    expect(inBanner(find.textContaining('Xem lại liều bổ sung')), findsNothing, reason: 'câu khuyên ghi ở cuối khung');
    final footer = find.descendant(of: box, matching: find.textContaining('Xem lại liều bổ sung'));
    expect(footer, findsOneWidget, reason: 'một câu khuyên cho cả khung');
    // Cách bày chung (đặc tả ul-card-unify): giới hạn mỗi ngày và mức vượt kèm đơn vị.
    expect(inBanner(find.text('Giới hạn 40\u00a0mg/ngày · vượt 40\u00a0mg (100%)')), findsOneWidget);
    expect(inBanner(find.text('Xem chi tiết')), findsNothing, reason: 'chạm cả mục, không có nút riêng');
    expect(inBanner(find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(
      find.bySemanticsLabel('Kẽm, 80\u00a0mg, giới hạn 40\u00a0mg mỗi ngày, vượt 40\u00a0mg, 100%. Xem chi tiết'),
      findsOneWidget,
    );

    // Lọc "Vượt giới hạn an toàn" (mục 8): chỉ còn sắt, kẽm.
    final chip = find.widgetWithText(PillChip, 'Vượt giới hạn an toàn');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Sắt'), findsNWidgets(2), reason: 'khung cảnh báo (mục thứ hai) và dòng trong danh sách');
    expect(inBanner(find.text('Kẽm')), findsOneWidget);
    expect(find.text('Kẽm'), findsNWidgets(2), reason: 'thẻ và dòng trong danh sách');
    expect(find.text('Vitamin tổng hợp'), findsNothing);
    await tester.tap(find.widgetWithText(PillChip, 'Tất cả'));
    await tester.pumpAndSettle();
    expect(find.text('Vitamin tổng hợp'), findsOneWidget);

    // Xem ngày khác (mục 7): không có thẻ vượt giới hạn; danh sách vẫn có chất vượt.
    await app.setDay(d.subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expect(find.byType(UlFlagRow), findsNothing, reason: 'không có thẻ vượt giới hạn');
    expect(find.text('Chưa ghi'), findsOneWidget);
    expect(find.textContaining('hôm nay'), findsNothing, reason: 'ngày khác không ghi "hôm nay"');
    await app.setDay(d);
    await tester.pumpAndSettle();
    expect(find.byType(UlFlagRow), findsNWidgets(2), reason: 'khung cảnh báo: kẽm, sắt');

    // Magie vượt sau cùng (giới hạn chỉ tính bổ sung): dòng vẫn ghi phạm vi.
    await dose('Magie', 3, 'magnesium', 500);
    await tester.pumpAndSettle();
    expect(inBanner(find.text('Magie')), findsOneWidget);
    expect(inBanner(find.text('500\u00a0mg')), findsOneWidget);
    expect(
      inBanner(find.text('Giới hạn 350\u00a0mg/ngày · vượt 150\u00a0mg (43%) · chỉ tính từ thuốc, thực phẩm bổ sung')),
      findsOneWidget,
      reason: 'phạm vi nối vào dòng thứ hai',
    );
  });
}
