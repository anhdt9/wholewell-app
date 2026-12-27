/// Kiểu dữ liệu đầu vào và kết quả của engine.
library;

enum Sex { male, female }

enum LifeStage { none, pregnant, lactating }

enum ActivityLevel { inactive, lowActive, active, veryActive }

enum BmiClass { underweight, normal, overweight, obese }

/// Nguồn của một lượng chất, dùng để xác định phạm vi UL.
enum IntakeSource { food, fortified, supplement }

/// Bữa ăn trong ngày.
enum MealSlot { breakfast, lunch, dinner, snack }

/// Phân biệt số trên nhãn là nguyên tố hay khối lượng hợp chất.
enum CompoundKind { elemental, compound, unknown }

/// Đơn vị đọc từ nhãn thực phẩm hoặc thực phẩm bổ sung.
enum LabelUnit { g, mg, ug, iu, ugRae, ugDfe, mgNe }

/// Mã dạng (`form`) dùng chung giữa gói dữ liệu, engine và CSDL.
abstract final class NutrientForm {
  static const unknown = 'unknown';

  // Vitamin A
  static const retinol = 'retinol';
  static const betaCarotene = 'beta_carotene';

  /// Lượng là khối lượng beta-caroten ("Beta-Carotene 6 mg" trên nhãn bổ sung), không phải lượng vitamin A quy đổi
  /// (µg RAE, IU) như [betaCarotene]: 2 µg beta-caroten bổ sung bằng 1 µg RAE (FDA).
  static const betaCaroteneMass = 'beta_carotene_mass';

  // Folate
  static const folicAcid = 'folic_acid';
  static const naturalFolate = 'natural_folate';

  // Vitamin E
  static const natural2r = 'natural_2r';
  static const synthetic2r = 'synthetic_2r';
  static const syntheticMass = 'synthetic_mass';
  static const dAlphaTocopherylAcetate = 'd_alpha_tocopheryl_acetate';
  static const dlAlphaTocopherylAcetate = 'dl_alpha_tocopheryl_acetate';
  static const dAlphaTocopherylSuccinate = 'd_alpha_tocopheryl_succinate';
  static const dlAlphaTocopherylSuccinate = 'dl_alpha_tocopheryl_succinate';

  // Khoáng chất
  static const elemental = 'elemental';

  static const vitaminEEsters = {
    dAlphaTocopherylAcetate,
    dlAlphaTocopherylAcetate,
    dAlphaTocopherylSuccinate,
    dlAlphaTocopherylSuccinate,
  };

  static bool isVitaminEEster(String form) => vitaminEEsters.contains(form);

  /// `true` cho este nguồn tự nhiên (`d-`), `false` cho tổng hợp (`dl-`), `null` nếu không thuộc tập cố định.
  static bool? vitaminEEsterIsNatural(String form) => switch (form) {
    dAlphaTocopherylAcetate || dAlphaTocopherylSuccinate => true,
    dlAlphaTocopherylAcetate || dlAlphaTocopherylSuccinate => false,
    _ => null,
  };
}

/// Phần hồ sơ quyết định nhóm tham chiếu và giới hạn an toàn: tuổi, giới, giai đoạn. Không cần chiều cao, cân nặng
/// (đặc tả kho-dung-chung: người nhà chỉ có hồ sơ vắn tắt để kiểm lịch vượt giới hạn).
class DriSubject {
  final int ageYears;
  final Sex sex;
  final LifeStage stage;

  const DriSubject({required this.ageYears, required this.sex, this.stage = LifeStage.none});

  /// Cùng giới và giai đoạn, tuổi [ageYears] (xét nhóm kế tiếp khi gần mốc đổi nhóm).
  DriSubject withAge(int ageYears) => DriSubject(ageYears: ageYears, sex: sex, stage: stage);
}

class Profile extends DriSubject {
  final double heightCm;
  final double weightKg;

  /// Tuần thai (chỉ khi [stage] == pregnant).
  final int? gestationWeek;

  /// Phân loại BMI trước khi mang thai (chỉ khi mang thai, quý 2–3).
  final BmiClass? prePregnancyBmi;

  /// Số tháng sau sinh (chỉ khi [stage] == lactating).
  final int? monthsPostpartum;

  /// Mức vận động người dùng xác nhận (app có thể gợi ý từ nhật ký).
  final ActivityLevel activityLevel;

  const Profile({
    required super.ageYears,
    required super.sex,
    required this.heightCm,
    required this.weightKg,
    super.stage,
    this.gestationWeek,
    this.prePregnancyBmi,
    this.monthsPostpartum,
    this.activityLevel = ActivityLevel.inactive,
  });

