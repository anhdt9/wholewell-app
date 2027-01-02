/// Lược đồ CSDL (đặc tả encrypted-db, mục Lược đồ v1).
///
/// Thời điểm: mili giây UTC (`at`) kèm độ lệch múi giờ lúc ghi (`tz_offset`, phút);
/// `day` là YYYY-MM-DD theo giờ địa phương lúc ăn, uống. Lượng chất theo đơn vị chuẩn
/// của gói dữ liệu. Không có cột tên bệnh, tên thuốc; thai kỳ thêm ở giai đoạn 2.
library;

import 'package:health_engine/health_engine.dart' show normalizeSearchAscii;
import 'package:sqlite3/sqlite3.dart' show Database;

import 'models.dart' show defaultScheduleSetName;

/// Phiên bản lược đồ bản app này biết.
const currentSchemaVersion = 21;

/// Các bước di chuyển lược đồ mặc định (từ phiên bản n lên n + 1).
final Map<int, void Function(Database db)> defaultDbMigrations = {
  1: (db) {
    db.execute('ALTER TABLE products ADD COLUMN barcode TEXT');
    db.execute('CREATE INDEX IF NOT EXISTS idx_products_barcode ON products (barcode) WHERE barcode IS NOT NULL');
  },
  2: (db) {
    db.execute(
      'ALTER TABLE settings ADD COLUMN has_breakfast INTEGER NOT NULL DEFAULT 1 CHECK (has_breakfast IN (0, 1))',
    );
    db.execute('ALTER TABLE settings ADD COLUMN has_lunch INTEGER NOT NULL DEFAULT 1 CHECK (has_lunch IN (0, 1))');
    db.execute('ALTER TABLE settings ADD COLUMN has_dinner INTEGER NOT NULL DEFAULT 1 CHECK (has_dinner IN (0, 1))');
    db.execute(
      'ALTER TABLE settings ADD COLUMN reminder_show_details INTEGER NOT NULL DEFAULT 1 CHECK (reminder_show_details IN (0, 1))',
    );
  },
  3: (db) {
    for (final sql in hotQueryIndexes) {
      db.execute(sql);
    }
  },
  4: (db) => db.execute(ingredientsFolicAcidColumn),
  5: (db) {
    for (final sql in schedulesKindColumns) {
      db.execute(sql);
    }
  },
  6: (db) {
    for (final sql in scheduleSetsSchema) {
      db.execute(sql);
    }
  },
  7: (db) {
    for (final sql in waterScheduleSchema) {
      db.execute(sql);
    }
  },
  8: (db) {
    for (final sql in customActivitiesSchema) {
      db.execute(sql);
    }
  },
  9: (db) {
    for (final sql in boxesFinishedAtSchema) {
      db.execute(sql);
    }
  },
  10: (db) {
    for (final sql in homeRecipesSchema) {
      db.execute(sql);
    }
  },
  11: (db) {
    for (final sql in labelFormColumns) {
      db.execute(sql);
    }
  },
  12: (db) {
    for (final sql in workoutPlansSchema) {
      db.execute(sql);
    }
  },
  13: (db) => db.execute(workoutPlansReplacedColumn),
  14: (db) {
    for (final sql in workoutWeightSchema) {
      db.execute(sql);
    }
  },
  15: _migrateFoodSearchAscii,
  16: (db) {
    for (final sql in householdSchema) {
      db.execute(sql);
    }
  },
  17: (db) => db.execute(customActivitiesAerobicColumn),
  18: (db) {
    for (final sql in productUsualUnitsColumns) {
      db.execute(sql);
    }
  },
  19: (db) => db.execute(productSpeechLangColumn),
  20: (db) => db.execute(productSpeechNameColumn),
};

/// Tên ngắn người dùng đặt để đọc to thay tên sản phẩm (v21; đặc tả doc-to-nhac-uong); `NULL` là đọc tên sản phẩm.
const productSpeechNameColumn =
    "ALTER TABLE products ADD COLUMN speech_name TEXT CHECK (speech_name IS NULL OR trim(speech_name) <> '')";

