// Luật viết SQL để báo thay đổi theo bảng đúng (ADR 0015, PR 5a-1). (Đổi tên từ `write_rules_audit_test.dart`
// 15/12/2026.)
//
// - Update hook của SQLite không thấy bảng `WITHOUT ROWID`, `DELETE FROM t` không có `WHERE` (xóa nhanh cả bảng) và
//   dòng bị xóa do `REPLACE`; contract test (`journal_change_test.dart`) dựa vào hook nên cấm cả ba trong SQL.
// - Hàm ghi nhiều câu lệnh phải nằm trong `db.transaction`, để ghi lỗi giữa chừng không để lại dữ liệu ghi dở và
//   không phát sự kiện nào.
import 'dart:io';

import 'package:test/test.dart';

/// Chuỗi trong mã Dart (gồm chuỗi ba dấu nháy); các chuỗi liền nhau được nối lại như Dart nối.
List<String> sqlStrings(String source) {
  final literal = RegExp(
    r"'''[\s\S]*?'''"
    r'|"""[\s\S]*?"""'
    r"|r?'(?:[^'\\\n]|\\.)*'"
    r'|r?"(?:[^"\\\n]|\\.)*"',
  );
  final out = <String>[];
  var buf = StringBuffer();
  var lastEnd = -1;
  for (final m in literal.allMatches(source)) {
    final between = lastEnd < 0 ? '' : source.substring(lastEnd, m.start);
    if (lastEnd >= 0 && between.trim().isNotEmpty) {
      out.add(buf.toString());
      buf = StringBuffer();
    }
    var s = m.group(0)!;
    if (s.startsWith('r')) s = s.substring(1);
    final q = s.startsWith("'''") || s.startsWith('"""') ? 3 : 1;
    buf.write(s.substring(q, s.length - q));
    lastEnd = m.end;
  }
  if (buf.isNotEmpty) out.add(buf.toString());
  return out;
}

final _withoutRowid = RegExp(r'\bWITHOUT\s+ROWID\b', caseSensitive: false);
final _replace = RegExp(r'\b(OR\s+REPLACE|REPLACE\s+INTO|CONFLICT\s+REPLACE)\b', caseSensitive: false);
final _deleteAll = RegExp(r'\bDELETE\s+FROM\s+\w+\s*(;|$)', caseSensitive: false, multiLine: true);

/// Câu SQL mà update hook không thấy.
List<String> hookBlindSql(String source) => [
  for (final s in sqlStrings(source))
    if (_withoutRowid.hasMatch(s) || _replace.hasMatch(s) || _deleteAll.hasMatch(s)) s,
];

/// Lời gọi ghi trong thân hàm: mỗi `_insert`/`_update` là một câu lệnh; `_insertLines`, `_deleteDoseTx` ghi nhiều câu.
final _writeCall = RegExp(r'\b(_insert|_update)\(');
final _multiWriteHelper = RegExp(r'\b(_insertLines|_deleteDoseTx)\(');

/// Hàm ghi (`writes: JournalWrites.…`) có nhiều câu lệnh ghi mà không nằm trong `db.transaction`.
List<String> writesOutsideTransaction(String source) {
  final members = source.split(RegExp(r'\n(?=  @override\n|  Future<)'));
  return [
    for (final m in members)
      if (m.contains('writes: JournalWrites.') &&
          (_writeCall.allMatches(m).length > 1 || _multiWriteHelper.hasMatch(m)) &&
          !m.contains('db.transaction'))
        RegExp(r'(\w+)\s*\(').firstMatch(m.substring(m.indexOf('Future<')))?.group(1) ?? m,
  ];
}

Iterable<File> get _libFiles =>
    Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

void main() {
  test('SQL trong journal_db không dùng WITHOUT ROWID, DELETE không WHERE, REPLACE', () {
    final bad = {
      for (final f in _libFiles)
        for (final s in hookBlindSql(f.readAsStringSync())) '${f.path}: $s',
    };
    expect(bad, isEmpty);
  });

  test('hàm ghi nhiều câu lệnh nằm trong db.transaction', () {
    expect(writesOutsideTransaction(File('lib/src/drift_repository.dart').readAsStringSync()), isEmpty);
  });

  test('bộ kiểm luật bắt được vi phạm', () {
    expect(hookBlindSql("const s = 'CREATE TABLE t (k TEXT PRIMARY KEY) WITHOUT ROWID';"), hasLength(1));
    expect(hookBlindSql("db.x('INSERT OR REPLACE INTO t (a) VALUES (?)');"), hasLength(1));
    expect(hookBlindSql("db.x('REPLACE INTO t (a) VALUES (?)');"), hasLength(1));
    expect(hookBlindSql("_update('DELETE FROM ui_state', []);"), hasLength(1));
    expect(hookBlindSql("_update('DELETE FROM ui_state '\n 'WHERE key = ?', [k]);"), isEmpty);
    expect(hookBlindSql("_update('UPDATE t SET a = replace(a, ?, ?) WHERE id = ?', []);"), isEmpty);

    const twoWrites = '''
  @override
  Future<void> moveFood(int id) => _guard(writes: JournalWrites.food, () async {
    await _update('UPDATE food_entries SET day = ? WHERE id = ?', [d, id]);
    await _update('UPDATE intake_lines SET day = ? WHERE food_entry_id = ?', [d, id]);
  });
''';
    expect(writesOutsideTransaction(twoWrites), ['moveFood']);
    expect(writesOutsideTransaction(twoWrites.replaceFirst('() async {', '() => db.transaction(() async {')), isEmpty);
    const helper = '''
  @override
  Future<int> addFood(FoodEntryInput e) => _guard(writes: JournalWrites.food, () async {
    final id = await _insert('INSERT INTO food_entries (a) VALUES (?)', [1]);
    return id;
  });
  Future<void> deleteDose(int id) => _guard(writes: JournalWrites.dose, () => _deleteDoseTx(id));
''';
    expect(writesOutsideTransaction(helper), ['deleteDose']);
  });
}