  Profile copyWith({
    int? ageYears,
    Sex? sex,
    double? heightCm,
    double? weightKg,
    LifeStage? stage,
    int? gestationWeek,
    BmiClass? prePregnancyBmi,
    int? monthsPostpartum,
    ActivityLevel? activityLevel,
  }) => Profile(
    ageYears: ageYears ?? this.ageYears,
    sex: sex ?? this.sex,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    stage: stage ?? this.stage,
    gestationWeek: gestationWeek ?? this.gestationWeek,
    prePregnancyBmi: prePregnancyBmi ?? this.prePregnancyBmi,
    monthsPostpartum: monthsPostpartum ?? this.monthsPostpartum,
    activityLevel: activityLevel ?? this.activityLevel,
  );
}

/// Một món ăn, đồ uống hoặc liều bổ sung đã ghi.
///
/// [nutrients] dùng id chất trong gói dữ liệu (vd. `vitC`, `iron`), cùng đơn vị
/// chuẩn của gói. Các khóa năng lượng: `energyKcal`, `protein`, `fat`,
/// `carbohydrate`, `addedSugar` (g).
class IntakeItem {
  final String label;
  final IntakeSource source;
  final MealSlot? meal;
  final DateTime? at;
  final bool addedSugarKnown;

  /// false khi món chưa có số năng lượng (nhập theo nhãn chưa nhập, hay món thư viện mà nguồn không có số), hoặc mới
  /// biết một phần (món nhà nấu có nguyên liệu thiếu số): [nutrients] thiếu phần này, không phải bằng 0.
  final bool energyKnown;

  /// false khi món chưa rõ hết đạm, béo, bột đường, cùng các trường hợp của [energyKnown].
  final bool macrosKnown;
  final String? entryId;
  final Map<String, double> nutrients;

  /// Lượng tính vào giới hạn an toàn cho các khóa khác [nutrients].
  final Map<String, double>? ulNutrients;

  const IntakeItem({
    required this.label,
    required this.source,
    required this.nutrients,
    this.ulNutrients,
    this.meal,
    this.at,
    this.addedSugarKnown = true,
    this.energyKnown = true,
    this.macrosKnown = true,
    this.entryId,
  });

  double amount(String key) => nutrients[key] ?? 0;

  /// Có lượng nào để tính: lượng thường, hoặc chỉ lượng so với giới hạn (hợp chất chưa rõ dạng).
  bool get hasAmounts => nutrients.isNotEmpty || (ulNutrients?.isNotEmpty ?? false);

  double amountForUlKey(String key) => ulNutrients?[key] ?? nutrients[key] ?? 0;
}

/// Mức gắng sức người dùng chọn cho hoạt động tự thêm (đặc tả custom-activity): nhẹ không tính vào phút vận động; vừa,
/// mạnh tính như hoạt động của thư viện từ 3 MET, từ 6 MET.
enum WorkoutIntensity { light, moderate, vigorous }

/// Số của hoạt động người dùng tự thêm (đặc tả custom-activity). Số calo là số người dùng tự nhập, không theo cân nặng.
class CustomActivityParams {
  /// Calo của 1 giờ; null khi người dùng để trống (buổi tập không có số calo).
  final double? kcalPerHour;
  final WorkoutIntensity intensity;
  final bool muscleStrengthening;

  /// Có vận động liên tục (như đi nhanh, đạp xe): phút tính vào phút vừa, mạnh. False khi chỉ tập tăng cơ, như bài tạ
  /// của thư viện.
  final bool aerobic;

  const CustomActivityParams({
    this.kcalPerHour,
    required this.intensity,
    this.muscleStrengthening = false,
    this.aerobic = true,
  });
}

/// Một buổi tập người dùng tự nhập.
class WorkoutEntry {
  final String activityCode;
  final double minutes;

  /// Ngày YYYY-MM-DD (dùng để đếm số ngày phân biệt tập tăng cơ).
  final String? day;

  /// Hoạt động tự thêm: số của hoạt động thay cho MET của thư viện; null với hoạt động của thư viện.
  final CustomActivityParams? custom;

  /// Cân nặng (kg) lúc ghi buổi tập (đặc tả workout-weight), để calo buổi đã ghi không đổi khi sửa hồ sơ; null với buổi
  /// chưa ghi (số xem trước) hay dòng không có cân nặng: dùng cân nặng của hồ sơ.
  final double? weightKg;

  const WorkoutEntry({required this.activityCode, required this.minutes, this.day, this.custom, this.weightKg});
}

/// Lý do engine không tính được một giá trị (để UI giải thích, không đoán).
enum NotComputedReason {
  ageUnsupported,
  eerUnderAge19,
  missingGestationWeek,
  missingPrePregnancyBmi,
  unknownActivity,

  /// Hoạt động tự thêm không có số calo (người dùng để trống).
  customActivityNoKcal,
  missingFoodBetaCaroteneFactor,
  missingEsterRatio,
  missingCompoundRatio,
  missingNutrientInPack,
  incompleteMacroData,

  /// Có món nhưng đạm, béo, bột đường đều làm tròn ra 0% năng lượng (vd. nước lọc, rượu mạnh): không có gì để so.
  noMacroEnergy,
}

class NotComputed implements Exception {
  final NotComputedReason reason;
  const NotComputed(this.reason);
  @override
  String toString() => 'NotComputed($reason)';
}
