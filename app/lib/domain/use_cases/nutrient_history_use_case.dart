/// Lịch sử 30 ngày của một chất (đặc tả nutrient-history-30d): lượng mỗi ngày, phần tính vào giới hạn an toàn, ngày
/// vượt giới hạn và trung bình các ngày có ghi. Chỉ dùng hàm có sẵn của engine (`checkUlDay`, `averageReport`,
/// `amountForUl`), không có số liệu hay quy tắc mới.
library;

import 'package:health_engine/health_engine.dart';

/// Số ngày của chế độ lịch sử.
const nutrientHistoryDays = 30;

/// Số ngày có món ăn (mục không phải viên bổ sung) trong [days], mỗi phần tử là các mục của một ngày. Trung bình chia cho
/// mọi ngày có ghi, nên ngày chỉ ghi viên kéo phần từ món ăn xuống (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 6).
int foodDaysOf(Iterable<List<IntakeItem>> days) =>
    days.where((items) => items.any((i) => i.source != IntakeSource.supplement)).length;

/// Một ngày trong lịch sử của chất.
class NutrientHistoryDay {
  const NutrientHistoryDay({
    required this.day,
    required this.logged,
    required this.total,
    required this.fromSupplement,
    required this.ulAmount,
    required this.overUl,
  });

  final DateTime day;

  /// Ngày có mục nhật ký (món hay lần uống) bất kỳ, kể cả không có chất này.
  final bool logged;

  /// Tổng mọi nguồn.
  final double total;
  final double fromSupplement;

  /// Phần tính vào giới hạn an toàn theo phạm vi của chất (đơn vị của chất giới hạn: retinol, axit folic dùng µg).
  final double ulAmount;

  /// Cờ vượt giới hạn trong ngày (của engine); null khi không vượt.
  final UlFlag? overUl;

  /// Thực phẩm và thực phẩm tăng cường.
  double get fromFood => total - fromSupplement;
}

class NutrientHistory {
  const NutrientHistory({required this.days, required this.average, required this.foodDays});

  /// Đủ [nutrientHistoryDays] ngày, cũ trước, ngày cuối là ngày đang xem.
  final List<NutrientHistoryDay> days;

  /// Trung bình các ngày có ghi; null khi không có ngày nào có ghi hoặc gói không có chất.
  final NutrientStatus? average;

  /// Số ngày có món ăn, không quá [loggedDays].
  final int foodDays;

  int get loggedDays => days.where((d) => d.logged).length;

  /// Các ngày vượt giới hạn, mới nhất trước.
  List<NutrientHistoryDay> get overUlDays => [
    for (final d in days.reversed)
      if (d.overUl != null) d,
  ];
}

class NutrientHistoryUseCase {
  const NutrientHistoryUseCase(this.pack);

  final ReferencePack pack;

  /// Lịch sử của [nutrientId] từ [window] (mỗi ngày một danh sách mục, cũ trước). Mục tiêu và giới hạn theo hồ sơ
  /// hiện tại [profile] cho mọi ngày (đặc tả, câu hỏi 2).
  NutrientHistory build(Profile profile, String nutrientId, List<({DateTime day, List<IntakeItem> items})> window) {
    final def = pack.nutrients[nutrientId];
    final ulKey = def?.ulKey;
    final ulDef = ulKey == null ? def : pack.nutrients[ulKey];
    final ids = {nutrientId, ?ulKey};
    final days = <NutrientHistoryDay>[];
    final logged = <List<IntakeItem>>[];
    for (final w in window) {
      final items = w.items;
      if (items.isNotEmpty) logged.add(items);
      var total = 0.0;
      var supplement = 0.0;
      for (final it in items) {
        final a = it.amount(nutrientId);
        total += a;
        if (it.source == IntakeSource.supplement) supplement += a;
      }
      final flag = items.isEmpty || def == null
          ? null
          : checkUlDay(pack, profile, items).where((f) => ids.contains(f.nutrientId)).firstOrNull;
      days.add(
        NutrientHistoryDay(
          day: w.day,
          logged: items.isNotEmpty,
          total: total,
          fromSupplement: supplement,
          ulAmount: ulDef == null ? 0 : amountForUl(ulDef, items),
          overUl: flag,
        ),
      );
    }
    final average = logged.isEmpty || def == null
        ? null
        : averageReport(pack, profile, logged).nutrients.where((n) => n.nutrientId == nutrientId).firstOrNull;
    return NutrientHistory(
      days: List.unmodifiable(days),
      average: average,
      foodDays: foodDaysOf(window.map((w) => w.items)),
    );
  }
}
