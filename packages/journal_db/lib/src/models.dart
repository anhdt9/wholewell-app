/// Kiểu dữ liệu đọc, ghi của nhật ký.
library;

import 'dart:math' show min;

import 'package:health_engine/health_engine.dart';

/// Phiên bản đồng ý chính thức của MVP (khác `'khung-tam-0'` của khung tạm).
const mvpConsentVersion = 'mvp-1';

/// Khóa `ui_state` lưu tuổi mới khi hệ thống vừa tự cộng thêm 12 tháng.
const ageBumpedNoticeKey = 'age_bumped_notice';

/// Trạng thái đồng ý `health_data` đang hiệu lực (`withdrawn_at IS NULL`).
class HealthConsentStatus {
  final String contentVersion;
  final DateTime grantedAt;
  const HealthConsentStatus(this.contentVersion, this.grantedAt);
}

/// Tuổi, ngày nhập tuổi, giới tính và câu trả lời chế độ thận trọng trong bảng `profile`. `sex` null ở dữ liệu tạo
/// khi bước Điều kiện chưa hỏi giới tính.
typedef ConsentProfileState = ({int ageYears, String ageEnteredOn, Sex? sex, bool caution, String cautionAnsweredOn});

/// Kết quả tính tự tăng tuổi theo chu kỳ 12 tháng dương lịch kể từ `age_entered_on`.
({int newAgeYears, String newEnteredOn})? computeAgeBump(int currentAge, String enteredOn, DateTime now) {
  final parts = enteredOn.split('-');
  if (parts.length != 3) return null;
  final baseYear = int.tryParse(parts[0]);
  final baseMonth = int.tryParse(parts[1]);
  final baseDay = int.tryParse(parts[2]);
  if (baseYear == null || baseMonth == null || baseDay == null) return null;

  final localNow = now.toLocal();
  final today = DateTime(localNow.year, localNow.month, localNow.day);

  DateTime anniversary(int addYears) {
    final ty = baseYear + addYears;
    final maxDay = DateTime(ty, baseMonth + 1, 0).day;
    return DateTime(ty, baseMonth, min(baseDay, maxDay));
  }

  var cycles = 0;
  while (currentAge + cycles < 120 && !anniversary(cycles + 1).isAfter(today)) {
    cycles++;
  }
  if (cycles == 0) return null;
  final nextAnchor = anniversary(cycles);
  return (newAgeYears: currentAge + cycles, newEnteredOn: dayKey(nextAnchor));
}

enum OnboardingStep { bodyProfile, calorieDisplay, done }

enum Meal { breakfast, lunch, dinner, snack }

enum DoseKind { scheduled, extra, oneOff }

/// Mã đơn vị đếm của sản phẩm; chữ "viên", "gói" chỉ để hiện.
enum CountUnit { tablet, capsule, softgel, sachet, drop, ml, g }

enum OccurrenceStatus { taken, skipped }

/// Khi chỉ còn hộp đã hết hạn: hỏi, trừ, hay không trừ.
enum ExpiredBoxChoice { ask, deduct, skip }

/// Loại mục trong nhật ký xóa ngay được rồi Hoàn tác.
enum JournalEntryKind { food, dose, water, workout }

/// YYYY-MM-DD theo giờ địa phương của [t].
String dayKey(DateTime t) {
  final l = t.toLocal();
  return '${l.year.toString().padLeft(4, '0')}-${_pad2(l.month)}-${_pad2(l.day)}';
}

/// YYYY-MM theo giờ địa phương của [t].
String monthKey(DateTime t) {
  final l = t.toLocal();
  return '${l.year.toString().padLeft(4, '0')}-${_pad2(l.month)}';
}

String _pad2(int v) => v.toString().padLeft(2, '0');

/// Ngày kế tiếp của một [dayKey].
String nextDay(String day) {
  final p = day.split('-').map(int.parse).toList();
  return dayKey(DateTime(p[0], p[1], p[2] + 1));
}

/// Ngày liền trước của một [dayKey].
String previousDay(String day) {
  final p = day.split('-').map(int.parse).toList();
  return dayKey(DateTime(p[0], p[1], p[2] - 1));
}

class FoodEntryInput {
  final DateTime at;
  final Meal meal;
  final String name;

  /// `usda:<id>`, `recipe:<id>`, `custom:<id>`; trống khi nhập theo nhãn không lưu.
  final String? foodRef;
  final String portionUnit;
  final double portionQty;

  /// Số trên nhãn tính cho bao nhiêu (chỉ món theo nhãn), vd. 100 ml.
  final double? labelBasisQty;
  final String? labelBasisUnit;

  /// false: "chưa rõ đường bổ sung", khác 0 g.
  final bool addedSugarKnown;
  final String packVersion;
  final List<IntakeLine> lines;

  const FoodEntryInput({
    required this.at,
    required this.meal,
    required this.name,
    this.foodRef,
    required this.portionUnit,
    required this.portionQty,
    this.labelBasisQty,
    this.labelBasisUnit,
    required this.addedSugarKnown,
    required this.packVersion,
    required this.lines,
  });
}

class FoodEntry {
  final int id;
  final DateTime at;
  final String day;
  final Meal meal;
  final String name;
  final String? foodRef;
  final String portionUnit;
  final double portionQty;
  final double? labelBasisQty;
  final String? labelBasisUnit;
  final bool addedSugarKnown;
  final String packVersion;
  final List<IntakeLine> lines;

  const FoodEntry({
    required this.id,
    required this.at,
    required this.day,
    required this.meal,
    required this.name,
    required this.foodRef,
    required this.portionUnit,
    required this.portionQty,
    required this.labelBasisQty,
    required this.labelBasisUnit,
    required this.addedSugarKnown,
    required this.packVersion,
    required this.lines,
  });

  /// Món nhập theo nhãn hoặc món đã lưu: số người dùng bỏ trống là "chưa rõ" (đặc tả audit-ux-2026-12-04, mục 3).
  bool get fromLabel => foodRef == null || foodRef!.startsWith('custom:');

  /// Món của thư viện món, tra lại được theo mã [foodRef]. Món nhập theo nhãn, món đã lưu và món nhà nấu thì không: ba
  /// loại này nằm trong nhật ký, không phải "không còn trong thư viện".
  bool get fromLibrary => !fromLabel && homeRecipeIdOf(foodRef) == null;

  /// false: chưa có số năng lượng (khác 0 kcal), hoặc món nhà nấu mới chỉ cộng được phần đã biết ([energyKcal]).
  bool get energyKnown => foodAmountKnown(lines, 'energyKcal', fromLabel: fromLabel);

