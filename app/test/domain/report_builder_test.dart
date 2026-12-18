// Báo cáo CSV (đặc tả report-export): số khớp engine (báo cáo ngày, trung bình các ngày có ghi), cờ vượt giới hạn,
// ẩn số calo, chế độ thận trọng, chống công thức bảng tính, đọc lại được bằng bộ đọc CSV.
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show intakeItemsFor;
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/csv.dart';
import 'package:wholewell/domain/report_builder.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/report_export/widgets/report_labels.dart';

import '../helpers/pump_app.dart' show testPack;

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);
final _l10n = lookupAppLocalizations(const Locale('vi'));
final _labels = reportLabels(_l10n);
final _from = DateTime(2026, 12, 4);
final _to = DateTime(2026, 12, 10);

FoodEntry _food(int id, DateTime at, String name, Map<String, double> amounts, {String? foodRef = 'usda:1'}) =>
    FoodEntry(
      id: id,
      at: at,
      day: dayKey(at),
      meal: Meal.lunch,
      name: name,
      foodRef: foodRef,
      portionUnit: 'phần',
      portionQty: 1.5,
      labelBasisQty: null,
      labelBasisUnit: null,
      addedSugarKnown: true,
      packVersion: 'test',
      lines: [
        for (final e in amounts.entries)
          IntakeLine(nutrientId: e.key, source: IntakeSource.food, amounts: {e.key: e.value}),
      ],
    );

DoseEntry _dose(int id, DateTime at, String name, double zinc, {DoseKind kind = DoseKind.scheduled}) => DoseEntry(
  id: id,
  at: at,
  day: dayKey(at),
  productId: null,
  name: name,
  kind: kind,
  servings: 1,
  packVersion: 'test',
  lines: [
    IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': zinc}),
  ],
  deductions: const [],
);

final _foods = [
  _food(1, DateTime(2026, 12, 4, 12), 'Cơm, "trắng"', {'zinc': 8, 'protein': 20, 'carbohydrate': 60}),
  _food(2, DateTime(2026, 12, 6, 19), '=1+1', {'zinc': 5}, foodRef: 'recipe:3'),
];
final _doses = [
  // Trước ngày đầu: chỉ vào cửa sổ 7 ngày, không có dòng trong tệp.
  _dose(1, DateTime(2026, 11, 30, 8), 'Kẽm', 10),
  _dose(2, DateTime(2026, 12, 4, 8, 2), 'Kẽm', 50),
  _dose(3, DateTime(2026, 12, 10, 8), 'Kẽm', 5, kind: DoseKind.extra),
];

ReportJournal _journal({
  bool caution = false,
  bool hideCalories = false,
  List<FoodEntry>? foods,
  List<DoseEntry>? doses,
  List<WorkoutRecord>? workouts,
  List<WaterRecord>? water,
}) => (
  profile: _profile,
  caution: caution,
  hideCalories: hideCalories,
  foods: foods ?? _foods,
  doses: doses ?? _doses,
  workouts:
      workouts ??
      [
        WorkoutRecord(
          1,
          DateTime(2026, 12, 7, 6),
          '2026-12-07',
          const WorkoutEntry(activityCode: '17152', minutes: 30, day: '2026-12-07'),
        ),
      ],
  water: water ?? [WaterRecord(1, DateTime(2026, 12, 5, 9), 300), WaterRecord(2, DateTime(2026, 12, 5, 15), 200)],
);

String _build(ReportJournal j) => buildReportCsv(
  pack: testPack,
  journal: j,
  from: _from,
  to: _to,
  exportedAt: DateTime(2026, 12, 11),
  labels: _labels,
);

