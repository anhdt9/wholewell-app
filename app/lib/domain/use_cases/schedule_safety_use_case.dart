/// Phần ghép an toàn của lịch uống (ADR 0015, PR 5a-3c): Schedule + Supplement (thành phần) + Settings (giờ bữa,
/// câu "Bạn có biết"). Không giữ state; ViewModel hoặc `AppCoordinator` nghe các repository rồi gọi.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../dose_lines.dart';

export '../dose_lines.dart';

class ScheduleSafetyUseCase {
  const ScheduleSafetyUseCase(this.pack);

  final ReferencePack pack;

  /// Cờ vượt giới hạn an toàn theo tổng lịch hằng ngày ([schedules] có thể là bản xem trước của màn Đặt lịch). Có
  /// [forProductIds] thì chỉ giữ cờ của chất mà lịch của các sản phẩm đó góp vào theo đúng phạm vi giới hạn.
  List<UlFlag> ulFlags({
    required DriSubject? profile,
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    Set<int>? forProductIds,
  }) {
    final p = profile;
    if (p == null || schedules.isEmpty) return const [];
    final items = _scheduleItems(schedules, products, ingredients);
    final flags = checkUlSchedule(pack, p, [for (final (_, item) in items) item]);
    if (forProductIds == null) return flags;
    final own = [
      for (final (productId, item) in items)
        if (forProductIds.contains(productId)) item,
    ];
    return [
      for (final f in flags)
        if (_contributes(f, own)) f,
    ];
  }

  /// [ulFlags] qua nhiều ngày ([days]: bộ lịch của từng ngày): mỗi chất lấy ngày có lượng nhiều nhất.
  List<UlFlag> worstUlFlags({
    required DriSubject? profile,
    required Iterable<List<Schedule>> days,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    Set<int>? forProductIds,
  }) {
    final worst = <String, UlFlag>{};
    for (final schedules in days) {
      for (final f in ulFlags(
        profile: profile,
        schedules: schedules,
        products: products,
        ingredients: ingredients,
        forProductIds: forProductIds,
      )) {
        final seen = worst[f.nutrientId];
        if (seen == null || f.amount > seen.amount) worst[f.nutrientId] = f;
      }
    }
    final flags = worst.values.toList();
    sortUlFlags(flags);
    return flags;
  }

  /// Như [worstUlFlags] nhưng kèm các thứ có cờ của từng chất (mặt nạ 7 bit, bit 0 là thứ hai): [days] là bộ lịch của
  /// từng ngày (`YYYY-MM-DD`). Dùng để báo "Vào: thứ 2, thứ 4" khi lịch chỉ vượt vào vài thứ.
  List<({UlFlag flag, int weekdays})> worstUlReport({
    required DriSubject? profile,
    required Map<String, List<Schedule>> days,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    Set<int>? forProductIds,
  }) {
    final worst = <String, UlFlag>{};
    final masks = <String, int>{};
    for (final MapEntry(key: day, value: schedules) in days.entries) {
      for (final f in ulFlags(
        profile: profile,
        schedules: schedules,
        products: products,
        ingredients: ingredients,
        forProductIds: forProductIds,
      )) {
        final seen = worst[f.nutrientId];
        if (seen == null || f.amount > seen.amount) worst[f.nutrientId] = f;
        masks[f.nutrientId] = (masks[f.nutrientId] ?? 0) | (1 << weekdayIndexOf(day));
      }
    }
    final flags = worst.values.toList();
    sortUlFlags(flags);
    return [for (final f in flags) (flag: f, weekdays: masks[f.nutrientId]!)];
  }

  /// [items] có góp lượng vào chất của cờ [flag] theo đúng phạm vi giới hạn.
  bool _contributes(UlFlag flag, List<IntakeItem> items) {
    final def = pack.nutrients[flag.nutrientId];
    return def != null && amountForUl(def, items) > 0;
  }

