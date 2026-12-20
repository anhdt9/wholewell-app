/// Kho dùng chung trong nhà (đặc tả kho-dung-chung): bật, tắt; người nhà; tự trừ kho theo lịch của người nhà; sửa
/// lịch sử uống của người nhà. Lịch của từng người nhà đọc, ghi qua `CachedScheduleRepository(memberId:)`.
library;

export '../../domain/household.dart' show MemberDose;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/household.dart' show MemberDose;
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Một người nhà, lịch của họ còn hiệu lực từ hôm nay và các lần đã đánh dấu hôm nay.
class HouseholdMemberData {
  const HouseholdMemberData({required this.member, required this.upcoming, required this.todayOccurrences});

  final HouseholdMember member;

  /// Lịch chưa kết thúc tính tới hôm nay (gồm lịch bắt đầu sau hôm nay).
  final List<Schedule> upcoming;
  final List<Occurrence> todayOccurrences;
}

class HouseholdData {
  const HouseholdData({required this.settings, required this.members});

  final HouseholdSettings settings;
  final List<HouseholdMemberData> members;

  bool get enabled => settings.enabled;

  HouseholdMemberData? memberData(int id) {
    for (final m in members) {
      if (m.member.id == id) return m;
    }
    return null;
  }

  static const empty = HouseholdData(settings: HouseholdSettings.off, members: []);
}

Future<HouseholdData> loadHousehold(JournalRepository journal, String today) async {
  final (settings, members) = await (journal.householdSettings(), journal.householdMembers()).wait;
  final data = <HouseholdMemberData>[];
  for (final m in members) {
    final scope = journal.forMember(m.id);
    final (upcoming, occurrences) = await (scope.schedulesFrom(today), scope.occurrencesOn(today)).wait;
    data.add(HouseholdMemberData(member: m, upcoming: upcoming, todayOccurrences: occurrences));
  }
  return HouseholdData(settings: settings, members: data);
}

/// Lịch sử uống một ngày của một người nhà: lịch có hiệu lực, lần đã đánh dấu, lần uống (kèm số đã trừ kho).
typedef MemberDay = ({List<Schedule> schedules, List<Occurrence> occurrences, List<DoseEntry> doses});

const MemberDay emptyMemberDay = (schedules: [], occurrences: [], doses: []);

Future<MemberDay> loadMemberDay(JournalRepository journal, (int, String) key) async {
  final (memberId, day) = key;
  final scope = journal.forMember(memberId);
  final (schedules, occurrences, doses) = await (
    scope.schedulesOn(day),
    scope.occurrencesOn(day),
    scope.dosesOn(day),
  ).wait;
  return (schedules: schedules, occurrences: occurrences, doses: doses);
}

abstract interface class HouseholdRepository {
  static const reads = {
    JournalTables.settings,
    JournalTables.householdMembers,
    JournalTables.scheduleSets,
    JournalTables.schedules,
    JournalTables.doseOccurrences,
  };

  /// Nghe cài đặt, người nhà và lịch của họ tính từ [today].
  CacheHandle<HouseholdData> watch(String today, VoidCallback onChange);

  /// Nghe lịch sử uống ngày [day] của người nhà [memberId].
  CacheHandle<MemberDay> watchMemberDay(int memberId, String day, VoidCallback onChange);

  Future<Result<void>> setEnabled(bool enabled);

  /// Thêm người nhà; trả mã. Trùng tên hay đã đủ [maxHouseholdMembers] người thì trả lỗi (màn kiểm trước).
  Future<Result<int>> addMember(HouseholdMemberInput input);

  Future<Result<void>> updateMember(int id, HouseholdMemberInput input);

  /// Xóa hẳn người nhà, lịch và lịch sử uống của họ; kho giữ nguyên.
  Future<Result<void>> deleteMember(int id);

  /// Trừ kho các lần theo lịch của người nhà đã tới giờ mà chưa đánh dấu. Trả số lần đã ghi.
  Future<Result<int>> deductDue(DateTime now);

