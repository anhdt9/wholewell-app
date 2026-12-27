// Dạng được làm nổi bật (đặc tả dang-chat-hap-thu, chủ dự án duyệt 23/12/2026): tách chữ dạng trên nhãn, nhận dạng theo
// mẫu của gói dữ liệu, gom dòng dạng theo ngày. Bảng chữ dạng lấy từ thư viện NIH DSLD (bản 16/01/2026) và nhãn thật
// thử 23/12/2026.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/form_highlight.dart';

import '../helpers/pump_app.dart' show testPack;

DoseEntry _dose(int id, List<IntakeLine> lines) => DoseEntry(
  id: id,
  at: DateTime(2026, 12, 23, 8),
  day: '2026-12-23',
  productId: id,
  name: 'Sản phẩm $id',
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: 'test',
  lines: lines,
  deductions: const [],
);

IntakeLine _line(String id, double amount, String? labelForm) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount}, labelForm: labelForm);

void main() {
  final pack = testPack;

  group('tách chữ dạng trên nhãn', () {
    test('theo dấu phẩy, "and", "&", "/"; bỏ "as" và ngoặc bao ngoài', () {
      expect(splitLabelForm('Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride'), [
        'Pyridoxal 5-Phosphate',
        'Pyridoxine Hydrochloride',
      ]);
      expect(splitLabelForm('Riboflavin and Riboflavin 5-Phosphate'), ['Riboflavin', 'Riboflavin 5-Phosphate']);
      expect(splitLabelForm('Cyanocobalamin & Methylcobalamin'), ['Cyanocobalamin', 'Methylcobalamin']);
      expect(splitLabelForm('(as methylcobalamin)'), ['methylcobalamin']);
    });

    test('đuôi muối gộp vào tên bên cạnh', () {
      expect(splitLabelForm('L-5-methyltetrahydrofolic acid, calcium salt'), [
        'L-5-methyltetrahydrofolic acid, calcium salt',
      ]);
      expect(splitLabelForm('(6S)-5-Methyltetrahydrofolic Acid, Glucosamine salt'), [
        '(6S)-5-Methyltetrahydrofolic Acid, Glucosamine salt',
      ]);
      expect(splitLabelForm('Calcium Salt, L-Methylfolate'), ['L-Methylfolate, Calcium Salt']);
    });
  });

  group('nhận dạng theo mẫu (bảng chữ dạng thật)', () {
    // (chất, chữ trên nhãn, id mục làm nổi bật mong đợi hoặc null)
    const cases = <(String, String, String?)>[
      ('thiamin', 'Thiamine Hydrochloride', null),
      ('thiamin', 'Thiamine Mononitrate', null),
      ('thiamin', 'thiamine HCl', null),
      ('thiamin', 'Thiamin Disulfide', null),
      ('thiamin', 'Benfotiamine', 'benfotiamine'),
      ('thiamin', 'Thiamine Pyrophosphate', 'thiamin_pyrophosphate'),
      ('thiamin', 'Cocarboxylase', 'thiamin_pyrophosphate'),
      ('riboflavin', 'Riboflavin', null),
      ('riboflavin', 'Riboflavin 5-Phosphate', 'riboflavin_5_phosphate'),
      ('riboflavin', "Riboflavin 5'-Phosphate Sodium", 'riboflavin_5_phosphate'),
      ('riboflavin', "Riboflavin 5' Phosphate", 'riboflavin_5_phosphate'),
      ('riboflavin', 'Riboflavin-5-Phosphate Sodium', 'riboflavin_5_phosphate'),
      ('riboflavin', 'Flavin Adenine Dinucleotide', 'fad'),
      ('riboflavin', 'FAD', 'fad'),
      ('riboflavin', 'Fadogia extract', null),
      ('niacin', 'Niacinamide', 'nicotinamide'),
      ('niacin', 'Nicotinamide', 'nicotinamide'),
      ('niacin', 'Nicotinic Acid', null),
      ('niacin', 'Inositol Hexanicotinate', null),
      ('niacin', 'Inositol Niacinate', null),
      ('niacin', 'Nicotinamide Riboside', null),
      ('niacin', 'Nicotinamide Riboside Chloride', null),
      ('niacin', 'Nicotinamide Mononucleotide', null),
      ('pantothenic', 'D-Calcium Pantothenate', 'pantothenic_d'),
      ('pantothenic', 'Calcium D-Pantothenate', 'pantothenic_d'),
      ('pantothenic', 'D-Panthenol', 'pantothenic_d'),
      ('pantothenic', 'Dexpanthenol', 'pantothenic_d'),
      ('pantothenic', 'Calcium Pantothenate', null),
      ('pantothenic', 'DL-Calcium Pantothenate', null),
      ('pantothenic', 'Pantethine', null),
      ('vitB6', 'Pyridoxine Hydrochloride', null),
      ('vitB6', 'Pyridoxal 5-Phosphate', 'pyridoxal_5_phosphate'),
      ('vitB6', "Pyridoxal 5'-Phosphate", 'pyridoxal_5_phosphate'),
      ('vitB6', 'pyridoxal-5-phosphate', 'pyridoxal_5_phosphate'),
      ('vitB6', 'Pyridoxal 5-Phosphate Monohydrate', 'pyridoxal_5_phosphate'),
      ('vitB6', 'P5P', 'pyridoxal_5_phosphate'),
      ('vitB6', 'P-5-P Monohydrate', 'pyridoxal_5_phosphate'),
      ('vitB6', 'Pyridoxine 5-Phosphate', null),
      ('vitB6', "Pyridoxamine 5'-Phosphate", null),
      ('biotin', 'D-Biotin', 'biotin_d'),
      ('biotin', 'Biotin', null),
      ('folate', 'Folic Acid', null),
      ('folate', 'Calcium Folinate', null),
      ('folate', 'L-5-Methyltetrahydrofolate', 'methylfolate'),
      ('folate', 'Calcium L-5-Methyltetrahydrofolate', 'methylfolate'),
      ('folate', 'L-5-methyltetrahydrofolic acid, calcium salt', 'methylfolate'),
      ('folate', '(6S)-5-Methyltetrahydrofolic Acid, Glucosamine salt', 'methylfolate'),
      ('folate', 'L-Methylfolate', 'methylfolate'),
      ('folate', 'L-5-MTHF', 'methylfolate'),
      ('folate', 'Quatrefolic', null), // tên thương mại: không có trong mẫu
      ('vitB12', 'Cyanocobalamin', null),
      ('vitB12', 'Hydroxocobalamin', null),
      ('vitB12', 'Methylcobalamin', 'methylcobalamin'),
      ('vitB12', 'Adenosylcobalamin', 'adenosylcobalamin'),
      ('vitB12', "5'-Deoxyadenosylcobalamin", 'adenosylcobalamin'),
      ('vitB12', 'Dibencozide', 'adenosylcobalamin'),
      ('vitB12', 'Cobamamide', 'adenosylcobalamin'),
      ('vitB12', 'Cobalamin', null),
      // Mẫu chỉ khớp chất của nó: methylcobalamin ghi ở dòng folate thì không làm nổi bật.
      ('folate', 'Methylcobalamin', null),
    ];
    for (final (nutrient, label, want) in cases) {
      test('$nutrient · "$label" → ${want ?? "không"}', () {
        expect(highlightOf(pack, nutrient, label)?.id, want);
      });
    }

    test('dạng hoạt động chỉ là mục NIH ODS gọi vậy', () {
      expect(highlightOf(pack, 'vitB12', 'Methylcobalamin')!.active, isTrue);
      expect(highlightOf(pack, 'niacin', 'Niacinamide')!.active, isFalse);
      expect(highlightOf(pack, 'thiamin', 'Benfotiamine')!.active, isFalse);
      expect(highlightOf(pack, 'biotin', 'D-Biotin')!.active, isFalse);
      // NIH ODS chỉ gọi FMN và FAD là "coenzyme" (tra 27/12/2026): vẫn làm nổi bật, không gọi là dạng hoạt động.
      expect(highlightOf(pack, 'riboflavin', "Riboflavin 5'-Phosphate")!.active, isFalse);
      expect(highlightOf(pack, 'riboflavin', 'Flavin Adenine Dinucleotide')!.active, isFalse);
    });

    test('5-MTHF: nhận mọi tên khác của nó, không nhận axit folic (câu giải thích cách tính giới hạn)', () {
      for (final label in ['L-5-MTHF', 'Methylfolate', 'L-Methylfolate Calcium', 'Levomefolic Acid']) {
        expect(namesMethylfolate(formNamesOf(pack, 'folate', label)), isTrue, reason: label);
      }
      expect(namesMethylfolate(formNamesOf(pack, 'folate', 'Folic Acid')), isFalse);
      expect(namesMethylfolate(formNamesOf(pack, 'folate', null)), isFalse);
    });

    test('dạng chuyển đổi: cyanocobalamin, hydroxocobalamin (không làm nổi bật)', () {
      expect(conversionOf(pack, 'vitB12', 'Cyanocobalamin'), isNotNull);
      expect(conversionOf(pack, 'vitB12', 'Hydroxycobalamin'), isNotNull);
      expect(conversionOf(pack, 'vitB12', 'Methylcobalamin'), isNull);
    });

    test('một chữ dạng nhiều tên: chỉ tên khớp được làm nổi bật', () {
      final names = formNamesOf(pack, 'vitB6', 'Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride');
      expect(
        [for (final n in names) (n.text, n.highlighted)],
        [('Pyridoxal 5-Phosphate', true), ('Pyridoxine Hydrochloride', false)],
      );
      expect(formNamesOf(pack, 'vitB12', null), isEmpty);
      expect(formNamesOf(pack, 'vitB12', '  '), isEmpty);
      expect(formNamesOf(pack, 'thiamin', 'thiamine HCl').single.text, 'Thiamine HCl');
    });

    test('mảnh chỉ là tên chất không phải dạng: bỏ; "Vitamin D3", "Vitamin K2" là dạng nên giữ (thử trên S24)', () {
      List<String> texts(String id, String label) => [for (final n in formNamesOf(pack, id, label)) n.text];
      expect(texts('thiamin', 'Thiamine Hydrochloride, Vitamin B1'), ['Thiamine Hydrochloride']);
      expect(texts('vitB12', 'Vitamin B-12, Methylcobalamin'), ['Methylcobalamin']);
      expect(texts('vitB12', 'Vitamin B12'), isEmpty);
      expect(texts('vitD', 'Vitamin D, Cholecalciferol'), ['Cholecalciferol']);
      expect(texts('vitD', 'Vitamin D3'), ['Vitamin D3']);
      expect(texts('vitK', 'Vitamin K2, Menaquinone-7'), ['Vitamin K2', 'Menaquinone-7']);
    });

    test('mảnh chỉ là tên khoáng chất: bỏ; "D3" giữ (đặc tả dang-chat-moi-nhom)', () {
      List<String> texts(String id, String label) => [for (final n in formNamesOf(pack, id, label)) n.text];
      expect(texts('magnesium', 'Magnesium'), isEmpty);
      expect(texts('chromium', 'Chromium'), isEmpty);
      expect(texts('calcium', 'Calcium, Calcium Carbonate'), ['Calcium Carbonate']);
      expect(texts('iodine', 'Iodine, Potassium Iodide'), ['Potassium Iodide']);
      expect(texts('magnesium', 'Magnesium Citrate, Magnesium Oxide'), ['Magnesium Citrate', 'Magnesium Oxide']);
      expect(texts('vitD', 'D3'), ['D3']);
      expect(texts('vitD', 'Cholecalciferol, Lanolin'), ['Cholecalciferol', 'Lanolin']);
    });
  });

  test('chuỗi của tính năng và câu trong gói không có chữ khuyên, tên người hay video nguồn', () {
    const banned = [
      'nên chọn',
      'nên tránh',
      'chuẩn',
      'tốt nhất',
      'ưu tiên',
      'bắt buộc',
      'bác sĩ',
      'video',
      'Phúc',
      'USP',
      'NSF',
    ];
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, dynamic>;
    final strings = <String>[
      for (final e in arb.entries)
        if (!e.key.startsWith('@') &&
            (e.key.startsWith('formActive') ||
                e.key.startsWith('formHighlighted') ||
                e.key.startsWith('todayForm') ||
                e.key.startsWith('nutrientForm') ||
                e.key.startsWith('nutrientHighlight')))
          e.value as String,
      for (final h in pack.highlightForms) ...[h.nameVi, ?h.noteVi],
      for (final c in pack.formConversions) c.textVi,
      for (final n in pack.formNotes) n.textVi,
    ];
    expect(strings.length, greaterThan(30));
    for (final s in strings) {
      for (final w in banned) {
        expect(s.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '"$s" chứa "$w"');
      }
    }
  });

  group('dòng dạng của ngày', () {
    test('một khẩu phần, hai khẩu phần (lượng của dòng đã nhân khẩu phần)', () {
      final one = formLinesFor(pack, 'vitB12', [
        _dose(1, [_line('vitB12', 300, 'Methylcobalamin')]),
      ]);
      expect(one.single.amount, 300);
      expect(one.single.names.single.highlighted, isTrue);
      final two = formLinesFor(pack, 'vitB12', [
        _dose(1, [_line('vitB12', 600, 'Methylcobalamin')]),
      ]);
      expect(two.single.amount, 600);
    });

    test(
      'cùng chữ dạng từ hai sản phẩm gộp, cộng lượng; lượng lớn trước; nhãn không ghi dạng hay chỉ ghi tên chất thì bỏ',
      () {
        final lines = formLinesFor(pack, 'vitB12', [
          _dose(1, [_line('vitB12', 300, 'Methylcobalamin')]),
          _dose(2, [_line('vitB12', 500, 'methylcobalamin'), _line('vitB12', 24, 'Cyanocobalamin')]),
          _dose(3, [_line('vitB12', 1000, null), _line('vitB12', 5, ''), _line('vitB12', 7, 'Vitamin B12')]),
        ]);
        expect(
          [for (final l in lines) (l.names.single.text, l.amount)],
          [('Methylcobalamin', 800), ('Cyanocobalamin', 24)],
        );
      },
    );

    test('nhiều dạng chung một lượng: một dòng, không chia lượng', () {
      final lines = formLinesFor(pack, 'vitB6', [
        _dose(1, [_line('vitB6', 75, 'Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride')]),
      ]);
      expect(lines.single.names, hasLength(2));
      expect(lines.single.amount, 75);
    });

    test('trung bình 7 ngày: chia cho số ngày có ghi', () {
      final lines = formLinesFor(pack, 'vitB12', [
        _dose(1, [_line('vitB12', 300, 'Methylcobalamin')]),
        _dose(2, [_line('vitB12', 300, 'Methylcobalamin')]),
      ], divisor: 5);
      expect(lines.single.amount, 120);
    });

    test('dòng axit folic góp vào folate theo lượng folate của dòng', () {
      final lines = formLinesFor(pack, 'folate', [
        _dose(1, [
          const IntakeLine(
            nutrientId: 'folicAcid',
            source: IntakeSource.supplement,
            amounts: {'folate': 680, 'folicAcid': 400},
            labelForm: 'Folic Acid',
          ),
        ]),
      ]);
      expect(lines.single.amount, 680);
      expect(lines.single.hasHighlight, isFalse);
    });
  });
}