  /// false: chưa rõ đủ cả đạm, béo, bột đường.
  bool get macrosKnown =>
      const ['protein', 'fat', 'carbohydrate'].every((k) => foodAmountKnown(lines, k, fromLabel: fromLabel));

  /// Năng lượng đã ghi (kcal); là phần đã biết khi [energyKnown] là false. Null khi món không có số năng lượng nào.
  double? get energyKcal {
    double? sum;
    for (final l in lines) {
      final v = l.amounts['energyKcal'];
      if (v != null) sum = (sum ?? 0) + v;
    }
    return sum;
  }
}

/// Các dòng [lines] của **một món** có đủ số [key] (một trong [mainFoodAmounts]) không; số 0 cũng là đủ. Dòng `uncertain`
/// chỉ là phần đã biết (món nhà nấu có nguyên liệu thiếu số).
///
/// Không có dòng nào của [key]: món nhập theo nhãn ([fromLabel]) là chưa nhập. Món thư viện không ghi dòng 0 g, nên đạm,
/// béo, bột đường là 0 g khi món có đủ năng lượng, và là nguồn không có số khi món thiếu năng lượng (cùng quy tắc với
/// `FoodDetail.knows`; đặc tả home-recipes, "Nguyên liệu thiếu số").
bool foodAmountKnown(List<IntakeLine> lines, String key, {required bool fromLabel}) {
  assert(mainFoodAmounts.contains(key), 'Chất khác không có dòng thì không biết là 0 hay thiếu số: $key');
  final own = lines.where((l) => l.amounts.containsKey(key));
  if (own.isNotEmpty) return own.every((l) => !l.uncertain);
  return !fromLabel && key != 'energyKcal' && foodAmountKnown(lines, 'energyKcal', fromLabel: false);
}

/// Lần theo lịch mà lần uống gắn vào.
class OccurrenceRef {
  final int scheduleId;
  final String day;
  const OccurrenceRef(this.scheduleId, this.day);
}

class DoseInput {
  final DateTime at;
  final int? productId;

  /// Ô "Tên (không bắt buộc)" của Ghi một lần.
  final String? name;
  final DoseKind kind;
  final double servings;
  final String packVersion;
  final List<IntakeLine> lines;
  final OccurrenceRef? occurrence;

  /// false: [Không trừ] (lần uống vẫn được ghi và tính vào giới hạn).
  final bool deductStock;
  final ExpiredBoxChoice expiredBoxes;

  const DoseInput({
    required this.at,
    this.productId,
    this.name,
    required this.kind,
    required this.servings,
    required this.packVersion,
    required this.lines,
    this.occurrence,
    this.deductStock = true,
    this.expiredBoxes = ExpiredBoxChoice.ask,
  });
}

class BoxDeduction {
  final int boxId;
  final double amount;
  const BoxDeduction(this.boxId, this.amount);
}

class DoseEntry {
  final int id;
  final DateTime at;
  final String day;
  final int? productId;
  final String? name;
  final DoseKind kind;
  final double servings;
  final String packVersion;
  final List<IntakeLine> lines;
  final List<BoxDeduction> deductions;

  const DoseEntry({
    required this.id,
    required this.at,
    required this.day,
    required this.productId,
    required this.name,
    required this.kind,
    required this.servings,
    required this.packVersion,
    required this.lines,
    required this.deductions,
  });
}

/// Một lần uống đúng như lúc chụp: dùng để Hoàn tác sau khi sửa (rà soát logic 03/12/2026, mục 2) trả lại giờ, tên,
/// loại, khẩu phần, dòng chất, phần trừ từng hộp và lần theo lịch đã gắn.
class DoseSnapshot {
  final DoseEntry entry;

  /// Lần theo lịch đang gắn với lần uống; null khi không gắn.
  final OccurrenceRef? occurrence;

  const DoseSnapshot(this.entry, this.occurrence);
}

/// Một mục vừa xóa bằng `JournalRepository.deleteEntry`, đủ để `restoreEntry` làm lại đúng như trước (đặc tả
/// ui-dong-bo: xóa ngay, có Hoàn tác). Chỉ kho đã tạo ra bản này mới khôi phục được, và chỉ một lần.
abstract interface class DeletedEntry {
  JournalEntryKind get kind;

  /// Mã của mục lúc xóa.
  int get id;
}

/// Một hộp vừa xóa bằng `JournalRepository.deleteBox`, đủ để `restoreBox` làm lại hộp và các dòng trừ kho của nó
/// (rà soát UX 04/12/2026, mục 4). Chỉ kho đã tạo ra bản này mới khôi phục được, và chỉ một lần.
abstract interface class DeletedBox {
  /// Mã của hộp lúc xóa.
  int get id;
}

sealed class DoseResult {
  const DoseResult();
}

final class DoseRecorded extends DoseResult {
  final int id;

  /// Phần không trừ được vì kho hết (theo đơn vị đếm). > 0: "Kho đã hết · Thêm hộp".
  final double shortfall;

  /// Có [shortfall] vì sản phẩm chưa có hộp nào (chưa phải là hết).
  final bool noBoxes;
  const DoseRecorded(this.id, this.shortfall, {this.noBoxes = false});
}

/// Chỉ còn hộp đã hết hạn: hỏi "Trừ vào hộp đã hết hạn?". Chưa ghi gì.
final class NeedsExpiredChoice extends DoseResult {
  const NeedsExpiredChoice();
}

enum IngredientOrigin { manual, barcode, ocr }

/// Tiếng người dùng chọn được để đọc to tên sản phẩm; tên của giá trị là mã lưu trong CSDL và mã giọng của máy.
enum NameLanguage { vi, en, fr, de, es, ja, ko, zh }

class Product {
  final int id;
  final String name;
  final CountUnit countUnit;

  /// Lượng trên nhãn tính cho mấy đơn vị đếm (một khẩu phần của nhãn).
  final double unitsPerServing;
  final String? barcode;
  final bool archived;

  /// Mỗi lần người dùng uống mấy đơn vị đếm (đặc tả so-vien-thuc-uong), chỉ để điền sẵn; null là theo nhãn.
  final double? usualUnits;

  /// Người dùng đã chọn giữ [unitsPerServing] khác thư viện nhãn.
  final bool servingChecked;

  /// Tiếng dùng để đọc to tên (đặc tả doc-to-nhac-uong); null là app tự nhận.
  final NameLanguage? speechLang;

