// Tab Hôm nay và nút đổi ngày (PR 6.8d): ViewModel và màn, dùng bản giả repository. Luồng thật (nút nước nhanh, mở
// Chi tiết chất, nhắc tuổi, lần uống kế tiếp) nằm ở các test dùng `pumpWholeWellApp`.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository, JournalStorageException, OnboardingStep;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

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
      pack: testPack,
    );
    addTearDown(vm.dispose);
    return vm;
  }
}

/// Lần đọc món kế tiếp lỗi.
class _FailingFoodsRepo extends InMemoryJournalRepository {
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

void main() {
  test('nước nhanh: lượng lần gần nhất, giờ hiện tại khi xem hôm nay, 12:00 ngày khác; hoàn tác xóa', () async {
    await withClock(Clock.fixed(_now), () async {
      final f = _Fakes();
      f.journal.lastWater = 330;
      final vm = f.vm();
      await pumpEventQueue();
      expect((vm.viewingToday, vm.quickWaterMl), (true, 330.0));

      await vm.quickAddWater.execute();
      final id = (vm.quickAddWater.result! as Ok<int>).value;
      await vm.undoWater(id);

      vm.setDay(DateTime(2026, 11, 28));
      expect(vm.viewingToday, isFalse);
      await vm.quickAddWater.execute();
      expect(f.journal.writes, ['water:add:330.0@09:15', 'water:delete:$id', 'water:add:330.0@12:00']);

      vm.resetToToday();
      expect(vm.day, DateTime(2026, 11, 30));
    });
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

  testWidgets('màn: chưa ghi gì thì có thẻ gợi ý; nước nhanh lỗi báo snack; thẻ chờ xóa Drive', (tester) async {
    final f = _Fakes();
    f.backup.setPendingDelete(active: true);
    final vm = f.vm();
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    expect(find.text('Chưa có mục nào hôm nay'), findsOneWidget);
    expect(find.text('Đăng nhập để xóa'), findsOneWidget);

    f.journal.nextWriteError = const StorageException('đầy');
    await tester.scrollUntilVisible(find.text('+250 ml'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('+250 ml'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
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

  testWidgets('ghi nước chỉ dựng lại thẻ Nước: màn không báo đổi, báo cáo không tính lại (PR 7)', (tester) async {
    final repo = InMemoryJournalRepository();
    await repo.saveProfile(_profile);
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final app = testApp(repo: repo);
    addTearDown(app.dispose);
    final vm = testTodayViewModel(app);
    await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)));
    expect(find.text('Chưa có mục nào hôm nay'), findsOneWidget);

    // Lần nước đầu tiên: ngày vừa có mục, thẻ gợi ý biến mất (cả màn dựng lại).
    await app.addWater(app.atNow(), 100);
    await tester.pumpAndSettle();
    expect(find.text('Chưa có mục nào hôm nay'), findsNothing);

    final report = vm.report;
    var screen = 0;
    var water = 0;
    vm.addListener(() => screen++);
    vm.waterChanges.addListener(() => water++);
    await app.addWater(app.atNow(), 200);
    await tester.pumpAndSettle();
    expect(screen, 0, reason: 'phần còn lại của màn không dựng lại');
    expect(water, greaterThan(0));
    expect(identical(vm.report, report), isTrue, reason: 'báo cáo ngày không tính lại');
    expect(find.text('Đã uống 300 ml'), findsOneWidget);
  });
}