/// Giọng đọc tên sản phẩm khi đọc to lời nhắc (v20; đặc tả doc-to-nhac-uong): mã ngôn ngữ người dùng chọn; `NULL` là app
/// tự nhận.
const productSpeechLangColumn =
    'ALTER TABLE products ADD COLUMN speech_lang TEXT CHECK (speech_lang IS NULL OR speech_lang IN '
    "('vi', 'en', 'fr', 'de', 'es', 'ja', 'ko', 'zh'))";

/// Số viên người dùng uống mỗi lần (v19; đặc tả so-vien-thuc-uong): `usual_units` theo đơn vị đếm của sản phẩm, chỉ để
/// điền sẵn lịch và lần uống mới; `NULL` là theo số trên nhãn (`units_per_serving`). `serving_checked`: người dùng đã
/// chọn giữ `units_per_serving` khác thư viện nhãn, không nhắc lại.
const productUsualUnitsColumns = <String>[
  'ALTER TABLE products ADD COLUMN usual_units REAL CHECK (usual_units IS NULL OR usual_units > 0)',
  'ALTER TABLE products ADD COLUMN serving_checked INTEGER NOT NULL DEFAULT 0 CHECK (serving_checked IN (0, 1))',
];

/// Hoạt động tự thêm có vận động liên tục hay chỉ tập tăng cơ (v18; đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8).
/// 0: phút không tính vào phút vận động, như bài tạ của thư viện. Hoạt động có từ trước là 1, giữ cách tính cũ.
const customActivitiesAerobicColumn =
    'ALTER TABLE custom_activities ADD COLUMN aerobic INTEGER NOT NULL DEFAULT 1 CHECK (aerobic IN (0, 1))';

/// Kho dùng chung trong nhà (v17; đặc tả kho-dung-chung): người nhà và phạm vi của lịch, lần uống.
///
/// - `household_members`: hồ sơ vắn tắt của người nhà. Chỉ người đủ điều kiện so giới hạn (`limits_checked = 1`: từ 18
///   tuổi, không mang thai, không cho con bú) mới có tuổi, giới, câu thận trọng; người khác chỉ có tên, màu, ngày đồng
///   ý. `consented_at`: lúc chủ máy tích ô người nhà đồng ý.
/// - `schedule_sets.member_id`: thời gian biểu của một người nhà (mỗi người đúng một); null là của chủ máy. Lịch thuộc
///   người nhà theo thời gian biểu của nó, không có cột riêng.
/// - `dose_entries.member_id`: lần uống của người nhà; null là của chủ máy. Lần uống của người nhà không có dòng chất
///   (`intake_lines`), nên không vào lượng nạp, cảnh báo, lịch sử của chủ máy.
/// - `settings.household_enabled`, `household_since`: bật tính năng và ngày bật gần nhất (tự trừ kho chỉ từ ngày này).
const householdSchema = <String>[
  '''
CREATE TABLE household_members (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 20),
  color INTEGER NOT NULL CHECK (color BETWEEN 0 AND 5),
  consented_at INTEGER NOT NULL,
  limits_checked INTEGER NOT NULL CHECK (limits_checked IN (0, 1)),
  age_years INTEGER CHECK (age_years IS NULL OR age_years BETWEEN 18 AND 120),
  age_entered_on TEXT,
  sex TEXT CHECK (sex IS NULL OR sex IN ('male', 'female')),
  caution INTEGER CHECK (caution IS NULL OR caution IN (0, 1)),
  caution_answered_on TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  CHECK (
    (limits_checked = 1 AND age_years IS NOT NULL AND age_entered_on IS NOT NULL AND sex IS NOT NULL
      AND caution IS NOT NULL AND caution_answered_on IS NOT NULL)
    OR (limits_checked = 0 AND age_years IS NULL AND age_entered_on IS NULL AND sex IS NULL
      AND caution IS NULL AND caution_answered_on IS NULL)
  )
)''',
  'ALTER TABLE schedule_sets ADD COLUMN member_id INTEGER',
  'ALTER TABLE dose_entries ADD COLUMN member_id INTEGER',
  'ALTER TABLE settings ADD COLUMN household_enabled INTEGER NOT NULL DEFAULT 0 CHECK (household_enabled IN (0, 1))',
  'ALTER TABLE settings ADD COLUMN household_since TEXT',
  'CREATE INDEX IF NOT EXISTS schedule_sets_member ON schedule_sets (member_id)',
  'CREATE INDEX IF NOT EXISTS dose_entries_member_day ON dose_entries (member_id, day)',
];