  /// Tên ngắn người dùng đặt, chỉ để đọc to; null là đọc [name].
  final String? speechName;
  const Product(
    this.id,
    this.name,
    this.countUnit,
    this.unitsPerServing, {
    this.barcode,
    this.archived = false,
    this.usualUnits,
    this.servingChecked = false,
    this.speechLang,
    this.speechName,
  });

  /// Tên dùng khi đọc to. Mọi chỗ hiện chữ vẫn dùng [name].
  String get spokenName => speechName ?? name;

  /// Số đơn vị điền sẵn cho một lần uống.
  double get doseUnitsPrefill => usualUnits ?? unitsPerServing;

  /// Số khẩu phần điền sẵn cho lịch mới, lần uống mới.
  double get servingsPrefill => switch (usualUnits) {
    final units? => units / unitsPerServing,
    null => 1,
  };
}

/// Một sản phẩm đã lưu trữ (đặc tả archived-products): số còn lại chưa hết hạn và các lần đã uống.
class ArchivedProduct {
  const ArchivedProduct({
    required this.product,
    required this.validRemaining,
    this.doseCount = 0,
    this.firstDay,
    this.lastDay,
  });

  final Product product;
  final double validRemaining;

  /// Số lần uống đã ghi; ngày đầu, ngày cuối (`YYYY-MM-DD`) null khi chưa uống lần nào.
  final int doseCount;
  final String? firstDay;
  final String? lastDay;
}

/// Những gì hộp thoại "Xóa hẳn sản phẩm?" cần nói (đặc tả product-delete, bổ sung 29/12/2026), tính cả chủ máy và người
/// nhà: số lần uống đã ghi (được giữ lại), số lịch đang chạy hôm nay (sẽ dừng) và trong đó bao nhiêu của người nhà.
typedef ProductDeleteSummary = ({int doses, int schedules, int memberSchedules});

class IngredientDraft {
  final String? nutrientId;
  final String? freeName;
  final String form;
  final double? amountPerServing;
  final String? unit;
  final double? labelAmount;
  final String? labelUnit;
  final bool isCompound;
  final IngredientOrigin origin;
  final bool confirmed;

  /// Dòng folate µg DFE: lượng axit folic (µg mỗi khẩu phần) nhãn ghi kèm; null khi nhãn không ghi.
  final double? folicAcidUg;

  /// Dạng trên nhãn, đúng chữ in trên nhãn (vd. "thiamine HCl"); chỉ để xem, cách tính theo [form].
  final String? labelForm;

  const IngredientDraft({
    this.nutrientId,
    this.freeName,
    this.form = 'unknown',
    this.amountPerServing,
    this.unit,
    this.labelAmount,
    this.labelUnit,
    this.isCompound = false,
    this.origin = IngredientOrigin.manual,
    this.confirmed = false,
    this.folicAcidUg,
    this.labelForm,
  });
}

class ProductIngredient {
  final int id;
  final int productId;
  final String? nutrientId;
  final String? freeName;
  final String form;
  final double? amountPerServing;
  final String? unit;
  final double? labelAmount;
  final String? labelUnit;
  final bool isCompound;
  final IngredientOrigin origin;
  final bool confirmed;

  /// Dòng folate µg DFE: lượng axit folic (µg mỗi khẩu phần) nhãn ghi kèm; null khi nhãn không ghi.
  final double? folicAcidUg;

  /// Dạng trên nhãn (xem [IngredientDraft.labelForm]); null với sản phẩm lưu trước v12.
  final String? labelForm;

  const ProductIngredient({
    required this.id,
    required this.productId,
    required this.nutrientId,
    required this.freeName,
    required this.form,
    required this.amountPerServing,
    required this.unit,
    required this.labelAmount,
    required this.labelUnit,
    required this.isCompound,
    required this.origin,
    required this.confirmed,
    this.folicAcidUg,
    this.labelForm,
  });
}

class ProductDetail {
  final Product product;
  final List<ProductIngredient> ingredients;
  final List<StockBox> boxes;

  const ProductDetail({required this.product, required this.ingredients, required this.boxes});
}

class ProductSummary {
  final Product product;
  final double validRemaining;
  final double expiredRemaining;
  final String? nearestExpiryMonth;
  final int? estimatedDaysLeft;
  final bool isLowStock;

  /// Dự kiến theo lịch; null khi sản phẩm không có lịch (hoặc không còn gì để dự kiến).
  final StockForecast? forecast;

  /// Các hộp của sản phẩm (cả hộp đã dùng hết), theo thứ tự thêm.
  final List<StockBox> boxes;

  const ProductSummary({
    required this.product,
    required this.validRemaining,
    required this.expiredRemaining,
    required this.nearestExpiryMonth,
    required this.estimatedDaysLeft,
    required this.isLowStock,
    this.forecast,
    this.boxes = const [],
  });
}

class UpdateDoseInput {
  final int doseId;
  final String? name;
  final double servings;
  final DateTime at;
  final String packVersion;
  final List<IntakeLine> lines;
  final ExpiredBoxChoice expiredBoxes;

  const UpdateDoseInput({
    required this.doseId,
    this.name,
    required this.servings,
    required this.at,
    required this.packVersion,
    required this.lines,
    this.expiredBoxes = ExpiredBoxChoice.ask,
  });
}

/// Làm tròn số đơn vị trong kho (6 chữ số thập phân): nhập theo viên, lưu theo khẩu phần không làm lệch kho.
double roundUnits(double units) => (units * 1e6).roundToDouble() / 1e6;

/// Số đơn vị (viên, gói, g…) của [servings] khẩu phần.
double doseUnits(double servings, double unitsPerServing) => roundUnits(servings * unitsPerServing);

/// "Sắp hết" khi ngày cuối còn đủ trọn lịch cách hôm nay không quá chừng này ngày (quy tắc của app).
const lowStockDays = 7;

/// Số còn đi được bao xa theo lịch sắp tới (đặc tả planner, đợt 0).
enum StockForecastKind {
  /// Không đủ cho các lần chưa đánh dấu của hôm nay.
  shortToday,

  /// Đủ trọn lịch tới hết ngày [StockForecast.lastDay].
  until,

  /// Đủ tới khi mọi lịch kết thúc.
  wholeSchedule,

  /// Vẫn đủ sau khoảng xét xa nhất (hơn 2 năm).
  beyondHorizon,
}

class StockForecast {
  const StockForecast(this.kind, {this.lastDay, this.daysAhead = 0, this.leftoverUnits = 0, this.expiringUnits = 0});

  final StockForecastKind kind;

