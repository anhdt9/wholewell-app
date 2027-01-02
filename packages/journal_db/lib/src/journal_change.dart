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
  static const waterSchedule = 'water_schedule';
  static const waterSlots = 'water_slots';
  static const waterOccurrences = 'water_occurrences';
  static const workoutEntries = 'workout_entries';
  static const customActivities = 'custom_activities';
  static const uiState = 'ui_state';
  static const homeRecipes = 'home_recipes';
  static const homeRecipeItems = 'home_recipe_items';
  static const workoutPlans = 'workout_plans';
  static const workoutPlanItems = 'workout_plan_items';
  static const workoutPlanSkips = 'workout_plan_skips';
  static const householdMembers = 'household_members';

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
    waterSchedule,
    waterSlots,
    waterOccurrences,
    workoutEntries,
    customActivities,
    uiState,
    homeRecipes,
    homeRecipeItems,
    workoutPlans,
    workoutPlanItems,
    workoutPlanSkips,
    householdMembers,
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

  /// Sửa, xóa lần nước: lần đã ghi theo lịch mất dấu khi bị xóa hay dời sang ngày khác.
  static const waterEdit = {JournalTables.waterEntries, JournalTables.waterOccurrences};
  static const workout = {JournalTables.workoutEntries};

  /// Thêm, sửa lịch tập (đặc tả planner, đợt 4): sửa lịch đang chạy đóng dòng cũ, mở dòng mới kèm hoạt động.
  static const workoutPlan = {JournalTables.workoutPlans, JournalTables.workoutPlanItems};

  /// Kết thúc (xóa) lịch tập và Hoàn tác: chỉ đổi ngày kết thúc.
  static const endWorkoutPlan = {JournalTables.workoutPlans};

  /// Ghi buổi theo lịch: các buổi tập trỏ tới buổi đó, bỏ dấu bỏ qua nếu có.
  static const logWorkoutPlanSession = {JournalTables.workoutEntries, JournalTables.workoutPlanSkips};

  /// Bỏ qua, hủy bỏ qua một buổi theo lịch.
  static const workoutPlanSkip = {JournalTables.workoutPlanSkips};

  /// Thêm, sửa, xóa (ẩn) và Hoàn tác hoạt động tự thêm (đặc tả custom-activity). Buổi tập đọc ra kèm số của hoạt
  /// động, nên nơi đọc buổi tập nghe cả bảng này.
  static const customActivity = {JournalTables.customActivities};

  /// Thời gian biểu uống nước (đặc tả water-schedule): tạo; bật, tắt (bật có thể dời giờ đã qua sang ngày mai).
  static const waterSchedule = {JournalTables.waterSchedule, JournalTables.waterSlots};

  /// Thêm, sửa một giờ uống nước.
  static const waterSlot = {JournalTables.waterSlots};

  /// Bỏ một giờ, thay các giờ (tạo lại): dấu của giờ bị bỏ mất theo.
  static const waterSlots = {JournalTables.waterSlots, JournalTables.waterOccurrences};

  /// Xóa thời gian biểu uống nước và Hoàn tác.
  static const deleteWaterSchedule = {
    JournalTables.waterSchedule,
    JournalTables.waterSlots,
    JournalTables.waterOccurrences,
  };

  /// Ghi nước theo lịch: lần nước và dấu đã uống.
  static const logScheduledWater = {JournalTables.waterEntries, JournalTables.waterOccurrences};

  /// Bỏ qua, hủy bỏ qua một giờ uống nước.
  static const waterOccurrence = {JournalTables.waterOccurrences};

  /// Ghi, sửa, dời, xóa món (xóa món xóa dòng chất theo khóa ngoại).
  static const food = _foodWithLines;
  static const saveCustomFood = {JournalTables.customFoods, JournalTables.customFoodLines};

  /// Bỏ lưu và lưu lại (Hoàn tác) món tự tạo.
  static const archiveCustomFood = {JournalTables.customFoods};

  /// Tạo, sửa món nhà nấu (sửa thay toàn bộ nguyên liệu).
  static const saveHomeRecipe = {JournalTables.homeRecipes, JournalTables.homeRecipeItems};

  /// Bỏ lưu và lưu lại (Hoàn tác) món nhà nấu.
  static const archiveHomeRecipe = {JournalTables.homeRecipes};

  static const product = {JournalTables.products};

  /// Sửa sản phẩm: đổi số đơn vị mỗi khẩu phần thì quy đổi khẩu phần của lịch và lần uống để giữ số đơn vị (đặc tả
  /// product-serving-edit).
  static const updateProduct = {JournalTables.products, JournalTables.schedules, JournalTables.doseEntries};

  /// Lưu trữ sản phẩm kết thúc các lịch của nó.
  static const archiveProduct = {JournalTables.products, JournalTables.schedules};

  /// Xóa hẳn sản phẩm: xóa thành phần, hộp (kèm dòng trừ kho), lịch (kèm trạng thái lần theo lịch); lần
  /// uống bỏ mã sản phẩm.
  static const deleteProduct = {
    JournalTables.products,
    JournalTables.ingredients,
    JournalTables.boxes,
    JournalTables.schedules,
    JournalTables.doseEntries,
    JournalTables.doseOccurrences,
    JournalTables.doseBoxDeductions,
  };

  /// Sửa thành phần: bỏ dấu "giữ số khác nhãn" của sản phẩm (đặc tả so-vien-thuc-uong).
  static const ingredients = {JournalTables.ingredients, JournalTables.products};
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

  /// Kho dùng chung (đặc tả kho-dung-chung): bật, tắt.
  static const householdSettings = {JournalTables.settings};

  /// Thêm, sửa người nhà: hồ sơ vắn tắt và thời gian biểu riêng (tên thời gian biểu theo tên gọi).
  static const householdMember = {JournalTables.householdMembers, JournalTables.scheduleSets};

  /// Xóa người nhà: hồ sơ, thời gian biểu, lịch, lần uống (kèm dòng trừ kho, dấu theo lịch); kho không hoàn lại.
  static const deleteHouseholdMember = {
    JournalTables.householdMembers,
    JournalTables.scheduleSets,
    JournalTables.schedules,
    JournalTables.doseEntries,
    JournalTables.doseOccurrences,
    JournalTables.doseBoxDeductions,
  };

  /// Tự trừ kho các lần đã tới giờ của người nhà: lần uống không có dòng chất, dòng trừ kho, dấu đã uống.
  static const deductDueMemberDoses = {
    JournalTables.doseEntries,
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
    JournalEntryKind.water => waterEdit,
    JournalEntryKind.workout => workout,
  };
}