/// Cột tìm kiếm không dấu `name_ascii` và index cho món tự tạo / món nhà nấu (v16): lọc bằng SQLite thay vì đọc toàn
/// bảng về Dart rồi mới bỏ dấu mỗi lần gõ tìm.
const foodSearchAsciiSchema = <String>[
  "ALTER TABLE custom_foods ADD COLUMN name_ascii TEXT NOT NULL DEFAULT ''",
  'CREATE INDEX IF NOT EXISTS custom_foods_active ON custom_foods (archived, created_at DESC, id DESC)',
  "ALTER TABLE home_recipes ADD COLUMN name_ascii TEXT NOT NULL DEFAULT ''",
  'CREATE INDEX IF NOT EXISTS home_recipes_active ON home_recipes (archived, updated_at DESC, id DESC)',
];

void _migrateFoodSearchAscii(Database db) {
  for (final sql in foodSearchAsciiSchema) {
    db.execute(sql);
  }
  for (final table in const ['custom_foods', 'home_recipes']) {
    final rows = db.select('SELECT id, name FROM $table');
    if (rows.isEmpty) continue;
    final stmt = db.prepare('UPDATE $table SET name_ascii = ? WHERE id = ?');
    try {
      for (final r in rows) {
        stmt.execute([normalizeSearchAscii(r['name']! as String), r['id']]);
      }
    } finally {
      stmt.close();
    }
  }
}

/// Cân nặng lúc ghi buổi tập (v15; đặc tả workout-weight): cân nặng của hồ sơ lúc ghi, để calo buổi đã ghi không đổi khi
/// sửa hồ sơ; sửa buổi tập giữ số này. Buổi đã có nhận cân nặng hiện tại của hồ sơ, nên số không đổi khi nâng cấp.
/// `NULL`: hồ sơ chưa có cân nặng (engine dùng cân nặng của hồ sơ).
const workoutWeightSchema = <String>[
  'ALTER TABLE workout_entries ADD COLUMN weight_kg REAL CHECK (weight_kg IS NULL OR weight_kg > 0)',
  'UPDATE workout_entries SET weight_kg = (SELECT weight_kg FROM profile WHERE id = 1)',
];

/// Lịch tập đã được thay bởi bản sửa (v14; thử trên máy 16/12/2026): mã dòng lịch mới. Dòng cũ còn hiệu lực tới ngày
/// áp dụng (buổi các ngày trước, buổi hôm nay đã đánh dấu) nhưng không hiện ở "Các lịch". `NULL`: chưa bị thay.
const workoutPlansReplacedColumn = 'ALTER TABLE workout_plans ADD COLUMN replaced_by INTEGER';

/// Lịch tập (v13; đặc tả planner, đợt 4). `workout_plans`: giờ, mặt nạ thứ (như `schedules.weekdays`), hiệu lực
/// `[valid_from, valid_to)`, nhắc; sửa lịch đang chạy là đóng dòng cũ và mở dòng mới nên quá khứ giữ nguyên, không xóa
/// dòng. `workout_plan_items`: các hoạt động và số phút, theo thứ tự. `workout_plan_skips`: buổi bỏ qua. Buổi tập ghi từ
/// lịch có `plan_id`, `plan_day` (ngày của buổi theo lịch); buổi theo lịch "đã tập" khi còn ít nhất một buổi trỏ tới nó.
/// `plan_id` là số nguyên thường, không `REFERENCES` (như `schedules.set_id`): dòng lịch không bao giờ bị xóa.
const workoutPlansSchema = <String>[
  '''
CREATE TABLE workout_plans (
  id INTEGER PRIMARY KEY,
  name TEXT CHECK (name IS NULL OR length(name) BETWEEN 1 AND 40),
  time_of_day INTEGER NOT NULL CHECK (time_of_day BETWEEN 0 AND 1439),
  weekdays INTEGER NOT NULL DEFAULT 127 CHECK (weekdays BETWEEN 1 AND 127),
  valid_from TEXT NOT NULL,
  valid_to TEXT,
  remind INTEGER NOT NULL DEFAULT 1 CHECK (remind IN (0, 1)),
  created_at INTEGER NOT NULL,
  CHECK (valid_to IS NULL OR valid_to >= valid_from)
)''',
  '''
CREATE TABLE workout_plan_items (
  plan_id INTEGER NOT NULL REFERENCES workout_plans (id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  activity_code TEXT NOT NULL,
  minutes REAL NOT NULL CHECK (minutes > 0 AND minutes <= 600),
  PRIMARY KEY (plan_id, position)
)''',
  '''
CREATE TABLE workout_plan_skips (
  plan_id INTEGER NOT NULL REFERENCES workout_plans (id) ON DELETE CASCADE,
  day TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (plan_id, day)
)''',
  'ALTER TABLE workout_entries ADD COLUMN plan_id INTEGER',
  'ALTER TABLE workout_entries ADD COLUMN plan_day TEXT',
  'CREATE INDEX workout_entries_plan ON workout_entries (plan_id, plan_day) WHERE plan_id IS NOT NULL',
  'CREATE INDEX workout_plans_valid ON workout_plans (valid_to, valid_from)',
];