  /// Ngày cuối còn đủ trọn lịch (`YYYY-MM-DD`); chỉ với [StockForecastKind.until].
  final String? lastDay;

  /// Số ngày từ hôm nay tới [lastDay] (0: chỉ đủ hôm nay).
  final int daysAhead;

  /// Số đơn vị còn dùng được cho ngày đầu tiên không đủ trọn lịch.
  final double leftoverUnits;

  /// Số đơn vị sẽ quá hạn trước khi dùng tới.
  final double expiringUnits;

  bool get isLow =>
      kind == StockForecastKind.shortToday || (kind == StockForecastKind.until && daysAhead <= lowStockDays);
}

/// Tổng hợp tồn kho và số ngày còn dùng được cho một sản phẩm. Sản phẩm có lịch ([scheduled]) theo [forecast] tính từ
/// lịch; không có lịch thì theo mức dùng trung bình 14 ngày.
ProductSummary summarizeProduct({
  required Product product,
  required List<StockBox> boxes,
  required List<DoseEntry> recentDoses14Days,
  required DateTime now,
  bool scheduled = false,
  StockForecast? forecast,
}) {
  final month = monthKey(now);
  var validRem = 0.0;
  var expiredRem = 0.0;
  String? nearest;
  for (final b in boxes) {
    final exp = b.expiryMonth;
    if (exp != null && exp.compareTo(month) < 0) {
      expiredRem += b.remaining;
    } else {
      validRem += b.remaining;
      if (b.remaining > 0 && exp != null) {
        if (nearest == null || exp.compareTo(nearest) < 0) {
          nearest = exp;
        }
      }
    }
  }
  final int? daysLeft;
  final bool low;
  if (scheduled) {
    daysLeft = switch (forecast?.kind) {
      StockForecastKind.until => forecast!.daysAhead,
      StockForecastKind.shortToday => 0,
      StockForecastKind.wholeSchedule || StockForecastKind.beyondHorizon || null => null,
    };
    low = forecast?.isLow ?? false;
  } else {
    var sum = 0.0;
    for (final d in recentDoses14Days) {
      sum += d.servings * product.unitsPerServing;
    }
    final dailyUnits = sum / 14.0;
    daysLeft = validRem > 0 && dailyUnits > 0 ? (validRem / dailyUnits).floor() : null;
    low = daysLeft != null && daysLeft <= lowStockDays;
  }
  return ProductSummary(
    product: product,
    validRemaining: roundUnits(validRem),
    expiredRemaining: roundUnits(expiredRem),
    nearestExpiryMonth: nearest,
    estimatedDaysLeft: daysLeft,
    isLowStock: low,
    forecast: forecast,
    boxes: List.unmodifiable(boxes),
  );
}

class StockBox {
  final int id;
  final int productId;
  final double remaining;
  final String? expiryMonth;

  /// Lúc thêm hộp (giờ máy); null khi nơi đọc không cần.
  final DateTime? addedAt;

  /// Lúc hộp dùng hết (giờ máy, v10); null khi còn số dương hay không rõ (hộp cũ chưa có lần trừ kho nào).
  final DateTime? finishedAt;

  const StockBox(this.id, this.productId, this.remaining, this.expiryMonth, {this.addedAt, this.finishedAt});

  /// Hộp này với số còn [value] (và hạn dùng [expiry] nếu đổi): còn số dương thì bỏ lúc dùng hết; về 0 thì giữ lúc dùng
  /// hết đã có, chưa có thì lấy [at].
  StockBox withRemaining(double value, {DateTime? at, String? expiry, bool changeExpiry = false}) => StockBox(
    id,
    productId,
    value,
    changeExpiry ? expiry : expiryMonth,
    addedAt: addedAt,
    finishedAt: value > 0 ? null : (finishedAt ?? at),
  );
}

/// Lịch [s] còn hiệu lực vào hoặc sau [day] (khoảng [valid_from, valid_to); lịch xóa trước khi bắt đầu thì không).
bool scheduleNotEnded(Schedule s, String day) {
  final to = s.validTo;
  return to == null || (to.compareTo(day) > 0 && to.compareTo(s.validFrom) > 0);
}

/// Ngày uống lại "chưa rõ" của lịch tạm dừng không hẹn ngày (đặc tả pause-no-date): lịch bắt đầu từ ngày này nên không
/// bao giờ tới hạn (không lần uống, không nhắc, không tính vào ngày đủ uống), không đổi lược đồ CSDL. Chọn năm 2999 để
/// ngày kế và so sánh chuỗi vẫn đúng; ô chọn ngày chỉ tới một năm nên không trùng ngày thật. Giao diện không bao giờ hiện
/// ngày này mà ghi "chưa rõ".
const indefiniteResumeDay = '2999-12-31';

/// [day] là ngày uống lại "chưa rõ" ([indefiniteResumeDay]).
bool isIndefiniteResume(String day) => day == indefiniteResumeDay;

/// Mặt nạ cả 7 thứ (bit 0 là thứ hai, bit 6 là chủ nhật).
const allWeekdays = 127;

/// Bit của thứ trong [day] (`YYYY-MM-DD`): 0 là thứ hai, 6 là chủ nhật.
int weekdayIndexOf(String day) {
  final p = day.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2], 12).weekday - 1;
}

/// Lịch có chạy vào thứ của [day] không ([Schedule.weekdays]).
bool weekdayMaskHas(int mask, String day) => (mask >> weekdayIndexOf(day)) & 1 == 1;

/// Mã thời gian biểu mặc định (thời gian biểu đầu tiên, tạo cùng lược đồ v7) và tên của nó.
const defaultScheduleSetId = 1;
const defaultScheduleSetName = 'Thời gian biểu của tôi';

/// Một thời gian biểu uống (bộ lịch, đặc tả timetables): có tên, bật hoặc tắt; các lịch thuộc nó qua [Schedule.setId].
class ScheduleSet {
  final int id;
  final String name;

  /// Đang bật: lịch của nó chạy. Tắt thì lịch kết thúc (giữ ở dạng [Schedule.suspended]) cho tới khi bật lại.
  final bool enabled;
  const ScheduleSet(this.id, this.name, {this.enabled = true});
}

/// Dữ liệu để Hoàn tác việc xóa một thời gian biểu: các lịch đã bị kết thúc, kèm ngày kết thúc và cờ tắt trước đó.
class ScheduleSetDeletion {
  final int setId;
  final bool wasEnabled;
  final List<({int scheduleId, String? previousValidTo, bool wasSuspended, String? suspendedTo})> schedules;
  const ScheduleSetDeletion(this.setId, this.wasEnabled, this.schedules);
}

