// Xem lại lịch uống (đặc tả dose-adherence): use case trên dữ liệu dựng tay, và số "chưa đánh dấu" khớp màn Lần chưa
// đánh dấu trên nhật ký bộ nhớ.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/domain/use_cases/dose_adherence_use_case.dart';

import '../helpers/pump_app.dart';

/// Thứ sáu 11/12/2026: 7 ngày qua là 4/12 (thứ sáu) tới 10/12 (thứ năm).
const _today = '2026-12-11';

ProductSummary _summary(int id, String name) => ProductSummary(
  product: Product(id, name, CountUnit.tablet, 1),
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

final _products = [_summary(1, 'Magie'), _summary(2, 'Viên tổng hợp')];

Schedule _s(
  int id, {
  int product = 1,
  int time = 8 * 60,
  String from = '2026-11-01',
  String? to,
  int weekdays = allWeekdays,
}) => Schedule(id, product, time, 1, from, to, weekdays: weekdays);

Occurrence _taken(int schedule, String day) => Occurrence(schedule, day, OccurrenceStatus.taken, null);
Occurrence _skipped(int schedule, String day) => Occurrence(schedule, day, OccurrenceStatus.skipped, null);

DoseEntry _extra(String day) => DoseEntry(
  id: 1,
  at: DateTime.parse('${day}T09:00:00'),
  day: day,
  productId: 1,
  name: 'Magie',
  kind: DoseKind.extra,
  servings: 1,
  packVersion: testPack.version,
  lines: const [],
  deductions: const [],
);

DoseAdherence _build(
  List<Schedule> schedules,
  List<Occurrence> occurrences, {
  List<DoseEntry> doses = const [],
  int days = 7,
}) => const DoseAdherenceUseCase().build(
  (schedules: schedules, occurrences: occurrences, doses: doses, products: _products),
  today: _today,
  days: days,
);

void main() {
  test('mỗi ngày 08:00: uống 5, bỏ qua 1, chưa đánh dấu 1 → 5/1/1, 71%; lần ngoài lịch không đổi tỷ lệ', () {
    final occurrences = [
      for (final d in ['2026-12-04', '2026-12-05', '2026-12-06', '2026-12-08', '2026-12-10']) _taken(1, d),
      _skipped(1, '2026-12-07'),
    ];
    final a = _build([_s(1)], occurrences, doses: [_extra('2026-12-08'), _extra('2026-12-09')]);
    expect(a.days.first, '2026-12-04');
    expect(a.days.last, '2026-12-10');
    final row = a.rows.single;
    expect((row.taken, row.skipped, row.unmarked, row.due), (5, 1, 1, 7));
    expect(row.statuses[5], AdherenceStatus.unmarked);
    expect(a.percent, 71);
    expect(a.extra, 2);
    expect(_build([_s(1)], occurrences).percent, 71);
  });

  test('lịch chỉ thứ hai, tư, sáu: chỉ các ngày đó đến hạn', () {
    // Bit 0 thứ hai, bit 2 thứ tư, bit 4 thứ sáu.
    final a = _build([_s(1, weekdays: 1 | 4 | 16)], const []);
    final row = a.rows.single;
    expect(row.due, 3);
    final due = [
      for (final (i, s) in row.statuses.indexed)
        if (s != AdherenceStatus.notDue) a.days[i],
    ];
    expect(due, ['2026-12-04', '2026-12-07', '2026-12-09']);
  });

  test('tạm dừng 3 ngày trong khoảng: 3 ngày đó không đến hạn, ghi khoảng tạm dừng', () {
    // Lịch cũ chạy tới hết 5/12; tạm dừng 6–8/12; lịch mới từ 9/12.
    final a = _build([_s(1, to: '2026-12-06'), _s(2, from: '2026-12-09')], const []);
    final row = a.rows.single;
    expect(row.due, 4);
    expect((row.pausedFrom, row.pausedTo), ('2026-12-06', '2026-12-08'));
    expect(row.pausedNow, isFalse);
    expect(row.endedOn, isNull);
  });

  test('lịch bắt đầu 5 ngày trước: 7 ngày chỉ đếm 5 ngày đến hạn; lịch đã kết thúc ghi ngày cuối', () {
    final a = _build([_s(1, from: '2026-12-06'), _s(2, product: 2, to: '2026-12-08')], const []);
    expect(a.rows.firstWhere((r) => r.productId == 1).due, 5);
    final ended = a.rows.firstWhere((r) => r.productId == 2);
    expect(ended.endedOn, '2026-12-07');
    expect(ended.due, 4);
  });

  test('cùng sản phẩm cùng giờ (đã sửa lịch) gộp một dòng; không giờ cố định đứng cuối; hôm nay tính riêng', () {
    const anytime = Schedule(3, 2, 0, 1, '2026-11-01', null, anytime: true);
    final a = _build([_s(1, to: '2026-12-08'), _s(2, from: '2026-12-08'), anytime], [_taken(2, _today)]);
    expect(a.rows.map((r) => (r.productId, r.timeOfDay)), [(1, 8 * 60), (2, null)]);
    expect(a.rows.first.due, 7);
    expect((a.todayMarked, a.todayDue), (1, 2));
  });

  test('số chưa đánh dấu của một ngày khớp màn Lần chưa đánh dấu', () async {
    final journal = InMemoryJournalRepository();
    final pid = await journal.addProduct('Magie', CountUnit.tablet, 1);
    await journal.addBox(pid, 30);
    final morning = await journal.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
    await journal.addSchedule(pid, 22 * 60, 1, validFrom: '2026-11-01');
    await journal.skipOccurrence(OccurrenceRef(morning, '2026-12-09'));
    final data = await loadAdherenceData(journal, _today);
    final a = const DoseAdherenceUseCase().build(data, today: _today, days: 7);
    final unmarked = await loadUnmarkedDoses(journal, _today);
    for (final (i, day) in a.days.indexed) {
      final fromScreen = unmarked.where((u) => u.day == day).length;
      final fromRows = a.rows.where((r) => r.statuses[i] == AdherenceStatus.unmarked).length;
      expect(fromRows, fromScreen, reason: day);
    }
  });
}
