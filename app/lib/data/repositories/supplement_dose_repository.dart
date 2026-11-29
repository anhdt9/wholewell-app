/// Ghi, sửa lần uống bổ sung kèm phản hồi (giới hạn an toàn, thiếu kho) (PR 6.6b, 6.7d).
///
/// Tới PR 6.9, bản thật là `AppStateSupplementDoseRepository` (lớp chuyển tiếp, refactor-plan mục 6): tính dòng chất
/// và phản hồi còn ở `DiaryController`.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart' show IntakeLine;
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

  /// Ghi lần uống tay: của sản phẩm [productId] (tự gắn với lần theo lịch chưa đánh dấu gần giờ đó) hoặc ghi một lần
  /// ([productId] null). [summaryLabel]: tên hiện trong phản hồi.
  Future<Result<DoseLogOutcome>> recordDose({
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  });

  /// Sửa lần uống [doseId] (giờ, số khẩu phần, dòng chất); gắn lại với lần theo lịch theo giờ mới.
  Future<Result<DoseLogOutcome>> updateDose({
    required int doseId,
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  });
}
