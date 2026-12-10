// Thời gian biểu uống nước (docs/specs/water-schedule.md): lược đồ v8, JournalRepository bản CSDL và bản bộ nhớ.
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _day = '2026-11-24';
const _nextDay = '2026-11-25';

/// Giờ máy trong ngày [_day].
DateTime _at(int h, [int m = 0]) => DateTime(2026, 11, 24, h, m);

/// 07:00 tới 21:00, cách 2 giờ, mỗi giờ [ml] (Tạo nhanh của đặc tả).
List<WaterSlotInput> _every2h({double ml = 250}) => [
  for (var t = 7 * 60; t <= 21 * 60; t += 120) (timeOfDay: t, ml: ml),
];

void main() {
  for (final memory in [false, true]) {
    group(memory ? 'bản bộ nhớ' : 'bản CSDL', () {
      late JournalRepository repo;

      setUp(() async {
        if (memory) {
          repo = InMemoryJournalRepository();
          addTearDown(repo.close);
        } else {
          repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
        }
      });

      Future<WaterSchedule> schedule() async => (await repo.waterSchedule())!;

      Future<int> slotAt(int timeOfDay) async =>
          (await schedule()).slots.firstWhere((s) => s.timeOfDay == timeOfDay).id;

      Future<WaterOccurrence?> mark(int slotId, [String day = _day]) async {
        for (final o in await repo.waterOccurrencesOn(day)) {
          if (o.slotId == slotId) return o;
        }
        return null;
      }

      test(
        'chưa có thời gian biểu; Tạo nhanh 07:00 tới 21:00, cách 2 giờ, 250 ml: 8 giờ, 2.000 ml, đang bật',
        () async {
          expect(await repo.waterSchedule(), isNull);
          await repo.createWaterSchedule(_every2h(), now: _at(6));
          final s = await schedule();
          expect(s.enabled, isTrue);
          expect([for (final x in s.slots) x.timeOfDay], [420, 540, 660, 780, 900, 1020, 1140, 1260]);
          expect(s.totalMl, 2000);
          expect(s.slotsOn(_day), hasLength(8));
          expect(await repo.waterOn(_day), isEmpty, reason: 'chưa đánh dấu thì lượng nước trong ngày không đổi');
        },
      );

      test('không tạo được thời gian biểu thứ hai; giờ trùng, quá 24 giờ, giờ hay lượng sai thì báo lỗi', () async {
        await expectLater(repo.addWaterSlot(600, 100, now: _at(9)), throwsStateError, reason: 'chưa có');
        await expectLater(repo.setWaterScheduleEnabled(true, now: _at(9)), throwsStateError, reason: 'chưa có');
        await expectLater(repo.replaceWaterSlots(_every2h(), now: _at(9)), throwsStateError, reason: 'chưa có');
        await expectLater(repo.createWaterSchedule(const [], now: _at(9)), throwsArgumentError);
        await repo.createWaterSchedule(_every2h(), now: _at(9));
        await expectLater(repo.createWaterSchedule(_every2h(), now: _at(9)), throwsStateError);
        await expectLater(repo.addWaterSlot(420, 100, now: _at(9)), throwsStateError, reason: 'trùng giờ 07:00');
        await expectLater(repo.addWaterSlot(-1, 100, now: _at(9)), throwsArgumentError);
        await expectLater(repo.addWaterSlot(1440, 100, now: _at(9)), throwsArgumentError);
        await expectLater(repo.addWaterSlot(600, 0, now: _at(9)), throwsArgumentError);
        await expectLater(
          repo.replaceWaterSlots(const [(timeOfDay: 420, ml: 100), (timeOfDay: 420, ml: 200)], now: _at(9)),
          throwsArgumentError,
        );
        await expectLater(
          repo.replaceWaterSlots([for (var m = 0; m < 25; m++) (timeOfDay: m, ml: 100)], now: _at(9)),
          throwsArgumentError,
          reason: 'tối đa 24 giờ',
        );
        await repo.replaceWaterSlots([for (var h = 0; h < 24; h++) (timeOfDay: h * 60, ml: 100)], now: _at(9));
        await expectLater(repo.addWaterSlot(30, 100, now: _at(9)), throwsStateError, reason: 'đã đủ 24 giờ');
        expect((await schedule()).slots, hasLength(24));
      });

      test('tạo lúc 15:00: các giờ trước 15:00 không có trong hôm nay, từ mai có đủ', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(15));
        final s = await schedule();
        expect([for (final x in s.slotsOn(_day)) x.timeOfDay], [900, 1020, 1140, 1260]);
        expect(s.slotsOn(_nextDay), hasLength(8));
      });

      test('thêm, đổi giờ, đổi lượng, bỏ một giờ; giờ đã qua tính từ mai, chỉ đổi lượng giữ ngày bắt đầu', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(6));
        Future<WaterSlot> get(int id) async => (await schedule()).slots.firstWhere((s) => s.id == id);

        final id = await repo.addWaterSlot(600, 150, now: _at(9));
        expect((await get(id)).startsOn, _day, reason: '10:00 chưa tới');
        await repo.updateWaterSlot(id, timeOfDay: 480, ml: 150, now: _at(9));
        expect((await get(id)).startsOn, _nextDay, reason: '08:00 đã qua');
        await repo.updateWaterSlot(id, timeOfDay: 480, ml: 200, now: _at(9));
        expect((await get(id)).ml, 200);
        expect((await get(id)).startsOn, _nextDay, reason: 'chỉ đổi lượng');
        await repo.updateWaterSlot(id, timeOfDay: 1320, ml: 200, now: _at(9));
        expect((await get(id)).startsOn, _day, reason: '22:00 chưa tới');
        await expectLater(
          repo.updateWaterSlot(id, timeOfDay: 420, ml: 200, now: _at(9)),
          throwsStateError,
          reason: 'trùng 07:00',
        );
        await expectLater(repo.updateWaterSlot(9999, timeOfDay: 600, ml: 200, now: _at(9)), throwsStateError);
        await repo.removeWaterSlot(id);
        expect((await schedule()).slots, hasLength(8));
      });

      test('"Đã uống" lúc 10:05 cho giờ 10:00: 250 ml lúc 10:05; bấm lần hai không ghi; Hoàn tác bỏ cả hai', () async {
        await repo.createWaterSchedule(const [(timeOfDay: 600, ml: 250)], now: _at(6));
        final slot = await slotAt(600);
        final id = await repo.logScheduledWater(slot, day: _day, at: _at(10, 5));
        expect(id, isNotNull);
        final water = await repo.waterOn(_day);
        expect(water.single.ml, 250);
        expect(water.single.at, _at(10, 5));
        expect(water.single.scheduled, isTrue);
        expect((await mark(slot))!.status, OccurrenceStatus.taken);
        expect((await mark(slot))!.waterEntryId, id);

        expect(
          await repo.logScheduledWater(slot, day: _day, at: _at(10, 6)),
          isNull,
          reason: 'bấm lần hai',
        );
        expect(await repo.waterOn(_day), hasLength(1));

        // Hoàn tác là xóa lần nước vừa ghi: dấu mất theo.
        await repo.deleteWater(id!);
        expect(await repo.waterOn(_day), isEmpty);
        expect(await mark(slot), isNull);
        await expectLater(repo.logScheduledWater(9999, day: _day, at: _at(10)), throwsStateError);
      });

      test('xóa lần nước trong Nhật ký: giờ trở lại chưa đánh dấu; Hoàn tác gắn lại dấu', () async {
        await repo.createWaterSchedule(const [(timeOfDay: 600, ml: 250)], now: _at(6));
        final slot = await slotAt(600);
        final id = await repo.logScheduledWater(slot, day: _day, at: _at(10, 5));
        final gone = await repo.deleteEntry(JournalEntryKind.water, id!);
        expect(await mark(slot), isNull);
        final back = await repo.restoreEntry(gone!);
        expect((await mark(slot))!.waterEntryId, back);
        expect((await repo.waterOn(_day)).single.scheduled, isTrue);
      });

      test(
        'sửa lần nước: cùng ngày giữ dấu; ghi sau nửa đêm cho giờ hôm qua, dời về hôm qua vẫn giữ; sang ngày khác thì '
        'mất dấu',
        () async {
          await repo.createWaterSchedule(const [(timeOfDay: 1260, ml: 250)], now: _at(6));
          final slot = await slotAt(1260);
          // Bấm "Đã uống" lúc 00:30 trên thông báo của 21:00 hôm qua: dấu của hôm qua, nước tính vào ngày uống thật.
          final id = await repo.logScheduledWater(slot, day: _day, at: DateTime(2026, 11, 25, 0, 30));
          expect((await repo.waterOn(_nextDay)).single.scheduled, isTrue);
          await repo.updateWater(id!, at: DateTime(2026, 11, 25, 0, 40), ml: 300);
          expect(await mark(slot), isNotNull, reason: 'cùng ngày');
          await repo.updateWater(id, at: _at(23, 50), ml: 300);
          expect(await mark(slot), isNotNull, reason: 'dời về đúng ngày của giờ hẹn');
          await repo.updateWater(id, at: DateTime(2026, 11, 22, 9), ml: 300);
          expect(await mark(slot), isNull, reason: 'sang ngày khác');
          expect((await repo.waterOn('2026-11-22')).single.scheduled, isFalse);
        },
      );

      test('bỏ qua, hủy bỏ qua; bỏ qua rồi đã uống thì thành đã uống; đã uống thì bỏ qua không đổi', () async {
        await repo.createWaterSchedule(const [(timeOfDay: 600, ml: 250)], now: _at(6));
        final slot = await slotAt(600);
        await repo.skipWaterSlot(slot, _day);
        expect((await mark(slot))!.status, OccurrenceStatus.skipped);
        await repo.clearWaterSkip(slot, _day);
        expect(await mark(slot), isNull);
        await repo.skipWaterSlot(slot, _day);
        final id = await repo.logScheduledWater(slot, day: _day, at: _at(10));
        expect((await mark(slot))!.status, OccurrenceStatus.taken);
        await repo.skipWaterSlot(slot, _day);
        await repo.clearWaterSkip(slot, _day);
        expect((await mark(slot))!.waterEntryId, id, reason: 'đã uống giữ nguyên');
        await expectLater(repo.skipWaterSlot(9999, _day), throwsStateError);
      });

      test(
        'tắt giữ các giờ; bật lúc 15:00: giờ đã qua chưa đánh dấu tính từ mai, giờ đã đánh dấu vẫn ở hôm nay',
        () async {
          await repo.createWaterSchedule(_every2h(), now: _at(6));
          await repo.logScheduledWater(await slotAt(420), day: _day, at: _at(7, 5));
          await repo.setWaterScheduleEnabled(false, now: _at(10));
          var s = await schedule();
          expect(s.enabled, isFalse);
          expect(s.slotsOn(_day), hasLength(8));
          await repo.setWaterScheduleEnabled(true, now: _at(15));
          s = await schedule();
          expect(s.enabled, isTrue);
          expect([for (final x in s.slotsOn(_day)) x.timeOfDay], [420, 900, 1020, 1140, 1260]);
          expect(s.slotsOn(_nextDay), hasLength(8));
          // Đã bật mà bật lại thì không đổi gì.
          await repo.setWaterScheduleEnabled(true, now: _at(23));
          expect((await schedule()).slotsOn(_day), hasLength(5));
        },
      );

      test('xóa rồi Hoàn tác: đủ giờ, công tắc, dấu của hôm nay; nước đã ghi vẫn ở nhật ký', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(6));
        final ids = [for (final s in (await schedule()).slots) s.id];
        await repo.logScheduledWater(await slotAt(420), day: _day, at: _at(7, 5));
        await repo.skipWaterSlot(await slotAt(540), _day);
        await repo.setWaterScheduleEnabled(false, now: _at(10));

        final deletion = await repo.deleteWaterSchedule();
        expect(await repo.waterSchedule(), isNull);
        expect(await repo.waterOccurrencesOn(_day), isEmpty);
        expect((await repo.waterOn(_day)).single.scheduled, isFalse, reason: 'nước đã ghi vẫn ở nhật ký');
        expect(await repo.deleteWaterSchedule(), isNull, reason: 'không còn gì để xóa');

        await repo.undoDeleteWaterSchedule(deletion!);
        final s = await schedule();
        expect(s.enabled, isFalse);
        expect([for (final x in s.slots) x.id], ids);
        expect(
          {for (final o in await repo.waterOccurrencesOn(_day)) o.status},
          {OccurrenceStatus.taken, OccurrenceStatus.skipped},
        );
        expect((await repo.waterOn(_day)).single.scheduled, isTrue);

        // Trong lúc chờ Hoàn tác đã tạo thời gian biểu khác: không hoàn tác được.
        final again = await repo.deleteWaterSchedule();
        await repo.createWaterSchedule(const [(timeOfDay: 600, ml: 100)], now: _at(6));
        await expectLater(repo.undoDeleteWaterSchedule(again!), throwsStateError);
      });

      test('xóa lần nước trong lúc chờ Hoàn tác xóa thời gian biểu: Hoàn tác bỏ dấu đã uống của lần đó', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(6));
        final id = await repo.logScheduledWater(await slotAt(420), day: _day, at: _at(7, 5));
        final deletion = await repo.deleteWaterSchedule();
        await repo.deleteWater(id!);
        await repo.undoDeleteWaterSchedule(deletion!);
        expect(await repo.waterOccurrencesOn(_day), isEmpty);
        expect((await schedule()).slots, hasLength(8));
      });

      test('Tạo lại nhanh: thay mọi giờ, giữ công tắc; dấu cũ mất, nước đã ghi giữ', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(6));
        await repo.logScheduledWater(await slotAt(420), day: _day, at: _at(7, 5));
        await repo.setWaterScheduleEnabled(false, now: _at(8));
        await repo.replaceWaterSlots(const [(timeOfDay: 480, ml: 200), (timeOfDay: 720, ml: 200)], now: _at(9));
        final s = await schedule();
        expect(s.enabled, isFalse);
        expect([for (final x in s.slots) (x.timeOfDay, x.startsOn)], [(480, _nextDay), (720, _day)]);
        expect(await repo.waterOccurrencesOn(_day), isEmpty);
        expect((await repo.waterOn(_day)).single.scheduled, isFalse);
      });

      test('bỏ giờ: dấu của giờ đó mất theo, nước đã ghi giữ', () async {
        await repo.createWaterSchedule(_every2h(), now: _at(6));
        final slot = await slotAt(420);
        await repo.logScheduledWater(slot, day: _day, at: _at(7, 5));
        await repo.removeWaterSlot(slot);
        expect(await repo.waterOccurrencesOn(_day), isEmpty);
        expect((await schedule()).slots, hasLength(7));
        expect((await repo.waterOn(_day)).single.scheduled, isFalse);
      });
    });
  }
}