/// Dạng trên nhãn (v12; đặc tả label-reading-accuracy, mục 3): chữ trên nhãn sau "as" hay trong ngoặc, vd. "thiamine
/// HCl", giữ nguyên như in để người dùng so với lọ. Chỉ để xem, không đổi cách tính (cách tính vẫn theo `form`). Lần
/// uống lưu dạng của lần đó; dòng cũ để `NULL`.
const labelFormColumns = <String>[
  'ALTER TABLE ingredients ADD COLUMN label_form TEXT',
  'ALTER TABLE intake_lines ADD COLUMN label_form TEXT',
];

/// Món nhà nấu (v11; đặc tả home-recipes), chỉ thêm bảng. Lần ghi món dùng `food_entries.food_ref = 'home:<id>'` và lưu
/// sẵn dòng chất như mọi món. Bỏ lưu là ẩn (`archived`), không xóa dòng. Nguyên liệu xóa theo món.
const homeRecipesSchema = <String>[
  '''
CREATE TABLE home_recipes (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  servings REAL NOT NULL CHECK (servings > 0),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
)''',
  '''
CREATE TABLE home_recipe_items (
  recipe_id INTEGER NOT NULL REFERENCES home_recipes (id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  food_ref TEXT NOT NULL,
  name_snapshot TEXT NOT NULL,
  grams REAL NOT NULL CHECK (grams > 0),
  PRIMARY KEY (recipe_id, position)
)''',
];

/// Lúc hộp dùng hết (v10; đặc tả stock-overview-expiry): mili giây UTC lúc số còn lại về 0, `NULL` khi hộp còn số dương
/// hay không rõ. Hộp cũ đang về 0 lấy lúc ghi của lần uống cuối có trừ vào hộp; không có thì để `NULL`.
const boxesFinishedAtSchema = <String>[
  'ALTER TABLE boxes ADD COLUMN finished_at INTEGER',
  '''
UPDATE boxes SET finished_at = (
  SELECT MAX(e.at) FROM dose_box_deductions d JOIN dose_entries e ON e.id = d.dose_entry_id WHERE d.box_id = boxes.id
)
WHERE remaining <= 0''',
];

/// Hoạt động tự thêm (v9; đặc tả custom-activity), chỉ thêm bảng. Buổi tập dùng hoạt động này lưu
/// `workout_entries.activity_code = 'custom:<id>'`. Xóa là ẩn (`archived`), không xóa dòng: buổi tập cũ vẫn có tên và số.
/// Tên không trùng do app kiểm (so cả tên trong thư viện, không phân biệt hoa thường và dấu).
const customActivitiesSchema = <String>[
  '''
CREATE TABLE custom_activities (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 40),
  kcal_per_hour REAL CHECK (kcal_per_hour IS NULL OR (kcal_per_hour > 0 AND kcal_per_hour <= 2000)),
  intensity TEXT NOT NULL CHECK (intensity IN ('light', 'moderate', 'vigorous')),
  muscle_strengthening INTEGER NOT NULL DEFAULT 0 CHECK (muscle_strengthening IN (0, 1)),
  created_at INTEGER NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
)''',
];

