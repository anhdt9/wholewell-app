import 'dart:io';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

/// Giờ cố định cho test: 09:00 ngày 24/11/2026 (giờ máy).
DateTime testNow() => DateTime(2026, 11, 24, 9);

const testConsent = ConsentInput(contentVersion: 'test-1', ageYears: 35, caution: false);

const testPack = 'test-pack-1';

/// Bỏ cột tên ngắn khi đọc của sản phẩm (v21), để giả lập CSDL v20.
const dropProductSpeechName = ['ALTER TABLE products DROP COLUMN speech_name'];

/// Bỏ cột giọng đọc tên của sản phẩm (v20) và cột của v21, để giả lập CSDL v19.
const dropProductSpeechLang = [...dropProductSpeechName, 'ALTER TABLE products DROP COLUMN speech_lang'];

/// Bỏ hai cột số viên mỗi lần của sản phẩm (v19) và cột của v20, để giả lập CSDL v18.
const dropProductUsualUnits = [
  ...dropProductSpeechLang,
  'ALTER TABLE products DROP COLUMN usual_units',
  'ALTER TABLE products DROP COLUMN serving_checked',
];

/// Bỏ cột vận động liên tục của hoạt động tự thêm (v18) và cột của v19, để giả lập CSDL v17.
const dropCustomActivitiesAerobic = [...dropProductUsualUnits, 'ALTER TABLE custom_activities DROP COLUMN aerobic'];

/// Bỏ phần kho dùng chung (v17) và cột của v18, để giả lập CSDL v16.
const dropHouseholdSchema = [
  ...dropCustomActivitiesAerobic,
  'DROP INDEX schedule_sets_member',
  'DROP INDEX dose_entries_member_day',
  'ALTER TABLE schedule_sets DROP COLUMN member_id',
  'ALTER TABLE dose_entries DROP COLUMN member_id',
  'ALTER TABLE settings DROP COLUMN household_enabled',
  'ALTER TABLE settings DROP COLUMN household_since',
  'DROP TABLE household_members',
];

/// Bỏ cột tìm kiếm không dấu và index (v16) và phần của v17, để giả lập CSDL v15.
const dropFoodSearchAscii = [
  ...dropHouseholdSchema,
  'DROP INDEX custom_foods_active',
  'DROP INDEX home_recipes_active',
  'ALTER TABLE custom_foods DROP COLUMN name_ascii',
  'ALTER TABLE home_recipes DROP COLUMN name_ascii',
];

/// Bỏ cột cân nặng lúc ghi buổi tập (v15) và phần của v16, để giả lập CSDL v14.
const dropWorkoutWeight = [...dropFoodSearchAscii, 'ALTER TABLE workout_entries DROP COLUMN weight_kg'];

/// Bỏ cột lịch đã bị thay (v14) và cột của v15, để giả lập CSDL v13.
const dropWorkoutPlansReplaced = [...dropWorkoutWeight, 'ALTER TABLE workout_plans DROP COLUMN replaced_by'];

/// Bỏ phần lịch tập (v13, cả cột của v14, v15), để giả lập CSDL cũ hơn v13.
const dropWorkoutPlansSchema = [
  ...dropWorkoutWeight,
  'DROP INDEX workout_entries_plan',
  'ALTER TABLE workout_entries DROP COLUMN plan_day',
  'ALTER TABLE workout_entries DROP COLUMN plan_id',
  'DROP TABLE workout_plan_skips',
  'DROP TABLE workout_plan_items',
  'DROP TABLE workout_plans',
];

/// Bỏ cột dạng trên nhãn (v12) và phần của v13, để giả lập CSDL cũ hơn v12.
const dropLabelFormColumns = [
  ...dropWorkoutPlansSchema,
  'ALTER TABLE ingredients DROP COLUMN label_form',
  'ALTER TABLE intake_lines DROP COLUMN label_form',
];

/// Bỏ hai bảng món nhà nấu (v11) và phần của v12, để giả lập CSDL cũ hơn v11.
const dropHomeRecipesTables = [...dropLabelFormColumns, 'DROP TABLE home_recipe_items', 'DROP TABLE home_recipes'];

/// Bỏ cột ngày dùng hết của hộp (v10) và phần của v11, để giả lập CSDL cũ hơn v10.
const dropBoxesFinishedAt = [...dropHomeRecipesTables, 'ALTER TABLE boxes DROP COLUMN finished_at'];

/// Bỏ bảng hoạt động tự thêm (v9) và phần của v10, để giả lập CSDL cũ hơn v9.
const dropCustomActivitiesTables = [...dropBoxesFinishedAt, 'DROP TABLE custom_activities'];

/// Bỏ các bảng từ v8 trở đi (ba bảng của thời gian biểu uống nước, rồi bảng của v9), để giả lập CSDL cũ hơn v8.
const dropWaterScheduleTables = [
  ...dropCustomActivitiesTables,
  'DROP TABLE water_occurrences',
  'DROP TABLE water_slots',
  'DROP TABLE water_schedule',
];

Directory tempDir() {
  final d = Directory.systemTemp.createTempSync('journal_db_');
  addTearDown(() {
    if (d.existsSync()) d.deleteSync(recursive: true);
  });
  return d;
}

DbOpener testOpener(
  Directory dir,
  SecureKeyStore keys, {
  int schemaVersion = currentSchemaVersion,
  Map<int, Migration>? migrations,
  DateTime Function() now = testNow,
}) => DbOpener(
  files: DbFiles(dir),
  keys: keys,
  executorFactory: sameIsolateExecutor,
  schemaVersion: schemaVersion,
  migrations: migrations,
  retryDelay: Duration.zero,
  now: now,
);

/// Tạo CSDL ở bước Đồng ý; đóng tự động khi test xong.
Future<DriftJournalRepository> createdRepo(DbOpener o) async {
  final r = await o.createNew(testConsent);
  expect(r, isA<Opened>());
  final repo = (r as Opened).repository;
  addTearDown(() async {
    try {
      await repo.close();
    } on Object {
      // Đã đóng trong test.
    }
  });
  return repo;
}

Future<DriftJournalRepository> reopened(DbOpener o) async {
  final r = await o.open();
  expect(r, isA<Opened>());
  final repo = (r as Opened).repository;
  addTearDown(() async {
    try {
      await repo.close();
    } on Object {
      // Đã đóng trong test.
    }
  });
  return repo;
}

IntakeLine line(String key, double v, {IntakeSource source = IntakeSource.food}) =>
    IntakeLine(nutrientId: key, source: source, amounts: {key: v});

FoodEntryInput food(
  String name,
  DateTime at,
  List<IntakeLine> lines, {
  Meal meal = Meal.breakfast,
  bool sugarKnown = true,
  double? basis,
  double qty = 1,
  String unit = 'bát',
}) => FoodEntryInput(
  at: at,
  meal: meal,
  name: name,
  portionUnit: unit,
  portionQty: qty,
  labelBasisQty: basis,
  labelBasisUnit: basis == null ? null : unit,
  addedSugarKnown: sugarKnown,
  packVersion: testPack,
  lines: lines,
);

List<String> fileNames(Directory d) =>
    [for (final e in d.listSync()) e.uri.pathSegments.where((s) => s.isNotEmpty).last]..sort();
