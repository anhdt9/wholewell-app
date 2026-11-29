/// Ghi lần uống bổ sung kèm phản hồi (giới hạn an toàn, thiếu kho) (PR 6.6b).
///
/// Tới PR 6.9, bản thật là `AppStateSupplementDoseRepository` (lớp chuyển tiếp, refactor-plan mục 6): tính dòng chất
/// và phản hồi còn ở `DiaryController`.
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';

import '../../domain/models/dose_log_outcome.dart';

export '../../domain/models/dose_log_outcome.dart';
export '../../domain/models/food_log_feedback.dart';

abstract interface class SupplementDoseRepository {
  /// Ghi lần uống theo [schedule] của ngày [scheduleDay] lúc [at]. [asExtra]: lần uống thêm, không gắn với lịch.
  /// [expiredBoxes]: cách trừ kho khi chỉ còn hộp hết hạn. null khi sản phẩm không còn.
  Future<Result<DoseLogOutcome?>> recordScheduledDose({
    required Schedule schedule,
    required String scheduleDay,
    required DateTime at,
    bool asExtra = false,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
  });
}
