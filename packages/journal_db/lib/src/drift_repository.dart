/// Nhật ký trên CSDL mã hóa (bản duy nhất của `JournalRepository`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:health_engine/health_engine.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'intake.dart';
import 'journal_change.dart';
import 'journal_database.dart';
import 'models.dart';
import 'repository.dart';
import 'schema.dart';
import 'stock_forecast.dart';
import 'stock_plan.dart';

/// Mẫu `LIKE` khớp chuỗi con cho giá trị đã qua `normalizeSearchAscii` (thoát ký tự đại diện phòng khi hàm đổi).
String _likeContainsPattern(String ascii) {
  final escaped = ascii.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
  return '%$escaped%';
}

/// SQLITE_FULL.
const _sqliteFull = 13;

/// Lỗi từ isolate nền được bọc lại; nhận ra qua mã lỗi trong chuỗi mô tả.
bool _isFull(Object e) => e is SqliteException
    ? e.resultCode == _sqliteFull
    : RegExp('SqliteException\\($_sqliteFull\\)').hasMatch(e.toString());

/// Loại lỗi và mã lỗi, không có câu SQL hay giá trị.
String _kind(Object e) {
  if (e is SqliteException) return 'SqliteException(${e.extendedResultCode})';
  final m = RegExp(r'SqliteException\((\d+)\)').firstMatch(e.toString());
  return m == null ? e.runtimeType.toString() : 'SqliteException(${m.group(1)})';
}

String _doseKindDb(DoseKind k) => switch (k) {
  DoseKind.scheduled => 'scheduled',
  DoseKind.extra => 'extra',
  DoseKind.oneOff => 'one_off',
};

DoseKind _doseKind(String s) => switch (s) {
  'scheduled' => DoseKind.scheduled,
  'extra' => DoseKind.extra,
  _ => DoseKind.oneOff,
};

String _stepDb(OnboardingStep s) => switch (s) {
  OnboardingStep.bodyProfile => 'body_profile',
  OnboardingStep.calorieDisplay => 'calorie_display',
  OnboardingStep.done => 'done',
};

OnboardingStep _step(String s) => switch (s) {
  'calorie_display' => OnboardingStep.calorieDisplay,
  'done' => OnboardingStep.done,
  _ => OnboardingStep.bodyProfile,
};

double _d(Object? v) => (v! as num).toDouble();
double? _dn(Object? v) => v == null ? null : (v as num).toDouble();

