/// Lớp chuyển tiếp (refactor-plan mục 6, PR 6.6b): `SupplementDoseRepository` gọi lại `DiaryController` (dòng chất,
/// phản hồi sau khi ghi). Xóa ở PR 6.9.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart' show IntakeLine;
import 'package:journal_db/models.dart';

import '../data/repositories/supplement_dose_repository.dart';
import 'app_state.dart';

class AppStateSupplementDoseRepository implements SupplementDoseRepository {
  AppStateSupplementDoseRepository(this._app);

  final AppState _app;

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDose({
    required Schedule schedule,
    required String scheduleDay,
    required DateTime at,
    bool asExtra = false,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
  }) async {
    try {
      final diary = _app.diary;
      final detail = await diary.getProductDetail(schedule.productId);
      if (detail == null) return const Result.ok(null);
      final hhmm =
          '${(schedule.timeOfDay ~/ 60).toString().padLeft(2, '0')}:${(schedule.timeOfDay % 60).toString().padLeft(2, '0')}';
      final outcome = await diary.recordSupplementDose(
        productId: detail.product.id,
        name: detail.product.name,
        servings: schedule.servings,
        at: at,
        lines: diary.buildDoseLinesFromIngredients(detail.ingredients, schedule.servings),
        expiredBoxes: expiredBoxes,
        occurrence: asExtra ? null : OccurrenceRef(schedule.id, scheduleDay),
        skipAutoMatch: asExtra,
        summaryLabel: asExtra ? 'lần uống thêm' : 'lần uống $hhmm theo lịch',
      );
      return Result.ok(outcome);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<DoseLogOutcome>> recordDose({
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  }) => _guard(
    () => _app.diary.recordSupplementDose(
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
      summaryLabel: summaryLabel,
    ),
  );

  @override
  Future<Result<DoseLogOutcome>> updateDose({
    required int doseId,
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  }) => _guard(
    () => _app.diary.updateSupplementDose(
      doseId: doseId,
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
      summaryLabel: summaryLabel,
    ),
  );

  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on Exception catch (e) {
      return Result.error(e);
    }
  }
}
