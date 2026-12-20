// Contract test của `changes` (ADR 0015, PR 5a-1).
//
// Bản CSDL chạy với update hook của SQLite (`Database.updatesSync`): mỗi hàm ghi phải báo đúng một sự kiện, tập
// bảng báo phải chứa mọi bảng SQLite thực sự đổi (kể cả xóa theo khóa ngoại), và gộp mọi ca của một hàm thì tập bảng
// khai không thừa bảng nào.
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:journal_db/src/connection.dart' show setUpConnection;
import 'package:test/test.dart';

import 'helpers.dart';

/// Ghi lại sự kiện của từng bước ghi.
abstract class _Recorder {
  _Recorder(this.repo) {
    repo.changes.listen(_events.add);
  }

  final JournalRepository repo;
  final _events = <JournalChange>[];

  /// Tập bảng báo trong `changes`, theo thứ tự bước.
  final reported = <(String, Set<String>?)>[];

  Set<String> _hookTablesSince();

  Future<T> step<T>(String name, Future<T> Function() op) async {
    final before = repo.lastChangeSeq;
    _events.clear();
    _hookTablesSince();
    final r = await op();
    // seq tăng đồng bộ: khi hàm ghi trả về thì đã tăng, trước khi sự kiện tới.
    expect(repo.lastChangeSeq, before + 1, reason: '$name: lastChangeSeq phải tăng đúng 1 khi hàm ghi trả về');
    await pumpEventQueue();
    expect(_events, hasLength(1), reason: '$name: mỗi lần ghi phát đúng một sự kiện');
    final e = _events.single;
    expect(e.seq, before + 1, reason: '$name: seq của sự kiện');
    reported.add((name, e.tables));
    onStep(name, e.tables, _hookTablesSince());
    return r;
  }

  /// Ghi lỗi: không phát sự kiện, `lastChangeSeq` giữ nguyên.
  Future<void> failingStep(String name, Future<Object?> Function() op) async {
    final before = repo.lastChangeSeq;
    _events.clear();
    await expectLater(op(), throwsA(anything), reason: name);
    await pumpEventQueue();
    expect(repo.lastChangeSeq, before, reason: '$name: ghi lỗi không tăng seq');
    expect(_events, isEmpty, reason: '$name: ghi lỗi không phát sự kiện');
    reported.add((name, null));
  }

  void onStep(String name, Set<String> reportedTables, Set<String> actual) {}
}

class _DriftRecorder extends _Recorder {
  _DriftRecorder(super.repo, this.hook);

  final Set<String> hook;

  /// Gộp bảng SQLite thực sự đổi theo hàm ghi (tên bước trước dấu ':').
  final actualByMethod = <String, Set<String>>{};
  final reportedByMethod = <String, Set<String>>{};

  @override
  Set<String> _hookTablesSince() {
    final s = {...hook};
    hook.clear();
    return s;
  }

  @override
  void onStep(String name, Set<String> reportedTables, Set<String> actual) {
    expect(
      actual.difference(reportedTables),
      isEmpty,
      reason: '$name: bảng đã đổi mà không báo (báo $reportedTables, thực đổi $actual)',
    );
    final method = name.split(':').first;
    (actualByMethod[method] ??= {}).addAll(actual);
    final prev = reportedByMethod[method];
    if (prev != null) expect(reportedTables, prev, reason: '$method: mọi lần gọi khai cùng tập bảng');
    reportedByMethod[method] = reportedTables;
  }
}

/// Bảng mà SQLite báo đổi qua update hook, cho mọi kết nối mở bằng [hookedExecutor].
final _hook = <String>{};

QueryExecutor hookedExecutor(File file, Uint8List key) {
  final k = Uint8List.fromList(key);
  return NativeDatabase(
    file,
    logStatements: false,
    enableMigrations: false,
    setup: (db) {
      setUpConnection(db, k);
      db.updatesSync.listen((u) => _hook.add(u.tableName));
    },
  );
}

