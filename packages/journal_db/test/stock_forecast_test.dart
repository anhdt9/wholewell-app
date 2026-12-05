// Tiêu chí đạt đợt 0 (docs/specs/planner.md): kho đúng theo thực tế.
import 'package:clock/clock.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Hôm nay trong test: [testNow] (24/11/2026).
const _today = '2026-11-24';

/// Ngày D+[offset].
String _day(int offset) => dayKey(DateTime(2026, 11, 24 + offset, 12));

const _product = Product(1, 'Sản phẩm B', CountUnit.tablet, 1);

Schedule _schedule({int id = 1, double servings = 4, String? from, String? to, int weekdays = allWeekdays}) =>
    Schedule(id, 1, 20 * 60, servings, from ?? _today, to, weekdays: weekdays);

StockBox _box(double remaining, {int id = 1, String? expiry}) => StockBox(id, 1, remaining, expiry);

StockForecast? _forecast(
  List<StockBox> boxes, {
  List<Schedule>? schedules,
  Set<int> marked = const {},
  Product product = _product,
}) => forecastStock(
  product: product,
  boxes: boxes,
  schedules: schedules ?? [_schedule()],
  markedToday: marked,
  now: testNow(),
);

void main() {
  group('dự kiến ngày hết', () {
    test('40 viên, lịch 4 viên mỗi ngày, hôm nay chưa uống: đủ đến hết D+9', () {
      final f = _forecast([_box(40)])!;
      expect(f.kind, StockForecastKind.until);
      expect(f.lastDay, _day(9));
      expect(f.daysAhead, 9);
      expect(f.leftoverUnits, 0);
      expect(f.isLow, isFalse);
    });

    test('còn 39 viên: đủ đến hết D+8, ngày D+9 còn 3 viên', () {
      final f = _forecast([_box(39)])!;
      expect(f.lastDay, _day(8));
      expect(f.leftoverUnits, 3);
    });

    test('lần hôm nay đã bỏ qua: 40 viên đủ đến hết D+10', () {
      expect(_forecast([_box(40)], marked: {1})!.lastDay, _day(10));
    });

    test('hôm nay đã uống 2 viên theo lịch: 38 viên đủ đến hết D+9, ngày D+10 còn 2 viên', () {
      final f = _forecast([_box(38)], marked: {1})!;
      expect(f.lastDay, _day(9));
      expect(f.leftoverUnits, 2);
    });

    test('không đủ cho lần còn lại hôm nay', () {
      final f = _forecast([_box(3)])!;
      expect(f.kind, StockForecastKind.shortToday);
      expect(f.leftoverUnits, 3);
      expect(f.isLow, isTrue);
    });

    test('chỉ đủ hôm nay; sắp hết khi ngày đủ cuối cách hôm nay không quá 7 ngày', () {
      final onlyToday = _forecast([_box(6)])!;
      expect(onlyToday.lastDay, _today);
      expect(onlyToday.daysAhead, 0);
      expect(onlyToday.leftoverUnits, 2);
      expect(_forecast([_box(32)])!.isLow, isTrue); // đủ đến hết D+7
      expect(_forecast([_box(36)])!.isLow, isFalse); // đủ đến hết D+8
    });

    test('hộp quá hạn trước khi dùng tới thì không tính', () {
      // Hộp hạn tháng 11 dùng được tới 30/11 (D+6): 7 ngày × 4 viên, 12 viên bỏ lại.
      final f = _forecast([_box(40, expiry: '2026-11')])!;
      expect(f.lastDay, '2026-11-30');
      expect(f.leftoverUnits, 0);
      expect(f.expiringUnits, 12);
    });

    test('dùng hộp hết hạn sớm trước, hộp sau vẫn tính', () {
      final f = _forecast([_box(40, expiry: '2027-06'), _box(8, id: 2, expiry: '2026-11')])!;
      expect(f.lastDay, _day(11));
      expect(f.expiringUnits, 0);
    });

    test('lịch kết thúc trước khi hết hàng', () {
      final f = _forecast([_box(40)], schedules: [_schedule(to: _day(3))])!;
      expect(f.kind, StockForecastKind.wholeSchedule);
      expect(f.isLow, isFalse);
    });

    test('lịch bắt đầu từ mai: hôm nay không tính', () {
      expect(_forecast([_box(40)], schedules: [_schedule(from: _day(1))])!.lastDay, _day(10));
    });

    test('lịch đổi từ mai: hôm nay theo lịch cũ, từ mai theo lịch mới', () {
      final f = _forecast(
        [_box(10)],
        schedules: [
          _schedule(to: _day(1)),
          _schedule(id: 2, servings: 1, from: _day(1)),
        ],
      )!;
      expect(f.lastDay, _day(6));
    });

    test('hơn 2 năm', () {
      expect(_forecast([_box(10000)], schedules: [_schedule(servings: 1)])!.kind, StockForecastKind.beyondHorizon);
    });

    test('không có lịch, lịch đã kết thúc, lịch xóa trước khi bắt đầu, hoặc hết kho: không dự kiến', () {
      expect(_forecast([_box(40)], schedules: []), isNull);
      expect(
        _forecast(
          [_box(40)],
          schedules: [_schedule(from: '2026-11-01', to: _today)],
        ),
        isNull,
      );
      expect(
        _forecast(
          [_box(40)],
          schedules: [_schedule(from: _day(1), to: _day(1))],
        ),
        isNull,
      );
      expect(_forecast([_box(0)]), isNull);
      expect(_forecast([_box(40, expiry: '2026-10')]), isNull);
      // Chỉ có lần hôm nay và đã đánh dấu, mai lịch hết: không còn gì để trừ.
      expect(
        _forecast(
          [_box(40)],
          schedules: [_schedule(to: _day(1))],
          marked: {1},
        ),
        isNull,
      );
    });

    test('lịch theo thứ (đợt 3): chỉ trừ vào các thứ có lịch', () {
      // 24/11/2026 là thứ ba. Thứ ba, năm, bảy (bit 1, 3, 5): 40 viên, 4 viên mỗi lần, đủ 10 lần.
      final f = _forecast([_box(40)], schedules: [_schedule(weekdays: 2 | 8 | 32)])!;
      expect(f.kind, StockForecastKind.until);
      expect(f.lastDay, _day(22), reason: 'lần thứ 11 rơi vào ngày D+23 (thứ năm)');
      // Mỗi ngày thì đủ 10 ngày: theo thứ đi được xa hơn.
      expect(_forecast([_box(40)])!.lastDay, _day(9));
      // Lịch chỉ chạy các thứ khác hôm nay: hôm nay không trừ.
      final tomorrowOnly = _forecast([_box(8)], schedules: [_schedule(weekdays: 4)])!;
      expect(tomorrowOnly.lastDay, _day(14), reason: 'thứ tư D+1 và D+8 dùng 8 viên, lần kế D+15 không đủ');
    });

    test('lịch một lần (hôm nay → mai): một mình thì không dự kiến, không phải lịch lặp', () {
      final once = _schedule(servings: 3, to: _day(1));
      expect(scheduleRecurs(once, _today), isFalse);
      expect(_forecast([_box(40)], schedules: [once]), isNull);
      // Lịch hằng ngày đã kết thúc hôm nay (hôm nay đã đánh dấu) cũng chỉ còn hôm nay.
      expect(
        _forecast(
          [_box(40)],
          schedules: [_schedule(from: '2026-11-01', to: _day(1))],
        ),
        isNull,
      );
      expect(scheduleRecurs(_schedule(), _today), isTrue);
      expect(scheduleRecurs(_schedule(to: _day(2)), _today), isTrue);
    });

    test('lịch hằng ngày kèm lịch một lần hôm nay: lần một lần chỉ trừ vào hôm nay', () {
      final daily = _schedule();
      final once = _schedule(id: 2, servings: 3, to: _day(1));
      // 4 viên mỗi ngày từ D: 40 viên đủ đến hết D+9. Thêm 3 viên một lần hôm nay: còn 33 sau hôm nay, D+1..D+8 đủ.
      final f = _forecast([_box(40)], schedules: [daily, once])!;
      expect(f.lastDay, _day(8));
      expect(f.leftoverUnits, 1);
      // Đã đánh dấu hoặc bỏ qua lần một lần thì không còn tính.
      expect(_forecast([_box(40)], schedules: [daily, once], marked: {2})!.lastDay, _day(9));
    });

    test('3 viên mỗi khẩu phần: nhập 1 viên rồi tính lại đúng số viên', () {
      expect(doseUnits(1 / 3, 3), 1);
      const three = Product(1, 'Sản phẩm C', CountUnit.tablet, 3);
      expect(
        _forecast(
          [_box(37)],
          schedules: [_schedule(servings: 1 / 3)],
          product: three,
        )!.lastDay,
        _day(36),
      );
    });
  });

  group('kho và dự kiến trên CSDL', () {
    Future<void> onBoth(Future<void> Function(JournalRepository repo) body) async {
      final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      await withClock(Clock.fixed(testNow()), () async {
        for (final repo in <JournalRepository>[drift, InMemoryJournalRepository()]) {
          await body(repo);
        }
      });
    }

    Future<StockForecast> forecastOf(JournalRepository repo) async => (await repo.listProducts()).single.forecast!;

    DoseInput dose(int productId, double servings, {OccurrenceRef? occurrence}) => DoseInput(
      at: testNow(),
      productId: productId,
      kind: occurrence == null ? DoseKind.extra : DoseKind.scheduled,
      servings: servings,
      packVersion: testPack,
      lines: const [],
      occurrence: occurrence,
    );

    test('uống thêm trừ kho và đổi ngày hết ngay; xóa rồi hoàn tác trả đúng', () async {
      await onBoth((repo) async {
        final pid = await repo.addProduct('Sản phẩm B', CountUnit.tablet, 1);
        await repo.addBox(pid, 40);
        await repo.addSchedule(pid, 20 * 60, 4, validFrom: _today);
        expect((await forecastOf(repo)).lastDay, _day(9));
        final id = (await repo.recordDose(dose(pid, 1)) as DoseRecorded).id;
        var f = await forecastOf(repo);
        expect((await repo.listProducts()).single.validRemaining, 39);
        expect(f.lastDay, _day(8));
        expect(f.leftoverUnits, 3);
        final deleted = (await repo.deleteEntry(JournalEntryKind.dose, id))!;
        expect((await forecastOf(repo)).lastDay, _day(9));
        await repo.restoreEntry(deleted);
        f = await forecastOf(repo);
        expect(f.lastDay, _day(8));
      });
    });

    test('đánh dấu hôm nay (bỏ qua, uống khác lượng lịch) đổi ngày hết', () async {
      await onBoth((repo) async {
        final pid = await repo.addProduct('Sản phẩm B', CountUnit.tablet, 1);
        await repo.addBox(pid, 40);
        final sid = await repo.addSchedule(pid, 20 * 60, 4, validFrom: _today);
        final slot = OccurrenceRef(sid, _today);
        await repo.skipOccurrence(slot);
        expect((await forecastOf(repo)).lastDay, _day(10));
        await repo.clearOccurrence(slot);
        await repo.recordDose(dose(pid, 2, occurrence: slot));
        final f = await forecastOf(repo);
        expect((await repo.listProducts()).single.validRemaining, 38);
        expect(f.lastDay, _day(9));
        expect(f.leftoverUnits, 2);
      });
    });

    test('3 viên mỗi khẩu phần: ghi 1 viên ba lần từ 40 còn đúng 37', () async {
      await onBoth((repo) async {
        final pid = await repo.addProduct('Sản phẩm C', CountUnit.tablet, 3);
        await repo.addBox(pid, 40);
        for (var i = 0; i < 3; i++) {
          await repo.recordDose(dose(pid, 1 / 3));
        }
        final s = (await repo.listProducts()).single;
        expect(s.validRemaining, 37);
        expect((await repo.productDetail(pid)).boxes.single.remaining, 37);
      });
    });

    test('lần đã ghi 1 viên: xóa trả đủ, kho không lệch', () async {
      await onBoth((repo) async {
        final pid = await repo.addProduct('Sản phẩm C', CountUnit.tablet, 3);
        await repo.addBox(pid, 40);
        final ids = [for (var i = 0; i < 3; i++) (await repo.recordDose(dose(pid, 1 / 3)) as DoseRecorded).id];
        for (final id in ids) {
          await repo.deleteDose(id);
        }
        expect((await repo.productDetail(pid)).boxes.single.remaining, 40);
      });
    });
  });
}
