/// Kết quả ghi một lần uống bổ sung: đã ghi (kèm phản hồi) hoặc cần hỏi có trừ vào hộp đã hết hạn không.
library;

import 'food_log_feedback.dart';

sealed class DoseLogOutcome {
  const DoseLogOutcome();
}

final class DoseLogged extends DoseLogOutcome {
  final FoodLogFeedback feedback;
  const DoseLogged(this.feedback);
}

final class DoseNeedsExpiredChoice extends DoseLogOutcome {
  const DoseNeedsExpiredChoice();
}