const _profile = Profile(
  ageYears: 36,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

DoseInput _dose(
  int productId,
  DateTime at, {
  OccurrenceRef? occurrence,
  ExpiredBoxChoice expired = ExpiredBoxChoice.ask,
}) => DoseInput(
  at: at,
  productId: productId,
  kind: occurrence == null ? DoseKind.extra : DoseKind.scheduled,
  servings: 1,
  packVersion: testPack,
  lines: [line('vitamin_d', 10, source: IntakeSource.supplement)],
  occurrence: occurrence,
  expiredBoxes: expired,
);

/// Mọi hàm ghi của `JournalRepository`, đủ các nhánh để mỗi bảng khai đều có ca thực sự đổi.
Future<void> _scenario(_Recorder r) async {
  final repo = r.repo;
  final now = testNow();
  final today = dayKey(now);
  final tomorrow = nextDay(today);

  // Hồ sơ, cài đặt, đồng ý, trạng thái giao diện (gồm hai lần ghi trong `_syncStageFromRepo` của app).
  await r.step(
    'upgradeHealthConsent',
    () => repo.upgradeHealthConsent(contentVersion: 'test-2', ageYears: 36, caution: false),
  );
  await r.step('saveProfile', () => repo.saveProfile(_profile));
  await r.step('saveProfileWithCaution', () => repo.saveProfileWithCaution(_profile, caution: true));
  await r.step('bumpAgeIfDue:đến hạn', () => repo.bumpAgeIfDue(DateTime(2028, 12)));
  await r.step('bumpAgeIfDue:chưa đến hạn', () => repo.bumpAgeIfDue(DateTime(2028, 12)));
  await r.step('saveHideCalories', () => repo.saveHideCalories(true));
  await r.step('saveDayTimesSettings', () => repo.saveDayTimesSettings(const DayTimesSettings(wake: 330)));
  await r.step('saveShowTipCard', () => repo.saveShowTipCard(false));
  await r.step('grantNotificationConsent', () => repo.grantNotificationConsent('n-1'));
  await r.step('withdrawNotificationConsent', repo.withdrawNotificationConsent);
  await r.step('grantDriveConsent', () => repo.grantDriveConsent('d-1'));
  await r.step('withdrawDriveConsent', repo.withdrawDriveConsent);
  await r.step('saveOnboardingStep', () => repo.saveOnboardingStep(OnboardingStep.done));
  await r.step('setUiState', () => repo.setUiState('k', 'v'));
  await r.step('deleteUiState', () => repo.deleteUiState('k'));
  await r.step('clearAgeBumpedNotice', repo.clearAgeBumpedNotice);

  // Nước, buổi tập.
  final water = await r.step('addWater', () => repo.addWater(now, 250));
  await r.step('updateWater', () => repo.updateWater(water, at: now, ml: 300));
  await r.step('deleteWater', () => repo.deleteWater(water));
  final cup = await r.step('addWater', () => repo.addWater(now, 100));
  final goneCup = await r.step('deleteEntry(water)', () => repo.deleteEntry(JournalEntryKind.water, cup));
  await r.step('deleteEntry(water):không còn', () => repo.deleteEntry(JournalEntryKind.water, cup));
  await r.step('restoreEntry(water)', () => repo.restoreEntry(goneCup!));
  const run = WorkoutEntry(activityCode: '12030', minutes: 30);
  final workout = await r.step('addWorkout', () => repo.addWorkout(now, run));
  await r.step('updateWorkout', () => repo.updateWorkout(workout, now, run));
  await r.step('deleteWorkout', () => repo.deleteWorkout(workout));
  final walk = await r.step('addWorkout', () => repo.addWorkout(now, run));
  final goneWalk = await r.step('deleteEntry(workout)', () => repo.deleteEntry(JournalEntryKind.workout, walk));
  await r.step('restoreEntry(workout)', () => repo.restoreEntry(goneWalk!));

  // Món ăn (xóa món xóa dòng chất theo khóa ngoại).
  final rice = await r.step('addFood', () => repo.addFood(food('Cơm', now, [line('iron', 1)])));
  await r.step('updateFoodMeta', () => repo.updateFoodMeta(rice, at: now, meal: Meal.lunch));
  await r.step('moveFood', () => repo.moveFood(rice, now.add(const Duration(days: 1))));
  await r.step(
    'replaceFoodLines',
    () => repo.replaceFoodLines(rice, portionQty: 2, lines: [line('iron', 2)], packVersion: testPack),
  );
  await r.step('deleteFood', () => repo.deleteFood(rice));
  final label = await r.step('addFood', () => repo.addFood(food('Sữa', now, [line('calcium', 100)], basis: 1)));
  await r.step('scaleLabelFoodPortion', () => repo.scaleLabelFoodPortion(label, 2));
  final goneLabel = await r.step('deleteEntry(food)', () => repo.deleteEntry(JournalEntryKind.food, label));
  await r.step('restoreEntry(food)', () => repo.restoreEntry(goneLabel!));
  final custom = await r.step(
    'saveCustomFood',
    () => repo.saveCustomFood(
      const CustomFoodInput(
        name: 'Bánh',
        portionUnit: 'cái',
        labelBasisQty: 1,
        labelBasisUnit: 'cái',
        lines: [CustomFoodLine(nutrientId: 'iron', labelAmount: 1, labelUnit: 'mg', source: IntakeSource.food)],
      ),
    ),
  );
  await r.step('archiveCustomFood', () => repo.archiveCustomFood(custom));
  await r.step('unarchiveCustomFood', () => repo.unarchiveCustomFood(custom));
  const soup = HomeRecipeInput(
    name: 'Canh',
    servings: 2,
    items: [HomeRecipeItem(foodRef: 'usda:1', nameSnapshot: 'Cà chua', grams: 100)],
  );
  final home = await r.step('saveHomeRecipe', () => repo.saveHomeRecipe(soup));
  await r.step('saveHomeRecipe:sửa', () => repo.saveHomeRecipe(soup, id: home));
  await r.step('archiveHomeRecipe', () => repo.archiveHomeRecipe(home));
  await r.step('unarchiveHomeRecipe', () => repo.unarchiveHomeRecipe(home));

  // Sản phẩm, kho, lịch.
  final product = await r.step('addProduct', () => repo.addProduct('Vitamin D', CountUnit.tablet, 1));
  await r.step(
    'updateProduct',
    () => repo.updateProduct(product, name: 'Vitamin D3', countUnit: CountUnit.tablet, unitsPerServing: 1),
  );
  await r.step(
    'saveProductIngredients',
    () => repo.saveProductIngredients(product, const [IngredientDraft(nutrientId: 'vitamin_d', amountPerServing: 25)]),
  );
  final box = await r.step('addBox', () => repo.addBox(product, 30));
  await r.step('updateBox', () => repo.updateBox(box, remaining: 20));
  final morning = await r.step('addSchedule', () => repo.addSchedule(product, 480, 1, validFrom: today));
  final evening = await r.step('addSchedule', () => repo.addSchedule(product, 1200, 1, validFrom: today));
  final noon = await r.step('addSchedule', () => repo.addSchedule(product, 720, 1, validFrom: today));

  // Lần uống: ghi theo lịch (trừ kho), sửa, dời, gắn lại, bỏ đánh dấu, xóa.
  final taken = await r.step(
    'recordDose',
    () => repo.recordDose(_dose(product, now, occurrence: OccurrenceRef(morning, today))),
  );
  final takenId = (taken as DoseRecorded).id;
  await r.step(
    'updateDose',
    () => repo.updateDose(
      UpdateDoseInput(doseId: takenId, servings: 2, at: now, packVersion: testPack, lines: [line('vitamin_d', 20)]),
    ),
  );
  await r.step('moveDose', () => repo.moveDose(takenId, now.add(const Duration(minutes: 5))));
  await r.step('relinkDoseOccurrence', () => repo.relinkDoseOccurrence(takenId, OccurrenceRef(evening, today)));
  await r.step('skipOccurrence', () => repo.skipOccurrence(OccurrenceRef(noon, today)));
  await r.step('clearOccurrence:đã bỏ qua', () => repo.clearOccurrence(OccurrenceRef(noon, today)));
  await r.step('clearOccurrence:không có gì', () => repo.clearOccurrence(OccurrenceRef(noon, tomorrow)));
  await r.step('clearOccurrence:đã uống', () => repo.clearOccurrence(OccurrenceRef(evening, today)));
  final extra = await r.step(
    'recordDose',
    () => repo.recordDose(_dose(product, now, occurrence: OccurrenceRef(morning, today))),
  );
  final goneExtra = await r.step(
    'deleteEntry(dose)',
    () => repo.deleteEntry(JournalEntryKind.dose, (extra as DoseRecorded).id),
  );
  final restored = await r.step('restoreEntry(dose)', () => repo.restoreEntry(goneExtra!));
  await r.step('deleteDose', () => repo.deleteDose(restored));
  final kept = await r.step('recordDose', () => repo.recordDose(_dose(product, now)));
  // Đổi số đơn vị mỗi khẩu phần: quy đổi lịch và lần uống (đặc tả product-serving-edit).
  await r.step(
    'updateProduct:đổi khẩu phần',
    () => repo.updateProduct(product, name: 'Vitamin D3', countUnit: CountUnit.tablet, unitsPerServing: 2),
  );
  await r.step('deleteBox', () => repo.deleteBox(box));
  await r.step('deleteDose', () => repo.deleteDose((kept as DoseRecorded).id));

  // Kho chỉ còn hộp hết hạn: hỏi trước, không ghi gì mà vẫn báo (hàm ghi đã chạy xong).
  await r.step('addBox', () => repo.addBox(product, 10, expiryMonth: '2020-01'));
  await r.step('recordDose:hỏi hộp hết hạn', () => repo.recordDose(_dose(product, now)));

  await r.step('updateSchedule', () => repo.updateSchedule(morning, timeOfDay: 540, today: today));
  await r.step('endSchedule', () => repo.endSchedule(evening, today: today));
  await r.step('endSchedule:đã kết thúc', () => repo.endSchedule(evening, today: today));

  // Thời gian biểu (đặc tả timetables): tạo (chép từ cái mặc định), đổi tên, tắt, bật, xóa, hoàn tác; xóa hết rồi thêm
  // lịch thì tự tạo thời gian biểu mặc định.
  final extraSet = await r.step(
    'createScheduleSet',
    () => repo.createScheduleSet('Bộ mới', copyFrom: defaultScheduleSetId, today: today),
  );
  await r.step('renameScheduleSet', () => repo.renameScheduleSet(extraSet, 'Bộ mới 2'));
  await r.step('setScheduleSetEnabled', () => repo.setScheduleSetEnabled(extraSet, false, today: today));
  await r.step('setScheduleSetEnabled:bật', () => repo.setScheduleSetEnabled(extraSet, true, today: today));
  final deletion = await r.step('deleteScheduleSet', () => repo.deleteScheduleSet(extraSet, today: today));
  await r.step('undoDeleteScheduleSet', () => repo.undoDeleteScheduleSet(deletion));
  await r.step('deleteScheduleSet:mặc định', () => repo.deleteScheduleSet(defaultScheduleSetId, today: today));
  await r.step('deleteScheduleSet:bộ mới', () => repo.deleteScheduleSet(extraSet, today: today));
  await r.step('addSchedule:tự tạo thời gian biểu', () => repo.addSchedule(product, 600, 1, validFrom: today));
  await r.step('archiveProduct', () => repo.archiveProduct(product));
  await r.step('unarchiveProduct', () => repo.unarchiveProduct(product));

  // Xóa hẳn sản phẩm đã lưu trữ (đặc tả product-delete): có thành phần, hộp, lịch, lần uống theo lịch đã trừ kho.
  final gone = await r.step('addProduct', () => repo.addProduct('Sắt', CountUnit.tablet, 1));
  await r.step(
    'saveProductIngredients',
    () => repo.saveProductIngredients(gone, const [IngredientDraft(nutrientId: 'iron', amountPerServing: 18)]),
  );
  await r.step('addBox', () => repo.addBox(gone, 30));
  final goneMorning = await r.step('addSchedule', () => repo.addSchedule(gone, 480, 1, validFrom: today));
  await r.step('recordDose', () => repo.recordDose(_dose(gone, now, occurrence: OccurrenceRef(goneMorning, today))));
  await r.failingStep('deleteProduct:chưa lưu trữ', () => repo.deleteProduct(gone));
  await r.step('archiveProduct', () => repo.archiveProduct(gone));
  await r.step('deleteProduct', () => repo.deleteProduct(gone));
  await r.failingStep('deleteProduct:không còn', () => repo.deleteProduct(gone));

  // Hoạt động tự thêm (đặc tả custom-activity): thêm, sửa, ẩn, Hoàn tác.
  final activity = await r.step(
    'addCustomActivity',
    () => repo.addCustomActivity(
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 400, intensity: WorkoutIntensity.moderate),
    ),
  );
  await r.step(
    'updateCustomActivity',
    () => repo.updateCustomActivity(
      activity,
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 500, intensity: WorkoutIntensity.vigorous),
    ),
  );
  await r.step('setCustomActivityArchived', () => repo.setCustomActivityArchived(activity, true));
  await r.step('setCustomActivityArchived:hoàn tác', () => repo.setCustomActivityArchived(activity, false));

  // Thời gian biểu uống nước (đặc tả water-schedule): tạo lúc 6 giờ (mọi giờ còn ở hôm nay), thêm, sửa, đánh dấu; lần
  // nước ghi theo lịch bị dời ngày, xóa, xóa ngay rồi Hoàn tác thì dấu đổi theo; tắt, bật lúc 21 giờ (giờ đã qua chưa
  // đánh dấu dời sang mai); bỏ giờ đã đánh dấu, xóa thời gian biểu có dấu, Hoàn tác, tạo lại nhanh.
  final early = DateTime(now.year, now.month, now.day, 6);
  await r.step(
    'createWaterSchedule',
    () => repo.createWaterSchedule(const [
      (timeOfDay: 420, ml: 250),
      (timeOfDay: 600, ml: 250),
      (timeOfDay: 1200, ml: 250),
    ], now: early),
  );
  final waterSlots = (await repo.waterSchedule())!.slots;
  final at7 = waterSlots[0].id;
  final at10 = waterSlots[1].id;
  final added = await r.step('addWaterSlot', () => repo.addWaterSlot(780, 200, now: now));
  await r.step('updateWaterSlot', () => repo.updateWaterSlot(added, timeOfDay: 840, ml: 200, now: now));
  final sip = await r.step('logScheduledWater', () => repo.logScheduledWater(at7, day: today, at: now));
  await r.step('logScheduledWater:đã uống', () => repo.logScheduledWater(at7, day: today, at: now));
  await r.step('skipWaterSlot', () => repo.skipWaterSlot(at10, today));
  await r.step('clearWaterSkip', () => repo.clearWaterSkip(at10, today));
  await r.step(
    'updateWater:dời ngày',
    () => repo.updateWater(sip!, at: now.subtract(const Duration(days: 2)), ml: 250),
  );
  final sip2 = await r.step('logScheduledWater', () => repo.logScheduledWater(at7, day: today, at: now));
  await r.step('deleteWater:theo lịch', () => repo.deleteWater(sip2!));
  final sip3 = await r.step('logScheduledWater', () => repo.logScheduledWater(at7, day: today, at: now));
  final goneSip = await r.step('deleteEntry(water):theo lịch', () => repo.deleteEntry(JournalEntryKind.water, sip3!));
  await r.step('restoreEntry(water):theo lịch', () => repo.restoreEntry(goneSip!));
  await r.step('setWaterScheduleEnabled', () => repo.setWaterScheduleEnabled(false, now: now));
  await r.step(
    'setWaterScheduleEnabled:bật',
    () => repo.setWaterScheduleEnabled(true, now: DateTime(now.year, now.month, now.day, 21)),
  );
  await r.step('removeWaterSlot', () => repo.removeWaterSlot(at7));
  await r.step('skipWaterSlot', () => repo.skipWaterSlot(at10, today));
  final waterDeletion = await r.step('deleteWaterSchedule', repo.deleteWaterSchedule);
  await r.step('deleteWaterSchedule:không có', repo.deleteWaterSchedule);
  await r.step('undoDeleteWaterSchedule', () => repo.undoDeleteWaterSchedule(waterDeletion!));
  await r.step('replaceWaterSlots', () => repo.replaceWaterSlots(const [(timeOfDay: 480, ml: 300)], now: now));

  // Lịch tập (đặc tả planner, đợt 4): thêm, bỏ qua rồi ghi buổi (bỏ dấu bỏ qua), ghi lần hai (không ghi), hủy bỏ qua,
  // sửa (lịch bắt đầu từ trước: đóng dòng cũ, mở dòng mới), xóa, Hoàn tác; buổi tập thay cho buổi theo lịch.
  const gym = WorkoutPlanInput(
    name: 'Gym',
    timeOfDay: 1080,
    validFrom: '2026-01-01',
    items: [WorkoutPlanItem('02010', 20), WorkoutPlanItem('02050', 40)],
  );
  final plan = await r.step('addWorkoutPlan', () => repo.addWorkoutPlan(gym));
  final session = (planId: plan, day: today);
  await r.step('skipWorkoutPlanSession', () => repo.skipWorkoutPlanSession(session));
  await r.step('clearWorkoutPlanSkip', () => repo.clearWorkoutPlanSkip(session));
  await r.step('skipWorkoutPlanSession', () => repo.skipWorkoutPlanSession(session));
  await r.step('logWorkoutPlanSession', () => repo.logWorkoutPlanSession(session, items: gym.items, startAt: now));
  await r.step(
    'logWorkoutPlanSession:đã tập',
    () => repo.logWorkoutPlanSession(session, items: gym.items, startAt: now),
  );
  final changed = await r.step('updateWorkoutPlan', () => repo.updateWorkoutPlan(plan, gym, today: today));
  final ended = await r.step('endWorkoutPlan', () => repo.endWorkoutPlan(changed.planId, today: today));
  await r.step('undoEndWorkoutPlan', () => repo.undoEndWorkoutPlan(ended));
  await r.step('addWorkout:thay cho buổi theo lịch', () => repo.addWorkout(now, run, plan: session));

  // Kho dùng chung trong nhà: bật, thêm người nhà, lịch của họ, tự trừ kho, xóa (kho không trả lại), tắt.
  final stock = await r.step('addProduct', () => repo.addProduct('Canxi', CountUnit.tablet, 1));
  await r.step('addBox', () => repo.addBox(stock, 40));
  await r.step('setHouseholdEnabled:bật', () => repo.setHouseholdEnabled(true));
  const mom = HouseholdMemberInput(name: 'Mẹ', color: 1);
  final memberId = await r.step('addHouseholdMember', () => repo.addHouseholdMember(mom));
  await r.step(
    'updateHouseholdMember',
    () => repo.updateHouseholdMember(memberId, const HouseholdMemberInput(name: 'Má', color: 2)),
  );
  final member = repo.forMember(memberId);
  // 22:30: sau lúc bật (09:00), trước lúc trừ (23:00).
  await r.step('addSchedule', () => member.addSchedule(stock, 22 * 60 + 30, 1, validFrom: today));
  await r.step(
    'deductDueMemberDoses',
    () => repo.deductDueMemberDoses(DateTime(now.year, now.month, now.day, 23), packVersion: testPack),
  );
  await r.step('deleteHouseholdMember', () => repo.deleteHouseholdMember(memberId));
  await r.step('setHouseholdEnabled:tắt', () => repo.setHouseholdEnabled(false));

  // Ghi lỗi: không phát, không tăng seq.
  await r.failingStep('updateSchedule:không có lịch', () => repo.updateSchedule(9999, today: today));
  await r.failingStep(
    'createWaterSchedule:đã có',
    () => repo.createWaterSchedule(const [(timeOfDay: 480, ml: 300)], now: now),
  );
}