/// Thời gian biểu uống nước (v8; đặc tả water-schedule), chỉ thêm bảng. `water_schedule` có nhiều nhất một dòng (chưa
/// có dòng là chưa tạo). `water_slots`: mỗi giờ một lượng (ml), giờ không trùng; `starts_on` là ngày đầu tiên giờ đó có
/// hiệu lực (giờ đã qua lúc tạo, sửa, bật thì từ ngày mai). `water_occurrences`: dấu của một giờ trong một ngày, cùng
/// khuôn với `dose_occurrences`; xóa giờ hay xóa lần nước thì dấu mất theo.
const waterScheduleSchema = <String>[
  '''
CREATE TABLE water_schedule (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1))
)''',
  '''
CREATE TABLE water_slots (
  id INTEGER PRIMARY KEY,
  time_of_day INTEGER NOT NULL UNIQUE CHECK (time_of_day BETWEEN 0 AND 1439),
  ml REAL NOT NULL CHECK (ml > 0),
  starts_on TEXT NOT NULL
)''',
  '''
CREATE TABLE water_occurrences (
  slot_id INTEGER NOT NULL REFERENCES water_slots (id) ON DELETE CASCADE,
  day TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('taken', 'skipped')),
  water_entry_id INTEGER UNIQUE REFERENCES water_entries (id) ON DELETE CASCADE,
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (slot_id, day),
  CHECK ((status = 'taken') = (water_entry_id IS NOT NULL))
)''',
  'CREATE INDEX water_occurrences_day ON water_occurrences (day)',
];

/// Lượng axit folic (µg mỗi khẩu phần) nhãn ghi kèm dòng folate µg DFE, vd. "Folate 1700 mcg DFE (1020 mcg folic acid)"
/// (v5; tái kiểm 03/12/2026, A3): phần tính giới hạn lấy đúng số này thay cho số suy ra từ DFE (làm tròn trên nhãn có
/// thể làm số suy ra thấp hơn). Null khi nhãn không ghi.
const ingredientsFolicAcidColumn =
    'ALTER TABLE ingredients ADD COLUMN folic_acid_ug REAL CHECK (folic_acid_ug IS NULL OR folic_acid_ug >= 0)';

/// Kiểu lặp của lịch uống (v6; đặc tả planner, đợt 3): `weekdays` là mặt nạ 7 thứ (bit 0 là thứ hai, bit 6 là chủ nhật;
/// lịch cũ là cả 7), `anytime` là lịch không giờ cố định (khi có thì `time_of_day` là giờ nhắc nếu `remind`), `remind`
/// là có nhắc giờ hay không (lịch cũ là có).
const schedulesKindColumns = <String>[
  'ALTER TABLE schedules ADD COLUMN weekdays INTEGER NOT NULL DEFAULT 127 CHECK (weekdays BETWEEN 1 AND 127)',
  'ALTER TABLE schedules ADD COLUMN anytime INTEGER NOT NULL DEFAULT 0 CHECK (anytime IN (0, 1))',
  'ALTER TABLE schedules ADD COLUMN remind INTEGER NOT NULL DEFAULT 1 CHECK (remind IN (0, 1))',
];

/// Thời gian biểu (bộ lịch, v7; đặc tả timetables): bảng `schedule_sets` và cột `schedules.set_id` (số nguyên thường,
/// không `REFERENCES`: SQLite không cho thêm cột tham chiếu có giá trị mặc định khác null khi đang bật khóa ngoại),
/// `suspended` (lịch bị kết thúc do Tắt) và `suspended_to` (ngày kết thúc ban đầu để Bật lập lại đúng). `deleted_on` là
/// ngày xóa mềm. Lịch cũ thuộc thời gian biểu mã 1, tên "Thời gian biểu của tôi", đang bật.
const scheduleSetsSchema = <String>[
  '''
CREATE TABLE schedule_sets (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 40),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
  created_at TEXT NOT NULL,
  deleted_on TEXT
)''',
  "INSERT INTO schedule_sets (id, name, enabled, created_at) VALUES (1, '$defaultScheduleSetName', 1, date('now'))",
  'ALTER TABLE schedules ADD COLUMN set_id INTEGER NOT NULL DEFAULT 1',
  'ALTER TABLE schedules ADD COLUMN suspended INTEGER NOT NULL DEFAULT 0 CHECK (suspended IN (0, 1))',
  'ALTER TABLE schedules ADD COLUMN suspended_to TEXT',
  'CREATE INDEX IF NOT EXISTS schedules_set ON schedules (set_id)',
];

