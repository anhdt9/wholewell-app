/// Phản hồi sau một lần ghi món hoặc lần uống: tóm tắt, cờ vượt giới hạn mới, đường bổ sung theo bữa, thiếu kho.
library;

import 'package:health_engine/health_engine.dart';

/// Chất vẫn vượt giới hạn sau lần ghi (không phải cờ mới); [amount] là lượng tính giới hạn trong ngày theo đơn vị chuẩn
/// của chất, null khi không kèm lượng. Giao diện định dạng theo đơn vị người dùng chọn.
class StillOverUl {
  final String nutrientId;
  final double? amount;
  const StillOverUl(this.nutrientId, [this.amount]);
}

class FoodLogFeedback {
  final int? savedFoodId;
  final int? savedDoseId;
  final double stockShortfall;
  final int? shortfallProductId;
  final String summaryText;
  final List<UlFlag> newUlFlags;
  final List<StillOverUl> stillOverUl;
  final List<MealSugarAlert> mealsOverSugar;
  final bool failed;

  const FoodLogFeedback({
    this.savedFoodId,
    this.savedDoseId,
    this.stockShortfall = 0,
    this.shortfallProductId,
    required this.summaryText,
    this.newUlFlags = const [],
    this.stillOverUl = const [],
    this.mealsOverSugar = const [],
    this.failed = false,
  });
}