/// Bộ đọc CSV theo RFC 4180 (ngoặc kép, dấu phẩy và xuống dòng trong ô).
List<List<String>> _parse(String csv) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < csv.length; i++) {
    final c = csv[i];
    if (quoted) {
      if (c == '"' && i + 1 < csv.length && csv[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') {
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
      i++;
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) rows.add([...row, cell.toString()]);
  return rows;
}

/// Các dòng của phần có tiêu đề [title] (bỏ dòng tên cột), tới dòng trống.
List<List<String>> _section(List<List<String>> rows, String title, {bool withHeader = false}) {
  final start = rows.indexWhere((r) => r.length == 1 && r.first == title);
  expect(start, isNot(-1), reason: title);
  final out = <List<String>>[];
  for (var i = start + (withHeader ? 1 : 2); i < rows.length; i++) {
    if (rows[i].length == 1 && rows[i].first.isEmpty) break;
    out.add(rows[i]);
  }
  return out;
}

List<IntakeItem> _itemsOn(DateTime d) =>
    intakeItemsFor(_foods.where((f) => f.day == dayKey(d)).toList(), _doses.where((x) => x.day == dayKey(d)).toList());

DailyReport _engineDay(DateTime d) {
  final window = [for (var i = 6; i >= 0; i--) DateTime(d.year, d.month, d.day - i)];
  return dailyReport(testPack, _profile, _itemsOn(d), last7Days: [for (final x in window) _itemsOn(x)]);
}

void main() {
  test('tên tệp chỉ có khoảng ngày', () {
    expect(reportFileName(_from, _to), 'wholewell-bao-cao-2026-12-04-2026-12-10.csv');
  });

  test('ô CSV: số dấu chấm, chữ có dấu phẩy hay ngoặc kép được bọc, ô bắt đầu bằng = + - @ thành chữ', () {
    expect(csvNumber(13.5), '13.5');
    expect(csvNumber(500.0), '500');
    expect(csvNumber(1 / 3), '0.33');
    expect(csvText('Cơm, "trắng"'), '"Cơm, ""trắng"""');
    for (final s in ['=1+1', '+1', '-1', '@x']) {
      expect(csvText(s), "'$s");
    }
  });

  test('phần đầu tệp: BOM, khoảng ngày, nhóm tham chiếu, chế độ thận trọng, nguồn; không có tên hay hồ sơ', () {
    final csv = _build(_journal());
    expect(csv.startsWith(csvBom), isTrue);
    expect(csv, contains('\r\n'));
    final rows = _parse(csv.substring(csvBom.length));
    expect(rows.take(7).toList(), [
      ['Báo cáo WholeWell'],
      ['Khoảng ngày', '2026-12-04', '2026-12-10'],
      ['Ngày xuất', '2026-12-11'],
      ['Phiên bản dữ liệu', testPack.version],
      ['Nhóm tham chiếu', 'Nam 31–50 tuổi'],
      ['Chế độ thận trọng', 'Không'],
      ['Nguồn', 'NASEM; Dietary Guidelines 2025–2030; Physical Activity Guidelines, bản 2'],
    ]);
    // Không có số đo cơ thể trong tệp.
    expect(csv, isNot(contains('170')));
  });

  test('vi chất theo ngày khớp báo cáo ngày của engine (7 ngày tới ngày đó); cờ vượt giới hạn', () {
    final rows = _parse(_build(_journal()).substring(csvBom.length));
    expect(rows.firstWhere((r) => r.first == 'Ngày' && r.length == 14), _labels.dailyHeader);
    final zinc = [
      for (final r in _section(rows, 'Vi chất theo ngày'))
        if (r[1] == testPack.nutrients['zinc']!.nameVi) r,
    ];
    // Chỉ ngày có ghi món hay lần uống (nước, buổi tập không tạo dòng vi chất).
    expect([for (final r in zinc) r.first], ['2026-12-04', '2026-12-06', '2026-12-10']);
    for (final r in zinc) {
      final s = _engineDay(DateTime.parse(r.first)).nutrients.firstWhere((n) => n.nutrientId == 'zinc');
      expect(r[3], csvNumber(s.totalAmount));
      expect(r[4], csvNumber(s.foodAmount + s.fortifiedAmount));
      expect(r[5], csvNumber(s.supplementAmount));
      expect(r[6], csvNumber(s.target!.value));
      expect(r[10], csvNumber(s.ul!));
    }
    expect([for (final r in zinc) r[11]], ['Có', 'Không', 'Không']);
    // Rà soát code và luồng 18/12/2026, mục 6: hai cột cuối nói giới hạn áp cho chất nào, đơn vị gì.
    for (final r in zinc) {
      expect((r[12], r[13]), ('Kẽm', 'mg'));
    }
    for (final r in _section(rows, 'Vi chất theo ngày')) {
      if (r.length == 14 && r[10].isEmpty) expect((r[12], r[13]), ('', ''), reason: 'chất không có giới hạn');
    }
  });

  test('trung bình các ngày có ghi khớp engine; đếm ngày vượt giới hạn', () {
    final rows = _parse(_build(_journal()).substring(csvBom.length));
    final avg = averageReport(testPack, _profile, [
      for (final d in [DateTime(2026, 12, 4), DateTime(2026, 12, 6), DateTime(2026, 12, 10)]) _itemsOn(d),
    ]);
    final s = avg.nutrients.firstWhere((n) => n.nutrientId == 'zinc');
    final row = _section(rows, 'Trung bình các ngày có ghi').firstWhere((r) => r.first == 'Kẽm');
    expect(row.sublist(2), [csvNumber(s.totalAmount), '3', '1']);
  });

  test(
    'lần uống, món, nước, buổi tập chỉ trong khoảng; món công thức là ước tính; chữ người dùng không thành công thức',
    () {
      final rows = _parse(_build(_journal()).substring(csvBom.length));
      expect(_section(rows, 'Lần uống bổ sung'), [
        ['2026-12-04 08:02', 'Kẽm', '1', 'Theo lịch'],
        ['2026-12-10 08:00', 'Kẽm', '1', 'Uống thêm'],
      ]);
      expect(_section(rows, 'Món đã ghi'), [
        ['2026-12-04 12:00', 'Bữa trưa', 'Cơm, "trắng"', '1.5', 'phần', 'Không'],
        ['2026-12-06 19:00', 'Bữa trưa', "'=1+1", '1.5', 'phần', 'Có'],
      ]);
      expect(_section(rows, 'Nước uống'), [
        ['2026-12-05', '500'],
      ]);
      final workout = _section(rows, 'Buổi tập').single;
      expect(workout..removeAt(1), ['2026-12-07 06:00', '30', 'Nhẹ', 'Không']);
    },
  );

  test('ẩn số calo: không có cột năng lượng', () {
    final shown = _section(
      _parse(_build(_journal()).substring(csvBom.length)),
      'Năng lượng và đa lượng theo ngày',
      withHeader: true,
    );
    expect(shown.first, ['Ngày', 'Năng lượng (kcal)', 'Đạm (g)', 'Béo (g)', 'Carb (g)', 'Chất xơ (g)']);
    expect(shown.skip(1).every((r) => r.length == 6), isTrue);

    final csv = _build(_journal(hideCalories: true));
    expect(csv, isNot(contains('kcal')));
    final hidden = _section(_parse(csv.substring(csvBom.length)), 'Năng lượng và đa lượng theo ngày', withHeader: true);
    expect(hidden.first, ['Ngày', 'Đạm (g)', 'Béo (g)', 'Carb (g)', 'Chất xơ (g)']);
    expect(hidden.skip(1).every((r) => r.length == 5), isTrue);
    expect(hidden[1].first, '2026-12-04');
    expect(hidden[1][1], '20');
  });

  test('chế độ thận trọng: cột ghi "Mức tham chiếu" và có dòng nhắc chung', () {
    final rows = _parse(_build(_journal(caution: true)).substring(csvBom.length));
    expect(rows, anyElement(equals(['Chế độ thận trọng', 'Có'])));
    expect(rows, anyElement(equals([_l10n.cautionBanner])));
    final header = rows.firstWhere((r) => r.first == 'Ngày' && r.length == 14);
    expect(header, containsAll(['Mức tham chiếu', '% mức tham chiếu']));
    expect(header, isNot(contains('Mức khuyến nghị')));
  });

  test('khoảng không có ngày nào được ghi: vẫn có tệp, có dòng báo', () {
    final csv = _build(_journal(foods: [], doses: [], workouts: [], water: []));
    final rows = _parse(csv.substring(csvBom.length));
    expect(rows, anyElement(equals(['Không có ngày nào được ghi trong khoảng này.'])));
    expect(_section(rows, 'Vi chất theo ngày'), isEmpty);
    expect(_section(rows, 'Trung bình các ngày có ghi'), isEmpty);
  });

  test('số ngày có ghi tính cả nước và buổi tập', () {
    expect(reportLoggedDays(_journal(), _from, _to), 5);
    expect(reportReadFrom(_from), DateTime(2026, 11, 28));
  });

  test('số tên cột đúng như dòng số liệu', () {
    for (final h in [_labels.dailyHeader, _labels.dailyHeaderCaution]) {
      expect(h, hasLength(14));
    }
    expect(_labels.averageHeader, hasLength(5));
    expect(_labels.energyHeader, hasLength(6));
    expect(_labels.dosesHeader, hasLength(4));
    expect(_labels.foodsHeader, hasLength(6));
    expect(_labels.waterHeader, hasLength(2));
    expect(_labels.workoutsHeader, hasLength(5));
  });
}
