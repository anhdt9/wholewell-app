// Kho dùng chung trong nhà (đặc tả kho-dung-chung): người nhà, phạm vi lịch và lần uống, tự trừ kho theo lịch.
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _mom = HouseholdMemberInput(name: 'Mẹ', color: 1);

final _day0 = DateTime(2026, 12, 20);
String _day(int offset) => dayKey(DateTime(_day0.year, _day0.month, _day0.day + offset));
DateTime _at(int offset, int hour, [int minute = 0]) =>
    DateTime(_day0.year, _day0.month, _day0.day + offset, hour, minute);

/// Kho mẫu: một sản phẩm Canxi, một hộp 40 viên; người nhà "Mẹ" uống 08:00 và 20:00 mỗi ngày từ ngày 0.
class _Home {
  _Home._(this.repo, this.clock, this.productId, this.boxId, this.memberId);

  final DriftJournalRepository repo;
  final List<DateTime> clock;
  final int productId;
  final int boxId;
  final int memberId;

  JournalRepository get member => repo.forMember(memberId);

  static Future<_Home> create({DateTime? at, bool enable = true, int fromOffset = 0, double box = 40}) async {
    final clock = [at ?? _at(0, 7)];
    final repo = memoryJournalRepository(now: () => clock.first);
    final pid = await repo.addProduct('Canxi', CountUnit.tablet, 1);
    final boxId = await repo.addBox(pid, box);
    final id = await repo.addHouseholdMember(_mom);
    final m = repo.forMember(id);
    await m.addSchedule(pid, 8 * 60, 1, validFrom: _day(fromOffset));
    await m.addSchedule(pid, 20 * 60, 1, validFrom: _day(fromOffset));
    if (enable) await repo.setHouseholdEnabled(true);
    return _Home._(repo, clock, pid, boxId, id);
  }

  Future<double> remaining() async => (await repo.boxesOf(productId)).singleWhere((b) => b.id == boxId).remaining;

  Future<int> deduct(DateTime now) {
    clock.first = now;
    return repo.deductDueMemberDoses(now, packVersion: testPack);
  }
}

/// Lần uống ghi thêm của [productId], không kèm tên (như lần ghi cũ).
DoseInput _extra(int productId, DateTime at) => DoseInput(
  at: at,
  productId: productId,
  kind: DoseKind.extra,
  servings: 1,
  packVersion: testPack,
  lines: const [],
  deductStock: false,
);

Future<int> _intakeLineCount(DriftJournalRepository repo) async =>
    (await repo.db.customSelect('SELECT COUNT(*) AS n FROM intake_lines').getSingle()).data['n']! as int;