class Schedule {
  final int id;
  final int productId;

  /// Giờ uống (phút trong ngày); với lịch không giờ cố định ([anytime]) là giờ nhắc nếu [remind].
  final int timeOfDay;
  final double servings;
  final String validFrom;

  /// Ngày đầu tiên lịch không còn hiệu lực (khoảng `[validFrom, validTo)`); null: không ngày kết thúc.
  final String? validTo;

  /// Các thứ lịch chạy (mặt nạ 7 bit; [allWeekdays]: mỗi ngày).
  final int weekdays;

  /// Không giờ cố định: uống lúc nào trong ngày cũng được.
  final bool anytime;

  /// Có nhắc giờ ở [timeOfDay] (lịch không giờ mặc định không nhắc).
  final bool remind;

  /// Thời gian biểu chứa lịch này ([defaultScheduleSetId] khi lịch cũ).
  final int setId;

  /// Lịch bị kết thúc do Tắt thời gian biểu của nó; bật lại thì lập lại từ hôm nay.
  final bool suspended;
  final String? suspendedTo;

  /// Lịch này từng chạy (cùng sản phẩm, giờ, lượng, các thứ) và đã kết thúc trước [validFrom], tức có quãng nghỉ: dấu
  /// hiệu của tạm dừng. Chỉ `schedulesFrom` tính; nơi khác để false.
  final bool afterBreak;

  const Schedule(
    this.id,
    this.productId,
    this.timeOfDay,
    this.servings,
    this.validFrom,
    this.validTo, {
    this.weekdays = allWeekdays,
    this.anytime = false,
    this.remind = true,
    this.setId = defaultScheduleSetId,
    this.suspended = false,
    this.suspendedTo,
    this.afterBreak = false,
  });

  /// Chạy mỗi ngày (đủ 7 thứ).
  bool get daily => weekdays == allWeekdays;

  /// Bản sao với ngày kết thúc [to] (`YYYY-MM-DD`, ngày đầu tiên lịch không còn hiệu lực); các trường khác giữ nguyên.
  Schedule withValidTo(String? to) => Schedule(
    id,
    productId,
    timeOfDay,
    servings,
    validFrom,
    to,
    weekdays: weekdays,
    anytime: anytime,
    remind: remind,
    setId: setId,
    suspended: suspended,
    suspendedTo: suspendedTo,
    afterBreak: afterBreak,
  );

  /// Còn hiệu lực vào [day] và trúng thứ của [day].
  bool runsOn(String day) =>
      validFrom.compareTo(day) <= 0 &&
      (validTo == null || validTo!.compareTo(day) > 0) &&
      weekdayMaskHas(weekdays, day);
}

/// Ngày kết thúc mới khi sửa lịch ([validTo] null: bỏ ngày kết thúc). Không truyền thì giữ ngày kết thúc cũ.
class ScheduleEnd {
  final String? validTo;
  const ScheduleEnd(this.validTo);
}

class Occurrence {
  final int scheduleId;
  final String day;
  final OccurrenceStatus status;
  final int? doseEntryId;
  const Occurrence(this.scheduleId, this.day, this.status, this.doseEntryId);
}

/// Thay đổi lịch: dòng mới và ngày bắt đầu có hiệu lực.
class ScheduleChange {
  final int newScheduleId;
  final String effectiveFrom;
  const ScheduleChange(this.newScheduleId, this.effectiveFrom);
}

/// Cài đặt giờ trong ngày, bật/tắt bữa chính, thẻ "Bạn có biết" và hiển thị tên SP trên thông báo.
class DayTimesSettings {
  final int wake;
  final int breakfast;
  final int lunch;
  final int dinner;
  final int sleep;
  final bool dayTimesConfirmed;
  final bool showTipCard;
  final bool hasBreakfast;
  final bool hasLunch;
  final bool hasDinner;
  final bool reminderShowDetails;

  const DayTimesSettings({
    this.wake = 360,
    this.breakfast = 420,
    this.lunch = 720,
    this.dinner = 1140,
    this.sleep = 1350,
    this.dayTimesConfirmed = false,
    this.showTipCard = true,
    this.hasBreakfast = true,
    this.hasLunch = true,
    this.hasDinner = true,
    this.reminderShowDetails = true,
  });

  DayTimesSettings copyWith({
    int? wake,
    int? breakfast,
    int? lunch,
    int? dinner,
    int? sleep,
    bool? dayTimesConfirmed,
    bool? showTipCard,
    bool? hasBreakfast,
    bool? hasLunch,
    bool? hasDinner,
    bool? reminderShowDetails,
  }) => DayTimesSettings(
    wake: wake ?? this.wake,
    breakfast: breakfast ?? this.breakfast,
    lunch: lunch ?? this.lunch,
    dinner: dinner ?? this.dinner,
    sleep: sleep ?? this.sleep,
    dayTimesConfirmed: dayTimesConfirmed ?? this.dayTimesConfirmed,
    showTipCard: showTipCard ?? this.showTipCard,
    hasBreakfast: hasBreakfast ?? this.hasBreakfast,
    hasLunch: hasLunch ?? this.hasLunch,
    hasDinner: hasDinner ?? this.hasDinner,
    reminderShowDetails: reminderShowDetails ?? this.reminderShowDetails,
  );
}

/// Tiền tố mã buổi tập của hoạt động tự thêm (đặc tả custom-activity): `custom:<id>`.
const customActivityCodePrefix = 'custom:';

/// Mã buổi tập của hoạt động tự thêm [id].
String customActivityCode(int id) => '$customActivityCodePrefix$id';

/// Mã hoạt động tự thêm trong [code]; null khi là hoạt động của thư viện.
int? customActivityIdOf(String code) =>
    code.startsWith(customActivityCodePrefix) ? int.tryParse(code.substring(customActivityCodePrefix.length)) : null;

/// Tên tối đa của hoạt động tự thêm.
const customActivityNameMax = 40;

/// Calo của 1 giờ tối đa của hoạt động tự thêm (quy tắc của app, chặn số gõ nhầm; đặc tả custom-activity).
const customActivityKcalPerHourMax = 2000.0;

/// Dữ liệu thêm, sửa một hoạt động tự thêm.
class CustomActivityInput {
  final String name;

  /// Calo của 1 giờ; null khi để trống.
  final double? kcalPerHour;
  final WorkoutIntensity intensity;
  final bool muscleStrengthening;