  /// Các chất vượt giới hạn an toàn **trong ngày hôm nay** (không tính thức ăn), nhiều nhất trước: các lần bổ sung đã ghi
  /// hôm nay ([taken], của mọi thời gian biểu và cả lần uống ngoài lịch) cộng phần chưa uống còn lại của lịch đang chạy
  /// ([pending]: lịch hôm nay chưa đánh dấu; lần đã bỏ qua không tính). Nhờ vậy đổi thời gian biểu giữa ngày vẫn cộng đúng
  /// tổng cả ngày. Rỗng khi chưa có hồ sơ hay không chất nào vượt.
  List<UlFlag> todayUlFlags({
    required DriSubject? profile,
    required List<Schedule> pending,
    required List<DoseEntry> taken,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
  }) {
    final p = profile;
    if (p == null) return const [];
    final items = [
      for (final (_, item) in _scheduleItems(pending, products, ingredients)) item,
      for (final d in taken) ...intakeItemsOfDose(d),
    ];
    if (items.isEmpty) return const [];
    return checkUlSchedule(pack, p, items);
  }

  /// Mỗi lịch một mục (mã sản phẩm, lượng một ngày theo lịch).
  List<(int, IntakeItem)> _scheduleItems(
    List<Schedule> schedules,
    List<ProductSummary> products,
    Map<int, List<ProductIngredient>> ingredients,
  ) {
    final prodMap = {for (final s in products) s.product.id: s.product.name};
    final items = <(int, IntakeItem)>[];
    for (final s in schedules) {
      final ings = ingredients[s.productId];
      if (ings == null || ings.isEmpty) continue;
      final lines = [
        for (final l in doseLinesFromIngredients(pack, ings, s.servings))
          if (l.nutrientId != null) l,
      ];
      // Một quy tắc gom duy nhất của engine: dòng không ghi lượng tính giới hạn vẫn được tính (PR 2).
      final item = itemFromLines(
        label: prodMap[s.productId] ?? 'Bổ sung #${s.productId}',
        source: IntakeSource.supplement,
        lines: lines,
      );
      // Dòng hợp chất chưa rõ dạng chỉ có lượng để so giới hạn, không có lượng thường (kiểm toán dinh dưỡng D18).
      if (item.hasAmounts) items.add((s.productId, item));
    }
    return items;
  }

  /// Đánh giá các quy tắc lịch từ gói dữ liệu (thuần dữ liệu) với [schedules], các lịch chạy vào ngày [day]
  /// (`YYYY-MM-DD`).
  List<ScheduleNotice> notices({
    required String day,
    required List<Schedule> schedules,
    required Map<int, List<ProductIngredient>> ingredients,
    required DayTimesSettings dayTimes,
  }) {
    if (schedules.isEmpty) return const [];
    final mealTimes = MealTimes(
      breakfast: dayTimes.hasBreakfast ? dayTimes.breakfast : null,
      lunch: dayTimes.hasLunch ? dayTimes.lunch : null,
      dinner: dayTimes.hasDinner ? dayTimes.dinner : null,
    );
    final (before, after) = (previousDay(day), nextDay(day));
    final inputs = <ScheduledDoseInput>[];
    for (final s in schedules) {
      // Lịch không giờ cố định không có giờ để so với các quy tắc về khoảng cách giờ uống.
      if (s.anytime) continue;
      final ings = ingredients[s.productId] ?? const [];
      final lines = doseLinesFromIngredients(pack, ings, s.servings);
      final nuts = <ScheduledNutrient>[];
      for (final l in lines) {
        if (l.nutrientId == null) continue;
        final val = l.amounts[l.nutrientId!];
        if (val != null && val > 0) {
          nuts.add(ScheduledNutrient(nutrientId: l.nutrientId!, form: l.form ?? 'unknown', amount: val));
        }
      }
      inputs.add(
        ScheduledDoseInput(
          scheduleId: s.id,
          productId: s.productId,
          timeOfDay: s.timeOfDay,
          nutrients: nuts,
          runsPreviousDay: s.runsOn(before),
          runsNextDay: s.runsOn(after),
        ),
      );
    }
    return evaluateScheduleRules(pack, mealTimes, inputs);
  }