Map<String, double> _decode(Object? json) => {
  for (final e in (jsonDecode(json! as String) as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble(),
};

/// Trạng thái ghi dùng chung giữa repository chủ máy và các phạm vi người nhà ([DriftJournalRepository.forMember]):
/// một luồng sự kiện, một số thứ tự, một hàng chờ ghi, một giao dịch.
class _WriteCore {
  final changes = StreamController<JournalChange>.broadcast();
  int seq = 0;
  Future<void>? pendingWrite;
}

class DriftJournalRepository implements JournalRepository {
  final JournalDatabase db;
  final DateTime Function() _now;
  final _WriteCore _core;

  @override
  final int? memberId;

  DriftJournalRepository(this.db, {DateTime Function()? now})
    : _now = now ?? (() => clock.now()),
      _core = _WriteCore(),
      memberId = null;

  DriftJournalRepository._member(this.db, this._now, this._core, int this.memberId);

  @override
  JournalRepository forMember(int memberId) => DriftJournalRepository._member(db, _now, _core, memberId);

  /// Điều kiện chọn thời gian biểu của phạm vi này (cột `member_id` của `schedule_sets`).
  String get _setScope => memberId == null ? 'member_id IS NULL' : 'member_id = $memberId';

  /// Mã các thời gian biểu của phạm vi này, để lọc `schedules.set_id`.
  String get _setIds => '(SELECT id FROM schedule_sets WHERE $_setScope)';

  static const _ownerSetIds = '(SELECT id FROM schedule_sets WHERE member_id IS NULL)';

  /// Điều kiện chọn lần uống của phạm vi này (cột `member_id` của `dose_entries`, [alias] là tên bảng trong câu).
  String _doseScope([String alias = '']) {
    final col = alias.isEmpty ? 'member_id' : '$alias.member_id';
    return memberId == null ? '$col IS NULL' : '$col = $memberId';
  }

  // ── Kho dùng chung trong nhà (đặc tả kho-dung-chung) ──

  @override
  Future<HouseholdSettings> householdSettings() => _guard(() async {
    final r = (await _select('SELECT household_enabled, household_since FROM settings WHERE id = 1')).first;
    final since = r['household_since'] as String?;
    return HouseholdSettings(enabled: r['household_enabled'] == 1, since: since == null ? null : DateTime.parse(since));
  });

  /// Bật thì ghi thời điểm bật, giờ địa phương (tự trừ kho chỉ các lần tới giờ từ lúc này, không trừ bù quãng đã tắt);
  /// tắt giữ người nhà và lịch.
  @override
  Future<void> setHouseholdEnabled(bool enabled) => _guard(
    writes: JournalWrites.householdSettings,
    () => _update(
      'UPDATE settings SET household_since = CASE WHEN ? = 1 AND household_enabled = 0 THEN ? ELSE household_since END, '
      'household_enabled = ? WHERE id = 1',
      [enabled, _now().toIso8601String(), enabled],
    ),
  );

  @override
  Future<List<HouseholdMember>> householdMembers() => _guard(
    () async => [
      for (final r in await _select(
        'SELECT m.*, (SELECT s.id FROM schedule_sets s WHERE s.member_id = m.id ORDER BY s.id LIMIT 1) AS set_id '
        'FROM household_members m ORDER BY m.id',
      ))
        HouseholdMember(
          id: r['id']! as int,
          name: r['name']! as String,
          color: r['color']! as int,
          setId: r['set_id']! as int,
          consentedAt: DateTime.fromMillisecondsSinceEpoch(r['consented_at']! as int),
          profile: r['limits_checked'] == 1
              ? HouseholdMemberProfile(
                  ageYears: r['age_years']! as int,
                  ageEnteredOn: r['age_entered_on']! as String,
                  sex: r['sex'] == 'female' ? Sex.female : Sex.male,
                  caution: r['caution'] == 1,
                  cautionAnsweredOn: r['caution_answered_on']! as String,
                )
              : null,
          createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        ),
    ],
  );

  /// Tên đã cắt khoảng trắng, đúng độ dài, không trùng (không phân biệt hoa thường) với người nhà khác.
  Future<String> _checkedMemberName(HouseholdMemberInput input, {int? exceptId}) async {
    final name = input.name.trim();
    if (name.isEmpty || name.runes.length > maxHouseholdMemberName) {
      throw ArgumentError.value(input.name, 'name', 'Tên từ 1 đến $maxHouseholdMemberName ký tự');
    }
    if (input.color < 0 || input.color >= householdMemberColors) throw ArgumentError.value(input.color, 'color');
    final age = input.profile?.ageYears;
    if (age != null && (age < householdMinLimitsAge || age > 120)) throw ArgumentError.value(age, 'ageYears');
    for (final r in await _select('SELECT id, name FROM household_members')) {
      if (r['id'] != exceptId && (r['name']! as String).toLowerCase() == name.toLowerCase()) {
        throw StateError('Tên "$name" đã có');
      }
    }
    return name;
  }

  static List<Object?> _memberProfileArgs(HouseholdMemberProfile? p) => [
    if (p != null) 1 else 0,
    p?.ageYears,
    p?.ageEnteredOn,
    p == null ? null : (p.sex == Sex.female ? 'female' : 'male'),
    p == null ? null : (p.caution ? 1 : 0),
    p?.cautionAnsweredOn,
  ];

  /// Thêm người nhà cùng thời gian biểu riêng (trống, đang bật). Tối đa [maxHouseholdMembers] người.
  @override
  Future<int> addHouseholdMember(HouseholdMemberInput input) => _guard(
    writes: JournalWrites.householdMember,
    () => db.transaction(() async {
      final count = (await _select('SELECT COUNT(*) AS n FROM household_members')).first['n']! as int;
      if (count >= maxHouseholdMembers) throw StateError('Tối đa $maxHouseholdMembers người nhà');
      final name = await _checkedMemberName(input);
      final ms = _nowMs;
      final id = await _insert(
        'INSERT INTO household_members (name, color, consented_at, limits_checked, age_years, age_entered_on, sex, '
        'caution, caution_answered_on, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [name, input.color, ms, ..._memberProfileArgs(input.profile), ms, ms],
      );
      await _insert('INSERT INTO schedule_sets (name, enabled, created_at, member_id) VALUES (?, 1, ?, ?)', [
        name,
        dayKey(_now()),
        id,
      ]);
      return id;
    }),
  );

  @override
  Future<void> updateHouseholdMember(int id, HouseholdMemberInput input) => _guard(
    writes: JournalWrites.householdMember,
    () => db.transaction(() async {
      final name = await _checkedMemberName(input, exceptId: id);
      final n = await _update(
        'UPDATE household_members SET name = ?, color = ?, limits_checked = ?, age_years = ?, age_entered_on = ?, '
        'sex = ?, caution = ?, caution_answered_on = ?, updated_at = ? WHERE id = ?',
        [name, input.color, ..._memberProfileArgs(input.profile), _nowMs, id],
      );
      if (n == 0) throw StateError('Không còn người nhà này');
      await _update('UPDATE schedule_sets SET name = ? WHERE member_id = ?', [name, id]);
    }),
  );

  /// Xóa hẳn người nhà, lịch và lịch sử uống của họ. Kho không đổi: viên đã trừ coi như đã dùng.
  @override
  Future<void> deleteHouseholdMember(int id) => _guard(
    writes: JournalWrites.deleteHouseholdMember,
    () => db.transaction(() async {
      const memberSchedules =
          'SELECT id FROM schedules WHERE set_id IN (SELECT id FROM schedule_sets WHERE member_id = ?)';
      // Dòng trừ kho, trạng thái lần theo lịch đi theo lần uống (khóa ngoại); kho không trả lại.
      await _update('DELETE FROM dose_entries WHERE member_id = ?', [id]);
      await _update('DELETE FROM dose_occurrences WHERE schedule_id IN ($memberSchedules)', [id]);
      await _update('DELETE FROM schedules WHERE set_id IN (SELECT id FROM schedule_sets WHERE member_id = ?)', [id]);
      await _update('DELETE FROM schedule_sets WHERE member_id = ?', [id]);
      await _update('DELETE FROM household_members WHERE id = ?', [id]);
    }),
  );

  /// Số ngày tối đa trừ bù một lần (máy để lâu không mở app).
  static const _maxDeductDays = 366;

  /// Trừ kho các lần theo lịch của người nhà đã tới giờ mà chưa đánh dấu, từ lúc bật tính năng (và lúc thêm người, ngày
  /// lịch bắt đầu) tới [now]: lần tới giờ trước mốc này không trừ. Lịch không giờ cố định tính từ đầu ngày, và tính cả
  /// ngày của mốc. Lần đã đánh dấu (đã uống, không uống) giữ nguyên. Trả số lần đã ghi; không có gì thì không ghi, không
  /// phát sự kiện.
  @override
  Future<int> deductDueMemberDoses(DateTime now, {required String packVersion}) async {
    final settings = await householdSettings();
    final since = settings.since;
    if (!settings.enabled || since == null) return 0;
    final members = await householdMembers();
    if (members.isEmpty) return 0;
    final due = await _guard(() => _dueMemberDoses(members, since, now));
    if (due.isEmpty) return 0;
    return _guard(
      writes: JournalWrites.deductDueMemberDoses,
      () => db.transaction(() async {
        var n = 0;
        for (final d in due) {
          final scope = DriftJournalRepository._member(db, _now, _core, d.memberId);
          // Đọc lại trong giao dịch: lần này có thể vừa được đánh dấu.
          final marked = await _select('SELECT 1 FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
            d.schedule.id,
            d.day,
          ]);
          if (marked.isNotEmpty) continue;
          await scope._recordDoseTx(
            DoseInput(
              at: d.at,
              productId: d.schedule.productId,
              kind: DoseKind.scheduled,
              servings: d.schedule.servings,
              packVersion: packVersion,
              lines: const [],
              occurrence: OccurrenceRef(d.schedule.id, d.day),
              expiredBoxes: ExpiredBoxChoice.skip,
            ),
          );
          n++;
        }
        return n;
      }),
    );
  }

  /// Mốc bắt đầu tự trừ kho của người nhà [m]: lúc bật tính năng [since] hay lúc thêm người, lấy lúc sau.
  static DateTime _memberStartAt(DateTime since, HouseholdMember m) => since.isAfter(m.createdAt) ? since : m.createdAt;

  /// Lần của lịch [s] tới giờ lúc [at] nằm trước mốc [startAt] nên không tự trừ (lịch không giờ cố định tính cả ngày
  /// của mốc). Dùng chung cho tự trừ và dự báo kho.
  static bool _beforeMemberStart(Schedule s, DateTime at, DateTime startAt) => !s.anytime && at.isBefore(startAt);

  Future<List<({int memberId, Schedule schedule, String day, DateTime at})>> _dueMemberDoses(
    List<HouseholdMember> members,
    DateTime since,
    DateTime now,
  ) async {
    final today = dayKey(now);
    final earliest = dayKey(DateTime(now.year, now.month, now.day - _maxDeductDays + 1));
    final out = <({int memberId, Schedule schedule, String day, DateTime at})>[];
    for (final m in members) {
      final startAt = _memberStartAt(since, m);
      var from = dayKey(startAt);
      if (from.compareTo(earliest) < 0) from = earliest;
      if (from.compareTo(today) > 0) continue;
      final scope = DriftJournalRepository._member(db, _now, _core, m.id);
      final scheds = await scope._schedulesWhere('valid_to IS NULL OR valid_to > ?', [from]);
      if (scheds.isEmpty) continue;
      final marked = {
        for (final r in await _select(
          'SELECT schedule_id, day FROM dose_occurrences WHERE day >= ? AND day <= ? '
          'AND schedule_id IN (SELECT id FROM schedules WHERE set_id IN (SELECT id FROM schedule_sets WHERE member_id = ?))',
          [from, today, m.id],
        ))
          '${r['schedule_id']}|${r['day']}',
      };
      final start = DateTime.parse(from);
      for (var d = start; dayKey(d).compareTo(today) <= 0; d = DateTime(d.year, d.month, d.day + 1)) {
        final day = dayKey(d);
        for (final s in scheds) {
          if (!s.runsOn(day) || marked.contains('${s.id}|$day')) continue;
          final at = s.anytime ? d : DateTime(d.year, d.month, d.day, 0, s.timeOfDay);
          if (at.isAfter(now) || _beforeMemberStart(s, at, startAt)) continue;
          out.add((memberId: m.id, schedule: s, day: day, at: at));
        }
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  @override
  Stream<JournalChange> get changes => _core.changes.stream;

  @override
  int get lastChangeSeq => _core.seq;

  /// Khóa vùng (zone) đánh dấu đang ở trong [transaction] của repository này, và danh sách bảng chờ phát.
  static final _txKey = Object();
  static final _txPendingKey = Object();

  bool get _inTransaction => identical(Zone.current[_txKey], _core);

  void _changed(Set<String> tables) {
    final pending = Zone.current[_txPendingKey];
    if (_inTransaction && pending is List<Set<String>>) {
      pending.add(tables);
      return;
    }
    _core.seq++;
    if (!_core.changes.isClosed) _core.changes.add(JournalChange(_core.seq, tables));
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) {
    if (_inTransaction) return action();
    return _serializeWrite(() async {
      final pending = <Set<String>>[];
      final T result;
      try {
        result = await runZoned(() => db.transaction(action), zoneValues: {_txKey: _core, _txPendingKey: pending});
      } on Error {
        rethrow;
      } on StorageFullException {
        rethrow;
      } on JournalStorageException {
        rethrow;
      } on Object catch (e) {
        if (_isFull(e)) throw const StorageFullException();
        throw JournalStorageException(_kind(e));
      }
      if (pending.isNotEmpty) _changed({for (final t in pending) ...t});
      return result;
    });
  }

  Future<T> _serializeWrite<T>(Future<T> Function() action) async {
    // Trong giao dịch: giao dịch đã giữ lượt ghi.
    if (_inTransaction) return action();
    while (_core.pendingWrite != null) {
      await _core.pendingWrite;
    }
    final completer = Completer<void>();
    _core.pendingWrite = completer.future;
    try {
      return await action();
    } finally {
      if (identical(_core.pendingWrite, completer.future)) {
        _core.pendingWrite = null;
      }
      if (!completer.isCompleted) completer.complete();
    }
  }

  /// Lỗi lưu trữ không được mang câu SQL hay giá trị ra ngoài (báo cáo crash).
  ///
  /// Hàm ghi truyền [writes] (tập bảng có thể đổi, `JournalWrites`): ghi tuần tự, và chỉ phát `changes` khi thân
  /// hàm xong (giao dịch đã xong); ghi lỗi thì không phát.
  Future<T> _guard<T>(Future<T> Function() body, {Set<String>? writes}) async {
    Future<T> run() async {
      try {
        final r = await body();
        if (writes != null) _changed(writes);
        return r;
      } on Error {
        rethrow;
      } on StorageFullException {
        rethrow;
      } on Object catch (e) {
        if (_isFull(e)) throw const StorageFullException();
        throw JournalStorageException(_kind(e));
      }
    }

    return writes != null ? _serializeWrite(run) : run();
  }

  static List<Variable<Object>> _vars(List<Object?> args) => [
    for (final a in args)
      switch (a) {
        null => const Variable<String>(null),
        bool() => Variable<int>(a ? 1 : 0),
        int() => Variable<int>(a),
        double() => Variable<double>(a),
        String() => Variable<String>(a),
        _ => throw ArgumentError.value(a),
      },
  ];

  Future<int> _insert(String sql, List<Object?> args) => db.customInsert(sql, variables: _vars(args));

  Future<int> _update(String sql, List<Object?> args) => db.customUpdate(sql, variables: _vars(args));

  Future<List<Map<String, Object?>>> _select(String sql, [List<Object?> args = const []]) async => [
    for (final r in await db.customSelect(sql, variables: _vars(args)).get()) r.data,
  ];

  (int, int, String) _when(DateTime t) {
    final l = t.toLocal();
    return (t.toUtc().millisecondsSinceEpoch, l.timeZoneOffset.inMinutes, dayKey(l));
  }

  static DateTime _at(Object? ms) => DateTime.fromMillisecondsSinceEpoch(ms! as int, isUtc: true).toLocal();

  static StockBox _stockBox(Map<String, Object?> r) => StockBox(
    r['id']! as int,
    r['product_id']! as int,
    _d(r['remaining']),
    r['expiry_month'] as String?,
    addedAt: _at(r['added_at']),
    finishedAt: r['finished_at'] == null ? null : _at(r['finished_at']),
  );

  int get _nowMs => _now().toUtc().millisecondsSinceEpoch;

  Future<int> _insertRow(String table, Map<String, Object?> row) => _insert(
    'INSERT INTO $table (${row.keys.join(', ')}) VALUES (${List.filled(row.length, '?').join(', ')})',
    row.values.toList(),
  );

  // ---------------------------------------------------------------- xóa ngay, Hoàn tác

  /// Bảng của mục và cột trỏ tới nó trong `intake_lines`.
  static (String, String?) _entryTable(JournalEntryKind kind) => switch (kind) {
    JournalEntryKind.food => (JournalTables.foodEntries, 'food_entry_id'),
    JournalEntryKind.dose => (JournalTables.doseEntries, 'dose_entry_id'),
    JournalEntryKind.water => (JournalTables.waterEntries, null),
    JournalEntryKind.workout => (JournalTables.workoutEntries, null),
  };

  @override
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id) => _guard(
    writes: JournalWrites.entry(kind),
    () => db.transaction(() async {
      final (table, lineColumn) = _entryTable(kind);
      final rows = await _select('SELECT * FROM $table WHERE id = ?', [id]);
      if (rows.isEmpty) return null;
      final isDose = kind == JournalEntryKind.dose;
      final deleted = _DriftDeletedEntry(
        owner: this,
        kind: kind,
        id: id,
        row: rows.single,
        lines: lineColumn == null
            ? const []
            : await _select('SELECT * FROM intake_lines WHERE $lineColumn = ? ORDER BY id', [id]),
        deductions: isDose
            ? await _select('SELECT * FROM dose_box_deductions WHERE dose_entry_id = ?', [id])
            : const [],
        occurrences: switch (kind) {
          JournalEntryKind.dose => await _select('SELECT * FROM dose_occurrences WHERE dose_entry_id = ?', [id]),
          JournalEntryKind.water => await _select('SELECT * FROM water_occurrences WHERE water_entry_id = ?', [id]),
          _ => const [],
        },
      );
      if (isDose) {
        await _deleteDoseTx(id);
      } else {
        await _update('DELETE FROM $table WHERE id = ?', [id]);
      }
      return deleted;
    }),
  );

  @override
  Future<int> restoreEntry(DeletedEntry deleted) async {
    if (deleted is! _DriftDeletedEntry || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Mục này đã khôi phục');
    deleted.restored = true;
    try {
      return await _guard(
        writes: JournalWrites.entry(deleted.kind),
        () => db.transaction(() => _restoreEntryTx(deleted)),
      );
    } on Object {
      // Chưa ghi gì: cho phép thử lại.
      deleted.restored = false;
      rethrow;
    }
  }

  /// Chèn lại đúng các hàng đã xóa; mã cũ đã có mục khác dùng thì lấy mã mới và trỏ các hàng con sang mã đó.
  Future<int> _restoreEntryTx(_DriftDeletedEntry deleted) async {
    final (table, lineColumn) = _entryTable(deleted.kind);
    final free = (await _select('SELECT 1 FROM $table WHERE id = ?', [deleted.id])).isEmpty;
    final id = await _insertRow(table, free ? deleted.row : ({...deleted.row}..remove('id')));
    for (final line in deleted.lines) {
      await _insertRow(JournalTables.intakeLines, {...line, lineColumn!: id}..remove('id'));
    }
    for (final x in deleted.deductions) {
      final box = await _select('SELECT remaining FROM boxes WHERE id = ?', [x['box_id']]);
      if (box.isEmpty) continue;
      final amount = math.min(_d(x['amount']), _d(box.single['remaining']));
      if (amount <= 0) continue;
      await _adjustBox(x['box_id'], -amount, deleted.row['at']! as int);
      await _insertRow(JournalTables.doseBoxDeductions, {...x, 'dose_entry_id': id, 'amount': amount});
    }
    // Gắn lại dấu đã uống của lần theo lịch (lần uống bổ sung hay lần nước), trừ khi lịch, giờ không còn hay đã có lần
    // khác đánh dấu.
    final (occurrences, owners, ownerColumn, entryColumn) = deleted.kind == JournalEntryKind.water
        ? (JournalTables.waterOccurrences, JournalTables.waterSlots, 'slot_id', 'water_entry_id')
        : (JournalTables.doseOccurrences, JournalTables.schedules, 'schedule_id', 'dose_entry_id');
    for (final o in deleted.occurrences) {
      final slot = [o[ownerColumn], o['day']];
      final owner = await _select('SELECT 1 FROM $owners WHERE id = ?', [o[ownerColumn]]);
      final taken = await _select(
        "SELECT 1 FROM $occurrences WHERE $ownerColumn = ? AND day = ? AND status = 'taken'",
        slot,
      );
      if (owner.isEmpty || taken.isNotEmpty) continue;
      await _update('DELETE FROM $occurrences WHERE $ownerColumn = ? AND day = ?', slot);
      await _insertRow(occurrences, {...o, entryColumn: id});
    }
    return id;
  }

  // ---------------------------------------------------------------- hồ sơ, cài đặt

  @override
  Future<Profile?> loadProfile() => _guard(() async {
    final rows = await _select('SELECT * FROM profile WHERE id = 1');
    if (rows.isEmpty) {
      return null;
    }
    final r = rows.first;
    if (r['sex'] == null || r['height_cm'] == null || r['weight_kg'] == null) {
      return null;
    }
    final level = r['activity_level'] as String?;
    return Profile(
      ageYears: r['age_years']! as int,
      sex: Sex.values.byName(r['sex']! as String),
      heightCm: _d(r['height_cm']),
      weightKg: _d(r['weight_kg']),
      activityLevel: level == null ? ActivityLevel.inactive : ActivityLevel.values.byName(level),
    );
  });

  @override
  Future<HealthConsentStatus?> latestHealthConsent() => _guard(() async {
    final rows = await _select(
      'SELECT content_version, granted_at FROM consents '
      "WHERE kind = 'health_data' AND withdrawn_at IS NULL "
      'ORDER BY granted_at DESC, id DESC LIMIT 1',
    );
    if (rows.isEmpty) {
      return null;
    }
    final r = rows.first;
    return HealthConsentStatus(r['content_version']! as String, _at(r['granted_at']));
  });

  /// Tuổi, ngày nhập, giới tính và câu thuốc, bệnh đã lưu ở bước Đồng ý.
  @override
  Future<ConsentProfileState?> loadConsentProfile() => _guard(() async {
    final rows = await _select(
      'SELECT age_years, age_entered_on, sex, caution, caution_answered_on FROM profile WHERE id = 1',
    );
    if (rows.isEmpty) {
      return null;
    }
    final r = rows.first;
    return (
      ageYears: r['age_years']! as int,
      ageEnteredOn: r['age_entered_on']! as String,
      sex: r['sex'] == null ? null : Sex.values.byName(r['sex']! as String),
      caution: r['caution'] == 1,
      cautionAnsweredOn: r['caution_answered_on']! as String,
    );
  });

  @override
  Future<void> upgradeHealthConsent({
    required String contentVersion,
    required int ageYears,
    Sex? sex,
    required bool caution,
  }) => _guard(
    writes: JournalWrites.upgradeHealthConsent,
    () => db.transaction(() async {
      final nowMs = _nowMs;
      final today = dayKey(_now());
      await _update("UPDATE consents SET withdrawn_at = ? WHERE kind = 'health_data' AND withdrawn_at IS NULL", [
        nowMs,
      ]);
      await _insert("INSERT INTO consents (kind, content_version, granted_at) VALUES ('health_data', ?, ?)", [
        contentVersion,
        nowMs,
      ]);
      final n = await _update(
        'UPDATE profile SET '
        'age_entered_on = CASE WHEN age_years = ? THEN age_entered_on ELSE ? END, '
        'age_years = ?, sex = COALESCE(?, sex), caution = ?, caution_answered_on = ?, updated_at = ? '
        'WHERE id = 1',
        [ageYears, today, ageYears, sex?.name, caution, today, nowMs],
      );
      if (n != 1) throw StateError('Chưa có hồ sơ để nâng cấp đồng ý');
    }),
  );

  /// Lưu giới tính, chiều cao, cân nặng, mức vận động, tuổi. Giai đoạn mang thai,
  /// cho con bú không lưu (MVP; giai đoạn 2 thêm bằng di chuyển lược đồ).
  @override
  Future<void> saveProfile(Profile p) => _guard(writes: JournalWrites.profile, () async {
    final n = await _update(
      'UPDATE profile SET '
      'age_entered_on = CASE WHEN age_years = ? THEN age_entered_on ELSE ? END, '
      'age_years = ?, sex = ?, height_cm = ?, weight_kg = ?, activity_level = ?, updated_at = ? '
      'WHERE id = 1',
      [p.ageYears, dayKey(_now()), p.ageYears, p.sex.name, p.heightCm, p.weightKg, p.activityLevel.name, _nowMs],
    );
    if (n != 1) throw StateError('Chưa có hồ sơ: hồ sơ được tạo ở bước Đồng ý');
  });

  @override
  Future<void> saveProfileWithCaution(Profile p, {required bool caution}) => _guard(
    writes: JournalWrites.profile,
    () => db.transaction(() async {
      final today = dayKey(_now());
      final n = await _update(
        'UPDATE profile SET '
        'age_entered_on = CASE WHEN age_years = ? THEN age_entered_on ELSE ? END, '
        'age_years = ?, caution = ?, caution_answered_on = ?, '
        'sex = ?, height_cm = ?, weight_kg = ?, activity_level = ?, updated_at = ? '
        'WHERE id = 1',
        [
          p.ageYears,
          today,
          p.ageYears,
          caution,
          today,
          p.sex.name,
          p.heightCm,
          p.weightKg,
          p.activityLevel.name,
          _nowMs,
        ],
      );
      if (n != 1) {
        throw StateError('Chưa có hồ sơ: hồ sơ được tạo ở bước Đồng ý');
      }
    }),
  );

  @override
  Future<int?> bumpAgeIfDue(DateTime now) => _guard(
    writes: JournalWrites.bumpAgeIfDue,
    () => db.transaction(() async {
      final rows = await _select('SELECT age_years, age_entered_on FROM profile WHERE id = 1');
      if (rows.isEmpty) {
        return null;
      }
      final r = rows.first;
      final bump = computeAgeBump(r['age_years']! as int, r['age_entered_on']! as String, now);
      if (bump == null) return null;
      await _update('UPDATE profile SET age_years = ?, age_entered_on = ?, updated_at = ? WHERE id = 1', [
        bump.newAgeYears,
        bump.newEnteredOn,
        _nowMs,
      ]);
      await _insert(
        'INSERT INTO ui_state (key, value) VALUES (?, ?) '
        'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
        [ageBumpedNoticeKey, '${bump.newAgeYears}'],
      );
      return bump.newAgeYears;
    }),
  );

  @override
  Future<bool?> loadHideCalories() => _guard(() async {
    final v = (await _select('SELECT hide_calories FROM settings WHERE id = 1')).first['hide_calories'];
    return v == null ? null : v == 1;
  });

  @override
  Future<void> saveHideCalories(bool v) =>
      _guard(writes: JournalWrites.settings, () => _update('UPDATE settings SET hide_calories = ? WHERE id = 1', [v]));

  @override
  Future<DayTimesSettings> loadDayTimesSettings() => _guard(() async {
    final r = (await _select(
      'SELECT wake, breakfast, lunch, dinner, sleep, day_times_confirmed, show_tip_card, '
      'has_breakfast, has_lunch, has_dinner, reminder_show_details '
      'FROM settings WHERE id = 1',
    )).first;
    return DayTimesSettings(
      wake: r['wake']! as int,
      breakfast: r['breakfast']! as int,
      lunch: r['lunch']! as int,
      dinner: r['dinner']! as int,
      sleep: r['sleep']! as int,
      dayTimesConfirmed: r['day_times_confirmed'] == 1,
      showTipCard: r['show_tip_card'] == 1,
      hasBreakfast: r['has_breakfast'] == 1,
      hasLunch: r['has_lunch'] == 1,
      hasDinner: r['has_dinner'] == 1,
      reminderShowDetails: r['reminder_show_details'] == 1,
    );
  });

  @override
  Future<void> saveDayTimesSettings(DayTimesSettings s) => _guard(
    writes: JournalWrites.settings,
    () => _update(
      'UPDATE settings SET wake = ?, breakfast = ?, lunch = ?, dinner = ?, sleep = ?, '
      'day_times_confirmed = ?, show_tip_card = ?, has_breakfast = ?, has_lunch = ?, '
      'has_dinner = ?, reminder_show_details = ? WHERE id = 1',
      [
        s.wake,
        s.breakfast,
        s.lunch,
        s.dinner,
        s.sleep,
        s.dayTimesConfirmed,
        s.showTipCard,
        s.hasBreakfast,
        s.hasLunch,
        s.hasDinner,
        s.reminderShowDetails,
      ],
    ),
  );

  @override
  Future<void> saveShowTipCard(bool show) => _guard(
    writes: JournalWrites.settings,
    () => _update('UPDATE settings SET show_tip_card = ? WHERE id = 1', [show]),
  );

  Future<HealthConsentStatus?> _latestConsent(String kind) => _guard(() async {
    final rows = await _select(
      'SELECT content_version, granted_at FROM consents '
      'WHERE kind = ? AND withdrawn_at IS NULL '
      'ORDER BY granted_at DESC, id DESC LIMIT 1',
      [kind],
    );
    if (rows.isEmpty) {
      return null;
    }
    final r = rows.first;
    return HealthConsentStatus(r['content_version']! as String, _at(r['granted_at']));
  });

  Future<void> _grantConsent(String kind, String contentVersion) => _guard(
    writes: JournalWrites.consents,
    () => db.transaction(() async {
      final nowMs = _nowMs;
      await _update('UPDATE consents SET withdrawn_at = ? WHERE kind = ? AND withdrawn_at IS NULL', [nowMs, kind]);
      await _insert('INSERT INTO consents (kind, content_version, granted_at) VALUES (?, ?, ?)', [
        kind,
        contentVersion,
        nowMs,
      ]);
    }),
  );

  Future<void> _withdrawConsent(String kind) => _guard(
    writes: JournalWrites.consents,
    () => _update('UPDATE consents SET withdrawn_at = ? WHERE kind = ? AND withdrawn_at IS NULL', [_nowMs, kind]),
  );

  @override
  Future<HealthConsentStatus?> latestNotificationConsent() => _latestConsent('notifications');

  @override
  Future<void> grantNotificationConsent(String contentVersion) => _grantConsent('notifications', contentVersion);

  @override
  Future<void> withdrawNotificationConsent() => _withdrawConsent('notifications');

  @override
  Future<HealthConsentStatus?> latestDriveConsent() => _latestConsent('drive');

  @override
  Future<void> grantDriveConsent(String contentVersion) => _grantConsent('drive', contentVersion);

  @override
  Future<void> withdrawDriveConsent() => _withdrawConsent('drive');

  @override
  Future<OnboardingStep> loadOnboardingStep() => _guard(
    () async =>
        _step((await _select('SELECT onboarding_step FROM meta WHERE id = 1')).first['onboarding_step']! as String),
  );

  @override
  Future<void> saveOnboardingStep(OnboardingStep s) => _guard(
    writes: JournalWrites.onboardingStep,
    () => _update('UPDATE meta SET onboarding_step = ? WHERE id = 1', [_stepDb(s)]),
  );

  @override
  Future<String?> getUiState(String key) => _guard(() async {
    final rows = await _select('SELECT value FROM ui_state WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value']! as String;
  });

  @override
  Future<Map<String, String>> getUiStates(Iterable<String> keys) => _guard(() async {
    final list = keys.toSet().toList();
    if (list.isEmpty) return const <String, String>{};
    final marks = List.filled(list.length, '?').join(', ');
    return {
      for (final r in await _select('SELECT key, value FROM ui_state WHERE key IN ($marks)', list))
        r['key']! as String: r['value']! as String,
    };
  });

  @override
  Future<void> setUiState(String key, String value) => _guard(
    writes: JournalWrites.uiState,
    () => _insert(
      'INSERT INTO ui_state (key, value) VALUES (?, ?) '
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      [key, value],
    ),
  );

  @override
  Future<void> deleteUiState(String key) =>
      _guard(writes: JournalWrites.uiState, () => _update('DELETE FROM ui_state WHERE key = ?', [key]));

  @override
  Future<int?> loadAgeBumpedNotice() async => int.tryParse(await getUiState(ageBumpedNoticeKey) ?? '');

  @override
  Future<void> clearAgeBumpedNotice() => deleteUiState(ageBumpedNoticeKey);

  // ---------------------------------------------------------------- dòng chất

  Future<void> _insertLines(List<IntakeLine> lines, {int? foodId, int? doseId, required String day}) async {
    for (final l in lines) {
      await _insert(
        'INSERT INTO intake_lines (food_entry_id, dose_entry_id, day, nutrient_id, free_name, source, '
        'form, uncertain, label_amount, label_unit, amounts, ul_amounts, label_form) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          foodId,
          doseId,
          day,
          l.nutrientId,
          l.freeName,
          l.source.name,
          l.form,
          l.uncertain,
          l.labelAmount,
          l.labelUnit,
          jsonEncode(l.amounts),
          l.ulAmounts == null ? null : jsonEncode(l.ulAmounts),
          l.labelForm,
        ],
      );
    }
  }

  static IntakeLine _line(Map<String, Object?> r) => IntakeLine(
    nutrientId: r['nutrient_id'] as String?,
    freeName: r['free_name'] as String?,
    source: IntakeSource.values.byName(r['source']! as String),
    form: r['form'] as String?,
    uncertain: r['uncertain'] == 1,
    labelAmount: _dn(r['label_amount']),
    labelUnit: r['label_unit'] as String?,
    amounts: _decode(r['amounts']),
    ulAmounts: r['ul_amounts'] == null ? null : _decode(r['ul_amounts']),
    labelForm: r['label_form'] as String?,
  );

  Future<Map<int, List<IntakeLine>>> _linesBetween(String fromDay, String toDay, String column) async {
    final out = <int, List<IntakeLine>>{};
    final rows = await _select(
      'SELECT * FROM intake_lines WHERE day >= ? AND day <= ? AND $column IS NOT NULL ORDER BY id',
      [fromDay, toDay],
    );
    for (final r in rows) {
      (out[r[column]! as int] ??= []).add(_line(r));
    }
    return out;
  }

  Future<Map<int, List<IntakeLine>>> _linesForIds(String column, List<int> ids) async {
    if (ids.isEmpty) return const {};
    final marks = List.filled(ids.length, '?').join(',');
    final out = <int, List<IntakeLine>>{};
    final rows = await _select('SELECT * FROM intake_lines WHERE $column IN ($marks) ORDER BY id', ids);
    for (final r in rows) {
      (out[r[column]! as int] ??= []).add(_line(r));
    }
    return out;
  }

  // ---------------------------------------------------------------- món ăn

  @override
  Future<int> addFood(FoodEntryInput e) async {
    checkLinesWritable(e.lines);
    return _guard(
      writes: JournalWrites.food,
      () => db.transaction(() async {
        final (ms, tz, day) = _when(e.at);
        final id = await _insert(
          'INSERT INTO food_entries (at, tz_offset, day, meal, name, food_ref, portion_unit, '
          'portion_qty, label_basis_qty, label_basis_unit, added_sugar_known, pack_version) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            ms,
            tz,
            day,
            e.meal.name,
            e.name,
            e.foodRef,
            e.portionUnit,
            e.portionQty,
            e.labelBasisQty,
            e.labelBasisUnit,
            e.addedSugarKnown,
            e.packVersion,
          ],
        );
        await _insertLines(e.lines, foodId: id, day: day);
        return id;
      }),
    );
  }

  @override
  Future<void> deleteFood(int id) =>
      _guard(writes: JournalWrites.food, () => _update('DELETE FROM food_entries WHERE id = ?', [id]));

  @override
  Future<List<FoodEntry>> foodsOn(String day) => foodsBetween(day, day);

  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) => _guard(() async {
    final lines = await _linesBetween(fromDay, toDay, 'food_entry_id');
    return [
      for (final r in await _select('SELECT * FROM food_entries WHERE day >= ? AND day <= ? ORDER BY day, at, id', [
        fromDay,
        toDay,
      ]))
        _food(r, lines[r['id']! as int] ?? const []),
    ];
  });

  @override
  Future<List<FoodEntry>> recentFoods({int limit = 20}) => _guard(() async {
    final rows = await _select('SELECT * FROM food_entries ORDER BY at DESC, id DESC LIMIT ?', [limit * 8]);
    final picked = <Map<String, Object?>>[];
    final seen = <String>{};
    for (final r in rows) {
      final ref = r['food_ref'] as String?;
      final name = r['name']! as String;
      final key = ref ?? 'label:${name.trim().toLowerCase()}';
      if (seen.add(key)) {
        picked.add(r);
        if (picked.length >= limit) break;
      }
    }
    final lines = await _linesForIds('food_entry_id', [for (final r in picked) r['id']! as int]);
    return [for (final r in picked) _food(r, lines[r['id']! as int] ?? const [])];
  });

  @override
  Future<FoodEntry?> foodById(int id) => _guard(() async {
    final rows = await _select('SELECT * FROM food_entries WHERE id = ?', [id]);
    if (rows.isEmpty) {
      return null;
    }
    final ls = await _select('SELECT * FROM intake_lines WHERE food_entry_id = ? ORDER BY id', [id]);
    return _food(rows.first, [for (final l in ls) _line(l)]);
  });

  static FoodEntry _food(Map<String, Object?> r, List<IntakeLine> lines) => FoodEntry(
    id: r['id']! as int,
    at: _at(r['at']),
    day: r['day']! as String,
    meal: Meal.values.byName(r['meal']! as String),
    name: r['name']! as String,
    foodRef: r['food_ref'] as String?,
    portionUnit: r['portion_unit']! as String,
    portionQty: _d(r['portion_qty']),
    labelBasisQty: _dn(r['label_basis_qty']),
    labelBasisUnit: r['label_basis_unit'] as String?,
    addedSugarKnown: r['added_sugar_known'] == 1,
    packVersion: r['pack_version']! as String,
    lines: List.unmodifiable(lines),
  );

  /// Đổi giờ, ngày của món; các dòng chất đổi `day` cùng giao dịch.
  @override
  Future<void> moveFood(int id, DateTime at) => _guard(
    writes: JournalWrites.food,
    () => db.transaction(() async {
      final (ms, tz, day) = _when(at);
      await _update('UPDATE food_entries SET at = ?, tz_offset = ?, day = ? WHERE id = ?', [ms, tz, day, id]);
      await _update('UPDATE intake_lines SET day = ? WHERE food_entry_id = ?', [day, id]);
    }),
  );

  @override
  Future<void> updateFoodMeta(int id, {required DateTime at, required Meal meal}) => _guard(
    writes: JournalWrites.food,
    () => db.transaction(() async {
      final (ms, tz, day) = _when(at);
      await _update('UPDATE food_entries SET at = ?, tz_offset = ?, day = ?, meal = ? WHERE id = ?', [
        ms,
        tz,
        day,
        meal.name,
        id,
      ]);
      await _update('UPDATE intake_lines SET day = ? WHERE food_entry_id = ?', [day, id]);
    }),
  );

  /// Đổi khẩu phần (và tùy chọn giờ/ngày/bữa) của món nhập theo nhãn trong một giao dịch.
  @override
  Future<void> scaleLabelFoodPortion(int id, double newQty, {DateTime? at, Meal? meal}) async {
    if (newQty <= 0) throw ArgumentError.value(newQty, 'newQty');
    return _guard(
      writes: JournalWrites.food,
      () => db.transaction(() async {
        final f = await foodById(id);
        if (f == null) throw StateError('Không có món $id');
        if (f.labelBasisQty == null) {
          throw StateError('Món không theo nhãn: tính lại theo gói dữ liệu (replaceFoodLines)');
        }
        final factor = newQty / f.portionQty;
        final nextAt = at ?? f.at;
        final (ms, tz, day) = _when(nextAt);
        await _update(
          'UPDATE food_entries SET portion_qty = ?, at = ?, tz_offset = ?, day = ?, meal = ? WHERE id = ?',
          [newQty, ms, tz, day, (meal ?? f.meal).name, id],
        );
        await _update('DELETE FROM intake_lines WHERE food_entry_id = ?', [id]);
        await _insertLines([for (final l in f.lines) l.scaled(factor)], foodId: id, day: day);
      }),
    );
  }

  /// Thay khẩu phần (và tùy chọn đơn vị/giờ/ngày/bữa) và các dòng đã tính lại trong một giao dịch.
  @override
  Future<void> replaceFoodLines(
    int id, {
    required double portionQty,
    String? portionUnit,
    DateTime? at,
    Meal? meal,
    required List<IntakeLine> lines,
    required String packVersion,
  }) async {
    if (portionQty <= 0) throw ArgumentError.value(portionQty, 'portionQty');
    checkLinesWritable(lines);
    return _guard(
      writes: JournalWrites.food,
      () => db.transaction(() async {
        final rows = await _select('SELECT at, tz_offset, day, meal, portion_unit FROM food_entries WHERE id = ?', [
          id,
        ]);
        if (rows.isEmpty) throw StateError('Không có món $id');
        final cur = rows.first;
        final String day;
        final int ms;
        final int tz;
        if (at != null) {
          (ms, tz, day) = _when(at);
        } else {
          ms = cur['at']! as int;
          tz = cur['tz_offset']! as int;
          day = cur['day']! as String;
        }
        final nextMeal = meal?.name ?? (cur['meal']! as String);
        final nextUnit = portionUnit ?? (cur['portion_unit']! as String);
        await _update(
          'UPDATE food_entries SET portion_qty = ?, portion_unit = ?, at = ?, tz_offset = ?, day = ?, meal = ?, pack_version = ? WHERE id = ?',
          [portionQty, nextUnit, ms, tz, day, nextMeal, packVersion, id],
        );
        await _update('DELETE FROM intake_lines WHERE food_entry_id = ?', [id]);
        await _insertLines(lines, foodId: id, day: day);
      }),
    );
  }

  @override
  Future<int> saveCustomFood(CustomFoodInput input) => _guard(
    writes: JournalWrites.saveCustomFood,
    () => db.transaction(() async {
      final id = await _insert(
        'INSERT INTO custom_foods (name, name_ascii, portion_unit, label_basis_qty, label_basis_unit, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          input.name,
          normalizeSearchAscii(input.name),
          input.portionUnit,
          input.labelBasisQty,
          input.labelBasisUnit,
          _nowMs,
        ],
      );
      for (final l in input.lines) {
        if (l.source == IntakeSource.supplement) {
          throw ArgumentError('custom_food_lines chỉ nhận food hoặc fortified');
        }
        await _insert(
          'INSERT INTO custom_food_lines (custom_food_id, nutrient_id, form, label_amount, label_unit, source) '
          'VALUES (?, ?, ?, ?, ?, ?)',
          [id, l.nutrientId, l.form, l.labelAmount, l.labelUnit, l.source.name],
        );
      }
      return id;
    }),
  );

  @override
  Future<List<CustomFood>> searchCustomFoods(String query, {int limit = 30}) => _guard(() async {
    final q = normalizeSearchAscii(query);
    final matched = q.isEmpty
        ? await _select('SELECT * FROM custom_foods WHERE archived = 0 ORDER BY created_at DESC, id DESC LIMIT ?', [
            limit,
          ])
        : await _select(
            r"SELECT * FROM custom_foods WHERE archived = 0 AND name_ascii LIKE ? ESCAPE '\' "
            'ORDER BY created_at DESC, id DESC LIMIT ?',
            [_likeContainsPattern(q), limit],
          );
    if (matched.isEmpty) return const [];
    final ids = [for (final r in matched) r['id']! as int];
    final marks = List.filled(ids.length, '?').join(',');
    final lineRows = await _select(
      'SELECT * FROM custom_food_lines WHERE custom_food_id IN ($marks) ORDER BY rowid',
      ids,
    );
    final byId = <int, List<CustomFoodLine>>{};
    for (final lr in lineRows) {
      (byId[lr['custom_food_id']! as int] ??= []).add(
        CustomFoodLine(
          nutrientId: lr['nutrient_id']! as String,
          form: lr['form'] as String?,
          labelAmount: _d(lr['label_amount']),
          labelUnit: lr['label_unit']! as String,
          source: IntakeSource.values.byName(lr['source']! as String),
        ),
      );
    }
    return [
      for (final r in matched)
        CustomFood(
          id: r['id']! as int,
          name: r['name']! as String,
          portionUnit: r['portion_unit']! as String,
          labelBasisQty: _d(r['label_basis_qty']),
          labelBasisUnit: r['label_basis_unit']! as String,
          createdAt: _at(r['created_at']),
          archived: r['archived'] == 1,
          lines: List.unmodifiable(byId[r['id']! as int] ?? const <CustomFoodLine>[]),
        ),
    ];
  });

  @override
  Future<int> saveHomeRecipe(HomeRecipeInput input, {int? id}) => _guard(
    writes: JournalWrites.saveHomeRecipe,
    () => db.transaction(() async {
      final now = _nowMs;
      final int rid;
      final nameAscii = normalizeSearchAscii(input.name);
      if (id == null) {
        rid = await _insert(
          'INSERT INTO home_recipes (name, name_ascii, servings, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
          [input.name, nameAscii, input.servings, now, now],
        );
      } else {
        rid = id;
        final n = await _update(
          'UPDATE home_recipes SET name = ?, name_ascii = ?, servings = ?, updated_at = ? WHERE id = ?',
          [input.name, nameAscii, input.servings, now, id],
        );
        if (n == 0) throw StateError('Không có món nhà nấu $id');
        await _update('DELETE FROM home_recipe_items WHERE recipe_id = ?', [id]);
      }
      for (var i = 0; i < input.items.length; i++) {
        final it = input.items[i];
        await _insert(
          'INSERT INTO home_recipe_items (recipe_id, position, food_ref, name_snapshot, grams) VALUES (?, ?, ?, ?, ?)',
          [rid, i, it.foodRef, it.nameSnapshot, it.grams],
        );
      }
      return rid;
    }),
  );

  @override
  Future<List<HomeRecipe>> homeRecipes({String query = '', int limit = 30}) => _guard(() async {
    final q = normalizeSearchAscii(query);
    final matched = q.isEmpty
        ? await _select('SELECT * FROM home_recipes WHERE archived = 0 ORDER BY updated_at DESC, id DESC LIMIT ?', [
            limit,
          ])
        : await _select(
            r"SELECT * FROM home_recipes WHERE archived = 0 AND name_ascii LIKE ? ESCAPE '\' "
            'ORDER BY updated_at DESC, id DESC LIMIT ?',
            [_likeContainsPattern(q), limit],
          );
    return _homeRecipesOf(matched);
  });

  @override
  Future<HomeRecipe?> homeRecipeById(int id) => _guard(() async {
    final rows = await _select('SELECT * FROM home_recipes WHERE id = ?', [id]);
    return rows.isEmpty ? null : (await _homeRecipesOf(rows)).single;
  });

  Future<List<HomeRecipe>> _homeRecipesOf(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return const [];
    final ids = [for (final r in rows) r['id']! as int];
    final marks = List.filled(ids.length, '?').join(',');
    final itemRows = await _select(
      'SELECT * FROM home_recipe_items WHERE recipe_id IN ($marks) ORDER BY recipe_id, position',
      ids,
    );
    final byId = <int, List<HomeRecipeItem>>{};
    for (final r in itemRows) {
      (byId[r['recipe_id']! as int] ??= []).add(
        HomeRecipeItem(
          foodRef: r['food_ref']! as String,
          nameSnapshot: r['name_snapshot']! as String,
          grams: _d(r['grams']),
        ),
      );
    }
    return [
      for (final r in rows)
        HomeRecipe(
          id: r['id']! as int,
          name: r['name']! as String,
          servings: _d(r['servings']),
          createdAt: _at(r['created_at']),
          updatedAt: _at(r['updated_at']),
          archived: r['archived'] == 1,
          items: List.unmodifiable(byId[r['id']! as int] ?? const <HomeRecipeItem>[]),
        ),
    ];
  }

  @override
  Future<void> archiveHomeRecipe(int id) => _guard(
    writes: JournalWrites.archiveHomeRecipe,
    () => _update('UPDATE home_recipes SET archived = 1 WHERE id = ?', [id]),
  );

  @override
  Future<void> unarchiveHomeRecipe(int id) => _guard(
    writes: JournalWrites.archiveHomeRecipe,
    () => _update('UPDATE home_recipes SET archived = 0 WHERE id = ?', [id]),
  );

  @override
  Future<void> archiveCustomFood(int id) => _guard(
    writes: JournalWrites.archiveCustomFood,
    () => _update('UPDATE custom_foods SET archived = 1 WHERE id = ?', [id]),
  );

  @override
  Future<void> unarchiveCustomFood(int id) => _guard(
    writes: JournalWrites.archiveCustomFood,
    () => _update('UPDATE custom_foods SET archived = 0 WHERE id = ?', [id]),
  );

  /// Số món "chưa rõ đường bổ sung" trong ngày.
  Future<int> unknownAddedSugarCount(String day) => _guard(
    () async =>
        (await _select('SELECT count(*) AS n FROM food_entries WHERE day = ? AND added_sugar_known = 0', [
              day,
            ])).first['n']!
            as int,
  );

  // ---------------------------------------------------------------- sản phẩm, kho, lịch

  @override
  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode, double? usualUnits}) =>
      _guard(
        writes: JournalWrites.product,
        () => _insert(
          'INSERT INTO products (name, count_unit, units_per_serving, barcode, usual_units, created_at) '
          'VALUES (?, ?, ?, ?, ?, ?)',
          [name, unit.name, unitsPerServing, barcode, usualUnits, _nowMs],
        ),
      );

  Product _productFromRow(Map<String, Object?> r) => Product(
    r['id']! as int,
    r['name']! as String,
    CountUnit.values.byName(r['count_unit']! as String),
    _d(r['units_per_serving']),
    barcode: r['barcode'] as String?,
    archived: (r['archived'] as int? ?? 0) != 0,
    usualUnits: r['usual_units'] == null ? null : _d(r['usual_units']),
    servingChecked: r['serving_checked'] == 1,
    speechLang: NameLanguage.values.asNameMap()[r['speech_lang']],
    speechName: r['speech_name'] as String?,
  );

  Future<Product> _product(int id) async {
    final rows = await _select('SELECT * FROM products WHERE id = ?', [id]);
    if (rows.isEmpty) throw StateError('Không có sản phẩm $id');
    return _productFromRow(rows.first);
  }

  @override
  Future<Product> productById(int id) => _guard(() => _product(id));

  @override
  Future<bool> productInUse(int productId) => _guard(() async {
    final rows = await _select(
      'SELECT EXISTS (SELECT 1 FROM boxes WHERE product_id = ?1) '
      'OR EXISTS (SELECT 1 FROM schedules WHERE product_id = ?1) '
      'OR EXISTS (SELECT 1 FROM dose_entries WHERE product_id = ?1) AS used',
      [productId],
    );
    return rows.first['used'] == 1;
  });

  @override
  Future<Product?> productByBarcode(String barcode) => _guard(() async {
    final rows = await _select('SELECT * FROM products WHERE barcode = ? ORDER BY archived, id DESC LIMIT 1', [
      barcode,
    ]);
    return rows.isEmpty ? null : _productFromRow(rows.first);
  });

  @override
  Future<List<ArchivedProduct>> archivedProducts() => _guard(() async {
    final products = [
      for (final r in await _select('SELECT * FROM products WHERE archived = 1 ORDER BY id')) _productFromRow(r),
    ];
    if (products.isEmpty) return const <ArchivedProduct>[];
    final boxes = <int, List<StockBox>>{};
    for (final r in await _select(
      'SELECT b.* FROM boxes b JOIN products p ON p.id = b.product_id WHERE p.archived = 1 ORDER BY b.id',
    )) {
      final pid = r['product_id']! as int;
      (boxes[pid] ??= []).add(StockBox(r['id']! as int, pid, _d(r['remaining']), r['expiry_month'] as String?));
    }
    final doses = {
      for (final r in await _select(
        'SELECT product_id, COUNT(*) AS n, MIN(day) AS first_day, MAX(day) AS last_day FROM dose_entries '
        'WHERE product_id IN (SELECT id FROM products WHERE archived = 1) AND member_id IS NULL GROUP BY product_id',
      ))
        r['product_id']! as int: r,
    };
    final now = _now();
    return [
      for (final p in products)
        ArchivedProduct(
          product: p,
          validRemaining: summarizeProduct(
            product: p,
            boxes: boxes[p.id] ?? const [],
            recentDoses14Days: const [],
            now: now,
          ).validRemaining,
          doseCount: doses[p.id]?['n'] as int? ?? 0,
          firstDay: doses[p.id]?['first_day'] as String?,
          lastDay: doses[p.id]?['last_day'] as String?,
        ),
    ];
  });

  @override
  Future<List<ProductSummary>> listProducts({bool includeArchived = false}) => _guard(() async {
    final t = _now();
    final today = dayKey(t);
    final from = dayKey(t.subtract(const Duration(days: 13)));
    final prods = await _select(
      includeArchived
          ? 'SELECT * FROM products ORDER BY id DESC'
          : 'SELECT * FROM products WHERE archived = 0 ORDER BY id DESC',
    );
    // Kho của cả máy: lịch của chủ máy, và của người nhà khi đang bật kho dùng chung (đặc tả kho-dung-chung).
    final household = await householdSettings();
    final stockSets = household.enabled ? '(SELECT id FROM schedule_sets)' : _ownerSetIds;
    final scheds = await _schedulesWhere(
      'valid_to IS NULL OR valid_to > ?',
      [today],
      withBreak: true,
      setIds: stockSets,
    );
    final markedToday = {
      for (final r in await _select('SELECT schedule_id FROM dose_occurrences WHERE day = ?', [today]))
        r['schedule_id']! as int,
      // Lần hôm nay của người nhà tới giờ trước lúc bật lại hay lúc thêm người: không tự trừ nên không tính vào hôm nay.
      ...await _memberSkippedToday(household, scheds, t),
    };
    final recentDoses = await dosesBetween(from, today);
    // Hộp của mọi sản phẩm trong một truy vấn, không truy vấn theo từng sản phẩm (rà soát P2-6).
    final boxesByProduct = <int, List<StockBox>>{};
    for (final r in await _select(
      includeArchived
          ? 'SELECT * FROM boxes ORDER BY id'
          : 'SELECT b.* FROM boxes b JOIN products p ON p.id = b.product_id WHERE p.archived = 0 ORDER BY b.id',
    )) {
      final pid = r['product_id']! as int;
      (boxesByProduct[pid] ??= []).add(_stockBox(r));
    }
    final out = <ProductSummary>[];
    for (final r in prods) {
      final p = _productFromRow(r);
      final boxes = boxesByProduct[p.id] ?? const <StockBox>[];
      out.add(
        productStockSummary(
          product: p,
          boxes: boxes,
          schedules: [
            for (final s in scheds)
              if (s.productId == p.id) s,
          ],
          markedToday: markedToday,
          recentDoses14Days: [
            for (final d in recentDoses)
              if (d.productId == p.id) d,
          ],
          now: t,
        ),
      );
    }
    return out;
  });

  /// Mã lịch người nhà có lần hôm nay ([now]) tới giờ trước mốc bắt đầu tự trừ của người đó (cùng điều kiện với
  /// [deductDueMemberDoses]).
  Future<Set<int>> _memberSkippedToday(HouseholdSettings household, List<Schedule> scheds, DateTime now) async {
    final since = household.since;
    if (!household.enabled || since == null) return const {};
    final today = dayKey(now);
    final startBySet = <int, DateTime>{
      for (final m in await householdMembers())
        if (dayKey(_memberStartAt(since, m)) == today) m.setId: _memberStartAt(since, m),
    };
    if (startBySet.isEmpty) return const {};
    final day = DateTime.parse(today);
    return {
      for (final s in scheds)
        if (startBySet[s.setId] case final startAt?)
          if (_beforeMemberStart(s, DateTime(day.year, day.month, day.day, 0, s.timeOfDay), startAt)) s.id,
    };
  }

  ProductIngredient _rowToIngredient(Map<String, Object?> r) => ProductIngredient(
    id: r['id']! as int,
    productId: r['product_id']! as int,
    nutrientId: r['nutrient_id'] as String?,
    freeName: r['free_name'] as String?,
    form: r['form']! as String,
    amountPerServing: r['amount_per_serving'] == null ? null : _d(r['amount_per_serving']),
    unit: r['unit'] as String?,
    labelAmount: r['label_amount'] == null ? null : _d(r['label_amount']),
    labelUnit: r['label_unit'] as String?,
    isCompound: (r['is_compound'] as int? ?? 0) != 0,
    origin: IngredientOrigin.values.byName(r['origin']! as String),
    confirmed: (r['confirmed'] as int? ?? 0) != 0,
    folicAcidUg: r['folic_acid_ug'] == null ? null : _d(r['folic_acid_ug']),
    labelForm: r['label_form'] as String?,
  );

  @override
  Future<Map<int, List<ProductIngredient>>> allProductIngredients() => _guard(() async {
    final rows = await _select('SELECT * FROM ingredients ORDER BY product_id, id');
    final out = <int, List<ProductIngredient>>{};
    for (final r in rows) {
      final ing = _rowToIngredient(r);
      (out[ing.productId] ??= []).add(ing);
    }
    return out;
  });

  @override
  Future<ProductDetail> productDetail(int productId) => _guard(() async {
    final p = await _product(productId);
    final ingRows = await _select('SELECT * FROM ingredients WHERE product_id = ? ORDER BY id', [productId]);
    final ings = [for (final r in ingRows) _rowToIngredient(r)];
    final boxes = await boxesOf(productId);
    return ProductDetail(product: p, ingredients: ings, boxes: boxes);
  });

  @override
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
    double? usualUnits,
  }) => _guard(
    writes: JournalWrites.updateProduct,
    () => db.transaction(() async {
      final before = await _product(id);
      final sameServing =
          before.unitsPerServing == unitsPerServing && before.countUnit == countUnit && before.barcode == barcode;
      await _update(
        'UPDATE products SET name = ?, count_unit = ?, units_per_serving = ?, barcode = ?, usual_units = ?, '
        'serving_checked = ? WHERE id = ?',
        [
          name,
          countUnit.name,
          unitsPerServing,
          barcode,
          usualUnits,
          if (sameServing && before.servingChecked) 1 else 0,
          id,
        ],
      );
      // Lịch và lần uống lưu theo khẩu phần, người dùng đặt và xem theo đơn vị: đổi số đơn vị mỗi khẩu phần thì quy
      // đổi để số đơn vị giữ nguyên. Lượng chất đã ghi, dòng trừ kho, hộp không đổi (đặc tả product-serving-edit).
      if (before.unitsPerServing != unitsPerServing) {
        final args = [before.unitsPerServing, unitsPerServing, id];
        await _update('UPDATE schedules SET servings = servings * ? / ? WHERE product_id = ?', args);
        await _update('UPDATE dose_entries SET servings = servings * ? / ? WHERE product_id = ?', args);
      }
    }),
  );

  @override
  Future<void> confirmProductServing(int id) => _guard(
    writes: JournalWrites.product,
    () => _update('UPDATE products SET serving_checked = 1 WHERE id = ?', [id]),
  );

  @override
  Future<void> setProductSpeech(int id, {required NameLanguage? lang, required String? name}) =>
      _guard(writes: JournalWrites.product, () {
        final spoken = name?.trim() ?? '';
        return _update('UPDATE products SET speech_lang = ?, speech_name = ? WHERE id = ?', [
          lang?.name,
          if (spoken.isEmpty) null else spoken,
          id,
        ]);
      });

  @override
  Future<void> archiveProduct(int id) => _guard(
    writes: JournalWrites.archiveProduct,
    () => db.transaction(() async {
      final today = dayKey(_now());
      await _update('UPDATE products SET archived = 1 WHERE id = ?', [id]);
      // Lịch chưa bắt đầu (đổi từ ngày mai, tạm dừng) đóng ở ngày bắt đầu: `valid_to` không được trước `valid_from`.
      await _update(
        'UPDATE schedules SET valid_to = MAX(valid_from, ?) WHERE product_id = ? AND (valid_to IS NULL OR valid_to > ?)',
        [today, id, today],
      );
    }),
  );

  @override
  Future<void> unarchiveProduct(int id) => _guard(
    writes: JournalWrites.product,
    () => db.transaction(() async {
      await _product(id);
      await _update('UPDATE products SET archived = 0 WHERE id = ?', [id]);
    }),
  );

  @override
  Future<ProductDeleteSummary> productDeleteSummary(int productId) => _guard(() async {
    await _product(productId);
    final today = dayKey(_now());
    final r = (await _select(
      'SELECT (SELECT COUNT(*) FROM dose_entries WHERE product_id = ?1) AS doses, '
      'COUNT(s.id) AS schedules, COUNT(t.member_id) AS member_schedules '
      'FROM schedules s JOIN schedule_sets t ON t.id = s.set_id '
      'WHERE s.product_id = ?1 AND s.valid_from <= ?2 AND (s.valid_to IS NULL OR s.valid_to > ?2)',
      [productId, today],
    )).first;
    return (
      doses: r['doses']! as int,
      schedules: r['schedules']! as int,
      memberSchedules: r['member_schedules']! as int,
    );
  });

  @override
  Future<void> deleteProduct(int id) => _guard(
    writes: JournalWrites.deleteProduct,
    () => db.transaction(() async {
      final product = await _product(id);
      await _update(
        'DELETE FROM dose_occurrences WHERE schedule_id IN (SELECT id FROM schedules WHERE product_id = ?)',
        [id],
      );
      await _update('DELETE FROM dose_box_deductions WHERE box_id IN (SELECT id FROM boxes WHERE product_id = ?)', [
        id,
      ]);
      // Lần uống giữ lượng chất đã ghi, thành lần ghi một lần mang tên sản phẩm (như ghi một lần không chọn sản phẩm).
      await _update(
        "UPDATE dose_entries SET product_id = NULL, kind = 'one_off', name = COALESCE(NULLIF(TRIM(name), ''), ?) "
        'WHERE product_id = ?',
        [product.name, id],
      );
      await _update('DELETE FROM schedules WHERE product_id = ?', [id]);
      await _update('DELETE FROM boxes WHERE product_id = ?', [id]);
      await _update('DELETE FROM ingredients WHERE product_id = ?', [id]);
      await _update('DELETE FROM products WHERE id = ?', [id]);
    }),
  );

  @override
  Future<void> saveProductIngredients(int productId, List<IngredientDraft> items) => _guard(
    writes: JournalWrites.ingredients,
    () => db.transaction(() async {
      await _product(productId);
      await _update('UPDATE products SET serving_checked = 0 WHERE id = ?', [productId]);
      await _update('DELETE FROM ingredients WHERE product_id = ?', [productId]);
      for (final item in items) {
        await _insert(
          'INSERT INTO ingredients '
          '(product_id, nutrient_id, free_name, form, amount_per_serving, unit, label_amount, label_unit, is_compound, origin, '
          'confirmed, folic_acid_ug, label_form) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            productId,
            item.nutrientId,
            item.freeName,
            item.form,
            item.amountPerServing,
            item.unit,
            item.labelAmount,
            item.labelUnit,
            item.isCompound ? 1 : 0,
            item.origin.name,
            item.confirmed ? 1 : 0,
            item.folicAcidUg,
            item.labelForm,
          ],
        );
      }
    }),
  );

  /// [remaining] theo đơn vị đếm của sản phẩm; [expiryMonth] dạng YYYY-MM.
  @override
  Future<int> addBox(int productId, double remaining, {String? expiryMonth}) => _guard(
    writes: JournalWrites.box,
    () => _insert('INSERT INTO boxes (product_id, remaining, expiry_month, added_at) VALUES (?, ?, ?, ?)', [
      productId,
      remaining,
      expiryMonth,
      _nowMs,
    ]),
  );

  @override
  Future<List<StockBox>> boxesOf(int productId) => _guard(
    () async => [
      for (final r in await _select('SELECT * FROM boxes WHERE product_id = ? ORDER BY id', [productId])) _stockBox(r),
    ],
  );

  @override
  Future<void> updateBox(int boxId, {required double remaining, String? expiryMonth}) {
    if (remaining < 0) throw ArgumentError.value(remaining, 'remaining');
    return _guard(
      writes: JournalWrites.box,
      () => _update(
        'UPDATE boxes SET remaining = ?, expiry_month = ?, '
        'finished_at = CASE WHEN ? > 0 THEN NULL ELSE COALESCE(finished_at, ?) END WHERE id = ?',
        [remaining, expiryMonth, remaining, _nowMs, boxId],
      ),
    );
  }

  /// Đổi số còn của hộp thêm [delta] (âm là trừ) và giữ lúc dùng hết: về 0 thì ghi [atMs] (đã có thì giữ), còn số dương
  /// thì xóa.
  Future<void> _adjustBox(Object? boxId, double delta, int atMs) async {
    await _update('UPDATE boxes SET remaining = ROUND(remaining + ?, 6) WHERE id = ?', [delta, boxId]);
    await _update(
      'UPDATE boxes SET finished_at = CASE WHEN remaining > 0 THEN NULL ELSE COALESCE(finished_at, ?) END WHERE id = ?',
      [atMs, boxId],
    );
  }

  @override
  Future<List<StockBox>> finishedBoxesOf(int productId) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT * FROM boxes WHERE product_id = ? AND remaining <= 0 ORDER BY COALESCE(finished_at, added_at) DESC, id DESC',
        [productId],
      ))
        _stockBox(r),
    ],
  );

  @override
  Future<DeletedBox?> deleteBox(int boxId) => _guard(
    writes: JournalWrites.deleteBox,
    () => db.transaction(() async {
      final rows = await _select('SELECT * FROM boxes WHERE id = ?', [boxId]);
      if (rows.isEmpty) return null;
      final deductions = await _select('SELECT * FROM dose_box_deductions WHERE box_id = ?', [boxId]);
      await _update('DELETE FROM dose_box_deductions WHERE box_id = ?', [boxId]);
      await _update('DELETE FROM boxes WHERE id = ?', [boxId]);
      return _DriftDeletedBox(owner: this, id: boxId, row: rows.single, deductions: deductions);
    }),
  );

  @override
  Future<int> restoreBox(DeletedBox deleted) async {
    if (deleted is! _DriftDeletedBox || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Hộp này đã khôi phục');
    deleted.restored = true;
    try {
      return await _guard(writes: JournalWrites.deleteBox, () => db.transaction(() => _restoreBoxTx(deleted)));
    } on Object {
      // Chưa ghi gì: cho phép thử lại.
      deleted.restored = false;
      rethrow;
    }
  }

  /// Chèn lại hộp (mã cũ đã có hộp khác dùng thì lấy mã mới) và dòng trừ kho của các lần uống còn lại.
  Future<int> _restoreBoxTx(_DriftDeletedBox deleted) async {
    final free = (await _select('SELECT 1 FROM boxes WHERE id = ?', [deleted.id])).isEmpty;
    final id = await _insertRow(JournalTables.boxes, free ? deleted.row : ({...deleted.row}..remove('id')));
    for (final x in deleted.deductions) {
      final dose = await _select('SELECT 1 FROM dose_entries WHERE id = ?', [x['dose_entry_id']]);
      if (dose.isEmpty) continue;
      await _insertRow(JournalTables.doseBoxDeductions, {...x, 'box_id': id});
    }
    return id;
  }

  @override
  Future<int> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
    int? setId,
  }) => _guard(
    writes: JournalWrites.scheduleSet,
    () => db.transaction(() async {
      final set = setId ?? await _defaultScheduleSetId();
      if (setId != null) {
        final rows = await _select(
          'SELECT enabled FROM schedule_sets WHERE id = ? AND deleted_on IS NULL AND $_setScope',
          [setId],
        );
        if (rows.isEmpty) throw StateError('Không có thời gian biểu $setId');
        if (rows.first['enabled'] != 1) throw StateError('Thời gian biểu $setId đang tắt');
      }
      return _insert(
        'INSERT INTO schedules (product_id, time_of_day, servings, valid_from, valid_to, weekdays, anytime, remind, set_id) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [productId, timeOfDay, servings, validFrom, validTo, weekdays, anytime ? 1 : 0, remind ? 1 : 0, set],
      );
    }),
  );

  /// Mã thời gian biểu cho lịch mới khi không chỉ định: cái đang bật đầu tiên; chưa có thì tạo thời gian biểu mặc định.
  Future<int> _defaultScheduleSetId() async {
    final rows = await _select(
      'SELECT id FROM schedule_sets WHERE deleted_on IS NULL AND enabled = 1 AND $_setScope ORDER BY id LIMIT 1',
    );
    if (rows.isNotEmpty) return rows.first['id']! as int;
    // Người nhà luôn có đúng một thời gian biểu, tạo khi thêm người.
    if (memberId != null) throw StateError('Người nhà $memberId không có thời gian biểu');
    return _insert('INSERT INTO schedule_sets (name, enabled, created_at) VALUES (?, 1, ?)', [
      await _freeScheduleSetName(defaultScheduleSetName),
      dayKey(_now()),
    ]);
  }

  /// [base], hoặc "[base] 2", "[base] 3"… khi đã có thời gian biểu chưa xóa trùng tên.
  Future<String> _freeScheduleSetName(String base) async {
    final taken = {
      for (final r in await _select('SELECT name FROM schedule_sets WHERE deleted_on IS NULL AND member_id IS NULL'))
        (r['name']! as String).toLowerCase(),
    };
    var name = base;
    for (var n = 2; taken.contains(name.toLowerCase()); n++) {
      name = '$base $n';
    }
    return name;
  }

  /// Sửa lịch: đóng dòng cũ, mở dòng mới. Có hiệu lực từ [today] nếu hôm nay chưa
  /// đánh dấu lần nào của lịch cũ; nếu đã đánh dấu thì từ ngày mai.
  @override
  Future<ScheduleChange> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  }) => _guard(
    writes: JournalWrites.schedule,
    () => db.transaction(() async {
      final rows = await _select('SELECT * FROM schedules WHERE id = ?', [id]);
      if (rows.isEmpty) throw StateError('Không có lịch $id');
      final old = rows.first;
      final marked = (await _select('SELECT 1 FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
        id,
        today,
      ])).isNotEmpty;
      var from = marked ? nextDay(today) : today;
      final oldFrom = old['valid_from']! as String;
      if (from.compareTo(oldFrom) < 0) from = oldFrom;
      final oldTo = old['valid_to'] as String?;
      if (oldTo != null && oldTo.compareTo(from) <= 0) throw StateError('Lịch $id đã đóng');
      await _update('UPDATE schedules SET valid_to = ? WHERE id = ?', [from, id]);
      final newId = await _insert(
        'INSERT INTO schedules (product_id, time_of_day, servings, valid_from, valid_to, weekdays, anytime, remind, set_id) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          old['product_id'],
          timeOfDay ?? old['time_of_day'],
          servings ?? _d(old['servings']),
          from,
          end == null ? oldTo : end.validTo,
          weekdays ?? old['weekdays'],
          (anytime ?? (old['anytime'] == 1)) ? 1 : 0,
          (remind ?? (old['remind'] == 1)) ? 1 : 0,
          old['set_id'],
        ],
      );
      return ScheduleChange(newId, from);
    }),
  );

  /// Kết thúc lịch (không xóa dòng cũ để giữ lịch sử). Có hiệu lực từ [today]
  /// nếu hôm nay chưa đánh dấu; ngược lại từ ngày mai. Trả ngày lịch hết hiệu lực (đã kết thúc thì ngày đã ghi).
  @override
  Future<String> endSchedule(int id, {required String today}) => _guard(
    writes: JournalWrites.schedule,
    () => db.transaction(() async {
      final rows = await _select('SELECT * FROM schedules WHERE id = ?', [id]);
      if (rows.isEmpty) throw StateError('Không có lịch $id');
      final old = rows.first;
      final closed = old['valid_to'] as String?;
      final marked = (await _select('SELECT 1 FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
        id,
        today,
      ])).isNotEmpty;
      var to = marked ? nextDay(today) : today;
      final oldFrom = old['valid_from']! as String;
      if (to.compareTo(oldFrom) < 0) to = oldFrom;
      // Lịch đã đóng sớm hơn thì giữ; đóng muộn hơn (lịch một lần) thì rút lại.
      if (closed != null && closed.compareTo(to) <= 0) return closed;
      await _update('UPDATE schedules SET valid_to = ? WHERE id = ?', [to, id]);
      return to;
    }),
  );

  /// Các dòng lịch có hiệu lực trong [day] (khoảng [valid_from, valid_to)).
  @override
  Future<List<Schedule>> schedulesOn(String day) => _guard(
    () async => [
      for (final s in await _schedulesWhere('valid_from <= ? AND (valid_to IS NULL OR valid_to > ?)', [day, day]))
        if (weekdayMaskHas(s.weekdays, day)) s,
    ],
  );

  @override
  Future<List<Schedule>> schedulesFrom(String day) =>
      _guard(() async => _schedulesWhere('valid_to IS NULL OR valid_to > ?', [day], withBreak: true));

  @override
  Future<List<Schedule>> suspendedSchedules() => _guard(() async => _schedulesWhere('suspended = 1', []));

  /// Có lịch giống hệt (sản phẩm, giờ, lượng, các thứ) đã kết thúc trước ngày nó bắt đầu. Tạm dừng ghi đúng như vậy:
  /// lịch cũ kết thúc, bản sao bắt đầu sau quãng nghỉ. Lịch kết thúc vì tắt cả thời gian biểu thì không phải tạm dừng.
  static String _afterBreak(String setIds) =>
      'EXISTS (SELECT 1 FROM schedules e WHERE e.product_id = s.product_id AND e.time_of_day = s.time_of_day '
      'AND e.servings = s.servings AND e.weekdays = s.weekdays AND e.anytime = s.anytime AND e.suspended = 0 '
      'AND e.valid_to < s.valid_from AND e.set_id IN $setIds)';

  /// Lịch thỏa [where] trong các thời gian biểu [setIds] (mặc định của phạm vi này: chủ máy, hay một người nhà).
  Future<List<Schedule>> _schedulesWhere(
    String where,
    List<Object?> args, {
    bool withBreak = false,
    String? setIds,
  }) async {
    final ids = setIds ?? _setIds;
    return [
      for (final r in await _select(
        'SELECT s.*, ${withBreak ? _afterBreak(ids) : '0'} AS after_break FROM schedules s '
        'WHERE ($where) AND s.set_id IN $ids ORDER BY time_of_day, id',
        args,
      ))
        Schedule(
          r['id']! as int,
          r['product_id']! as int,
          r['time_of_day']! as int,
          _d(r['servings']),
          r['valid_from']! as String,
          r['valid_to'] as String?,
          weekdays: r['weekdays']! as int,
          anytime: r['anytime'] == 1,
          remind: r['remind'] == 1,
          setId: r['set_id']! as int,
          suspended: r['suspended'] == 1,
          suspendedTo: r['suspended_to'] as String?,
          afterBreak: r['after_break'] == 1,
        ),
    ];
  }

  // ---- Thời gian biểu (đặc tả timetables) ----

  @override
  Future<List<ScheduleSet>> scheduleSets() => _guard(
    () async => [
      for (final r in await _select('SELECT * FROM schedule_sets WHERE deleted_on IS NULL AND $_setScope ORDER BY id'))
        ScheduleSet(r['id']! as int, r['name']! as String, enabled: r['enabled'] == 1),
    ],
  );

  /// Tên đã cắt khoảng trắng; `ArgumentError` khi trống hay quá 40 ký tự, `StateError` khi trùng tên một thời gian biểu
  /// chưa xóa khác ([exceptId] là chính nó khi đổi tên).
  Future<String> _checkedScheduleSetName(String raw, {int? exceptId}) async {
    final name = raw.trim();
    if (name.isEmpty || name.runes.length > 40) throw ArgumentError.value(raw, 'name', 'Tên từ 1 đến 40 ký tự');
    final dup = await _select(
      'SELECT 1 FROM schedule_sets WHERE deleted_on IS NULL AND member_id IS NULL AND lower(name) = ? AND id != ?',
      [name.toLowerCase(), exceptId ?? -1],
    );
    if (dup.isNotEmpty) throw StateError('Tên "$name" đã có');
    return name;
  }

  /// Ngày một lịch kết thúc khi đóng cả thời gian biểu từ [today]: **luôn từ hôm nay**, kể cả giờ đã đánh dấu (lần uống
  /// đã ghi nằm ở Nhật ký, không phụ thuộc lịch); chưa bắt đầu thì đóng ở ngày bắt đầu; null khi lịch không cần đóng
  /// (đã kết thúc sớm hơn hay cùng ngày đó).
  static String? _endDayFor(Map<String, Object?> row, String today) {
    final closed = row['valid_to'] as String?;
    var to = today;
    final from = row['valid_from']! as String;
    if (to.compareTo(from) < 0) to = from;
    if (closed != null && closed.compareTo(to) <= 0) return null;
    return to;
  }

  /// Ngày sớm nhất một lịch [row] được lập lại khi chép hay bật lại từ [today]: ngày mai nếu lịch đó đã có lần đánh dấu
  /// hôm nay (tránh uống hai lần cùng giờ trong ngày), ngược lại hôm nay.
  Future<String> _restartDay(Map<String, Object?> row, String today) async {
    final marked = (await _select('SELECT 1 FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
      row['id'],
      today,
    ])).isNotEmpty;
    return marked ? nextDay(today) : today;
  }

  Future<List<Map<String, Object?>>> _openRowsOf(int setId, String today) => _select(
    'SELECT * FROM schedules WHERE set_id = ? AND suspended = 0 AND (valid_to IS NULL OR valid_to > ?) '
    'ORDER BY time_of_day, id',
    [setId, today],
  );

  @override
  Future<int> createScheduleSet(String name, {int? copyFrom, required String today}) => _guard(
    writes: JournalWrites.scheduleSet,
    () => db.transaction(() async {
      final checked = await _checkedScheduleSetName(name);
      final id = await _insert('INSERT INTO schedule_sets (name, enabled, created_at) VALUES (?, 1, ?)', [
        checked,
        today,
      ]);
      if (copyFrom != null) {
        final src = await _select('SELECT enabled FROM schedule_sets WHERE id = ? AND deleted_on IS NULL', [copyFrom]);
        if (src.isEmpty) throw StateError('Không có thời gian biểu $copyFrom');
        // Nguồn đang tắt thì chép các lịch bị tắt của nó (ngày kết thúc ban đầu); đang bật thì chép lịch đang mở.
        final rows = src.first['enabled'] == 1
            ? await _openRowsOf(copyFrom, today)
            : await _select('SELECT * FROM schedules WHERE set_id = ? AND suspended = 1 ORDER BY time_of_day, id', [
                copyFrom,
              ]);
        for (final r in rows) {
          final end = src.first['enabled'] == 1 ? r['valid_to'] as String? : r['suspended_to'] as String?;
          final from = _laterDay(await _restartDay(r, today), r['valid_from']! as String);
          await _copyScheduleRow(r, setId: id, from: from, to: end);
        }
      }
      // Chỉ một thời gian biểu chạy: cái mới chạy, cái đang chạy trước đó tắt (sau khi đã chép xong từ nó).
      await _disableOtherScheduleSets(id, today);
      return id;
    }),
  );

  /// Tắt mọi thời gian biểu đang bật trừ [exceptId] (chỉ một thời gian biểu chạy tại một thời điểm).
  Future<void> _disableOtherScheduleSets(int exceptId, String today) async {
    for (final r in await _select(
      'SELECT id FROM schedule_sets WHERE deleted_on IS NULL AND enabled = 1 AND id != ? AND $_setScope',
      [exceptId],
    )) {
      await _disableScheduleSet(r['id']! as int, today);
    }
  }

  /// Tắt [id]: mọi lịch đang mở hoặc sắp bắt đầu kết thúc từ [today] và được đánh dấu bị tắt.
  Future<void> _disableScheduleSet(int id, String today) async {
    for (final r in await _openRowsOf(id, today)) {
      final to = _endDayFor(r, today);
      if (to == null) continue;
      await _update('UPDATE schedules SET valid_to = ?, suspended = 1, suspended_to = ? WHERE id = ?', [
        to,
        r['valid_to'],
        r['id'],
      ]);
    }
    await _update('UPDATE schedule_sets SET enabled = 0 WHERE id = ?', [id]);
  }

  /// Bật [id] từ [today]. Lịch bị tắt cùng ngày (hoặc chưa bắt đầu) thì **trả đúng lịch cũ**: mở lại chính dòng đó với ngày
  /// kết thúc ban đầu, nên tắt rồi bật lại trong ngày không đổi gì (giờ đã đánh dấu vẫn "đã uống"). Lịch bị tắt từ ngày
  /// trước thì lập lịch mới từ [today]. Lịch đã hết hạn hay của sản phẩm đã lưu trữ thì bỏ.
  Future<void> _enableScheduleSet(int id, String today) async {
    for (final r in await _select('SELECT * FROM schedules WHERE set_id = ? AND suspended = 1 ORDER BY id', [id])) {
      final closedOn = r['valid_to'] as String?;
      final end = r['suspended_to'] as String?;
      if (closedOn != null && closedOn.compareTo(today) >= 0) {
        final alive = end == null || end.compareTo(_laterDay(today, r['valid_from']! as String)) > 0;
        if (alive && await _productUsable(r['product_id'])) {
          await _update('UPDATE schedules SET valid_to = ?, suspended = 0, suspended_to = NULL WHERE id = ?', [
            end,
            r['id'],
          ]);
          continue;
        }
      } else {
        await _copyScheduleRow(r, setId: id, from: today, to: end);
      }
      await _update('UPDATE schedules SET suspended = 0, suspended_to = NULL WHERE id = ?', [r['id']]);
    }
    await _update('UPDATE schedule_sets SET enabled = 1 WHERE id = ?', [id]);
  }

  /// Sản phẩm còn dùng được (có và chưa lưu trữ).
  Future<bool> _productUsable(Object? productId) async {
    final product = await _select('SELECT archived FROM products WHERE id = ?', [productId]);
    return product.isNotEmpty && product.first['archived'] != 1;
  }

  /// Chép dòng lịch [row] vào thời gian biểu [setId] từ [from] tới [to]; bỏ qua nếu sản phẩm đã lưu trữ hay lịch đã hết
  /// hạn trước [from]. Trả true khi có chép.
  Future<bool> _copyScheduleRow(
    Map<String, Object?> row, {
    required int setId,
    required String from,
    String? to,
  }) async {
    if (to != null && to.compareTo(from) <= 0) return false;
    if (!await _productUsable(row['product_id'])) return false;
    await _insert(
      'INSERT INTO schedules (product_id, time_of_day, servings, valid_from, valid_to, weekdays, anytime, remind, set_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        row['product_id'],
        row['time_of_day'],
        _d(row['servings']),
        from,
        to,
        row['weekdays'],
        row['anytime'],
        row['remind'],
        setId,
      ],
    );
    return true;
  }

  static String _laterDay(String a, String b) => a.compareTo(b) >= 0 ? a : b;

  @override
  Future<void> renameScheduleSet(int id, String name) => _guard(
    writes: JournalWrites.scheduleSetName,
    () => db.transaction(() async {
      final exists = await _select('SELECT 1 FROM schedule_sets WHERE id = ? AND deleted_on IS NULL', [id]);
      if (exists.isEmpty) throw StateError('Không có thời gian biểu $id');
      await _update('UPDATE schedule_sets SET name = ? WHERE id = ?', [
        await _checkedScheduleSetName(name, exceptId: id),
        id,
      ]);
    }),
  );

  @override
  Future<void> setScheduleSetEnabled(int id, bool enabled, {required String today}) => _guard(
    writes: JournalWrites.scheduleSet,
    () => db.transaction(() async {
      final rows = await _select('SELECT enabled FROM schedule_sets WHERE id = ? AND deleted_on IS NULL', [id]);
      if (rows.isEmpty) throw StateError('Không có thời gian biểu $id');
      if ((rows.first['enabled'] == 1) == enabled) return;
      if (!enabled) {
        await _disableScheduleSet(id, today);
      } else {
        // Chỉ một thời gian biểu chạy: bật cái này thì cái đang chạy (nếu có) tự tắt.
        await _disableOtherScheduleSets(id, today);
        await _enableScheduleSet(id, today);
      }
    }),
  );

  @override
  Future<ScheduleSetDeletion> deleteScheduleSet(int id, {required String today}) => _guard(
    writes: JournalWrites.scheduleSet,
    () => db.transaction(() async {
      final rows = await _select('SELECT enabled FROM schedule_sets WHERE id = ? AND deleted_on IS NULL', [id]);
      if (rows.isEmpty) throw StateError('Không có thời gian biểu $id');
      final undo = <({int scheduleId, String? previousValidTo, bool wasSuspended, String? suspendedTo})>[];
      for (final r in await _select(
        'SELECT * FROM schedules WHERE set_id = ? AND (suspended = 1 OR valid_to IS NULL OR valid_to > ?)',
        [id, today],
      )) {
        final sid = r['id']! as int;
        final suspended = r['suspended'] == 1;
        final to = suspended ? null : _endDayFor(r, today);
        if (!suspended && to == null) continue;
        undo.add((
          scheduleId: sid,
          previousValidTo: r['valid_to'] as String?,
          wasSuspended: suspended,
          suspendedTo: r['suspended_to'] as String?,
        ));
        if (suspended) {
          await _update('UPDATE schedules SET suspended = 0, suspended_to = NULL WHERE id = ?', [sid]);
        } else {
          await _update('UPDATE schedules SET valid_to = ? WHERE id = ?', [to, sid]);
        }
      }
      await _update('UPDATE schedule_sets SET deleted_on = ? WHERE id = ?', [today, id]);
      return ScheduleSetDeletion(id, rows.first['enabled'] == 1, undo);
    }),
  );

  @override
  Future<void> undoDeleteScheduleSet(ScheduleSetDeletion deletion) => _guard(
    writes: JournalWrites.scheduleSet,
    () => db.transaction(() async {
      final rows = await _select('SELECT 1 FROM schedule_sets WHERE id = ? AND deleted_on IS NOT NULL', [
        deletion.setId,
      ]);
      if (rows.isEmpty) return;
      for (final s in deletion.schedules) {
        await _update('UPDATE schedules SET valid_to = ?, suspended = ?, suspended_to = ? WHERE id = ?', [
          s.previousValidTo,
          s.wasSuspended ? 1 : 0,
          s.suspendedTo,
          s.scheduleId,
        ]);
      }
      // Tên có thể đã bị lấy khi chờ Hoàn tác: thêm số cho tới khi không trùng.
      final name =
          (await _select('SELECT name FROM schedule_sets WHERE id = ?', [deletion.setId])).first['name']! as String;
      final free = await _freeScheduleSetName(name);
      await _update('UPDATE schedule_sets SET deleted_on = NULL, name = ? WHERE id = ?', [free, deletion.setId]);
      // Trong lúc chờ Hoàn tác có thể một thời gian biểu khác đã chạy: chỉ một chạy một lúc, nên cái được hoàn tác về
      // trạng thái tắt (giữ lại để bật sau).
      if (deletion.wasEnabled) {
        final others = await _select(
          'SELECT 1 FROM schedule_sets WHERE deleted_on IS NULL AND enabled = 1 AND id != ?',
          [deletion.setId],
        );
        if (others.isNotEmpty) await _disableScheduleSet(deletion.setId, dayKey(_now()));
      }
    }),
  );

  @override
  Future<List<Occurrence>> occurrencesOn(String day) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT * FROM dose_occurrences WHERE day = ? AND schedule_id IN (SELECT id FROM schedules WHERE set_id IN $_setIds)',
        [day],
      ))
        Occurrence(
          r['schedule_id']! as int,
          r['day']! as String,
          OccurrenceStatus.values.byName(r['status']! as String),
          r['dose_entry_id'] as int?,
        ),
    ],
  );

  @override
  Future<List<Occurrence>> occurrencesBetween(String fromDay, String toDay) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT * FROM dose_occurrences WHERE day >= ? AND day <= ? '
        'AND schedule_id IN (SELECT id FROM schedules WHERE set_id IN $_setIds) ORDER BY day, schedule_id',
        [fromDay, toDay],
      ))
        Occurrence(
          r['schedule_id']! as int,
          r['day']! as String,
          OccurrenceStatus.values.byName(r['status']! as String),
          r['dose_entry_id'] as int?,
        ),
    ],
  );

  /// [Bỏ qua] một lần theo lịch.
  @override
  Future<void> skipOccurrence(OccurrenceRef o) => _guard(
    writes: JournalWrites.occurrence,
    () => db.transaction(() async {
      final rows = await _select('SELECT status FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
        o.scheduleId,
        o.day,
      ]);
      if (rows.isNotEmpty && rows.first['status'] == 'taken') {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
      await _insert(
        'INSERT INTO dose_occurrences (schedule_id, day, status, dose_entry_id, updated_at) '
        "VALUES (?, ?, 'skipped', NULL, ?) "
        'ON CONFLICT (schedule_id, day) DO UPDATE SET updated_at = excluded.updated_at',
        [o.scheduleId, o.day, _nowMs],
      );
    }),
  );

  /// Bỏ đánh dấu, về "Chưa đánh dấu". Lần đã uống thì xóa lần uống và trả kho.
  @override
  Future<void> clearOccurrence(OccurrenceRef o) => _guard(
    writes: JournalWrites.dose,
    () => db.transaction(() async {
      final rows = await _select('SELECT dose_entry_id FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
        o.scheduleId,
        o.day,
      ]);
      if (rows.isEmpty) return;
      final doseId = rows.first['dose_entry_id'] as int?;
      if (doseId != null) {
        await _deleteDoseTx(doseId);
      } else {
        await _update('DELETE FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [o.scheduleId, o.day]);
      }
    }),
  );

  @override
  Future<void> relinkDoseOccurrence(int doseId, OccurrenceRef? newOccurrence) => _guard(
    writes: JournalWrites.occurrence,
    () => db.transaction(() async {
      await _update('DELETE FROM dose_occurrences WHERE dose_entry_id = ?', [doseId]);
      if (newOccurrence != null) {
        final rows = await _select('SELECT status FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
          newOccurrence.scheduleId,
          newOccurrence.day,
        ]);
        if (rows.isNotEmpty && rows.first['status'] == 'taken') {
          throw StateError('Lần này đã đánh dấu đã uống');
        }
        await _insert(
          'INSERT INTO dose_occurrences (schedule_id, day, status, dose_entry_id, updated_at) '
          "VALUES (?, ?, 'taken', ?, ?) "
          "ON CONFLICT (schedule_id, day) DO UPDATE SET status = 'taken', "
          'dose_entry_id = excluded.dose_entry_id, updated_at = excluded.updated_at',
          [newOccurrence.scheduleId, newOccurrence.day, doseId, _nowMs],
        );
      }
    }),
  );

  // ---------------------------------------------------------------- lần uống

  /// Hộp của sản phẩm theo thứ tự thêm (đưa vào [planStockDeduction]); [includeEmpty]: cả hộp đã hết.
  Future<List<StockBox>> _boxesOf(int productId, {bool includeEmpty = false}) async => [
    for (final b in await _select(
      'SELECT id, remaining, expiry_month FROM boxes WHERE product_id = ?${includeEmpty ? '' : ' AND remaining > 0'} '
      'ORDER BY added_at, id',
      [productId],
    ))
      StockBox(b['id']! as int, productId, _d(b['remaining']), b['expiry_month'] as String?),
  ];

  /// Ghi lần uống. Luôn ghi và luôn tính vào giới hạn; kho chỉ ảnh hưởng việc trừ.
  /// Trừ hộp còn hạn hết hạn sớm nhất trước; chỉ còn hộp hết hạn thì theo
  /// [DoseInput.expiredBoxes]; số còn không bao giờ âm.
  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    checkLinesWritable(d.lines);
    if (d.servings <= 0) throw ArgumentError.value(d.servings, 'servings');
    return _guard(writes: JournalWrites.dose, () => db.transaction<DoseResult>(() => _recordDoseTx(d)));
  }

  /// Thân của [recordDose], chạy trong giao dịch của người gọi. Phạm vi người nhà: lần uống mang `member_id`, không có
  /// dòng chất (không vào lượng nạp, cảnh báo của chủ máy).
  Future<DoseResult> _recordDoseTx(DoseInput d) async {
    final (ms, tz, day) = _when(d.at);
    final deductions = <BoxDeduction>[];
    var shortfall = 0.0;
    var noBoxes = false;
    if (d.productId != null && d.deductStock) {
      final product = await _product(d.productId!);
      final boxes = await _boxesOf(d.productId!, includeEmpty: true);
      noBoxes = boxes.isEmpty;
      final plan = planStockDeduction(
        boxes: boxes,
        need: doseUnits(d.servings, product.unitsPerServing),
        at: d.at,
        choice: d.expiredBoxes,
      );
      switch (plan) {
        case StockPlanNeedsChoice():
          return const NeedsExpiredChoice();
        case StockPlanReady(deductions: final planned, shortfall: final short):
          for (final x in planned) {
            await _adjustBox(x.boxId, -x.amount, ms);
            deductions.add(x);
          }
          shortfall = short;
      }
    }
    final id = await _insert(
      'INSERT INTO dose_entries (at, tz_offset, day, product_id, name, kind, servings, pack_version, member_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [ms, tz, day, d.productId, d.name, _doseKindDb(d.kind), d.servings, d.packVersion, memberId],
    );
    if (memberId == null) await _insertLines(d.lines, doseId: id, day: day);
    for (final x in deductions) {
      await _insert('INSERT INTO dose_box_deductions (dose_entry_id, box_id, amount) VALUES (?, ?, ?)', [
        id,
        x.boxId,
        x.amount,
      ]);
    }
    final o = d.occurrence;
    if (o != null) {
      final rows = await _select('SELECT status FROM dose_occurrences WHERE schedule_id = ? AND day = ?', [
        o.scheduleId,
        o.day,
      ]);
      if (rows.isNotEmpty && rows.first['status'] == 'taken') {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
      await _insert(
        'INSERT INTO dose_occurrences (schedule_id, day, status, dose_entry_id, updated_at) '
        "VALUES (?, ?, 'taken', ?, ?) "
        "ON CONFLICT (schedule_id, day) DO UPDATE SET status = 'taken', "
        'dose_entry_id = excluded.dose_entry_id, updated_at = excluded.updated_at',
        [o.scheduleId, o.day, id, _nowMs],
      );
    }
    return DoseRecorded(id, shortfall, noBoxes: noBoxes && shortfall > 0);
  }

  Future<void> _deleteDoseTx(int id) async {
    for (final r in await _select('SELECT box_id, amount FROM dose_box_deductions WHERE dose_entry_id = ?', [id])) {
      await _adjustBox(r['box_id'], _d(r['amount']), _nowMs);
    }
    // Dòng chất, dòng trừ kho, trạng thái lần theo lịch xóa theo khóa ngoại.
    await _update('DELETE FROM dose_entries WHERE id = ?', [id]);
  }

  /// Xóa, Hoàn tác: trả kho đúng các hộp đã trừ, bỏ đánh dấu lần theo lịch.
  @override
  Future<void> deleteDose(int id) => _guard(writes: JournalWrites.dose, () => db.transaction(() => _deleteDoseTx(id)));

  /// Đổi giờ, ngày của lần uống; các dòng chất đổi `day` cùng giao dịch.
  @override
  Future<void> moveDose(int id, DateTime at) => _guard(
    writes: JournalWrites.moveDose,
    () => db.transaction(() async {
      final (ms, tz, day) = _when(at);
      await _update('UPDATE dose_entries SET at = ?, tz_offset = ?, day = ? WHERE id = ?', [ms, tz, day, id]);
      await _update('UPDATE intake_lines SET day = ? WHERE dose_entry_id = ?', [day, id]);
    }),
  );

  @override
  Future<DoseResult> updateDose(UpdateDoseInput input) async {
    checkLinesWritable(input.lines);
    if (input.servings <= 0) {
      throw ArgumentError.value(input.servings, 'servings');
    }
    return _guard(
      writes: JournalWrites.updateDose,
      () => db.transaction<DoseResult>(() async {
        final rows = await _select('SELECT * FROM dose_entries WHERE id = ?', [input.doseId]);
        if (rows.isEmpty) throw StateError('Không có lần uống ${input.doseId}');
        final old = rows.first;
        final productId = old['product_id'] as int?;
        final oldDeductions = await _select('SELECT box_id, amount FROM dose_box_deductions WHERE dose_entry_id = ?', [
          input.doseId,
        ]);

        // Chỉ đổi số lượng thì mới tính lại kho; đổi giờ, tên hay dòng chất giữ nguyên phần đã trừ (chủ dự án chốt
        // 17/12/2026): hộp thêm sau lần uống là số người dùng vừa đếm, không trừ thêm vì một lần sửa giờ.
        final stockUnchanged = (_d(old['servings']) - input.servings).abs() < 1e-9;
        // Kế hoạch trừ trên kho đã trả lại phần của lần cũ; cần hỏi thì dừng trước mọi thay đổi.
        var newDeductions = const <BoxDeduction>[];
        var shortfall = 0.0;
        var noBoxes = false;
        if (productId != null && !stockUnchanged) {
          final boxes = await _boxesOf(productId, includeEmpty: true);
          noBoxes = boxes.isEmpty;
          final product = await _product(productId);
          final restored = [for (final r in oldDeductions) BoxDeduction(r['box_id']! as int, -_d(r['amount']))];
          final plan = planStockDeduction(
            boxes: applyStockDeductions(boxes, restored),
            need: doseUnits(input.servings, product.unitsPerServing),
            at: input.at,
            choice: input.expiredBoxes,
          );
          switch (plan) {
            case StockPlanNeedsChoice():
              return const NeedsExpiredChoice();
            case StockPlanReady(:final deductions, shortfall: final short):
              newDeductions = deductions;
              shortfall = short;
          }
        }

        if (!stockUnchanged) {
          final atMs = input.at.toUtc().millisecondsSinceEpoch;
          for (final r in oldDeductions) {
            await _adjustBox(r['box_id'], _d(r['amount']), atMs);
          }
          await _update('DELETE FROM dose_box_deductions WHERE dose_entry_id = ?', [input.doseId]);
          for (final x in newDeductions) {
            await _adjustBox(x.boxId, -x.amount, atMs);
            await _insert('INSERT INTO dose_box_deductions (dose_entry_id, box_id, amount) VALUES (?, ?, ?)', [
              input.doseId,
              x.boxId,
              x.amount,
            ]);
          }
        }

        final (ms, tz, day) = _when(input.at);
        await _update(
          'UPDATE dose_entries SET at = ?, tz_offset = ?, day = ?, name = COALESCE(?, name), servings = ?, pack_version = ? WHERE id = ?',
          [ms, tz, day, input.name, input.servings, input.packVersion, input.doseId],
        );
        await _update('DELETE FROM intake_lines WHERE dose_entry_id = ?', [input.doseId]);
        await _insertLines(input.lines, doseId: input.doseId, day: day);
        return DoseRecorded(input.doseId, shortfall, noBoxes: noBoxes && shortfall > 0);
      }),
    );
  }

  @override
  Future<DoseSnapshot?> doseSnapshot(int id) => _guard(() async {
    final rows = await _select('SELECT day FROM dose_entries WHERE id = ?', [id]);
    if (rows.isEmpty) return null;
    final entry = (await dosesOn(rows.first['day']! as String)).where((d) => d.id == id).firstOrNull;
    if (entry == null) return null;
    final occ = await _select('SELECT schedule_id, day FROM dose_occurrences WHERE dose_entry_id = ?', [id]);
    return DoseSnapshot(
      entry,
      occ.isEmpty ? null : OccurrenceRef(occ.first['schedule_id']! as int, occ.first['day']! as String),
    );
  });

  @override
  Future<void> restoreDose(DoseSnapshot snapshot) {
    final e = snapshot.entry;
    checkLinesWritable(e.lines);
    return _guard(
      writes: JournalWrites.restoreDose,
      () => db.transaction(() async {
        if ((await _select('SELECT 1 FROM dose_entries WHERE id = ?', [e.id])).isEmpty) {
          throw StateError('Không có lần uống ${e.id}');
        }
        for (final r in await _select('SELECT box_id, amount FROM dose_box_deductions WHERE dose_entry_id = ?', [
          e.id,
        ])) {
          await _adjustBox(r['box_id'], _d(r['amount']), e.at.toUtc().millisecondsSinceEpoch);
        }
        await _update('DELETE FROM dose_box_deductions WHERE dose_entry_id = ?', [e.id]);
        for (final x in e.deductions) {
          await _adjustBox(x.boxId, -x.amount, e.at.toUtc().millisecondsSinceEpoch);
          await _insert('INSERT INTO dose_box_deductions (dose_entry_id, box_id, amount) VALUES (?, ?, ?)', [
            e.id,
            x.boxId,
            x.amount,
          ]);
        }
        final (ms, tz, day) = _when(e.at);
        await _update(
          'UPDATE dose_entries SET at = ?, tz_offset = ?, day = ?, name = ?, kind = ?, servings = ?, pack_version = ? '
          'WHERE id = ?',
          [ms, tz, day, e.name, _doseKindDb(e.kind), e.servings, e.packVersion, e.id],
        );
        await _update('DELETE FROM intake_lines WHERE dose_entry_id = ?', [e.id]);
        await _insertLines(e.lines, doseId: e.id, day: day);
        await _update('DELETE FROM dose_occurrences WHERE dose_entry_id = ?', [e.id]);
        final o = snapshot.occurrence;
        if (o != null) {
          await _insert(
            'INSERT INTO dose_occurrences (schedule_id, day, status, dose_entry_id, updated_at) '
            "VALUES (?, ?, 'taken', ?, ?) "
            "ON CONFLICT (schedule_id, day) DO UPDATE SET status = 'taken', "
            'dose_entry_id = excluded.dose_entry_id, updated_at = excluded.updated_at',
            [o.scheduleId, o.day, e.id, _nowMs],
          );
        }
      }),
    );
  }

  @override
  Future<List<DoseEntry>> dosesOn(String day) => dosesBetween(day, day);

  @override
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay) => _guard(() async {
    final lines = await _linesBetween(fromDay, toDay, 'dose_entry_id');
    final deductions = <int, List<BoxDeduction>>{};
    for (final r in await _select(
      'SELECT x.dose_entry_id, x.box_id, x.amount FROM dose_box_deductions x '
      'JOIN dose_entries d ON d.id = x.dose_entry_id WHERE d.day >= ? AND d.day <= ? AND ${_doseScope('d')}',
      [fromDay, toDay],
    )) {
      (deductions[r['dose_entry_id']! as int] ??= []).add(BoxDeduction(r['box_id']! as int, _d(r['amount'])));
    }
    return [
      for (final r in await _select(
        'SELECT * FROM dose_entries WHERE day >= ? AND day <= ? AND ${_doseScope()} ORDER BY day, at, id',
        [fromDay, toDay],
      ))
        DoseEntry(
          id: r['id']! as int,
          at: _at(r['at']),
          day: r['day']! as String,
          productId: r['product_id'] as int?,
          name: r['name'] as String?,
          kind: _doseKind(r['kind']! as String),
          servings: _d(r['servings']),
          packVersion: r['pack_version']! as String,
          lines: List.unmodifiable(lines[r['id']! as int] ?? const <IntakeLine>[]),
          deductions: List.unmodifiable(deductions[r['id']! as int] ?? const <BoxDeduction>[]),
        ),
    ];
  });

  // ---------------------------------------------------------------- nước, buổi tập

  @override
  Future<int> addWater(DateTime at, double ml) {
    final (ms, tz, day) = _when(at);
    return _guard(
      writes: JournalWrites.water,
      () => _insert('INSERT INTO water_entries (at, tz_offset, day, ml) VALUES (?, ?, ?, ?)', [ms, tz, day, ml]),
    );
  }

  @override
  Future<void> updateWater(int id, {required DateTime at, required double ml}) {
    final (ms, tz, day) = _when(at);
    return _guard(
      writes: JournalWrites.waterEdit,
      () => db.transaction(() async {
        // Lần ghi theo lịch dời sang ngày khác (khác ngày cũ lẫn ngày của giờ hẹn): giờ đó trở lại chưa đánh dấu.
        await _update(
          'DELETE FROM water_occurrences WHERE water_entry_id = ? AND day <> ? '
          'AND (SELECT day FROM water_entries WHERE id = ?) <> ?',
          [id, day, id, day],
        );
        await _update('UPDATE water_entries SET at = ?, tz_offset = ?, day = ?, ml = ? WHERE id = ?', [
          ms,
          tz,
          day,
          ml,
          id,
        ]);
      }),
    );
  }

  /// Dấu đã uống trỏ tới lần nước mất theo khóa ngoại.
  @override
  Future<void> deleteWater(int id) =>
      _guard(writes: JournalWrites.waterEdit, () => _update('DELETE FROM water_entries WHERE id = ?', [id]));

  @override
  Future<List<WaterRecord>> waterOn(String day) => waterBetween(day, day);

  @override
  Future<List<WaterRecord>> waterBetween(String fromDay, String toDay) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT w.*, EXISTS (SELECT 1 FROM water_occurrences o WHERE o.water_entry_id = w.id) AS scheduled '
        'FROM water_entries w WHERE w.day >= ? AND w.day <= ? ORDER BY w.day, w.at, w.id',
        [fromDay, toDay],
      ))
        WaterRecord(r['id']! as int, _at(r['at']), _d(r['ml']), scheduled: r['scheduled'] == 1),
    ],
  );

  @override
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay}) => _guard(() async {
    final range = [fromDay ?? '0000-00-00', toDay ?? '9999-99-99'];
    const tables = ['food_entries', 'dose_entries', 'water_entries', 'workout_entries'];
    // Lần uống của người nhà không phải mục nhật ký của chủ máy.
    final days = [
      for (final t in tables)
        'SELECT day FROM $t WHERE day >= ? AND day <= ?${t == 'dose_entries' ? ' AND member_id IS NULL' : ''}',
    ].join(' UNION ');
    final rows = await _select('SELECT COUNT(*) AS n FROM ($days LIMIT ?)', [for (final _ in tables) ...range, atMost]);
    return rows.first['n']! as int;
  });

  @override
  Future<double?> lastWaterMl() => _guard(() async {
    final rows = await _select('SELECT ml FROM water_entries ORDER BY at DESC, id DESC LIMIT 1');
    return rows.isEmpty ? null : _d(rows.first['ml']);
  });

  // ---------------------------------------------------------------- thời gian biểu uống nước (đặc tả water-schedule)

  @override
  Future<WaterSchedule?> waterSchedule() => _guard(() async {
    final rows = await _select('SELECT enabled FROM water_schedule WHERE id = 1');
    if (rows.isEmpty) return null;
    return WaterSchedule(enabled: rows.single['enabled'] == 1, slots: await _waterSlots());
  });

  Future<List<WaterSlot>> _waterSlots() async => [
    for (final r in await _select('SELECT * FROM water_slots ORDER BY time_of_day'))
      WaterSlot(r['id']! as int, r['time_of_day']! as int, _d(r['ml']), r['starts_on']! as String),
  ];

  static WaterOccurrence _waterOccurrence(Map<String, Object?> r) => WaterOccurrence(
    r['slot_id']! as int,
    r['day']! as String,
    OccurrenceStatus.values.byName(r['status']! as String),
    r['water_entry_id'] as int?,
  );

  Future<bool> _hasWaterSchedule() async => (await _select('SELECT 1 FROM water_schedule WHERE id = 1')).isNotEmpty;

  Future<void> _insertWaterSlots(List<WaterSlotInput> slots, DateTime now) async {
    for (final s in slots) {
      await _insert('INSERT INTO water_slots (time_of_day, ml, starts_on) VALUES (?, ?, ?)', [
        s.timeOfDay,
        s.ml,
        waterSlotStartsOn(s.timeOfDay, now),
      ]);
    }
  }

  @override
  Future<void> createWaterSchedule(List<WaterSlotInput> slots, {required DateTime now}) async {
    checkWaterSlotInputs(slots);
    await _guard(
      writes: JournalWrites.waterSchedule,
      () => db.transaction(() async {
        if (await _hasWaterSchedule()) throw StateError('Đã có thời gian biểu uống nước');
        await _insert('INSERT INTO water_schedule (id, enabled) VALUES (1, 1)', const []);
        await _insertWaterSlots(slots, now);
      }),
    );
  }

  @override
  Future<void> replaceWaterSlots(List<WaterSlotInput> slots, {required DateTime now}) async {
    checkWaterSlotInputs(slots);
    await _guard(
      writes: JournalWrites.waterSlots,
      () => db.transaction(() async {
        if (!await _hasWaterSchedule()) throw StateError('Chưa có thời gian biểu uống nước');
        // Dấu của các giờ cũ mất theo khóa ngoại; lần nước đã ghi giữ nguyên. Có WHERE để SQLite xóa từng dòng (update
        // hook thấy), không xóa nhanh cả bảng.
        await _update('DELETE FROM water_slots WHERE id > 0', const []);
        await _insertWaterSlots(slots, now);
      }),
    );
  }

  @override
  Future<void> setWaterScheduleEnabled(bool enabled, {required DateTime now}) => _guard(
    writes: JournalWrites.waterSchedule,
    () => db.transaction(() async {
      final rows = await _select('SELECT enabled FROM water_schedule WHERE id = 1');
      if (rows.isEmpty) throw StateError('Chưa có thời gian biểu uống nước');
      if ((rows.single['enabled'] == 1) == enabled) return;
      if (enabled) {
        // Giờ đã qua mà hôm nay chưa đánh dấu thì tính từ ngày mai.
        final local = now.toLocal();
        final today = dayKey(local);
        await _update(
          'UPDATE water_slots SET starts_on = ? WHERE time_of_day < ? AND starts_on <= ? '
          'AND id NOT IN (SELECT slot_id FROM water_occurrences WHERE day = ?)',
          [nextDay(today), local.hour * 60 + local.minute, today, today],
        );
      }
      await _update('UPDATE water_schedule SET enabled = ? WHERE id = 1', [enabled]);
    }),
  );

  @override
  Future<int> addWaterSlot(int timeOfDay, double ml, {required DateTime now}) async {
    checkWaterSlot(timeOfDay, ml);
    return _guard(
      writes: JournalWrites.waterSlot,
      () => db.transaction(() async {
        if (!await _hasWaterSchedule()) throw StateError('Chưa có thời gian biểu uống nước');
        final times = [for (final r in await _select('SELECT time_of_day FROM water_slots')) r['time_of_day']];
        if (times.length >= maxWaterSlots) throw StateError('Đã đủ $maxWaterSlots giờ');
        if (times.contains(timeOfDay)) throw StateError('Đã có giờ $timeOfDay');
        return _insert('INSERT INTO water_slots (time_of_day, ml, starts_on) VALUES (?, ?, ?)', [
          timeOfDay,
          ml,
          waterSlotStartsOn(timeOfDay, now),
        ]);
      }),
    );
  }

  @override
  Future<void> updateWaterSlot(int id, {required int timeOfDay, required double ml, required DateTime now}) async {
    checkWaterSlot(timeOfDay, ml);
    await _guard(
      writes: JournalWrites.waterSlot,
      () => db.transaction(() async {
        final rows = await _select('SELECT time_of_day, starts_on FROM water_slots WHERE id = ?', [id]);
        if (rows.isEmpty) throw StateError('Không có giờ uống nước $id');
        final clash = await _select('SELECT 1 FROM water_slots WHERE time_of_day = ? AND id <> ?', [timeOfDay, id]);
        if (clash.isNotEmpty) throw StateError('Đã có giờ $timeOfDay');
        var startsOn = rows.single['starts_on']! as String;
        if (rows.single['time_of_day'] != timeOfDay) {
          final marked = await _select('SELECT 1 FROM water_occurrences WHERE slot_id = ? AND day = ?', [
            id,
            dayKey(now.toLocal()),
          ]);
          if (marked.isEmpty) startsOn = waterSlotStartsOn(timeOfDay, now);
        }
        await _update('UPDATE water_slots SET time_of_day = ?, ml = ?, starts_on = ? WHERE id = ?', [
          timeOfDay,
          ml,
          startsOn,
          id,
        ]);
      }),
    );
  }

  /// Dấu của giờ này mất theo khóa ngoại.
  @override
  Future<void> removeWaterSlot(int id) =>
      _guard(writes: JournalWrites.waterSlots, () => _update('DELETE FROM water_slots WHERE id = ?', [id]));

  @override
  Future<WaterScheduleDeletion?> deleteWaterSchedule() => _guard(
    writes: JournalWrites.deleteWaterSchedule,
    () => db.transaction(() async {
      final rows = await _select('SELECT enabled FROM water_schedule WHERE id = 1');
      if (rows.isEmpty) return null;
      final deletion = WaterScheduleDeletion(
        enabled: rows.single['enabled'] == 1,
        slots: await _waterSlots(),
        occurrences: [
          for (final r in await _select('SELECT * FROM water_occurrences ORDER BY slot_id, day')) _waterOccurrence(r),
        ],
      );
      await _update('DELETE FROM water_slots WHERE id > 0', const []);
      await _update('DELETE FROM water_schedule WHERE id = 1', const []);
      return deletion;
    }),
  );

  @override
  Future<void> undoDeleteWaterSchedule(WaterScheduleDeletion deletion) => _guard(
    writes: JournalWrites.deleteWaterSchedule,
    () => db.transaction(() async {
      if (await _hasWaterSchedule()) throw StateError('Đã có thời gian biểu uống nước');
      await _insert('INSERT INTO water_schedule (id, enabled) VALUES (1, ?)', [deletion.enabled]);
      for (final s in deletion.slots) {
        await _insert('INSERT INTO water_slots (id, time_of_day, ml, starts_on) VALUES (?, ?, ?, ?)', [
          s.id,
          s.timeOfDay,
          s.ml,
          s.startsOn,
        ]);
      }
      for (final o in deletion.occurrences) {
        final entry = o.waterEntryId;
        // Lần nước đã bị xóa trong lúc chờ: bỏ dấu đã uống của nó.
        if (entry != null && (await _select('SELECT 1 FROM water_entries WHERE id = ?', [entry])).isEmpty) continue;
        await _insert(
          'INSERT INTO water_occurrences (slot_id, day, status, water_entry_id, updated_at) VALUES (?, ?, ?, ?, ?)',
          [o.slotId, o.day, o.status.name, entry, _nowMs],
        );
      }
    }),
  );

  @override
  Future<List<WaterOccurrence>> waterOccurrencesOn(String day) => _guard(
    () async => [
      for (final r in await _select('SELECT * FROM water_occurrences WHERE day = ? ORDER BY slot_id', [day]))
        _waterOccurrence(r),
    ],
  );

  @override
  Future<int?> logScheduledWater(int slotId, {required String day, required DateTime at}) {
    final (ms, tz, entryDay) = _when(at);
    return _guard(
      writes: JournalWrites.logScheduledWater,
      () => db.transaction(() async {
        final slot = await _select('SELECT ml FROM water_slots WHERE id = ?', [slotId]);
        if (slot.isEmpty) throw StateError('Không có giờ uống nước $slotId');
        final mark = await _select('SELECT status FROM water_occurrences WHERE slot_id = ? AND day = ?', [slotId, day]);
        if (mark.isNotEmpty && mark.single['status'] == 'taken') return null;
        final id = await _insert('INSERT INTO water_entries (at, tz_offset, day, ml) VALUES (?, ?, ?, ?)', [
          ms,
          tz,
          entryDay,
          _d(slot.single['ml']),
        ]);
        await _update('DELETE FROM water_occurrences WHERE slot_id = ? AND day = ?', [slotId, day]);
        await _insert(
          "INSERT INTO water_occurrences (slot_id, day, status, water_entry_id, updated_at) VALUES (?, ?, 'taken', ?, ?)",
          [slotId, day, id, _nowMs],
        );
        return id;
      }),
    );
  }

  @override
  Future<void> skipWaterSlot(int slotId, String day) => _guard(
    writes: JournalWrites.waterOccurrence,
    () => db.transaction(() async {
      if ((await _select('SELECT 1 FROM water_slots WHERE id = ?', [slotId])).isEmpty) {
        throw StateError('Không có giờ uống nước $slotId');
      }
      // Đã có dấu (đã uống hay đã bỏ qua) thì giữ nguyên.
      await _update(
        'INSERT OR IGNORE INTO water_occurrences (slot_id, day, status, water_entry_id, updated_at) '
        "VALUES (?, ?, 'skipped', NULL, ?)",
        [slotId, day, _nowMs],
      );
    }),
  );

  @override
  Future<void> clearWaterSkip(int slotId, String day) => _guard(
    writes: JournalWrites.waterOccurrence,
    () => _update("DELETE FROM water_occurrences WHERE slot_id = ? AND day = ? AND status = 'skipped'", [slotId, day]),
  );

  /// Cân nặng của hồ sơ lúc ghi buổi tập (đặc tả workout-weight), lấy trong cùng câu `INSERT`; sửa buổi tập giữ số này.
  static const _profileWeight = '(SELECT weight_kg FROM profile WHERE id = 1)';

  @override
  Future<int> addWorkout(DateTime startAt, WorkoutEntry w, {WorkoutPlanSession? plan}) {
    final (ms, tz, day) = _when(startAt);
    return _guard(
      writes: JournalWrites.workout,
      () => _insert(
        'INSERT INTO workout_entries (start_at, tz_offset, day, activity_code, minutes, plan_id, plan_day, weight_kg) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, $_profileWeight)',
        [ms, tz, day, w.activityCode, w.minutes, plan?.planId, plan?.day],
      ),
    );
  }

  @override
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w) {
    final (ms, tz, day) = _when(startAt);
    return _guard(
      writes: JournalWrites.workout,
      // Dời sang ngày khác ngày của buổi theo lịch thì bỏ liên kết (SQLite tính vế phải theo giá trị cũ của dòng).
      () => _update(
        'UPDATE workout_entries SET start_at = ?, tz_offset = ?, day = ?, activity_code = ?, minutes = ?, '
        'plan_id = CASE WHEN plan_day = ? THEN plan_id END, plan_day = CASE WHEN plan_day = ? THEN plan_day END '
        'WHERE id = ?',
        [ms, tz, day, w.activityCode, w.minutes, day, day, id],
      ),
    );
  }

  @override
  Future<void> deleteWorkout(int id) =>
      _guard(writes: JournalWrites.workout, () => _update('DELETE FROM workout_entries WHERE id = ?', [id]));

  @override
  Future<List<WorkoutRecord>> workoutsOn(String day) => workoutsBetween(day, day);

  @override
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay) => _guard(
    () async => [
      // Kèm số của hoạt động tự thêm (kể cả đã ẩn): sửa số calo thì buổi tập cũ tính theo số mới.
      for (final r in await _select(
        'SELECT w.*, c.id AS c_id, c.name AS c_name, c.kcal_per_hour AS c_kcal, c.intensity AS c_intensity, '
        'c.muscle_strengthening AS c_strength, c.aerobic AS c_aerobic FROM workout_entries w '
        "LEFT JOIN custom_activities c ON w.activity_code = '$customActivityCodePrefix' || c.id "
        'WHERE w.day >= ? AND w.day <= ? ORDER BY w.day, w.start_at, w.id',
        [fromDay, toDay],
      ))
        WorkoutRecord(
          r['id']! as int,
          _at(r['start_at']),
          r['day']! as String,
          WorkoutEntry(
            activityCode: r['activity_code']! as String,
            minutes: _d(r['minutes']),
            day: r['day']! as String,
            custom: r['c_id'] == null
                ? null
                : CustomActivityParams(
                    kcalPerHour: r['c_kcal'] == null ? null : _d(r['c_kcal']),
                    intensity: WorkoutIntensity.values.byName(r['c_intensity']! as String),
                    muscleStrengthening: r['c_strength'] == 1,
                    aerobic: r['c_aerobic'] == 1,
                  ),
            weightKg: r['weight_kg'] == null ? null : _d(r['weight_kg']),
          ),
          customName: r['c_name'] as String?,
          plan: r['plan_id'] == null ? null : (planId: r['plan_id']! as int, day: r['plan_day']! as String),
        ),
    ],
  );

  CustomActivity _customActivityOf(Map<String, Object?> r) => CustomActivity(
    id: r['id']! as int,
    name: r['name']! as String,
    kcalPerHour: r['kcal_per_hour'] == null ? null : _d(r['kcal_per_hour']),
    intensity: WorkoutIntensity.values.byName(r['intensity']! as String),
    muscleStrengthening: r['muscle_strengthening'] == 1,
    aerobic: r['aerobic'] == 1,
    archived: r['archived'] == 1,
  );

  @override
  Future<List<CustomActivity>> customActivities({bool includeArchived = false}) => _guard(
    () async => [
      for (final r in await _select(
        includeArchived
            ? 'SELECT * FROM custom_activities ORDER BY id'
            : 'SELECT * FROM custom_activities WHERE archived = 0 ORDER BY id',
      ))
        _customActivityOf(r),
    ],
  );

  /// Giá trị các cột người dùng nhập, theo thứ tự name, kcal_per_hour, intensity, muscle_strengthening, aerobic. Không
  /// tập tăng cơ thì luôn có vận động liên tục: không có hoạt động nào không tính vào đâu cả.
  List<Object?> _customActivityValues(CustomActivityInput input) => [
    input.name.trim(),
    input.kcalPerHour,
    input.intensity.name,
    input.muscleStrengthening ? 1 : 0,
    input.aerobic || !input.muscleStrengthening ? 1 : 0,
  ];

  @override
  Future<int> addCustomActivity(CustomActivityInput input) async {
    checkCustomActivityInput(input);
    return _guard(
      writes: JournalWrites.customActivity,
      () => _insert(
        'INSERT INTO custom_activities (name, kcal_per_hour, intensity, muscle_strengthening, aerobic, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [..._customActivityValues(input), _nowMs],
      ),
    );
  }

  @override
  Future<void> updateCustomActivity(int id, CustomActivityInput input) async {
    checkCustomActivityInput(input);
    return _guard(writes: JournalWrites.customActivity, () async {
      final n = await _update(
        'UPDATE custom_activities SET name = ?, kcal_per_hour = ?, intensity = ?, muscle_strengthening = ?, aerobic = ? '
        'WHERE id = ?',
        [..._customActivityValues(input), id],
      );
      if (n == 0) throw StateError('Không còn hoạt động $id');
    });
  }

  @override
  Future<void> setCustomActivityArchived(int id, bool archived) =>
      _guard(writes: JournalWrites.customActivity, () async {
        final n = await _update('UPDATE custom_activities SET archived = ? WHERE id = ?', [archived ? 1 : 0, id]);
        if (n == 0) throw StateError('Không còn hoạt động $id');
      });

  @override
  Future<List<String>> recentActivityCodes({int limit = 5}) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT activity_code FROM workout_entries GROUP BY activity_code '
        'ORDER BY MAX(start_at) DESC, MAX(id) DESC LIMIT ?',
        [limit],
      ))
        r['activity_code']! as String,
    ],
  );

  @override
  Future<double?> lastWorkoutMinutes(String activityCode) => _guard(() async {
    final rows = await _select(
      'SELECT minutes FROM workout_entries WHERE activity_code = ? ORDER BY start_at DESC, id DESC LIMIT 1',
      [activityCode],
    );
    return rows.isEmpty ? null : _d(rows.first['minutes']);
  });

  // ---------------------------------------------------------------- lịch tập (đặc tả planner, đợt 4)

  Future<List<WorkoutPlan>> _plansWhere(String where, List<Object?> args) async {
    final rows = await _select('SELECT * FROM workout_plans WHERE $where ORDER BY time_of_day, id', args);
    if (rows.isEmpty) return const [];
    final ids = [for (final r in rows) r['id']! as int];
    final items = <int, List<WorkoutPlanItem>>{};
    for (final r in await _select(
      'SELECT * FROM workout_plan_items WHERE plan_id IN (${List.filled(ids.length, '?').join(', ')}) '
      'ORDER BY plan_id, position',
      ids,
    )) {
      (items[r['plan_id']! as int] ??= []).add(
        WorkoutPlanItem(r['activity_code']! as String, _d(r['minutes']).round()),
      );
    }
    return [
      for (final r in rows)
        WorkoutPlan(
          id: r['id']! as int,
          name: r['name'] as String?,
          timeOfDay: r['time_of_day']! as int,
          weekdays: r['weekdays']! as int,
          validFrom: r['valid_from']! as String,
          validTo: r['valid_to'] as String?,
          remind: r['remind'] == 1,
          items: items[r['id']] ?? const [],
          replacedBy: r['replaced_by'] as int?,
        ),
    ];
  }

  @override
  Future<List<WorkoutPlan>> workoutPlansFrom(String day) =>
      _guard(() => _plansWhere('valid_to IS NULL OR valid_to > ?', [day]));

  @override
  Future<List<WorkoutPlanSkip>> workoutPlanSkipsBetween(String fromDay, String toDay) => _guard(
    () async => [
      for (final r in await _select(
        'SELECT plan_id, day FROM workout_plan_skips WHERE day >= ? AND day <= ? ORDER BY day, plan_id',
        [fromDay, toDay],
      ))
        (planId: r['plan_id']! as int, day: r['day']! as String),
    ],
  );

  static String? _planName(String? name) {
    final t = name?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  Future<void> _insertPlanItems(int planId, List<WorkoutPlanItem> items) async {
    for (var i = 0; i < items.length; i++) {
      await _insert('INSERT INTO workout_plan_items (plan_id, position, activity_code, minutes) VALUES (?, ?, ?, ?)', [
        planId,
        i,
        items[i].activityCode,
        items[i].minutes,
      ]);
    }
  }

  Future<int> _insertPlan(WorkoutPlanInput input, {required String validFrom, String? validTo}) async {
    final id = await _insert(
      'INSERT INTO workout_plans (name, time_of_day, weekdays, valid_from, valid_to, remind, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [_planName(input.name), input.timeOfDay, input.weekdays, validFrom, validTo, input.remind ? 1 : 0, _nowMs],
    );
    await _insertPlanItems(id, input.items);
    return id;
  }

  /// Buổi [session] đã đánh dấu: có buổi tập thuộc nó hoặc đã bỏ qua.
  Future<bool> _sessionMarked(WorkoutPlanSession session) async => (await _select(
    'SELECT 1 FROM workout_entries WHERE plan_id = ?1 AND plan_day = ?2 '
    'UNION ALL SELECT 1 FROM workout_plan_skips WHERE plan_id = ?1 AND day = ?2 LIMIT 1',
    [session.planId, session.day],
  )).isNotEmpty;

  /// Lịch có [weekdays] có buổi nào trong `[from, to)` (xét tối đa 7 ngày là đủ mọi thứ trong tuần).
  static bool _anyPlanRunDay(int weekdays, String from, String to) {
    var day = from;
    for (var i = 0; i < 7 && day.compareTo(to) < 0; i++, day = nextDay(day)) {
      if (weekdayMaskHas(weekdays, day)) return true;
    }
    return false;
  }

  Future<Map<String, Object?>> _planRow(int id) async {
    final rows = await _select('SELECT * FROM workout_plans WHERE id = ?', [id]);
    if (rows.isEmpty) throw StateError('Không còn lịch tập $id');
    return rows.single;
  }

  @override
  Future<int> addWorkoutPlan(WorkoutPlanInput input) async {
    checkWorkoutPlanInput(input);
    return _guard(
      writes: JournalWrites.workoutPlan,
      () => db.transaction(() => _insertPlan(input, validFrom: input.validFrom, validTo: input.validTo)),
    );
  }

  @override
  Future<WorkoutPlanChange> updateWorkoutPlan(int id, WorkoutPlanInput input, {required String today}) async {
    checkWorkoutPlanInput(input);
    return _guard(
      writes: JournalWrites.workoutPlan,
      () => db.transaction(() async {
        final old = await _planRow(id);
        final effective = await _sessionMarked((planId: id, day: today)) ? nextDay(today) : today;
        final oldTo = old['valid_to'] as String?;
        if (oldTo != null && oldTo.compareTo(effective) <= 0) throw StateError('Lịch tập $id đã hết');
        final oldFrom = old['valid_from']! as String;
        if (oldFrom.compareTo(effective) >= 0) {
          // Lịch chưa chạy ngày nào trước ngày áp dụng: sửa tại chỗ, giữ ngày bắt đầu.
          final to = input.validTo == null || input.validTo!.compareTo(oldFrom) >= 0 ? input.validTo : oldFrom;
          await _update(
            'UPDATE workout_plans SET name = ?, time_of_day = ?, weekdays = ?, valid_to = ?, remind = ? WHERE id = ?',
            [_planName(input.name), input.timeOfDay, input.weekdays, to, input.remind ? 1 : 0, id],
          );
          await _update('DELETE FROM workout_plan_items WHERE plan_id = ?', [id]);
          await _insertPlanItems(id, input.items);
          return WorkoutPlanChange(id, oldFrom);
        }
        await _update('UPDATE workout_plans SET valid_to = ? WHERE id = ?', [effective, id]);
        final to = input.validTo == null || input.validTo!.compareTo(effective) >= 0 ? input.validTo : effective;
        // Từ ngày áp dụng tới ngày kết thúc không còn buổi nào (buổi hôm nay đã đánh dấu, ngày kết thúc là hôm nay hay
        // không trúng thứ đã chọn): lần sửa chỉ kết thúc lịch cũ sau hôm nay, không thêm lịch rỗng vào danh sách.
        if (to != null && !_anyPlanRunDay(input.weekdays, effective, to)) return WorkoutPlanChange(id, effective);
        final newId = await _insertPlan(input, validFrom: effective, validTo: to);
        await _update('UPDATE workout_plans SET replaced_by = ? WHERE id = ?', [newId, id]);
        return WorkoutPlanChange(newId, effective);
      }),
    );
  }

  @override
  Future<WorkoutPlanDeletion> endWorkoutPlan(int id, {required String today}) => _guard(
    writes: JournalWrites.endWorkoutPlan,
    () => db.transaction(() async {
      final row = await _planRow(id);
      final previous = row['valid_to'] as String?;
      final end = await _sessionMarked((planId: id, day: today)) ? nextDay(today) : today;
      if (previous == null || previous.compareTo(end) > 0) {
        final from = row['valid_from']! as String;
        await _update('UPDATE workout_plans SET valid_to = ? WHERE id = ?', [
          if (from.compareTo(end) > 0) from else end,
          id,
        ]);
      }
      return WorkoutPlanDeletion(id, previous);
    }),
  );

  @override
  Future<void> undoEndWorkoutPlan(WorkoutPlanDeletion deletion) =>
      _guard(writes: JournalWrites.endWorkoutPlan, () async {
        final n = await _update('UPDATE workout_plans SET valid_to = ? WHERE id = ?', [
          deletion.previousValidTo,
          deletion.planId,
        ]);
        if (n == 0) throw StateError('Không còn lịch tập ${deletion.planId}');
      });

  @override
  Future<List<int>?> logWorkoutPlanSession(
    WorkoutPlanSession session, {
    required List<WorkoutPlanItem> items,
    required DateTime startAt,
  }) async {
    if (items.isEmpty) throw ArgumentError.value(items.length, 'items');
    for (final i in items) {
      if (i.minutes < 1 || i.minutes > maxWorkoutPlanMinutes) throw ArgumentError.value(i.minutes, 'minutes');
    }
    final (ms, tz, day) = _when(startAt);
    return _guard(
      writes: JournalWrites.logWorkoutPlanSession,
      () => db.transaction(() async {
        await _planRow(session.planId);
        final done = await _select('SELECT 1 FROM workout_entries WHERE plan_id = ? AND plan_day = ? LIMIT 1', [
          session.planId,
          session.day,
        ]);
        if (done.isNotEmpty) return null;
        await _update('DELETE FROM workout_plan_skips WHERE plan_id = ? AND day = ?', [session.planId, session.day]);
        return [
          for (final i in items)
            await _insert(
              'INSERT INTO workout_entries (start_at, tz_offset, day, activity_code, minutes, plan_id, plan_day, '
              'weight_kg) VALUES (?, ?, ?, ?, ?, ?, ?, $_profileWeight)',
              [ms, tz, day, i.activityCode, i.minutes, session.planId, session.day],
            ),
        ];
      }),
    );
  }

  @override
  Future<void> skipWorkoutPlanSession(WorkoutPlanSession session) => _guard(
    writes: JournalWrites.workoutPlanSkip,
    () => db.transaction(() async {
      await _planRow(session.planId);
      // Đã tập thì giữ nguyên; đã bỏ qua rồi thì thôi.
      await _update(
        'INSERT OR IGNORE INTO workout_plan_skips (plan_id, day, updated_at) SELECT ?1, ?2, ?3 '
        'WHERE NOT EXISTS (SELECT 1 FROM workout_entries WHERE plan_id = ?1 AND plan_day = ?2)',
        [session.planId, session.day, _nowMs],
      );
    }),
  );

  @override
  Future<void> clearWorkoutPlanSkip(WorkoutPlanSession session) => _guard(
    writes: JournalWrites.workoutPlanSkip,
    () => _update('DELETE FROM workout_plan_skips WHERE plan_id = ? AND day = ?', [session.planId, session.day]),
  );

  /// Chờ ghi hiện tại xong, dồn WAL (`TRUNCATE`) và sao chép tệp CSDL sang [dest].
  Future<void> copyTruncatedDbTo(File dest) => _serializeWrite(() async {
    try {
      await db.customSelect('PRAGMA wal_checkpoint(TRUNCATE)').get();
      final dbs = await db.customSelect('PRAGMA database_list').get();
      String? mainPath;
      for (final r in dbs) {
        if (r.data['name'] == 'main') {
          mainPath = r.data['file'] as String?;
          break;
        }
      }
      if (mainPath == null || mainPath.isEmpty) {
        throw const JournalStorageException('NoMainDatabaseFile');
      }
      dest.parent.createSync(recursive: true);
      File(mainPath).copySync(dest.path);
    } on Error {
      rethrow;
    } on Object catch (e) {
      if (e is JournalStorageException) rethrow;
      if (_isFull(e)) throw const StorageFullException();
      throw JournalStorageException(_kind(e));
    }
  });

  @override
  Future<Map<String, Object?>> exportReadableJson() async =>
      jsonDecode((await readableJsonChunks().toList()).join()) as Map<String, Object?>;

  /// Bảng xuất theo thứ tự. Thứ tự sắp `null`: bảng có khóa `id` số nguyên, đọc từng phần theo `id`; còn lại là bảng
  /// nhỏ, đọc một lần.
  static const _readableTables = <(String, String?)>[
    ('meta', null),
    ('consents', null),
    ('profile', null),
    ('settings', null),
    ('products', null),
    ('ingredients', null),
    ('boxes', null),
    ('schedules', null),
    ('schedule_sets', null),
    ('dose_entries', null),
    ('dose_occurrences', 'schedule_id, day'),
    ('dose_box_deductions', 'dose_entry_id, box_id'),
    ('food_entries', null),
    ('custom_foods', null),
    ('custom_food_lines', 'custom_food_id, nutrient_id'),
    ('home_recipes', null),
    ('home_recipe_items', 'recipe_id, position'),
    ('intake_lines', null),
    ('water_entries', null),
    ('water_schedule', null),
    ('water_slots', null),
    ('water_occurrences', 'slot_id, day'),
    ('workout_entries', null),
    ('custom_activities', null),
    ('workout_plans', null),
    ('workout_plan_items', 'plan_id, position'),
    ('workout_plan_skips', 'plan_id, day'),
    ('ui_state', 'key'),
    ('household_members', null),
  ];

  /// Số dòng mỗi lần đọc khi xuất: giữ bộ nhớ và thời gian mỗi khúc nhỏ.
  static const readableChunkRows = 2000;

  @override
  Stream<String> readableJsonChunks() async* {
    final head = jsonEncode({
      'app': 'WholeWell',
      'schemaVersion': currentSchemaVersion,
      'exportedAt': _now().toUtc().toIso8601String(),
    });
    yield '${head.substring(0, head.length - 1)},"tables":{';
    for (var t = 0; t < _readableTables.length; t++) {
      final (name, order) = _readableTables[t];
      yield '${t == 0 ? '' : ','}\n${jsonEncode(name)}:[';
      var first = true;
      String rowsJson(List<Map<String, Object?>> rows) {
        final b = StringBuffer();
        for (final r in rows) {
          b
            ..write(first ? '\n' : ',\n')
            ..write(jsonEncode(r));
          first = false;
        }
        return b.toString();
      }

      if (order != null) {
        yield rowsJson(await _guard(() => _select('SELECT * FROM $name ORDER BY $order')));
      } else {
        var last = -1;
        while (true) {
          final after = last;
          final rows = await _guard(
            () => _select('SELECT * FROM $name WHERE id > ? ORDER BY id LIMIT ?', [after, readableChunkRows]),
          );
          if (rows.isEmpty) break;
          yield rowsJson(rows);
          last = rows.last['id']! as int;
          if (rows.length < readableChunkRows) break;
        }
      }
      yield '\n]';
    }
    yield '\n}}\n';
  }

  @override
  Future<void> close() async {
    // Phạm vi người nhà dùng chung kết nối của chủ máy: chỉ bản chủ máy đóng.
    if (memberId != null) return;
    await _core.changes.close();
    await db.close();
  }
}

/// Hộp đã xóa của bản CSDL: hàng hộp và dòng trừ kho chép nguyên để chèn lại.
final class _DriftDeletedBox implements DeletedBox {
  _DriftDeletedBox({required this.owner, required this.id, required this.row, required this.deductions});

  final DriftJournalRepository owner;

  @override
  final int id;

  final Map<String, Object?> row;
  final List<Map<String, Object?>> deductions;
  bool restored = false;
}

/// Mục đã xóa của bản CSDL: các hàng chép nguyên để chèn lại.
final class _DriftDeletedEntry implements DeletedEntry {
  _DriftDeletedEntry({
    required this.owner,
    required this.kind,
    required this.id,
    required this.row,
    required this.lines,
    required this.deductions,
    required this.occurrences,
  });

  final DriftJournalRepository owner;

  @override
  final JournalEntryKind kind;

  @override
  final int id;

  final Map<String, Object?> row;
  final List<Map<String, Object?>> lines;
  final List<Map<String, Object?>> deductions;
  final List<Map<String, Object?>> occurrences;
  bool restored = false;
}
