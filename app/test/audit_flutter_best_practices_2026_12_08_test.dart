// Rà soát Flutter best practices 08/12/2026 (docs/audit-flutter-best-practices-2026-12-08.md): các mục là lỗi thật.
// 3.1 hủy AppBootstrap đóng thư viện món, DSLD, OCR; 3.2 màn mở bằng Navigator.push không đăng ký lại vào ViewModel đã
// hủy; 4.1 chữ bộ lọc rỗng theo Sáng/Tối; 4.2 tab Bổ sung qua 0 giờ; 4.3 đệm đáy chừa thanh điều hướng; 4.4 đồng bộ nhắc
// giờ lỗi thì đồng bộ lại, Drive lỗi lúc mở app vẫn dọn tệp tạm.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/dsld_library_service.dart';
import 'package:wholewell/data/services/food_library_service.dart';
import 'package:wholewell/ui/core/system_bar_padding.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/food_portion_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';
import 'package:wholewell/ui/privacy_policy_screen.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../testing/fakes/fake_food_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

/// Kẽm 08:00 mỗi ngày; 08/12 đã uống, 09/12 chưa.
({SupplementsViewModel vm, FakeJournalDayRepository journal}) _supplements() {
  const schedule = Schedule(1, 4, 480, 1, '2026-11-01', null);
  final schedules = FakeScheduleRepository()
    ..setDay('2026-12-08', (
      schedules: const [schedule],
      occurrences: const [Occurrence(1, '2026-12-08', OccurrenceStatus.taken, 3)],
    ))
    ..setDay('2026-12-09', (schedules: const [schedule], occurrences: const []));
  final journal = FakeJournalDayRepository();
  final vm = SupplementsViewModel(
    supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
    schedules: schedules,
    settings: FakeSettingsRepository(SettingsData.empty),
    journalDay: journal,
    pack: testPack,
  );
  return (vm: vm, journal: journal);
}

class _CountingFoodLibrary extends FakeFoodLibraryRepository {
  _CountingFoodLibrary() : super(const []);

  int closes = 0;

  @override
  Future<void> close() async {
    closes++;
  }
}

class _CountingDsldLibrary extends FakeDsldLibraryRepository {
  int closes = 0;

  @override
  void close() => closes++;
}

class _CountingOcr extends FakeOcrService {
  int disposes = 0;

  @override
  Future<void> dispose() async {
    disposes++;
  }
}

/// Đặt chuông lỗi [failNext] lần tới (như phần native ném lỗi).
class _FlakyScheduler extends FakeNotificationService {
  int syncCalls = 0;
  int failNext = 0;

  @override
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots) {
    syncCalls++;
    if (failNext > 0) {
      failNext--;
      return Future.error(StateError('đặt chuông lỗi'));
    }
    return super.syncSchedules(slots);
  }
}

class _BrokenPendingDeleteStore extends InMemoryDrivePendingDeleteStore {
  @override
  Future<bool> hasPendingDelete() => Future.error(StateError('không đọc được cờ chờ xóa'));
}

/// Chạy [f] trong vùng thời gian giả tới khi xong (bản CSDL bộ nhớ không cần thời gian thật).
T _wait<T>(FakeAsync async, Future<T> f) {
  T? value;
  Object? error;
  var done = false;
  unawaited(
    f.then(
      (v) {
        value = v;
        done = true;
      },
      onError: (Object e) {
        error = e;
        done = true;
      },
    ),
  );
  async.flushMicrotasks();
  if (error != null) fail('future lỗi: $error');
  expect(done, isTrue, reason: 'future chưa xong');
  return value as T;
}

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

Future<AppBootstrap> _readyState({FakeNotificationService? notifications}) async {
  final state = testApp(notifications: notifications);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

/// App tối giản đổi được Sáng/Tối: dựng lại với chế độ khác là `Navigator` cập nhật như khi đổi giao diện trong app.
Widget _app(Widget home, {ThemeMode mode = ThemeMode.light}) => MaterialApp(
  locale: appLocale,
  supportedLocales: appSupportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  theme: buildWholeWellTheme(Brightness.light),
  darkTheme: buildWholeWellTheme(Brightness.dark),
  themeMode: mode,
  home: home,
);

/// Màn gọi như `AddFoodScreen`, `DiaryEntryTile`: mở bằng `Navigator.push`, hủy ViewModel trong `finally`.
class _PushHost extends StatelessWidget {
  const _PushHost({required this.screen, required this.viewModel});

  final Widget Function() screen;
  final ChangeNotifier viewModel;

  Future<void> _open(BuildContext context) async {
    try {
      await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => screen()));
    } finally {
      viewModel.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(onPressed: () => unawaited(_open(context)), child: const Text('Mở')),
    ),
  );
}

