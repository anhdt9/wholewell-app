// Nhiều thời gian biểu uống (đặc tả docs/specs/timetables.md): tạo, chép, đổi tên, tắt, bật, xóa, hoàn tác; chạy trên cả
// bản CSDL và bản trong bộ nhớ.
import 'package:clock/clock.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Hôm nay 06/12/2026 (chủ nhật).
final _now = DateTime(2026, 12, 6, 10);
const _today = '2026-12-06';
const _tomorrow = '2026-12-07';

/// Chạy [body] với bản trong bộ nhớ rồi bản CSDL thật, cùng một đồng hồ cố định.
Future<void> _eachRepo(Future<void> Function(JournalRepository repo, String name) body) async {
  await withClock(Clock.fixed(_now), () async {
    final memory = InMemoryJournalRepository();
    await body(memory, 'bộ nhớ');
    final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
    await body(drift, 'CSDL');
    await drift.close();
  });
}

Future<int> _product(JournalRepository repo, String name) => repo.addProduct(name, CountUnit.tablet, 1);

Future<int> _add(
  JournalRepository repo,
  int product,
  int minutes, {
  String from = '2026-11-01',
  String? to,
  int? setId,
  double servings = 1,
}) => repo.addSchedule(product, minutes, servings, validFrom: from, validTo: to, setId: setId);

