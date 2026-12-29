/// Phản hồi sau một lần ghi món hoặc lần uống: tóm tắt, cờ vượt giới hạn mới, đường bổ sung theo bữa, thiếu kho.
library;

import 'package:health_engine/health_engine.dart';

/// Câu về kho kèm phản hồi sau khi ghi lần uống: trừ đủ (không nói gì), kho đã hết, hay chưa thêm hộp nào.
enum StockNotice { none, empty, noBoxes }

/// Câu tóm tắt của phản hồi, theo kiểu (rà soát 03/12, L6): lớp dữ liệu không viết chữ hiển thị; giao diện lấy chữ từ
/// `app_vi.arb` (`feedbackSummaryText`).
sealed class FeedbackSummary {
  const FeedbackSummary();
}

/// "Đã ghi {name}, {portion}" ([portion] null: "Đã ghi {name}"); [stock]: thêm "· Kho đã hết" hay "· Chưa có hộp".
class LoggedSummary extends FeedbackSummary {
  final String name;
  final String? portion;
  final StockNotice stock;
  const LoggedSummary(this.name, {this.portion, this.stock = StockNotice.none});
}

/// Lần uống theo lịch: "Đã ghi lần uống {HH:mm} theo lịch"; [timeOfDay] null: "Đã ghi lần uống thêm". [stock]:
/// thêm "· Kho đã hết" hay "· Chưa có hộp".
class ScheduledLoggedSummary extends FeedbackSummary {
  final int? timeOfDay;
  final StockNotice stock;
  const ScheduledLoggedSummary(this.timeOfDay, {this.stock = StockNotice.none});
}

/// Ghi nhanh gần giờ lịch: "Đã ghi {name}, tính cho lần {HH:mm}"; [timeOfDay] null: "Đã ghi {name}, uống thêm".
/// [anytime]: lịch không giờ cố định, ghi "trong ngày" thay cho giờ. [stock]: thêm "· Kho đã hết" hay "· Chưa có hộp".
class LinkedLoggedSummary extends FeedbackSummary {
  final String name;
  final int? timeOfDay;
  final bool anytime;
  final StockNotice stock;
  const LinkedLoggedSummary(this.name, this.timeOfDay, {this.anytime = false, this.stock = StockNotice.none});
}

/// Ghi cả khung giờ: "Đã ghi {count} lần uống"; [stock]: thêm "· Kho đã hết" hay "· Chưa có hộp" (đặc tả audit-ux-2026-12, mục A).
class ScheduledGroupSummary extends FeedbackSummary {
  final int count;
  final StockNotice stock;
  const ScheduledGroupSummary(this.count, {this.stock = StockNotice.none});
}

/// Ghi lại cả một bữa đã ăn: "Đã ghi {count} món vào bữa {meal}" (đặc tả food-repeat-meal).
class MealRepeatedSummary extends FeedbackSummary {
  final int count;
  final MealSlot meal;
  const MealRepeatedSummary(this.count, this.meal);
}

/// "Đã lưu {name}, {portion}" (sửa món).
/// Sửa lần uống: "Đã lưu {name}"; [stock]: thêm "· Kho đã hết" hay "· Chưa có hộp".
class DoseUpdatedSummary extends FeedbackSummary {
  final String name;
  final StockNotice stock;
  const DoseUpdatedSummary(this.name, {this.stock = StockNotice.none});
}

class SavedSummary extends FeedbackSummary {
  final String name;
  final String portion;
  const SavedSummary(this.name, this.portion);
}

/// Ghi hỏng: "Chưa lưu được. Thử lại".
class SaveFailedSummary extends FeedbackSummary {
  const SaveFailedSummary();
}

/// Máy hết dung lượng.
class StorageFullSummary extends FeedbackSummary {
  const StorageFullSummary();
}

/// Món tự tạo đã lưu có đơn vị không đọc được.
class CustomFoodUnreadableSummary extends FeedbackSummary {
  const CustomFoodUnreadableSummary();
}

/// Chữ giao diện đã dịch sẵn (phản hồi dựng ở giao diện, vd. "Đã xóa …").
class TextSummary extends FeedbackSummary {
  final String text;
  const TextSummary(this.text);
}

/// Chất vẫn vượt giới hạn sau lần ghi (không phải cờ mới); [amount] là lượng tính giới hạn trong ngày theo đơn vị chuẩn
/// của chất, null khi không kèm lượng. Giao diện định dạng theo đơn vị người dùng chọn.
class StillOverUl {
  final String nutrientId;
  final double? amount;
  const StillOverUl(this.nutrientId, [this.amount]);
}

class FoodLogFeedback {
  final int? savedFoodId;

  /// Các món vừa ghi khi ghi lại cả bữa, theo thứ tự của bữa nguồn (Hoàn tác gỡ cả bữa); rỗng khi ghi một món.
  final List<int> savedFoodIds;
  final int? savedDoseId;

  /// Các lần uống vừa ghi khi ghi cả nhóm (Hoàn tác gỡ cả nhóm); rỗng khi ghi một lần.
  final List<int> savedDoseIds;
  final double stockShortfall;
  final int? shortfallProductId;

  /// Mọi sản phẩm thiếu kho đều chưa có hộp nào: ghi "Chưa có hộp" thay cho "Kho đã hết".
  final bool shortfallNoBoxes;
  final FeedbackSummary summary;
  final List<UlFlag> newUlFlags;
  final List<StillOverUl> stillOverUl;
  final List<MealSugarAlert> mealsOverSugar;
  final bool failed;

  const FoodLogFeedback({
    this.savedFoodId,
    this.savedFoodIds = const [],
    this.savedDoseId,
    this.savedDoseIds = const [],
    this.stockShortfall = 0,
    this.shortfallProductId,
    this.shortfallNoBoxes = false,
    required this.summary,
    this.newUlFlags = const [],
    this.stillOverUl = const [],
    this.mealsOverSugar = const [],
    this.failed = false,
  });
}