  /// Đánh dấu các lần [doses] của người nhà [memberId] là đã uống (trừ kho) hay không uống (trả kho về đúng hộp), trong
  /// một giao dịch. Trả lượng thực đã trừ (khi [taken]) hay đã trả vào kho (theo đơn vị đếm): kho thiếu, hộp đã xóa thì
  /// ít hơn lượng theo lịch.
  Future<Result<double>> setTaken(int memberId, List<MemberDose> doses, {required bool taken});

  Future<void> dispose();
}

class CachedHouseholdRepository implements HouseholdRepository {
  CachedHouseholdRepository(JournalDbService db, {required String packVersion})
    : _db = db,
      _packVersion = packVersion,
      _cache = TableCache(db: db, reads: HouseholdRepository.reads, load: loadHousehold, empty: HouseholdData.empty),
      _dayCache = TableCache(
        db: db,
        reads: const {
          JournalTables.schedules,
          JournalTables.doseOccurrences,
          JournalTables.doseEntries,
          JournalTables.doseBoxDeductions,
        },
        load: loadMemberDay,
        empty: emptyMemberDay,
      );

  final JournalDbService _db;
  final String _packVersion;
  final TableCache<String, HouseholdData> _cache;
  final TableCache<(int, String), MemberDay> _dayCache;

  @override
  CacheHandle<HouseholdData> watch(String today, VoidCallback onChange) => _cache.listen(today, onChange);

  @override
  CacheHandle<MemberDay> watchMemberDay(int memberId, String day, VoidCallback onChange) =>
      _dayCache.listen((memberId, day), onChange);

  @override
  Future<Result<void>> setEnabled(bool enabled) => writeJournal(_db, (j) => j.setHouseholdEnabled(enabled));

  @override
  Future<Result<int>> addMember(HouseholdMemberInput input) => writeJournal(_db, (j) => j.addHouseholdMember(input));

  @override
  Future<Result<void>> updateMember(int id, HouseholdMemberInput input) =>
      writeJournal(_db, (j) => j.updateHouseholdMember(id, input));

  @override
  Future<Result<void>> deleteMember(int id) => writeJournal(_db, (j) => j.deleteHouseholdMember(id));

  @override
  Future<Result<int>> deductDue(DateTime now) =>
      writeJournal(_db, (j) => j.deductDueMemberDoses(now, packVersion: _packVersion));

  @override
  Future<Result<double>> setTaken(int memberId, List<MemberDose> doses, {required bool taken}) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      final m = j.forMember(memberId);
      var returned = 0.0;
      var deducted = 0.0;
      for (final d in doses) {
        final ref = OccurrenceRef(d.schedule.id, d.day);
        // Bỏ dấu cũ (lần đã uống thì trả kho về đúng hộp còn trong kho), rồi đánh dấu mới.
        final old = (await m.occurrencesOn(d.day)).where((o) => o.scheduleId == d.schedule.id).firstOrNull;
        if (old?.doseEntryId case final id?) returned += await _deductedBy(m, d.day, id);
        await m.clearOccurrence(ref);
        if (taken) {
          final day = DateTime.parse(d.day);
          final r = await m.recordDose(
            DoseInput(
              at: d.schedule.anytime ? day : DateTime(day.year, day.month, day.day, 0, d.schedule.timeOfDay),
              productId: d.schedule.productId,
              kind: DoseKind.scheduled,
              servings: d.schedule.servings,
              packVersion: _packVersion,
              lines: const [],
              occurrence: ref,
              expiredBoxes: ExpiredBoxChoice.skip,
            ),
          );
          if (r case DoseRecorded(:final id)) deducted += await _deductedBy(m, d.day, id);
        } else {
          await m.skipOccurrence(ref);
        }
      }
      return taken ? deducted : returned;
    }),
  );

  /// Lượng lần uống [doseId] ngày [day] đang trừ ở các hộp còn trong kho.
  static Future<double> _deductedBy(JournalRepository m, String day, int doseId) async {
    final dose = (await m.dosesOn(day)).where((x) => x.id == doseId).firstOrNull;
    return dose?.deductions.fold<double>(0, (sum, x) => sum + x.amount) ?? 0;
  }

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _dayCache.dispose();
  }
}
