/// Báo thay đổi theo bảng (ADR 0015, PR 5a-1): mỗi lần ghi xong phát một [JournalChange].
library;

import 'models.dart';

/// Tên các bảng của nhật ký, đúng như trong lược đồ (`schema.dart`).
abstract final class JournalTables {
  static const meta = 'meta';
  static const consents = 'consents';
  static const profile = 'profile';
  static const settings = 'settings';
  static const products = 'products';
  static const ingredients = 'ingredients';
  static const boxes = 'boxes';
  static const schedules = 'schedules';
  static const scheduleSets = 'schedule_sets';
  static const doseEntries = 'dose_entries';
  static const doseOccurrences = 'dose_occurrences';
  static const doseBoxDeductions = 'dose_box_deductions';
  static const foodEntries = 'food_entries';
  static const customFoods = 'custom_foods';
  static const customFoodLines = 'custom_food_lines';
  static const intakeLines = 'intake_lines';
  static const waterEntries = 'water_entries';
  static const workoutEntries = 'workout_entries';
  static const uiState = 'ui_state';

  /// Mọi bảng: dùng khi thay kết nối, khôi phục, xóa toàn bộ.
  static const all = {
    meta,
    consents,
    profile,
    settings,
    products,
    ingredients,
    boxes,
    schedules,
    scheduleSets,
    doseEntries,
    doseOccurrences,
    doseBoxDeductions,
    foodEntries,
    customFoods,
    customFoodLines,
    intakeLines,
    waterEntries,
    workoutEntries,
    uiState,
  };
}

/// Một lần ghi đã xong.
final class JournalChange {
  /// Số thứ tự của kết nối, tăng đồng bộ trước khi phát: khi hàm ghi trả về thì `lastChangeSeq` đã bằng số này.
  final int seq;

  /// Các bảng mà hàm ghi có thể đổi, kể cả bảng bị xóa theo `ON DELETE CASCADE`. Khai theo từng hàm ghi
  /// ([JournalWrites]); contract test so với update hook của SQLite: không thiếu bảng nào, không khai bảng mà
  /// không ca nào đổi.
  final Set<String> tables;

  const JournalChange(this.seq, this.tables);

  @override
  String toString() => 'JournalChange($seq, $tables)';
}

/// Bảng mà mỗi hàm ghi của `JournalRepository` có thể đổi. Bản CSDL và bản bộ nhớ dùng chung, nên báo giống hệt.
abstract final class JournalWrites {
  static const _foodWithLines = {JournalTables.foodEntries, JournalTables.intakeLines};

  static const upgradeHealthConsent = {JournalTables.consents, JournalTables.profile};
  static const profile = {JournalTables.profile};
  static const bumpAgeIfDue = {JournalTables.profile, JournalTables.uiState};
  static const settings = {JournalTables.settings};
  static const consents = {JournalTables.consents};
  static const onboardingStep = {JournalTables.meta};
  static const uiState = {JournalTables.uiState};

  static const water = {JournalTables.waterEntries};
  static const workout = {JournalTables.workoutEntries};

  /// Ghi, sửa, dời, xóa món (xóa món xóa dòng chất theo khóa ngoại).
  static const food = _foodWithLines;
  static const saveCustomFood = {JournalTables.customFoods, JournalTables.customFoodLines};
  static const archiveCustomFood = {JournalTables.customFoods};

  static const product = {JournalTables.products};

  /// Lưu trữ sản phẩm kết thúc các lịch của nó.
  static const archiveProduct = {JournalTables.products, JournalTables.schedules};
  static const ingredients = {JournalTables.ingredients};
  static const box = {JournalTables.boxes};
  static const deleteBox = {JournalTables.boxes, JournalTables.doseBoxDeductions};
  static const schedule = {JournalTables.schedules};

  /// Thêm, đổi tên, bật, tắt, xóa thời gian biểu (kèm lịch của nó).
  static const scheduleSet = {JournalTables.scheduleSets, JournalTables.schedules};

  /// Đổi tên thời gian biểu: chỉ bảng thời gian biểu.
  static const scheduleSetName = {JournalTables.scheduleSets};

  /// Bỏ qua, gắn lại lần uống vào lịch.
  static const occurrence = {JournalTables.doseOccurrences};

  /// Ghi, xóa lần uống; bỏ đánh dấu lần đã uống (xóa lần uống, trả kho). Xóa lần uống xóa dòng chất, dòng trừ kho
  /// và trạng thái lần theo lịch theo khóa ngoại.
  static const dose = {
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    JournalTables.boxes,
    JournalTables.doseOccurrences,
  };

  /// Sửa lần uống: trả kho, trừ lại, thay dòng chất; không đổi trạng thái lần theo lịch.
  static const updateDose = {
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    JournalTables.boxes,
  };
  static const moveDose = {JournalTables.doseEntries, JournalTables.intakeLines};

  /// Trả lần uống về bản chụp: như sửa, kèm gắn lại lần theo lịch.
  static const restoreDose = {...updateDose, JournalTables.doseOccurrences};

  /// Xóa ngay một mục và Hoàn tác (`deleteEntry`, `restoreEntry`).
  static Set<String> entry(JournalEntryKind kind) => switch (kind) {
    JournalEntryKind.food => food,
    JournalEntryKind.dose => dose,
    JournalEntryKind.water => water,
    JournalEntryKind.workout => workout,
  };
}
