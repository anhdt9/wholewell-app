// Gốc lắp ghép `AppBootstrap` (PR 6.9c): mở phiên, tự tăng tuổi, xóa dữ liệu, nền tảng chưa hỗ trợ; báo cáo ngày
// tính từ nhật ký qua hàm dựng của test.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../helpers/pump_app.dart';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  const profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);

  test('báo cáo ngày: cờ UL trung bình ngày có ghi và vận động tăng cơ', () async {
    final s = testApp(pack: pack);
    addTearDown(s.dispose);
    await s.start();
    expect(await s.report(), isNull);
    await s.saveProfile(profile);
    await s.addItem(
      const IntakeItem(label: 'Viên magie', source: IntakeSource.supplement, nutrients: {'magnesium': 500}),
    );
    await s.addWorkout(const WorkoutEntry(activityCode: '17200', minutes: 30));
    await s.addWorkout(const WorkoutEntry(activityCode: '02054', minutes: 20));
    final r = (await s.report())!;
    expect(r.eerKcal, 2450);
    expect(r.loggedDaysCount, 1);
    expect(r.ulFlags.where((f) => f.nutrientId == 'magnesium').map((f) => f.kind).toSet(), {
      UlFlagKind.daily,
      UlFlagKind.sevenDayAverage,
    });
    expect(r.energyOutWorkoutKcal, closeTo((4.8 * 30 + 3.5 * 20) * 65 / 60, 1e-9));
    expect(r.activity7Days.strengthDays, 1);
  });

  test('recordDose qua UnitConverter tính đúng UL vitamin E tổng hợp', () async {
    final s = testApp(pack: pack);
    addTearDown(s.dispose);
    await s.start();
    await s.saveProfile(profile);
    final conv = UnitConverter(pack).convertIntakeLine(
      const IntakeLineInput(
        nutrientId: 'vitE',
        source: IntakeSource.supplement,
        form: NutrientForm.synthetic2r,
        amount: 1200,
        unit: LabelUnit.iu,
      ),
    );
    await s.recordDose('VitE 1200 IU', [
      IntakeLine(
        nutrientId: 'vitE',
        source: IntakeSource.supplement,
        form: NutrientForm.synthetic2r,
        labelAmount: 1200,
        labelUnit: 'iu',
        amounts: conv.amounts,
        ulAmounts: conv.ulAmounts,
      ),
    ]);
    final r = (await s.report())!;
    expect(r.ulFlags.any((f) => f.nutrientId == 'vitE'), isTrue);
  });

  test('ẩn số calo và nhật ký lưu qua nhật ký, đọc lại khi mở lại', () async {
    final repo = memoryJournalRepository();
    final a = testApp(pack: pack, repo: repo);
    addTearDown(a.dispose);
    await a.start();
    await a.saveProfile(profile);
    await a.setHideCalories(true);
    await a.addItem(
      const IntakeItem(
        label: 'Cơm',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 200, 'protein': 4},
      ),
    );
    final b = testApp(pack: pack, repo: repo);
    addTearDown(b.dispose);
    await b.start();
    expect(b.stage, SessionStage.ready);
    expect(await b.hideCalories(), isTrue);
    expect((await b.profile())?.weightKg, 65);
    expect((await b.todayItems()).single.meal, MealSlot.lunch);
    expect((await b.todayItems()).single.nutrients, {'energyKcal': 200.0, 'protein': 4.0});
  });

  test('mở CSDL: chưa có dữ liệu thì về lần đầu; máy đang khóa thì chờ', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_app_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final keys = FakeSecureKeyStore();
    final s = testAppWithOpener(
      DbOpener(files: DbFiles(dir), keys: keys, retryDelay: Duration.zero),
      pack: pack,
    );
    addTearDown(s.dispose);
    await s.start();
    expect(s.status, DataStatus.welcome);
    keys
      ..unavailableReads = -1
      ..unlocked = false;
    await s.start();
    expect(s.status, DataStatus.waitingForUnlock);
    expect(dir.listSync(), isEmpty);
  });

  test('gọi start chồng nhau chỉ mở CSDL một lần', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_app_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final keys = FakeSecureKeyStore();
    final s = testAppWithOpener(
      DbOpener(files: DbFiles(dir), keys: keys, retryDelay: Duration.zero),
      pack: pack,
    );
    addTearDown(s.dispose);
    await Future.wait([s.start(), s.start()]);
    expect(keys.reads, 1);
    expect(s.status, DataStatus.welcome);
  });

  test('mở phiên khi đã xong onboarding: tự tăng tuổi, báo nhật ký đã nạp', () async {
    final oldAnchor = dayKey(clock.now().subtract(const Duration(days: 380)));
    final repo = memoryJournalRepository(ageEnteredOn: oldAnchor);
    await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final s = testApp(pack: pack, repo: repo);
    addTearDown(s.dispose);
    var loads = 0;
    s.journalLoads.addListener(() => loads++);

    await s.start();
    expect(loads, 1);
    expect((await s.profile())?.ageYears, 36);
    expect(await repo.loadAgeBumpedNotice(), 36);
  });

  test(
    'xóa dữ liệu: hủy mọi nhắc giờ, nhắc uống nước, nhắc tập và danh sách sắp hết, đóng nhật ký, về Chào mừng',
    () async {
      final notifications = FakeNotificationService();
      final s = testApp(pack: pack, notifications: notifications);
      addTearDown(s.dispose);
      await s.start();
      await s.saveProfile(profile);

      await s.clear();
      expect(notifications.syncedSlots, isEmpty);
      final low = notifications.lowStock!;
      expect(low.enabled, isFalse);
      expect(low.entries, isEmpty);
      expect(low.lowProductIds, isEmpty);
      expect(notifications.water!.enabled, isFalse);
      expect(notifications.water!.slots, isEmpty);
      expect(notifications.workouts!.enabled, isFalse);
      expect(notifications.workouts!.plans, isEmpty);
      expect(s.journalDb.journal, isNull);
      expect((s.status, s.stage), (DataStatus.welcome, SessionStage.welcome));
    },
  );

  test('nền tảng chưa hỗ trợ: không mở, không có nhật ký', () async {
    final s = AppBootstrap.unsupportedPlatform(pack: pack);
    addTearDown(s.dispose);
    await s.start();
    expect(s.status, DataStatus.unsupportedPlatform);
    expect(s.journalDb.journal, isNull);
    expect(s.backupRepository.canRestoreFromFile, isFalse);
  });

  test('lineCountsTowardUl đồng bộ với amountForUl cho vitA (retinol) và magnesium', () {
    final vitA = pack.nutrients['vitA']!;
    final mag = pack.nutrients['magnesium']!;

    expect(lineCountsTowardUl(vitA, source: IntakeSource.food, amounts: const {'vitA': 500, 'retinol': 500}), isTrue);
    expect(lineCountsTowardUl(vitA, source: IntakeSource.food, amounts: const {'vitA': 500}), isFalse);
    expect(lineCountsTowardUl(mag, source: IntakeSource.food, amounts: const {'magnesium': 200}), isFalse);
    expect(lineCountsTowardUl(mag, source: IntakeSource.supplement, amounts: const {'magnesium': 200}), isTrue);
  });
}
