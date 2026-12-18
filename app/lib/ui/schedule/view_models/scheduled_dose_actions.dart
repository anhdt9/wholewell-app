/// Ghi lần uống theo lịch và hoàn tác (PR 6.6b), dùng chung cho màn Lần uống hôm nay, sheet Đến giờ uống và thẻ Lần
/// uống trên màn Hôm nay. ViewModel giữ nó hủy nó.
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';

export '../../../data/repositories/supplement_dose_repository.dart'
    show DoseLogOutcome, DoseLogged, DoseNeedsExpiredChoice;

/// Một lần ghi: lịch, ngày của lịch, giờ uống, có phải lần uống thêm không, cách trừ kho khi chỉ còn hộp hết hạn.
typedef DoseTakeRequest = ({Schedule schedule, String day, DateTime at, bool asExtra, ExpiredBoxChoice expiredBoxes});

/// Ghi cả nhóm: các lịch và ngày của lịch, giờ uống, cách trừ kho khi chỉ còn hộp hết hạn. `atScheduleTime`: mỗi lần
/// ghi đúng giờ lịch của nó thay vì cùng giờ `at`.
typedef DoseGroupRequest = ({
  List<({Schedule schedule, String day})> items,
  DateTime at,
  ExpiredBoxChoice expiredBoxes,
  bool atScheduleTime,
});

class ScheduledDoseActions {
  ScheduledDoseActions({required SupplementDoseRepository doses, required JournalDayRepository journalDay})
    : _journalDay = journalDay,
      take = Command1(
        (r) => doses.recordScheduledDose(
          schedule: r.schedule,
          scheduleDay: r.day,
          at: r.at,
          asExtra: r.asExtra,
          expiredBoxes: r.expiredBoxes,
        ),
      ),
      takeGroup = Command1(
        (r) => doses.recordScheduledDoses(
          items: r.items,
          at: r.at,
          expiredBoxes: r.expiredBoxes,
          atScheduleTime: r.atScheduleTime,
        ),
      );

  final JournalDayRepository _journalDay;

  /// Ghi lần uống; kết quả null khi sản phẩm không còn. Bấm lần hai khi đang ghi thì bỏ qua.
  final Command1<DoseLogOutcome?, DoseTakeRequest> take;

  /// Ghi cả nhóm trong một giao dịch (đặc tả audit-ux-2026-12, mục A).
  final Command1<DoseLogOutcome?, DoseGroupRequest> takeGroup;

  /// Hoàn tác lần uống [doseId] vừa ghi. Gọi thẳng repository, không qua [Command], nên dùng được cả khi chủ của đối
  /// tượng này đã hủy (vd. bảng xác nhận từ thông báo đóng trước khi thông báo nhỏ có Hoàn tác hết hạn; rà soát chất
  /// lượng 02/12/2026, P1-2).
  UndoAction undoFor(int doseId) {
    final journalDay = _journalDay;
    return () => journalDay.deleteDose(doseId);
  }

  /// Hoàn tác cả nhóm vừa ghi (một giao dịch); dùng được sau khi chủ đã hủy như [undoFor].
  UndoAction undoGroup(List<int> doseIds) {
    final journalDay = _journalDay;
    return () => journalDay.deleteDoses(doseIds);
  }

  void dispose() {
    take.dispose();
    takeGroup.dispose();
  }
}