/// Mở màn, đóng, rồi dựng lại app (đổi sang Tối) khi màn còn đang chạy hiệu ứng đóng.
Future<void> _closeThenRebuildApp(WidgetTester tester, _PushHost host) async {
  await tester.pumpWidget(_app(host));
  await tester.tap(find.text('Mở'));
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pump();
  await tester.pumpWidget(_app(host, mode: ThemeMode.dark));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.text('Mở'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 4.2: tab Bổ sung qua 0 giờ chuyển sang hôm nay mới', () {
    test('tab đang mở lúc 0 giờ: lịch, trạng thái từng lần, nhật ký đổi sang ngày mới; hẹn lại mốc kế tiếp', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime(2026, 12, 8, 23, 50)), () {
          final (:vm, :journal) = _supplements();
          var notified = 0;
          vm
            ..addListener(() => notified++)
            ..activate();
          expect((vm.takenToday, vm.plannedToday), (1, 1));
          expect(journal.watchedDays, [DateTime(2026, 12, 8)]);

          async.elapse(const Duration(minutes: 9, seconds: 59));
          expect((vm.takenToday, vm.plannedToday), (1, 1));
          expect(notified, 0);

          async.elapse(const Duration(seconds: 1));
          expect((vm.takenToday, vm.plannedToday), (0, 1));
          expect(vm.todayPreview.next?.timeOfDay, 480);
          expect(journal.watchedDays, [DateTime(2026, 12, 9)], reason: 'bỏ nghe ngày cũ, nghe ngày mới');
          expect(notified, greaterThan(0));
          expect(async.pendingTimers, hasLength(1), reason: 'hẹn mốc 0 giờ kế tiếp');

          vm.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });
    });

    testWidgets('app trở lại sau 0 giờ: thẻ lần uống hôm nay đổi ngay sang ngày mới', (tester) async {
      var now = DateTime(2026, 12, 8, 23, 50);
      await withClock(Clock(() => now), () async {
        final (:vm, journal: _) = _supplements();
        await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
        expect(find.text('Hôm nay (đã uống 1/1)'), findsOneWidget);

        now = DateTime(2026, 12, 9, 8);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text('Hôm nay (đã uống 0/1)'), findsOneWidget);
        // Hủy trong test để không còn hẹn giờ 0 giờ khi test kết thúc.
        vm.dispose();
      });
    });
  });

  group('mục 3.2: màn mở bằng Navigator.push, app dựng lại khi màn đang đóng', () {
    final at = DateTime(2026, 12, 8, 12);

    testWidgets('Sửa món: không đăng ký lại vào ViewModel đã hủy', (tester) async {
      final vm = EditFoodViewModel(
        food: FakeFoodRepository(),
        settings: FakeSettingsRepository(),
        journalDay: FakeJournalDayRepository(),
        entry: FoodEntry(
          id: 3,
          at: at,
          day: dayKey(at),
          meal: Meal.lunch,
          name: 'Cơm',
          foodRef: 'fdc:1',
          portionUnit: 'Bát',
          portionQty: 1,
          labelBasisQty: null,
          labelBasisUnit: null,
          addedSugarKnown: true,
          packVersion: 'test',
          lines: const [],
        ),
      );
      await _closeThenRebuildApp(
        tester,
        _PushHost(
          screen: () => EditFoodScreen(viewModel: vm),
          viewModel: vm,
        ),
      );
    });

    testWidgets('Chọn khẩu phần: không đăng ký lại vào ViewModel đã hủy', (tester) async {
      final vm = FoodPortionViewModel.custom(
        food: FakeFoodRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
        custom: CustomFood(
          id: 7,
          name: 'Bánh',
          portionUnit: 'gói',
          labelBasisQty: 1,
          labelBasisUnit: 'gói',
          createdAt: at,
          archived: false,
          lines: const [],
        ),
        meal: Meal.snack,
        at: at,
      );
      await _closeThenRebuildApp(
        tester,
        _PushHost(
          screen: () => FoodPortionScreen(viewModel: vm),
          viewModel: vm,
        ),
      );
    });
  });

  testWidgets('mục 4.1: chữ "không có vi chất" của bộ lọc đổi màu khi chuyển Sáng sang Tối', (tester) async {
    final state = await _readyState();
    addTearDown(state.dispose);
    final home = testTodayScreen(state);
    await tester.pumpWidget(wrapApp(state, home));
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(FilterChip, 'Vượt giới hạn an toàn');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final empty = find.text('Không có vi chất nào thuộc mục lọc này.');
    expect(tester.widget<Text>(empty).style?.color, buildWholeWellTheme(Brightness.light).colorScheme.onSurfaceVariant);

    await tester.pumpWidget(wrapApp(state, home, brightness: Brightness.dark));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(empty).style?.color, buildWholeWellTheme(Brightness.dark).colorScheme.onSurfaceVariant);
  });

  group('mục 4.3: danh sách có đệm riêng chừa thanh điều hướng của hệ thống', () {
    testWidgets('đệm đáy cộng phần thanh điều hướng; không có thanh thì giữ nguyên', (tester) async {
      const pad = EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg);
      Future<EdgeInsets> resolve(EdgeInsets systemPadding) async {
        late EdgeInsets out;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(padding: systemPadding),
            child: Builder(
              builder: (context) {
                out = pad.withSystemBottom(context);
                return const SizedBox();
              },
            ),
          ),
        );
        return out;
      }

      expect(
        await resolve(const EdgeInsets.only(bottom: 48)),
        const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg + 48),
      );
      expect(await resolve(EdgeInsets.zero), pad);
    });

    testWidgets('Chính sách quyền riêng tư: mục cuối nằm trên thanh 3 nút (48 dp)', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 144);
      tester.view.viewPadding = const FakeViewPadding(bottom: 144);
      addTearDown(tester.view.reset);
      await pumpScreen(tester, const PrivacyPolicyScreen());
      final list = tester.widget<ListView>(find.byType(ListView));
      final bar = 144 / tester.view.devicePixelRatio;
      expect(list.padding, EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg + bar));
    });
  });

  group('mục 4.4: lỗi bất đồng bộ', () {
    test('đặt chuông lỗi ở lần đồng bộ bắt buộc lúc 0 giờ: ghi log, lần đổi dữ liệu sau đồng bộ lại', () {
      fakeAsync((async) {
        final reports = <String>[];
        ErrorReporter.install((e, st, source) => reports.add(source));
        addTearDown(() => ErrorReporter.install(null));
        final scheduler = _FlakyScheduler();
        final state = _wait(async, _readyState(notifications: scheduler));
        _wait(async, state.grantNotificationConsent('notif-1'));
        _wait(
          async,
          state.dayTimesSettings().then((d) => state.saveDayTimesSettings(d.copyWith(reminderShowDetails: false))),
        );
        final pid = _wait(
          async,
          state.createProductWithIngredientsAndBox(
            name: 'Kẽm',
            countUnit: CountUnit.tablet,
            unitsPerServing: 1,
            ingredients: const [],
          ),
        );
        _wait(async, state.addSchedule(pid, 480, 1, validFrom: dayKey(clock.now())));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        final calls = scheduler.syncCalls;
        expect(calls, greaterThan(0));

        // Qua 0 giờ: đồng bộ bắt buộc, phần native lỗi (cả các lần thử ngay sau đó).
        scheduler.failNext = 1000;
        async.elapse(const Duration(hours: 14, minutes: 1));
        async.flushMicrotasks();
        final failedCalls = scheduler.syncCalls;
        expect(failedCalls, greaterThan(calls));
        expect(reports, contains('app_coordinator'));

        // Phần native hết lỗi; ghi không đổi khung giờ (ẩn calo): lần trước lỗi nên vẫn đồng bộ lại.
        scheduler.failNext = 0;
        _wait(async, state.setHideCalories(true));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, failedCalls + 1);
        expect(scheduler.syncedSlots.map((s) => s.timeOfDayMinutes), [480]);

        // Đã đồng bộ được: ghi không đổi khung giờ thì không đặt lại.
        _wait(async, state.setHideCalories(false));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, failedCalls + 1);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 8, 10));
    });

    test('Drive lỗi lúc mở app: vẫn dọn ảnh nhãn tạm và tệp JSON tạm', () async {
      final ocr = FakeOcrService();
      final files = FakeBackupFileService();
      final state = testApp(ocr: ocr, backupFiles: files, drivePendingDeleteStore: _BrokenPendingDeleteStore());
      addTearDown(state.dispose);
      await expectLater(state.start(), throwsStateError);
      expect((ocr.purgeCalls, files.purgeCalls), (1, 1));
    });
  });

  group('mục 3.1: giải phóng thư viện và OCR', () {
    test('hủy AppBootstrap đóng thư viện món, thư viện DSLD và OCR', () {
      final food = _CountingFoodLibrary();
      final dsld = _CountingDsldLibrary();
      final ocr = _CountingOcr();
      testApp(foodLibrary: food, dsldLibrary: dsld, ocr: ocr).dispose();
      expect((food.closes, dsld.closes, ocr.disposes), (1, 1, 1));
    });

    test('thư viện mở xong sau khi đã hủy: đóng luôn, không báo người nghe', () async {
      final food = FoodLibraryService();
      var notified = 0;
      food
        ..addListener(() => notified++)
        ..dispose();
      final lib = _CountingFoodLibrary();
      food.attach(lib);
      expect((lib.closes, notified), (1, 0));

      final dsld = DsldLibraryService();
      final opening = Completer<DsldLibraryRepository>();
      final done = dsld.ensureOpen(() => opening.future);
      dsld.dispose();
      final dl = _CountingDsldLibrary();
      opening.complete(dl);
      await done;
      expect((dl.closes, dsld.library), (1, null));
    });
  });
}