  /// Có vận động liên tục; false (chỉ khi [muscleStrengthening]) thì phút không tính vào phút vận động.
  final bool aerobic;

  const CustomActivityInput({
    required this.name,
    this.kcalPerHour,
    required this.intensity,
    this.muscleStrengthening = false,
    this.aerobic = true,
  });
}

/// Kiểm dữ liệu hoạt động tự thêm: tên 1–40 ký tự (sau khi bỏ khoảng trắng hai đầu), calo lớn hơn 0 và tối đa 2.000.
/// Sai thì `ArgumentError`. Trùng tên do app kiểm (cần cả tên trong thư viện).
void checkCustomActivityInput(CustomActivityInput input) {
  final name = input.name.trim();
  if (name.isEmpty || name.length > customActivityNameMax) throw ArgumentError.value(input.name, 'name');
  final kcal = input.kcalPerHour;
  if (kcal != null && (!kcal.isFinite || kcal <= 0 || kcal > customActivityKcalPerHourMax)) {
    throw ArgumentError.value(kcal, 'kcalPerHour');
  }
}

/// Hoạt động người dùng tự thêm (đặc tả custom-activity). Xóa là ẩn ([archived]): buổi tập cũ vẫn có tên và số.
class CustomActivity {
  final int id;
  final String name;
  final double? kcalPerHour;
  final WorkoutIntensity intensity;
  final bool muscleStrengthening;

  /// Có vận động liên tục; false khi chỉ tập tăng cơ.
  final bool aerobic;
  final bool archived;

  const CustomActivity({
    required this.id,
    required this.name,
    this.kcalPerHour,
    required this.intensity,
    this.muscleStrengthening = false,
    this.aerobic = true,
    this.archived = false,
  });

  /// Mã buổi tập.
  String get code => customActivityCode(id);

  /// Số đưa cho engine.
  CustomActivityParams get params => CustomActivityParams(
    kcalPerHour: kcalPerHour,
    intensity: intensity,
    muscleStrengthening: muscleStrengthening,
    aerobic: aerobic,
  );
}

class WorkoutRecord {
  final int id;
  final DateTime startAt;
  final String day;
  final WorkoutEntry workout;

  /// Tên hoạt động tự thêm (kể cả đã xóa), đọc cùng buổi tập; null với hoạt động của thư viện.
  final String? customName;

  /// Buổi theo lịch mà buổi tập này thuộc (đặc tả planner, đợt 4); null khi ghi tay.
  final WorkoutPlanSession? plan;
  const WorkoutRecord(this.id, this.startAt, this.day, this.workout, {this.customName, this.plan});
}

/// Số hoạt động tối đa của một lịch tập và số phút mỗi hoạt động (quy tắc của app; thiết kế planner, đợt 4).
const maxWorkoutPlanItems = 10;
const maxWorkoutPlanMinutes = 600;

/// [minutes] nếu là số phút hợp lệ của một buổi tập (số nguyên 1–[maxWorkoutPlanMinutes], dùng chung cho lịch tập và
/// Thêm, Sửa buổi tập; chủ dự án chốt 22/12/2026), không thì null.
int? validWorkoutMinutes(int? minutes) =>
    minutes != null && minutes >= 1 && minutes <= maxWorkoutPlanMinutes ? minutes : null;

/// Độ dài tối đa của tên lịch tập.
const workoutPlanNameMax = 40;

/// Một buổi theo lịch: lịch `planId` vào ngày `day` (`YYYY-MM-DD`).
typedef WorkoutPlanSession = ({int planId, String day});

/// Một hoạt động của lịch tập và số phút.
class WorkoutPlanItem {
  final String activityCode;
  final int minutes;
  const WorkoutPlanItem(this.activityCode, this.minutes);
}

/// Dữ liệu thêm, sửa lịch tập. [validTo]: ngày đầu tiên lịch hết hiệu lực (khoảng `[validFrom, validTo)`), null khi
/// không có ngày kết thúc. Khi sửa, [validFrom] không dùng (lịch mới chạy từ ngày áp dụng).
class WorkoutPlanInput {
  /// Tên (trống thì null).
  final String? name;
  final int timeOfDay;
  final int weekdays;
  final String validFrom;
  final String? validTo;
  final bool remind;
  final List<WorkoutPlanItem> items;

  const WorkoutPlanInput({
    this.name,
    required this.timeOfDay,
    this.weekdays = allWeekdays,
    required this.validFrom,
    this.validTo,
    this.remind = true,
    required this.items,
  });
}

/// Kiểm dữ liệu lịch tập: tên tối đa [workoutPlanNameMax] ký tự, giờ trong ngày, ít nhất một thứ, 1 tới
/// [maxWorkoutPlanItems] hoạt động, mỗi hoạt động 1 tới [maxWorkoutPlanMinutes] phút, ngày kết thúc không trước ngày bắt
/// đầu. Sai thì `ArgumentError`.
void checkWorkoutPlanInput(WorkoutPlanInput input) {
  final name = input.name?.trim();
  if (name != null && name.length > workoutPlanNameMax) throw ArgumentError.value(input.name, 'name');
  if (input.timeOfDay < 0 || input.timeOfDay > 1439) throw ArgumentError.value(input.timeOfDay, 'timeOfDay');
  if (input.weekdays < 1 || input.weekdays > allWeekdays) throw ArgumentError.value(input.weekdays, 'weekdays');
  if (input.items.isEmpty || input.items.length > maxWorkoutPlanItems) {
    throw ArgumentError.value(input.items.length, 'items');
  }
  for (final i in input.items) {
    if (i.activityCode.isEmpty) throw ArgumentError.value(i.activityCode, 'activityCode');
    if (i.minutes < 1 || i.minutes > maxWorkoutPlanMinutes) throw ArgumentError.value(i.minutes, 'minutes');
  }
  final to = input.validTo;
  if (to != null && to.compareTo(input.validFrom) < 0) throw ArgumentError.value(to, 'validTo');
}

/// Lịch tập (đặc tả planner, đợt 4): một hoặc nhiều hoạt động ở một giờ, hằng ngày hoặc theo thứ, có hiệu lực
/// `[validFrom, validTo)`. Lịch một lần là lịch chỉ hiệu lực đúng một ngày ([oneOff]).
class WorkoutPlan {
  final int id;

  /// Tên người dùng đặt; null khi để trống.
  final String? name;
  final int timeOfDay;
  final int weekdays;
  final String validFrom;
  final String? validTo;
  final bool remind;
  final List<WorkoutPlanItem> items;