  /// Gộp câu nhắc lịch theo quy tắc (đặc tả today-warnings-and-energy, mục 2): mỗi quy tắc một mục, kèm giờ các lịch
  /// liên quan (tăng dần, không lặp). Thứ tự mục theo lần đầu quy tắc xuất hiện trong [notices].
  static List<GroupedScheduleNotice> group(List<ScheduleNotice> notices) {
    final messages = <String, String>{};
    final times = <String, Set<int>>{};
    final occurrences = <String, Map<String, ScheduleNoticeOccurrence>>{};
    for (final n in notices) {
      messages.putIfAbsent(n.ruleId, () => n.messageVi);
      times.putIfAbsent(n.ruleId, () => <int>{}).add(n.timeOfDay);
      final ids = [...n.productIds]..sort();
      occurrences
          .putIfAbsent(n.ruleId, () => {})
          .putIfAbsent('${n.timeOfDay}|${ids.join(',')}', () => (productIds: ids, timeOfDay: n.timeOfDay));
    }
    return [
      for (final id in messages.keys)
        GroupedScheduleNotice(
          ruleId: id,
          messageVi: messages[id]!,
          timesOfDay: times[id]!.toList()..sort(),
          occurrences: occurrences[id]!.values.toList()
            ..sort((a, b) {
              final c = a.timeOfDay.compareTo(b.timeOfDay);
              return c != 0 ? c : a.productIds.join(',').compareTo(b.productIds.join(','));
            }),
        ),
    ];
  }

  /// Chữ ký của bộ câu nhắc lịch (để nhớ người dùng đã ẩn bộ nào).
  static String signature(List<ScheduleNotice> notices) {
    final keys = [for (final n in notices) '${n.ruleId}@${n.timeOfDay}@${n.productIds.join(",")}']..sort();
    return keys.join('|');
  }

  /// Câu "Bạn có biết" của [day] (1 câu/ngày): chỉ khi đang xem hôm nay, đã bật, không vượt giới hạn, chưa ẩn; bỏ
  /// quy tắc đang nhắc; chỉ quy tắc mà mọi chất đều có trong kho.
  ScheduleRule? tipRule({
    required DateTime day,
    required bool isViewingToday,
    required DayTimesSettings dayTimes,
    required bool hasUlWarnings,
    required bool tipHidden,
    required List<ScheduleNotice> notices,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
  }) {
    if (!isViewingToday || !dayTimes.showTipCard || hasUlWarnings || tipHidden) return null;
    final activeRuleIds = {
      for (final n in notices)
        if (n.severity == 'notice') n.ruleId,
    };
    final inStockNutrients = <String>{};
    for (final s in products) {
      for (final ing in ingredients[s.product.id] ?? const <ProductIngredient>[]) {
        if (ing.nutrientId != null) inStockNutrients.add(ing.nutrientId!);
      }
    }
    final eligible = [
      for (final r in pack.scheduleRules)
        if (!activeRuleIds.contains(r.id) && r.nutrients.every(inStockNutrients.contains)) r,
    ];
    if (eligible.isEmpty) return null;
    final dayIdx = day.difference(DateTime(2026, 1, 1)).inDays.abs();
    return eligible[dayIdx % eligible.length];
  }
}

/// Một lần liên quan của lưu ý lịch: các sản phẩm (id tăng dần) và giờ (phút trong ngày).
typedef ScheduleNoticeOccurrence = ({List<int> productIds, int timeOfDay});

/// Như [ScheduleNoticeOccurrence] nhưng đã đổi mã sản phẩm thành tên (null khi sản phẩm không còn).
typedef ScheduleNoticePart = ({List<String?> names, int timeOfDay});

/// Một lưu ý lịch đã gộp: câu của quy tắc, giờ (phút trong ngày) và các lần liên quan.
class GroupedScheduleNotice {
  const GroupedScheduleNotice({
    required this.ruleId,
    required this.messageVi,
    required this.timesOfDay,
    this.occurrences = const [],
  });

  final String ruleId;
  final String messageVi;

  /// Phút trong ngày, tăng dần, không lặp.
  final List<int> timesOfDay;

  /// Các lần liên quan (sản phẩm và giờ), không lặp, theo giờ tăng dần (đặc tả alerts-improve-1, mục C).
  final List<ScheduleNoticeOccurrence> occurrences;

  /// [occurrences] kèm tên sản phẩm lấy bằng [productName].
  List<ScheduleNoticePart> parts(String? Function(int productId) productName) => [
    for (final o in occurrences) (names: [for (final id in o.productIds) productName(id)], timeOfDay: o.timeOfDay),
  ];
}