void main() {
  test('mới tạo có một thời gian biểu mặc định đang bật; lịch không chỉ định vào đó', () async {
    await _eachRepo((repo, name) async {
      final sets = await repo.scheduleSets();
      expect(
        [for (final s in sets) (s.id, s.name, s.enabled)],
        [(defaultScheduleSetId, defaultScheduleSetName, true)],
        reason: name,
      );
      final id = await _add(repo, await _product(repo, 'A'), 480);
      final s = (await repo.schedulesOn(_today)).single;
      expect((s.id, s.setId, s.suspended), (id, defaultScheduleSetId, false), reason: name);
    });
  });

  test('tên: cắt khoảng trắng, không trống, tối đa 40 ký tự, không trùng (không phân biệt hoa thường)', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.createScheduleSet('  Bộ mới  ', today: _today);
      expect((await repo.scheduleSets()).map((s) => s.name), [defaultScheduleSetName, 'Bộ mới'], reason: name);
      await expectLater(repo.createScheduleSet('   ', today: _today), throwsArgumentError, reason: name);
      await expectLater(repo.createScheduleSet('x' * 41, today: _today), throwsArgumentError, reason: name);
      await expectLater(repo.createScheduleSet('BỘ MỚI', today: _today), throwsStateError, reason: name);
      await expectLater(
        repo.renameScheduleSet(id, defaultScheduleSetName.toUpperCase()),
        throwsStateError,
        reason: name,
      );
      await repo.renameScheduleSet(id, 'Bộ mới'); // đổi sang chính tên của nó thì được
      await repo.renameScheduleSet(id, 'Bộ vi chất mới');
      expect((await repo.scheduleSets()).map((s) => s.name), [defaultScheduleSetName, 'Bộ vi chất mới'], reason: name);
      await expectLater(repo.renameScheduleSet(999, 'Khác'), throwsStateError, reason: name);
    });
  });

  test('chép từ một thời gian biểu: lịch đang mở, từ hôm nay, giữ giờ, lượng, kiểu lặp và ngày kết thúc', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final b = await _product(repo, 'B');
      await repo.addSchedule(a, 480, 2, validFrom: '2026-11-01', weekdays: 1 | 4, remind: false);
      await _add(repo, b, 720, to: '2026-12-31');
      final ended = await _add(repo, a, 900, to: _today); // đã kết thúc: không chép
      await _add(repo, b, 1200, from: '2026-12-10'); // chưa bắt đầu: chép, giữ ngày bắt đầu
      final id = await repo.createScheduleSet('Bộ cũ', copyFrom: defaultScheduleSetId, today: _today);
      final copies = [
        for (final s in await repo.schedulesFrom(_today))
          if (s.setId == id) s,
      ];
      expect(
        [for (final s in copies) (s.productId, s.timeOfDay, s.servings, s.validFrom, s.validTo, s.weekdays, s.remind)],
        [
          (a, 480, 2.0, _today, null, 5, false),
          (b, 720, 1.0, _today, '2026-12-31', allWeekdays, true),
          (b, 1200, 1.0, '2026-12-10', null, allWeekdays, true),
        ],
        reason: name,
      );
      expect(copies.any((s) => s.id == ended), isFalse, reason: name);
      // Chỉ một chạy: thời gian biểu gốc tắt, các lịch đang mở của nó kết thúc từ hôm nay và được giữ để bật sau.
      expect(
        [for (final s in await repo.scheduleSets()) (s.id, s.enabled)],
        [(defaultScheduleSetId, false), (id, true)],
        reason: name,
      );
      expect(await repo.suspendedSchedules(), hasLength(3), reason: name);
    });
  });

  test('chép: giờ đã đánh dấu hôm nay chép từ ngày mai, giờ chưa đánh dấu từ hôm nay', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final taken = await _add(repo, a, 480);
      await _add(repo, a, 720);
      await repo.skipOccurrence(OccurrenceRef(taken, _today));
      final id = await repo.createScheduleSet('Bộ mới', copyFrom: defaultScheduleSetId, today: _today);
      final copies = [
        for (final s in await repo.schedulesFrom(_today))
          if (s.setId == id) s,
      ];
      expect([for (final s in copies) (s.timeOfDay, s.validFrom)], [(480, _tomorrow), (720, _today)], reason: name);
      // Hôm nay chỉ còn giờ chưa đánh dấu của bộ mới; giờ đã đánh dấu không hiện lại.
      expect([for (final s in await repo.schedulesOn(_today)) (s.setId, s.timeOfDay)], [(id, 720)], reason: name);
    });
  });

  test('chỉ một thời gian biểu chạy: tạo mới thì cái mới chạy và cái cũ tắt', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      await _add(repo, a, 480);
      final id = await repo.createScheduleSet('Bộ mới', today: _today);
      expect(
        [for (final s in await repo.scheduleSets()) (s.name, s.enabled)],
        [(defaultScheduleSetName, false), ('Bộ mới', true)],
        reason: name,
      );
      expect(await repo.schedulesOn(_today), isEmpty, reason: 'bộ cũ không còn chạy: $name');
      final fresh = await _add(repo, a, 900, setId: id);
      expect([for (final s in await repo.schedulesOn(_today)) s.id], [fresh], reason: name);
      await expectLater(_add(repo, a, 1000, setId: defaultScheduleSetId), throwsStateError, reason: name);
    });
  });

  test('chỉ một thời gian biểu chạy: Bật một cái thì cái đang chạy tắt, qua lại giữ đúng giờ và lượng', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      await repo.addSchedule(a, 480, 2, validFrom: '2026-11-01');
      final other = await repo.createScheduleSet('Bộ khác', today: _today);
      await repo.addSchedule(a, 900, 3, validFrom: _today, setId: other);

      await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: _today);
      expect(
        [for (final s in await repo.scheduleSets()) (s.id, s.enabled)],
        [(defaultScheduleSetId, true), (other, false)],
        reason: name,
      );
      expect(
        [for (final s in await repo.schedulesOn(_today)) (s.setId, s.timeOfDay, s.servings)],
        [(defaultScheduleSetId, 480, 2.0)],
        reason: 'chỉ bộ vừa bật chạy: $name',
      );

      await repo.setScheduleSetEnabled(other, true, today: _today);
      expect(
        [for (final s in await repo.scheduleSets()) (s.id, s.enabled)],
        [(defaultScheduleSetId, false), (other, true)],
        reason: name,
      );
      expect(
        [for (final s in await repo.schedulesOn(_today)) (s.setId, s.timeOfDay, s.servings)],
        [(other, 900, 3.0)],
        reason: name,
      );
      // Mọi lúc không quá một thời gian biểu bật.
      expect((await repo.scheduleSets()).where((s) => s.enabled), hasLength(1), reason: name);
    });
  });

  test(
    'Tắt: mọi lịch kết thúc từ hôm nay (kể cả giờ đã đánh dấu), không còn chạy; thêm lịch vào bộ tắt thì lỗi',
    () async {
      await _eachRepo((repo, name) async {
        final a = await _product(repo, 'A');
        final taken = await _add(repo, a, 480);
        await _add(repo, a, 720, to: '2026-12-31');
        await _add(repo, a, 1380);
        await repo.skipOccurrence(OccurrenceRef(taken, _today)); // hôm nay giờ 480 đã đánh dấu
        await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);

        expect((await repo.scheduleSets()).single.enabled, isFalse, reason: name);
        expect(
          await repo.schedulesOn(_today),
          isEmpty,
          reason: 'không còn giờ nào hôm nay, kể cả giờ đã đánh dấu: $name',
        );
        final suspended = await repo.suspendedSchedules();
        expect(
          [for (final s in suspended) (s.timeOfDay, s.setId, s.validTo)],
          [
            (480, defaultScheduleSetId, _today),
            (720, defaultScheduleSetId, _today),
            (1380, defaultScheduleSetId, _today),
          ],
          reason: name,
        );
        expect(suspended.every((s) => s.suspended), isTrue, reason: name);
        // Hôm qua vẫn tính: lịch giữ lịch sử.
        expect(await repo.schedulesOn('2026-12-05'), hasLength(3), reason: name);
        await expectLater(_add(repo, a, 1000, setId: defaultScheduleSetId), throwsStateError, reason: name);
        // Tắt lần nữa không làm gì.
        await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
        expect(await repo.suspendedSchedules(), hasLength(3), reason: name);
      });
    },
  );

  test(
    'Bật cùng ngày: trả đúng lịch cũ (cùng dòng, ngày kết thúc ban đầu); lịch hết hạn hay sản phẩm lưu trữ bị bỏ',
    () async {
      await _eachRepo((repo, name) async {
        final a = await _product(repo, 'A');
        final gone = await _product(repo, 'Đã lưu trữ');
        final first = await repo.addSchedule(a, 480, 2, validFrom: '2026-11-01', weekdays: 2);
        final second = await _add(repo, a, 720, to: '2026-12-31');
        final third = await _add(repo, a, 1000, to: '2026-12-08');
        final archivedRow = await _add(repo, gone, 1100);
        await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
        await repo.archiveProduct(gone);
        await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: _today);

        expect((await repo.scheduleSets()).single.enabled, isTrue, reason: name);
        expect(await repo.suspendedSchedules(), isEmpty, reason: 'cờ bị tắt được gỡ: $name');
        final running = [for (final s in await repo.schedulesFrom(_today)) s];
        expect(
          [for (final s in running) (s.id, s.productId, s.timeOfDay, s.servings, s.validFrom, s.validTo, s.weekdays)],
          [
            (first, a, 480, 2.0, '2026-11-01', null, 2),
            (second, a, 720, 1.0, '2026-11-01', '2026-12-31', allWeekdays),
            (third, a, 1000, 1.0, '2026-11-01', '2026-12-08', allWeekdays),
          ],
          reason: 'đúng các dòng cũ, không tạo dòng mới: $name',
        );
        expect(running.every((s) => s.setId == defaultScheduleSetId && !s.suspended), isTrue, reason: name);
        expect(running.any((s) => s.id == archivedRow), isFalse, reason: 'sản phẩm đã lưu trữ bị bỏ: $name');
      });
    },
  );

  test('Bật ở ngày sau: lập lịch mới từ ngày đó với ngày kết thúc ban đầu; lịch đã hết hạn bị bỏ', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final open = await _add(repo, a, 480);
      final limited = await _add(repo, a, 720, to: '2026-12-31');
      await _add(repo, a, 1000, to: '2026-12-08'); // hết hạn trước ngày bật
      await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
      await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: '2026-12-09');

      expect(await repo.suspendedSchedules(), isEmpty, reason: name);
      expect(await repo.schedulesOn('2026-12-07'), isEmpty, reason: 'những ngày tắt không có lịch: $name');
      final running = await repo.schedulesOn('2026-12-09');
      expect(
        [for (final s in running) (s.timeOfDay, s.validFrom, s.validTo)],
        [(480, '2026-12-09', null), (720, '2026-12-09', '2026-12-31')],
        reason: name,
      );
      expect(running.any((s) => s.id == open || s.id == limited), isFalse, reason: 'là dòng mới: $name');
    });
  });

  test('Tắt rồi Bật cùng ngày khi hôm nay đã đánh dấu: lịch trở lại đúng như cũ, giờ đã uống vẫn là đã uống', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final sid = await _add(repo, a, 480);
      await repo.skipOccurrence(OccurrenceRef(sid, _today)); // hôm nay đã đánh dấu
      await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
      expect((await repo.suspendedSchedules()).single.validTo, _today, reason: 'tắt thì kết thúc từ hôm nay: $name');
      expect(await repo.schedulesOn(_today), isEmpty, reason: name);
      await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: _today);
      expect([for (final s in await repo.schedulesOn(_today)) s.id], [sid], reason: 'lại là lịch cũ hôm nay: $name');
      expect([for (final o in await repo.occurrencesOn(_today)) o.scheduleId], [sid], reason: 'vẫn đã đánh dấu: $name');
      expect(await repo.schedulesFrom(_today), hasLength(1), reason: 'không có dòng lịch mới: $name');
      // Tắt rồi bật nhiều lần trong ngày vẫn như cũ.
      await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
      await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: _today);
      expect([for (final s in await repo.schedulesFrom(_today)) s.id], [sid], reason: name);
    });
  });

  test('lịch chưa bắt đầu: Tắt đóng ở ngày bắt đầu (rỗng), Bật vẫn bắt đầu đúng ngày đó', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      await _add(repo, a, 480, from: '2026-12-10');
      await repo.setScheduleSetEnabled(defaultScheduleSetId, false, today: _today);
      expect(await repo.schedulesOn('2026-12-11'), isEmpty, reason: name);
      await repo.setScheduleSetEnabled(defaultScheduleSetId, true, today: _today);
      final s = (await repo.schedulesOn('2026-12-11')).single;
      expect((s.validFrom, s.validTo, s.suspended), ('2026-12-10', null, false), reason: name);
    });
  });

  test('Xóa: lịch kết thúc từ hôm nay (kể cả giờ đã đánh dấu); Hoàn tác trả ngày kết thúc, cờ và tên', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final id = await repo.createScheduleSet('Bộ cũ', today: _today);
      final open = await _add(repo, a, 480, setId: id);
      final limited = await _add(repo, a, 720, to: '2026-12-31', setId: id);
      await repo.skipOccurrence(OccurrenceRef(open, _today));
      final deletion = await repo.deleteScheduleSet(id, today: _today);

      expect((await repo.scheduleSets()).map((s) => s.name), [defaultScheduleSetName], reason: name);
      expect(await repo.schedulesOn(_today), isEmpty, reason: name);
      expect(await repo.schedulesOn('2026-12-05'), hasLength(2), reason: 'lịch sử giữ: $name');
      await repo.undoDeleteScheduleSet(deletion);
      expect((await repo.scheduleSets()).map((s) => (s.name, s.enabled)), [
        (defaultScheduleSetName, false),
        ('Bộ cũ', true),
      ], reason: name);
      final restored = [for (final s in await repo.schedulesOn(_today)) (s.id, s.validTo)];
      expect(restored, [(open, null), (limited, '2026-12-31')], reason: name);
      // Hoàn tác lần hai không làm gì.
      await repo.undoDeleteScheduleSet(deletion);
      expect(await repo.schedulesOn(_today), hasLength(2), reason: name);
      await expectLater(repo.deleteScheduleSet(999, today: _today), throwsStateError, reason: name);
    });
  });

  test('Hoàn tác khi trong lúc chờ đã có thời gian biểu khác chạy: cái được hoàn tác ở trạng thái tắt', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final id = await repo.createScheduleSet('Bộ cũ', today: _today);
      await _add(repo, a, 480, to: '2026-12-31', setId: id);
      final deletion = await repo.deleteScheduleSet(id, today: _today);
      // Tên được dùng lại sau khi xóa; bộ mới chạy.
      final reused = await repo.createScheduleSet('Bộ cũ', today: _today);
      await repo.undoDeleteScheduleSet(deletion);

      final sets = await repo.scheduleSets();
      expect({for (final s in sets) s.name}, {defaultScheduleSetName, 'Bộ cũ', 'Bộ cũ 2'}, reason: 'tên trùng: $name');
      expect(reused == id, isFalse, reason: name);
      expect(
        {
          for (final s in sets)
            if (s.enabled) s.id,
        },
        {reused},
        reason: 'chỉ bộ mới chạy: $name',
      );
      expect(await repo.schedulesOn(_today), isEmpty, reason: name);
      expect((await repo.suspendedSchedules()).single.setId, id, reason: 'lịch được giữ để bật sau: $name');
      await repo.setScheduleSetEnabled(id, true, today: _today);
      expect((await repo.schedulesOn(_today)).single.validTo, '2026-12-31', reason: name);
    });
  });

  test(
    'Xóa thời gian biểu đang tắt: lịch bị tắt thành lịch sử; Hoàn tác trả lại trạng thái tắt, Bật vẫn lập lại đúng',
    () async {
      await _eachRepo((repo, name) async {
        final a = await _product(repo, 'A');
        final id = await repo.createScheduleSet('Bộ cũ', today: _today);
        await _add(repo, a, 480, to: '2026-12-31', setId: id);
        await repo.setScheduleSetEnabled(id, false, today: _today);
        final deletion = await repo.deleteScheduleSet(id, today: _today);
        expect(deletion.wasEnabled, isFalse, reason: name);
        expect(await repo.suspendedSchedules(), isEmpty, reason: 'cờ gỡ khi xóa: $name');
        await repo.undoDeleteScheduleSet(deletion);
        expect((await repo.scheduleSets()).firstWhere((s) => s.id == id).enabled, isFalse, reason: name);
        expect(await repo.suspendedSchedules(), hasLength(1), reason: name);
        await repo.setScheduleSetEnabled(id, true, today: _today);
        final s = (await repo.schedulesOn(_today)).single;
        expect((s.validTo, s.setId), ('2026-12-31', id), reason: name);
      });
    },
  );

  test('xóa hết thời gian biểu rồi thêm lịch: tự tạo thời gian biểu mặc định', () async {
    await _eachRepo((repo, name) async {
      await repo.deleteScheduleSet(defaultScheduleSetId, today: _today);
      expect(await repo.scheduleSets(), isEmpty, reason: name);
      final id = await _add(repo, await _product(repo, 'A'), 480);
      final sets = await repo.scheduleSets();
      expect([for (final s in sets) (s.name, s.enabled)], [(defaultScheduleSetName, true)], reason: name);
      expect((await repo.schedulesOn(_today)).single.setId, sets.single.id, reason: '$name lịch $id');
    });
  });

  test('sửa lịch (đổi giờ, lượng) giữ nguyên thời gian biểu của lịch', () async {
    await _eachRepo((repo, name) async {
      final a = await _product(repo, 'A');
      final other = await repo.createScheduleSet('Bộ khác', today: _today);
      final id = await _add(repo, a, 480, setId: other);
      final change = await repo.updateSchedule(id, timeOfDay: 540, today: _today);
      final s = (await repo.schedulesOn(change.effectiveFrom)).single;
      expect((s.timeOfDay, s.setId), (540, other), reason: name);
    });
  });

  test('nâng lược đồ v6 lên v7: lịch cũ thuộc thời gian biểu mặc định đang bật', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final repo = await createdRepo(o);
    final pid = await repo.addProduct('Canxi', CountUnit.tablet, 1);
    await repo.addSchedule(pid, 480, 1, validFrom: '2026-11-01');
    await repo.addSchedule(pid, 720, 1, validFrom: '2026-11-01', validTo: '2026-11-10');
    for (final sql in [
      'DROP INDEX IF EXISTS schedules_set',
      'ALTER TABLE schedules DROP COLUMN set_id',
      'ALTER TABLE schedules DROP COLUMN suspended',
      'ALTER TABLE schedules DROP COLUMN suspended_to',
      'DROP TABLE schedule_sets',
      ...dropWaterScheduleTables,
      'UPDATE meta SET schema_version = 6',
    ]) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    final sets = await migrated.scheduleSets();
    expect([for (final s in sets) (s.id, s.name, s.enabled)], [(defaultScheduleSetId, defaultScheduleSetName, true)]);
    final all = await migrated.schedulesFrom('2026-11-01');
    expect(all.map((s) => (s.timeOfDay, s.setId, s.suspended)), [
      (480, defaultScheduleSetId, false),
      (720, defaultScheduleSetId, false),
    ]);
    await migrated.close();
  });
}