  /// Mã dòng lịch thay cho dòng này khi người dùng sửa lịch; null khi chưa bị thay. Dòng đã bị thay không hiện ở "Các
  /// lịch" nhưng vẫn là lịch của các buổi trước ngày áp dụng.
  final int? replacedBy;

  const WorkoutPlan({
    required this.id,
    this.name,
    required this.timeOfDay,
    this.weekdays = allWeekdays,
    required this.validFrom,
    this.validTo,
    this.remind = true,
    required this.items,
    this.replacedBy,
  });

  /// Tổng số phút của các hoạt động.
  int get totalMinutes => items.fold(0, (sum, i) => sum + i.minutes);

  /// Chạy mỗi ngày (đủ 7 thứ).
  bool get daily => weekdays == allWeekdays;

  /// Lịch chỉ hiệu lực đúng một ngày (đặt từ màn ghi buổi tập, "Chỉ hôm nay").
  bool get oneOff => validTo != null && validTo == nextDay(validFrom);

  /// Còn hiệu lực vào [day] và trúng thứ của [day].
  bool runsOn(String day) =>
      validFrom.compareTo(day) <= 0 &&
      (validTo == null || validTo!.compareTo(day) > 0) &&
      weekdayMaskHas(weekdays, day);
}

/// Dấu bỏ qua của một buổi theo lịch.
typedef WorkoutPlanSkip = WorkoutPlanSession;

/// Sửa lịch tập: mã lịch mang thay đổi (mã cũ khi sửa tại chỗ) và ngày bắt đầu có hiệu lực.
class WorkoutPlanChange {
  final int planId;
  final String effectiveFrom;
  const WorkoutPlanChange(this.planId, this.effectiveFrom);
}

/// Dữ liệu để Hoàn tác việc xóa (kết thúc) một lịch tập: ngày kết thúc trước đó.
class WorkoutPlanDeletion {
  final int planId;
  final String? previousValidTo;
  const WorkoutPlanDeletion(this.planId, this.previousValidTo);
}

class WaterRecord {
  final int id;
  final DateTime at;
  final double ml;

  /// Ghi theo thời gian biểu uống nước (đã đánh dấu một giờ): ghi nhanh không gộp vào lần này.
  final bool scheduled;
  const WaterRecord(this.id, this.at, this.ml, {this.scheduled = false});
}

/// Số giờ tối đa của thời gian biểu uống nước (đặc tả water-schedule).
const maxWaterSlots = 24;

/// Thời gian biểu uống nước (đặc tả water-schedule): chỉ có một, bật hoặc tắt; mỗi giờ một lượng, lặp mỗi ngày.
class WaterSchedule {
  final bool enabled;

  /// Các giờ, xếp theo giờ.
  final List<WaterSlot> slots;
  const WaterSchedule({required this.enabled, required this.slots});

  /// Tổng lượng của các giờ (ml mỗi ngày).
  double get totalMl => slots.fold(0, (sum, s) => sum + s.ml);

  /// Các giờ có hiệu lực vào [day], xếp theo giờ.
  List<WaterSlot> slotsOn(String day) => [
    for (final s in slots)
      if (s.runsOn(day)) s,
  ];
}

/// Một giờ uống nước.
class WaterSlot {
  final int id;

  /// Giờ uống (phút trong ngày).
  final int timeOfDay;
  final double ml;

  /// Ngày đầu tiên giờ này có hiệu lực (`YYYY-MM-DD`): giờ đã qua lúc tạo, sửa hay bật thì tính từ ngày mai.
  final String startsOn;
  const WaterSlot(this.id, this.timeOfDay, this.ml, this.startsOn);

  bool runsOn(String day) => startsOn.compareTo(day) <= 0;
}

/// Một giờ uống nước cần lưu (tạo, tạo lại nhanh).
typedef WaterSlotInput = ({int timeOfDay, double ml});

/// Ngày đầu tiên giờ uống nước [timeOfDay] (phút trong ngày) có hiệu lực khi lưu lúc [now]: giờ đã qua thì từ ngày mai,
/// chưa qua thì từ hôm nay, để không hiện một loạt giờ "chưa đánh dấu" (đặc tả water-schedule).
String waterSlotStartsOn(int timeOfDay, DateTime now) {
  final local = now.toLocal();
  final today = dayKey(local);
  return timeOfDay < local.hour * 60 + local.minute ? nextDay(today) : today;
}

/// Kiểm một giờ uống nước: giờ trong ngày, lượng lớn hơn 0 (`ArgumentError` khi sai).
void checkWaterSlot(int timeOfDay, double ml) {
  if (timeOfDay < 0 || timeOfDay > 1439) throw ArgumentError.value(timeOfDay, 'timeOfDay');
  if (!ml.isFinite || ml <= 0) throw ArgumentError.value(ml, 'ml');
}

/// Kiểm các giờ cần lưu (tạo, tạo lại nhanh): 1 tới [maxWaterSlots] giờ, mỗi giờ hợp lệ, không trùng giờ.
void checkWaterSlotInputs(List<WaterSlotInput> slots) {
  if (slots.isEmpty || slots.length > maxWaterSlots) throw ArgumentError.value(slots.length, 'slots');
  final seen = <int>{};
  for (final s in slots) {
    checkWaterSlot(s.timeOfDay, s.ml);
    if (!seen.add(s.timeOfDay)) throw ArgumentError.value(s.timeOfDay, 'slots', 'Trùng giờ');
  }
}

/// Dấu của một giờ uống nước trong một ngày: đã uống (kèm lần nước đã ghi) hoặc bỏ qua.
class WaterOccurrence {
  final int slotId;
  final String day;
  final OccurrenceStatus status;
  final int? waterEntryId;
  const WaterOccurrence(this.slotId, this.day, this.status, this.waterEntryId);
}

/// Dữ liệu để Hoàn tác việc xóa thời gian biểu uống nước: trạng thái bật tắt, các giờ và các dấu lúc xóa.
class WaterScheduleDeletion {
  final bool enabled;
  final List<WaterSlot> slots;
  final List<WaterOccurrence> occurrences;
  const WaterScheduleDeletion({required this.enabled, required this.slots, required this.occurrences});
}

class CustomFoodLine {
  final String nutrientId;
  final String? form;
  final double labelAmount;
  final String labelUnit;
  final IntakeSource source;

  const CustomFoodLine({
    required this.nutrientId,
    this.form,
    required this.labelAmount,
    required this.labelUnit,
    required this.source,
  });
}

class CustomFoodInput {
  final String name;
  final String portionUnit;
  final double labelBasisQty;
  final String labelBasisUnit;
  final List<CustomFoodLine> lines;