/// Index cho các truy vấn nóng (v4; rà soát chất lượng 02/12/2026, P2-6): món gần đây, lần uống nước gần nhất, lần
/// uống theo ngày, lịch còn hiệu lực.
const hotQueryIndexes = <String>[
  'CREATE INDEX IF NOT EXISTS food_entries_at ON food_entries (at, id)',
  'CREATE INDEX IF NOT EXISTS water_entries_at ON water_entries (at, id)',
  'CREATE INDEX IF NOT EXISTS dose_occurrences_day ON dose_occurrences (day)',
  'CREATE INDEX IF NOT EXISTS schedules_valid ON schedules (valid_to, valid_from)',
];

/// Các câu tạo lược đồ mới nhất, chạy trong một giao dịch khi tạo CSDL mới.
List<String> get schemaCurrent => [
  ...schemaV1.map((s) {
    if (s.contains('CREATE TABLE products (')) {
      return '''
CREATE TABLE products (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  count_unit TEXT NOT NULL
    CHECK (count_unit IN ('tablet', 'capsule', 'softgel', 'sachet', 'drop', 'ml', 'g')),
  units_per_serving REAL NOT NULL CHECK (units_per_serving > 0),
  barcode TEXT,
  created_at INTEGER NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
)''';
    }
    if (s.contains('CREATE TABLE settings (')) {
      return '''
CREATE TABLE settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  hide_calories INTEGER CHECK (hide_calories IN (0, 1)),
  show_tip_card INTEGER NOT NULL DEFAULT 1 CHECK (show_tip_card IN (0, 1)),
  wake INTEGER NOT NULL DEFAULT 360 CHECK (wake BETWEEN 0 AND 1439),
  breakfast INTEGER NOT NULL DEFAULT 420 CHECK (breakfast BETWEEN 0 AND 1439),
  lunch INTEGER NOT NULL DEFAULT 720 CHECK (lunch BETWEEN 0 AND 1439),
  dinner INTEGER NOT NULL DEFAULT 1140 CHECK (dinner BETWEEN 0 AND 1439),
  sleep INTEGER NOT NULL DEFAULT 1350 CHECK (sleep BETWEEN 0 AND 1439),
  day_times_confirmed INTEGER NOT NULL DEFAULT 0 CHECK (day_times_confirmed IN (0, 1)),
  has_breakfast INTEGER NOT NULL DEFAULT 1 CHECK (has_breakfast IN (0, 1)),
  has_lunch INTEGER NOT NULL DEFAULT 1 CHECK (has_lunch IN (0, 1)),
  has_dinner INTEGER NOT NULL DEFAULT 1 CHECK (has_dinner IN (0, 1)),
  reminder_show_details INTEGER NOT NULL DEFAULT 1 CHECK (reminder_show_details IN (0, 1))
)''';
    }
    return s;
  }),
  'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products (barcode) WHERE barcode IS NOT NULL',
  ...hotQueryIndexes,
  ingredientsFolicAcidColumn,
  ...schedulesKindColumns,
  ...scheduleSetsSchema,
  ...waterScheduleSchema,
  ...customActivitiesSchema,
  ...boxesFinishedAtSchema,
  ...homeRecipesSchema,
  ...labelFormColumns,
  ...workoutPlansSchema,
  workoutPlansReplacedColumn,
  ...workoutWeightSchema,
  ...foodSearchAsciiSchema,
  ...householdSchema,
  customActivitiesAerobicColumn,
  ...productUsualUnitsColumns,
  productSpeechLangColumn,
  productSpeechNameColumn,
];