void main() {
  test('bản CSDL: mỗi hàm ghi báo đúng các bảng SQLite thực sự đổi (update hook), không khai thừa', () async {
    final opener = DbOpener(
      files: DbFiles(tempDir()),
      keys: FakeSecureKeyStore(),
      executorFactory: hookedExecutor,
      retryDelay: Duration.zero,
      now: testNow,
    );
    final repo = await createdRepo(opener);
    final r = _DriftRecorder(repo, _hook);
    await _scenario(r);

    for (final MapEntry(key: method, value: declared) in r.reportedByMethod.entries) {
      expect(
        declared.difference(r.actualByMethod[method]!),
        isEmpty,
        reason: '$method: khai bảng mà không ca nào đổi (khai $declared, thực đổi ${r.actualByMethod[method]})',
      );
    }
    // `deleteEntry(food)`, `deleteEntry(water)`… là một hàm ghi, báo bảng theo loại mục.
    expect(
      {for (final k in r.reportedByMethod.keys) k.split('(').first},
      hasLength(85),
      reason: 'đủ 85 hàm ghi của JournalRepository',
    );
  });

  test('lastChangeSeq tăng khi hàm ghi trả về; mọi bảng có tên trong JournalTables.all', () async {
    final repo = memoryJournalRepository();
    final events = <JournalChange>[];
    repo.changes.listen(events.add);
    await repo.addWater(testNow(), 100);
    expect(repo.lastChangeSeq, 1);
    await pumpEventQueue();
    expect(events.single.seq, 1);
    expect(JournalTables.all, hasLength(29));
  });
}