  const CustomFoodInput({
    required this.name,
    required this.portionUnit,
    required this.labelBasisQty,
    required this.labelBasisUnit,
    required this.lines,
  });
}

class CustomFood {
  final int id;
  final String name;
  final String portionUnit;
  final double labelBasisQty;
  final String labelBasisUnit;
  final DateTime createdAt;
  final bool archived;
  final List<CustomFoodLine> lines;

  const CustomFood({
    required this.id,
    required this.name,
    required this.portionUnit,
    required this.labelBasisQty,
    required this.labelBasisUnit,
    required this.createdAt,
    required this.archived,
    required this.lines,
  });

  /// Quy ước schemaV1: có dòng `addedSugar` (dù `0`) => đã biết đường bổ sung.
  bool get addedSugarKnown => lines.any((l) => l.nutrientId == 'addedSugar');
}

/// Nguyên liệu của món nhà nấu (đặc tả home-recipes): món trong thư viện ([foodRef] `usda:<id>` hoặc `recipe:<slug>`)
/// theo gam nguyên liệu sống. [nameSnapshot] là tên lúc thêm, để hiện khi thư viện không còn món đó.
class HomeRecipeItem {
  final String foodRef;
  final String nameSnapshot;
  final double grams;

  const HomeRecipeItem({required this.foodRef, required this.nameSnapshot, required this.grams});
}

/// Món nhà nấu: ghép từ nguyên liệu trong thư viện, nồi chia [servings] phần. Ghi món dùng `foodRef = home:<id>`; dòng
/// chất lưu sẵn lúc ghi, nên sửa món không đổi lần ghi cũ. Bỏ lưu là ẩn ([archived]), không xóa.
class HomeRecipe {
  final int id;
  final String name;
  final double servings;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool archived;
  final List<HomeRecipeItem> items;

  const HomeRecipe({
    required this.id,
    required this.name,
    required this.servings,
    required this.createdAt,
    required this.updatedAt,
    required this.archived,
    required this.items,
  });

  /// Mã món khi ghi vào nhật ký.
  String get foodRef => homeRecipeRef(id);

  /// Tổng gam nguyên liệu sống.
  double get totalGrams => items.fold(0, (s, i) => s + i.grams);
}

/// Dữ liệu để tạo hay sửa món nhà nấu.
class HomeRecipeInput {
  final String name;
  final double servings;
  final List<HomeRecipeItem> items;

  const HomeRecipeInput({required this.name, required this.servings, required this.items});
}

/// Mã `home:<id>` của món nhà nấu trong `food_entries.food_ref`.
String homeRecipeRef(int id) => 'home:$id';

/// Số id của mã `home:<id>`; null khi không phải món nhà nấu.
int? homeRecipeIdOf(String? foodRef) =>
    foodRef != null && foodRef.startsWith('home:') ? int.tryParse(foodRef.substring(5)) : null;

/// Hết dung lượng: "Chưa lưu được. Thử lại". Giao dịch đã hoàn tác.
class StorageFullException implements Exception {
  const StorageFullException();
  @override
  String toString() => 'StorageFullException';
}

/// Lỗi lưu trữ khác. Chỉ giữ loại lỗi và mã lỗi SQLite (vd. `SqliteException(787)`)
/// để tra crash; không chứa câu SQL hay giá trị.
class JournalStorageException implements Exception {
  final String kind;
  const JournalStorageException([this.kind = '']);
  @override
  String toString() => 'JournalStorageException($kind)';
}

// ---------------------------------------------------------------- kho dùng chung trong nhà (đặc tả kho-dung-chung)

/// Số người nhà tối đa, ngoài chủ máy (quy tắc của app).
const maxHouseholdMembers = 5;

/// Số ký tự tối đa của tên gọi người nhà.
const maxHouseholdMemberName = 20;

/// Số màu để phân biệt người nhà (chỉ số 0–5 của `design_system`).
const householdMemberColors = 6;

/// Tuổi nhỏ nhất được so giới hạn an toàn (như điều kiện dùng app của chủ máy).
const householdMinLimitsAge = 18;

/// Hồ sơ vắn tắt của người nhà khi đủ điều kiện so giới hạn: tuổi lúc nhập, ngày nhập, giới, câu thận trọng.
class HouseholdMemberProfile {
  final int ageYears;
  final String ageEnteredOn;
  final Sex sex;
  final bool caution;
  final String cautionAnsweredOn;

  const HouseholdMemberProfile({
    required this.ageYears,
    required this.ageEnteredOn,
    required this.sex,
    required this.caution,
    required this.cautionAnsweredOn,
  });

  /// Tuổi tại [now]: tự tăng mỗi 12 tháng kể từ ngày nhập, như hồ sơ chủ máy.
  int ageAt(DateTime now) => computeAgeBump(ageYears, ageEnteredOn, now)?.newAgeYears ?? ageYears;

  /// Nhóm tham chiếu để kiểm lịch vượt giới hạn tại [now].
  DriSubject subjectAt(DateTime now) => DriSubject(ageYears: ageAt(now), sex: sex);
}

/// Một người nhà. [profile] null khi chưa so giới hạn (dưới 18 tuổi, mang thai, cho con bú): app không lưu tuổi, giới.
class HouseholdMember {
  final int id;
  final String name;
  final int color;

  /// Thời gian biểu riêng của người này (mỗi người đúng một).
  final int setId;
  final DateTime consentedAt;
  final HouseholdMemberProfile? profile;
  final DateTime createdAt;

  const HouseholdMember({
    required this.id,
    required this.name,
    required this.color,
    required this.setId,
    required this.consentedAt,
    required this.profile,
    required this.createdAt,
  });

  bool get limitsChecked => profile != null;

  /// Ngày thêm (`YYYY-MM-DD`, giờ địa phương): lịch sử uống bắt đầu từ ngày này.
  String get createdDay => dayKey(createdAt);
}

/// Dữ liệu ghi của một người nhà. [profile] null khi chưa so giới hạn.
class HouseholdMemberInput {
  final String name;
  final int color;
  final HouseholdMemberProfile? profile;

  const HouseholdMemberInput({required this.name, required this.color, this.profile});
}

/// Bật tính năng và lúc bật gần nhất (giờ địa phương): tự trừ kho chỉ các lần tới giờ từ lúc này.
class HouseholdSettings {
  final bool enabled;
  final DateTime? since;

  const HouseholdSettings({required this.enabled, this.since});

  static const off = HouseholdSettings(enabled: false);
}