/// Các câu tạo lược đồ v1, chạy trong một giao dịch.
const schemaV1 = <String>[
  '''
CREATE TABLE meta (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  schema_version INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  onboarding_step TEXT NOT NULL
    CHECK (onboarding_step IN ('body_profile', 'calorie_display', 'done'))
)''',
  '''
CREATE TABLE consents (
  id INTEGER PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('health_data', 'notifications', 'drive')),
  content_version TEXT NOT NULL,
  granted_at INTEGER NOT NULL,
  withdrawn_at INTEGER
)''',
  '''
CREATE TABLE profile (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  age_years INTEGER NOT NULL CHECK (age_years BETWEEN 1 AND 120),
  age_entered_on TEXT NOT NULL,
  caution INTEGER NOT NULL CHECK (caution IN (0, 1)),
  caution_answered_on TEXT NOT NULL,
  sex TEXT CHECK (sex IN ('male', 'female')),
  height_cm REAL CHECK (height_cm > 0),
  weight_kg REAL CHECK (weight_kg > 0),
  activity_level TEXT
    CHECK (activity_level IN ('inactive', 'lowActive', 'active', 'veryActive')),
  updated_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  hide_calories INTEGER CHECK (hide_calories IN (0, 1)),
  show_tip_card INTEGER NOT NULL DEFAULT 1 CHECK (show_tip_card IN (0, 1)),
  wake INTEGER NOT NULL DEFAULT 360 CHECK (wake BETWEEN 0 AND 1439),
  breakfast INTEGER NOT NULL DEFAULT 420 CHECK (breakfast BETWEEN 0 AND 1439),
  lunch INTEGER NOT NULL DEFAULT 720 CHECK (lunch BETWEEN 0 AND 1439),
  dinner INTEGER NOT NULL DEFAULT 1140 CHECK (dinner BETWEEN 0 AND 1439),
  sleep INTEGER NOT NULL DEFAULT 1350 CHECK (sleep BETWEEN 0 AND 1439),
  day_times_confirmed INTEGER NOT NULL DEFAULT 0 CHECK (day_times_confirmed IN (0, 1))
)''',
  '''
CREATE TABLE products (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  count_unit TEXT NOT NULL
    CHECK (count_unit IN ('tablet', 'capsule', 'softgel', 'sachet', 'drop', 'ml', 'g')),
  units_per_serving REAL NOT NULL CHECK (units_per_serving > 0),
  created_at INTEGER NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
)''',
  '''
CREATE TABLE ingredients (
  id INTEGER PRIMARY KEY,
  product_id INTEGER NOT NULL REFERENCES products (id),
  nutrient_id TEXT,
  free_name TEXT,
  form TEXT NOT NULL DEFAULT 'unknown',
  amount_per_serving REAL,
  unit TEXT,
  label_amount REAL,
  label_unit TEXT,
  is_compound INTEGER NOT NULL DEFAULT 0 CHECK (is_compound IN (0, 1)),
  origin TEXT NOT NULL CHECK (origin IN ('manual', 'barcode', 'ocr')),
  confirmed INTEGER NOT NULL DEFAULT 0 CHECK (confirmed IN (0, 1)),
  CHECK (nutrient_id IS NOT NULL OR free_name IS NOT NULL)
)''',
  '''
CREATE TABLE boxes (
  id INTEGER PRIMARY KEY,
  product_id INTEGER NOT NULL REFERENCES products (id),
  remaining REAL NOT NULL CHECK (remaining >= 0),
  expiry_month TEXT CHECK (expiry_month GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]'),
  added_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE schedules (
  id INTEGER PRIMARY KEY,
  product_id INTEGER NOT NULL REFERENCES products (id),
  time_of_day INTEGER NOT NULL CHECK (time_of_day BETWEEN 0 AND 1439),
  servings REAL NOT NULL CHECK (servings > 0),
  valid_from TEXT NOT NULL,
  valid_to TEXT,
  CHECK (valid_to IS NULL OR valid_to >= valid_from)
)''',
  '''
CREATE TABLE dose_entries (
  id INTEGER PRIMARY KEY,
  at INTEGER NOT NULL,
  tz_offset INTEGER NOT NULL,
  day TEXT NOT NULL,
  product_id INTEGER REFERENCES products (id),
  name TEXT,
  kind TEXT NOT NULL CHECK (kind IN ('scheduled', 'extra', 'one_off')),
  servings REAL NOT NULL CHECK (servings > 0),
  pack_version TEXT NOT NULL
)''',
  '''
CREATE TABLE dose_occurrences (
  schedule_id INTEGER NOT NULL REFERENCES schedules (id),
  day TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('taken', 'skipped')),
  dose_entry_id INTEGER UNIQUE REFERENCES dose_entries (id) ON DELETE CASCADE,
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (schedule_id, day),
  CHECK ((status = 'taken') = (dose_entry_id IS NOT NULL))
)''',
  '''
CREATE TABLE dose_box_deductions (
  dose_entry_id INTEGER NOT NULL REFERENCES dose_entries (id) ON DELETE CASCADE,
  box_id INTEGER NOT NULL REFERENCES boxes (id),
  amount REAL NOT NULL CHECK (amount > 0),
  PRIMARY KEY (dose_entry_id, box_id)
)''',
  '''
CREATE TABLE food_entries (
  id INTEGER PRIMARY KEY,
  at INTEGER NOT NULL,
  tz_offset INTEGER NOT NULL,
  day TEXT NOT NULL,
  meal TEXT NOT NULL CHECK (meal IN ('breakfast', 'lunch', 'dinner', 'snack')),
  name TEXT NOT NULL,
  food_ref TEXT,
  portion_unit TEXT NOT NULL,
  portion_qty REAL NOT NULL CHECK (portion_qty > 0),
  label_basis_qty REAL CHECK (label_basis_qty > 0),
  label_basis_unit TEXT,
  added_sugar_known INTEGER NOT NULL CHECK (added_sugar_known IN (0, 1)),
  pack_version TEXT NOT NULL
)''',
  '''
CREATE TABLE custom_foods (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  portion_unit TEXT NOT NULL,
  label_basis_qty REAL NOT NULL CHECK (label_basis_qty > 0),
  label_basis_unit TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
)''',
  '''
CREATE TABLE custom_food_lines (
  custom_food_id INTEGER NOT NULL REFERENCES custom_foods (id) ON DELETE CASCADE,
  nutrient_id TEXT NOT NULL,
  form TEXT,
  label_amount REAL NOT NULL,
  label_unit TEXT NOT NULL,
  source TEXT NOT NULL CHECK (source IN ('food', 'fortified'))
)''',
  '''
CREATE TABLE intake_lines (
  id INTEGER PRIMARY KEY,
  food_entry_id INTEGER REFERENCES food_entries (id) ON DELETE CASCADE,
  dose_entry_id INTEGER REFERENCES dose_entries (id) ON DELETE CASCADE,
  day TEXT NOT NULL,
  nutrient_id TEXT,
  free_name TEXT,
  source TEXT NOT NULL CHECK (source IN ('food', 'fortified', 'supplement')),
  form TEXT,
  uncertain INTEGER NOT NULL DEFAULT 0 CHECK (uncertain IN (0, 1)),
  label_amount REAL,
  label_unit TEXT,
  amounts TEXT NOT NULL CHECK (json_valid(amounts)),
  ul_amounts TEXT CHECK (ul_amounts IS NULL OR json_valid(ul_amounts)),
  CHECK ((food_entry_id IS NULL) <> (dose_entry_id IS NULL)),
  CHECK (nutrient_id IS NOT NULL OR free_name IS NOT NULL)
)''',
  '''
CREATE TABLE water_entries (
  id INTEGER PRIMARY KEY,
  at INTEGER NOT NULL,
  tz_offset INTEGER NOT NULL,
  day TEXT NOT NULL,
  ml REAL NOT NULL CHECK (ml > 0)
)''',
  '''
CREATE TABLE workout_entries (
  id INTEGER PRIMARY KEY,
  start_at INTEGER NOT NULL,
  tz_offset INTEGER NOT NULL,
  day TEXT NOT NULL,
  activity_code TEXT NOT NULL,
  minutes REAL NOT NULL CHECK (minutes > 0)
)''',
  '''
CREATE TABLE ui_state (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
)''',
  'CREATE INDEX food_entries_day ON food_entries (day)',
  'CREATE INDEX dose_entries_day ON dose_entries (day)',
  'CREATE INDEX intake_lines_day ON intake_lines (day)',
  'CREATE INDEX intake_lines_food ON intake_lines (food_entry_id)',
  'CREATE INDEX intake_lines_dose ON intake_lines (dose_entry_id)',
  'CREATE INDEX water_entries_day ON water_entries (day)',
  'CREATE INDEX workout_entries_day ON workout_entries (day)',
  'CREATE INDEX boxes_product ON boxes (product_id)',
  'CREATE INDEX schedules_product ON schedules (product_id)',
  'CREATE INDEX ingredients_product ON ingredients (product_id)',
  'CREATE INDEX dose_box_deductions_box ON dose_box_deductions (box_id)',
];
