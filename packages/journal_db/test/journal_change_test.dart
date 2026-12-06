// Contract test của `changes` (ADR 0015, PR 5a-1).
//
// Bản CSDL chạy với update hook của SQLite (`Database.updatesSync`): mỗi hàm ghi phải báo đúng một sự kiện, tập
// bảng báo phải chứa mọi bảng SQLite thực sự đổi (kể cả xóa theo khóa ngoại), và gộp mọi ca của một hàm thì tập bảng
// khai không thừa bảng nào. Bản bộ nhớ chạy cùng kịch bản và phải báo giống hệt bản CSDL.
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

class _MemoryRecorder extends _Recorder {
  _MemoryRecorder(super.repo);

  @override
  Set<String> _hookTablesSince() => const {};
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

  // Ghi lỗi: không phát, không tăng seq.
  await r.failingStep('updateSchedule:không có lịch', () => repo.updateSchedule(9999, today: today));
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
      hasLength(53),
      reason: 'đủ 53 hàm ghi của JournalRepository',
    );
  });

  test('bản bộ nhớ báo giống hệt bản CSDL', () async {
    final opener = DbOpener(
      files: DbFiles(tempDir()),
      keys: FakeSecureKeyStore(),
      executorFactory: hookedExecutor,
      retryDelay: Duration.zero,
      now: testNow,
    );
    final drift = _DriftRecorder(await createdRepo(opener), _hook);
    await _scenario(drift);
    final memory = _MemoryRecorder(InMemoryJournalRepository());
    await _scenario(memory);
    expect(memory.reported, drift.reported);
  });

  test('lastChangeSeq tăng khi hàm ghi trả về; mọi bảng có tên trong JournalTables.all', () async {
    final repo = InMemoryJournalRepository();
    final events = <JournalChange>[];
    repo.changes.listen(events.add);
    await repo.addWater(testNow(), 100);
    expect(repo.lastChangeSeq, 1);
    await pumpEventQueue();
    expect(events.single.seq, 1);
    expect(JournalTables.all, hasLength(19));
  });
}
