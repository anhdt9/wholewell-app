/// Phản hồi sau một lần ghi món hoặc lần uống: tóm tắt, cờ vượt giới hạn mới, đường bổ sung theo bữa, thiếu kho.
library;

import 'package:health_engine/health_engine.dart';

class FoodLogFeedback {
  final int? savedFoodId;
  final int? savedDoseId;
  final double stockShortfall;
  final int? shortfallProductId;
  final String summaryText;
  final List<UlFlag> newUlFlags;
  final List<String> stillOverUlLines;
  final List<MealSugarAlert> mealsOverSugar;
  final bool failed;

  const FoodLogFeedback({
    this.savedFoodId,
    this.savedDoseId,
    this.stockShortfall = 0,
    this.shortfallProductId,
    required this.summaryText,
    this.newUlFlags = const [],
    this.stillOverUlLines = const [],
    this.mealsOverSugar = const [],
    this.failed = false,
  });
}