void main() {
  test(
    'xóa hẳn sản phẩm nhiều người dùng (đặc tả product-delete): đếm lần uống, lịch đang chạy của cả nhà; xóa thì mất '
    'lịch của mọi người, lần đã uống của mỗi người ở lại mang tên sản phẩm',
    () async {
      final h = await _Home.create();
      final repo = h.repo;
      final other = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
      expect(await repo.productDeleteSummary(other), (doses: 0, schedules: 0, memberSchedules: 0));

      await repo.addSchedule(h.productId, 9 * 60, 1, validFrom: _day(0));
      // Đã kết thúc, và chưa bắt đầu: không phải lịch đang chạy.
      await repo.addSchedule(h.productId, 10 * 60, 1, validFrom: _day(-5), validTo: _day(0));
      await repo.addSchedule(h.productId, 11 * 60, 1, validFrom: _day(3));
      await repo.addSchedule(other, 9 * 60, 1, validFrom: _day(0));
      await repo.recordDose(_extra(h.productId, _at(0, 7)));
      expect(await h.deduct(_at(0, 9)), 1);
      expect(await repo.productDeleteSummary(h.productId), (doses: 2, schedules: 3, memberSchedules: 2));

      await repo.deleteProduct(h.productId);

      await expectLater(repo.productDeleteSummary(h.productId), throwsStateError);
      expect(await h.member.schedulesFrom(_day(0)), isEmpty);
      expect([for (final s in await repo.schedulesFrom(_day(0))) s.productId], [other]);
      expect([for (final d in await repo.dosesOn(_day(0))) (d.productId, d.name)], [(null, 'Canxi')]);
      expect([for (final d in await h.member.dosesOn(_day(0))) (d.productId, d.name)], [(null, 'Canxi')]);
      expect(await h.deduct(_at(1, 9)), 0, reason: 'không còn lịch để tự trừ');
    },
  );

  group('người nhà', () {
    test('thêm, sửa, đọc lại hồ sơ vắn tắt; mỗi người có một thời gian biểu riêng mang tên họ', () async {
      final repo = memoryJournalRepository(now: () => _at(0, 9));
      const profile = HouseholdMemberProfile(
        ageYears: 62,
        ageEnteredOn: '2026-12-20',
        sex: Sex.female,
        caution: true,
        cautionAnsweredOn: '2026-12-20',
      );
      final id = await repo.addHouseholdMember(const HouseholdMemberInput(name: ' Mẹ ', color: 3, profile: profile));
      final m = (await repo.householdMembers()).single;
      expect((m.id, m.name, m.color, m.limitsChecked), (id, 'Mẹ', 3, true));
      expect((m.profile!.ageYears, m.profile!.sex, m.profile!.caution), (62, Sex.female, true));
      expect(m.profile!.ageAt(DateTime(2027, 12, 21)), 63);

      await repo.updateHouseholdMember(id, const HouseholdMemberInput(name: 'Má', color: 0));
      final edited = (await repo.householdMembers()).single;
      expect((edited.name, edited.color, edited.profile), ('Má', 0, null));
      final sets = await repo.forMember(id).scheduleSets();
      expect([for (final s in sets) (s.id, s.name)], [(edited.setId, 'Má')]);
      // Thời gian biểu của người nhà không hiện trong danh sách của chủ máy, không chặn trùng tên.
      expect([for (final s in await repo.scheduleSets()) s.id], isNot(contains(edited.setId)));
      await repo.createScheduleSet('Má', today: _day(0));
    });

    test('tối đa 5 người; tên trống, quá dài, trùng (không phân biệt hoa thường) bị từ chối', () async {
      final repo = memoryJournalRepository(now: () => _at(0, 9));
      await expectLater(repo.addHouseholdMember(const HouseholdMemberInput(name: '  ', color: 0)), throwsArgumentError);
      await expectLater(
        repo.addHouseholdMember(HouseholdMemberInput(name: 'a' * (maxHouseholdMemberName + 1), color: 0)),
        throwsArgumentError,
      );
      await repo.addHouseholdMember(const HouseholdMemberInput(name: 'Bố', color: 0));
      await expectLater(repo.addHouseholdMember(const HouseholdMemberInput(name: 'BỐ', color: 1)), throwsStateError);
      for (final n in ['Mẹ', 'An', 'Bình', 'Chi']) {
        await repo.addHouseholdMember(HouseholdMemberInput(name: n, color: 0));
      }
      expect(await repo.householdMembers(), hasLength(maxHouseholdMembers));
      await expectLater(repo.addHouseholdMember(const HouseholdMemberInput(name: 'Dũng', color: 0)), throwsStateError);
    });

    test('bật ghi lúc bật; tắt rồi bật lại thì lúc bật là lúc bật lại', () async {
      final clock = [_at(0, 9, 30)];
      final repo = memoryJournalRepository(now: () => clock.first);
      expect((await repo.householdSettings()).enabled, isFalse);
      await repo.setHouseholdEnabled(true);
      expect(((await repo.householdSettings()).enabled, (await repo.householdSettings()).since), (true, _at(0, 9, 30)));
      clock.first = _at(2, 9);
      await repo.setHouseholdEnabled(true);
      expect((await repo.householdSettings()).since, _at(0, 9, 30));
      await repo.setHouseholdEnabled(false);
      clock.first = _at(5, 12);
      await repo.setHouseholdEnabled(true);
      expect((await repo.householdSettings()).since, _at(5, 12));
    });
  });

  group('phạm vi', () {
    test('lịch, lần uống của người nhà không lẫn vào của chủ máy, không có dòng chất', () async {
      final h = await _Home.create();
      final owner = h.repo;
      await owner.addSchedule(h.productId, 9 * 60, 1, validFrom: _day(0));
      expect([for (final s in await owner.schedulesOn(_day(0))) s.timeOfDay], [540]);
      expect([for (final s in await h.member.schedulesOn(_day(0))) s.timeOfDay], [480, 1200]);

      await h.deduct(_at(0, 20, 5));
      expect(await owner.dosesBetween(_day(0), _day(0)), isEmpty);
      expect(await owner.occurrencesOn(_day(0)), isEmpty);
      final doses = await h.member.dosesBetween(_day(0), _day(0));
      expect([for (final d in doses) d.kind], [DoseKind.scheduled, DoseKind.scheduled]);
      expect(await h.member.occurrencesOn(_day(0)), hasLength(2));
      expect(await _intakeLineCount(owner), 0);
      expect(await owner.entryDayCount(fromDay: _day(0), toDay: _day(0)), 0);
    });
  });

  group('tự trừ kho', () {
    test('tới giờ thì trừ: 20:05 trừ hai lần 08:00 và 20:00, còn 38; chạy lại không trừ thêm', () async {
      final h = await _Home.create();
      expect(await h.deduct(_at(0, 7, 59)), 0);
      expect(await h.deduct(_at(0, 8)), 1);
      expect(await h.remaining(), 39);
      expect(await h.deduct(_at(0, 20, 5)), 1);
      expect(await h.remaining(), 38);
      expect(await h.deduct(_at(0, 23)), 0);
      expect(await h.remaining(), 38);
    });

    test('ba ngày không mở app: trừ bù đủ 6 lần', () async {
      final h = await _Home.create();
      expect(await h.deduct(_at(2, 21)), 6);
      expect(await h.remaining(), 34);
    });

    test('không trừ trước lúc bật, không trừ khi đang tắt', () async {
      final h = await _Home.create(at: _at(0, 7), enable: false, fromOffset: -5);
      expect(await h.deduct(_at(0, 21)), 0);
      expect(await h.remaining(), 40);
      await h.repo.setHouseholdEnabled(true);
      expect(await h.deduct(_at(0, 21, 30)), 0, reason: '08:00 và 20:00 tới giờ trước lúc bật');
      expect(await h.deduct(_at(1, 21)), 2);
      await h.repo.setHouseholdEnabled(false);
      expect(await h.deduct(_at(2, 21)), 0);
      expect(await h.remaining(), 38);
    });

    test('tắt từ hôm trước, bật lại 12:00: không trừ lần 08:00; 20:00 trừ; chạy lại không trừ thêm', () async {
      final h = await _Home.create(at: _at(-1, 6));
      await h.repo.setHouseholdEnabled(false);
      h.clock.first = _at(0, 12);
      await h.repo.setHouseholdEnabled(true);
      expect(await h.deduct(_at(0, 12)), 0);
      expect(await h.remaining(), 40);
      expect(await h.deduct(_at(0, 20)), 1);
      expect(await h.deduct(_at(0, 20, 30)), 0);
      expect(await h.remaining(), 39);
    });

    test('tắt 07:00, bật lại 12:00 cùng ngày: bỏ qua lần 08:00', () async {
      final h = await _Home.create(at: _at(0, 6));
      expect(await h.deduct(_at(0, 7)), 0);
      await h.repo.setHouseholdEnabled(false);
      h.clock.first = _at(0, 12);
      await h.repo.setHouseholdEnabled(true);
      expect(await h.deduct(_at(0, 12)), 0);
      expect(await h.remaining(), 40);
    });

    test('thêm người nhà lúc 12:00: không trừ lần 08:00 hôm đó', () async {
      final h = await _Home.create(at: _at(0, 12));
      expect(await h.deduct(_at(0, 12)), 0);
      expect(await h.deduct(_at(0, 20)), 1);
    });

    test('lần đã đánh dấu không uống thì không trừ', () async {
      final h = await _Home.create();
      final sched = (await h.member.schedulesOn(_day(0))).first;
      await h.member.skipOccurrence(OccurrenceRef(sched.id, _day(0)));
      expect(await h.deduct(_at(0, 21)), 1);
      expect(await h.remaining(), 39);
    });
  });

  group('sửa lịch sử ngày cũ', () {
    test('bỏ tích trả viên về đúng hộp, lần đó thành không uống; tích lại thì trừ lại', () async {
      final h = await _Home.create();
      await h.deduct(_at(1, 21));
      expect(await h.remaining(), 36);
      final sched = (await h.member.schedulesOn(_day(0))).first;
      final ref = OccurrenceRef(sched.id, _day(0));

      await h.member.clearOccurrence(ref);
      await h.member.skipOccurrence(ref);
      expect(await h.remaining(), 37);
      final occ = (await h.member.occurrencesOn(_day(0))).firstWhere((o) => o.scheduleId == sched.id);
      expect(occ.status, OccurrenceStatus.skipped);
      // Tự trừ không đè lần đã đánh dấu.
      expect(await h.deduct(_at(1, 22)), 0);

      await h.member.clearOccurrence(ref);
      final r = await h.member.recordDose(
        DoseInput(
          at: _at(0, 8),
          productId: h.productId,
          kind: DoseKind.scheduled,
          servings: 1,
          packVersion: testPack,
          lines: const [],
          occurrence: ref,
        ),
      );
      expect(r, isA<DoseRecorded>());
      expect(await h.remaining(), 36);
      expect(await h.repo.dosesBetween(_day(0), _day(1)), isEmpty);
    });
  });

  test('dự báo kho tính cả lịch người nhà khi bật', () async {
    final h = await _Home.create();
    await h.repo.addSchedule(h.productId, 9 * 60, 1, validFrom: _day(0));
    final on = (await h.repo.listProducts()).single.estimatedDaysLeft!;
    await h.repo.setHouseholdEnabled(false);
    final off = (await h.repo.listProducts()).single.estimatedDaysLeft!;
    expect((on, off), (12, 39));
  });

  group('dự báo hôm nay bỏ lần trước mốc bắt đầu tự trừ (cùng điều kiện với tự trừ)', () {
    Future<StockForecastKind?> kind(_Home h) async => (await h.repo.listProducts()).single.forecast?.kind;

    test('còn 1 viên, bật lại 12:00: đủ cho 20:00, không báo thiếu hôm nay; 20:00 trừ viên cuối', () async {
      final h = await _Home.create(at: _at(-1, 6), box: 1);
      await h.repo.setHouseholdEnabled(false);
      h.clock.first = _at(0, 12);
      await h.repo.setHouseholdEnabled(true);
      expect(await kind(h), StockForecastKind.until);
      expect(await h.deduct(_at(0, 20)), 1);
      expect(await h.remaining(), 0);
    });

    test('còn 1 viên, thêm người nhà 12:00: đủ cho 20:00', () async {
      final h = await _Home.create(at: _at(0, 12), box: 1);
      expect(await kind(h), StockForecastKind.until);
      expect(await h.deduct(_at(0, 20)), 1);
      expect(await h.remaining(), 0);
    });

    test('bật từ sáng sớm: lần 08:00 chưa trừ vẫn tính vào hôm nay', () async {
      final h = await _Home.create(at: _at(0, 6), box: 1);
      h.clock.first = _at(0, 12);
      expect(await kind(h), StockForecastKind.shortToday);
    });
  });

  test('xóa người nhà: xóa lịch và lịch sử, kho giữ nguyên', () async {
    final h = await _Home.create();
    await h.deduct(_at(0, 21));
    expect(await h.remaining(), 38);
    await h.repo.deleteHouseholdMember(h.memberId);
    expect(await h.repo.householdMembers(), isEmpty);
    expect(await h.member.schedulesOn(_day(0)), isEmpty);
    expect(await h.member.dosesBetween(_day(0), _day(0)), isEmpty);
    expect(await h.remaining(), 38);
  });

  test('nâng lược đồ v16 lên v17: dữ liệu cũ giữ nguyên, chưa bật, chưa có người nhà', () async {
    final o = testOpener(tempDir(), FakeSecureKeyStore(), now: () => _at(0, 9));
    final repo = await createdRepo(o);
    final pid = await repo.addProduct('Canxi', CountUnit.tablet, 1);
    await repo.addSchedule(pid, 480, 1, validFrom: _day(0));
    await repo.recordDose(
      DoseInput(
        at: _at(0, 8),
        productId: pid,
        kind: DoseKind.extra,
        servings: 1,
        packVersion: testPack,
        lines: [line('calcium', 500, source: IntakeSource.supplement)],
      ),
    );
    for (final sql in [...dropHouseholdSchema, 'UPDATE meta SET schema_version = 16']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    expect((await migrated.householdSettings()).enabled, isFalse);
    expect(await migrated.householdMembers(), isEmpty);
    expect(await migrated.schedulesOn(_day(0)), hasLength(1));
    expect(await migrated.dosesBetween(_day(0), _day(0)), hasLength(1));
    expect(await _intakeLineCount(migrated), 1);
    await migrated.close();
  });
}
