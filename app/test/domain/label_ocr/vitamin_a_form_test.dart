// Dạng vitamin A đọc từ nhãn (đặc tả audit-fixes-2026-12, A2; kiểm toán dinh dưỡng 24/12/2026, D01).
// Beta-caroten không tính vào giới hạn an toàn, nên chỉ được nhận khi nhãn nói rõ chỉ có chất đó. Chữ nhãn lấy từ ảnh
// nhãn NIH DSLD, giữ nguyên lỗi OCR; số trong ghi chú là mã DSLD.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// Dạng của từng dòng vitamin A đọc được từ các hàng nhãn.
List<String> _forms(List<String> rows) => [
  for (final l in SupplementLabelParser.parseLines(rows))
    if (l.nutrientId == 'vitA') l.form,
];

void _expectUnknown(List<String> rows) => expect(_forms(rows), [NutrientForm.unknown], reason: rows.join(' / '));

void _expectBeta(List<String> rows) => expect(_forms(rows), [NutrientForm.betaCarotene], reason: rows.join(' / '));

void main() {
  group('nhãn không chỉ có beta-caroten: chưa rõ dạng, tính cả vào giới hạn', () {
    test('beta-caroten cùng vitamin A acetate, palmitate, dầu gan cá', () {
      for (final row in [
        'Vitamin A (as beta-carotene and vitamin A acetate) 3500 mcg RAE',
        'Vitamin A (50% as beta-carotene and 50% as vitamin A palmitate) 9000 mcg RAE',
        'Vitamin A (from Acetate and Beta Carotene) 4000 IU', // 242618
        'Vitamin A (as Acetate and 40% Beta Carotene) 750 mcg 83%', // 255361
        '(as vitamin A acetate & beta-carotene) 2,213 mcg 250%', // 239434
        '(80% as beta-carotene & 20% as palmitate) .......500 IU 125%', // 297018
        'Vitamin A (as fish liver oil, natural beta-carotene) 10,000 IU',
        'Vitamin A Palmitate (with beta-carotene) 5000 IU',
        'Vitamin A Acetate, Beta-Carotene 5000 IU',
        'Vitamin A (as beta-carotene) (as vitamin A palmitate) 5000 IU',
        'Vitamin A 5000 IU (beta-carotene, vitamin A palmitate)',
        // Beta-caroten là phần thêm vào vitamin A.
        'Vitamin A/Beta Carotene complex 6300 IU', // 9488
        'Vitamin A & Beta-Carotene 10,000 IU',
        'Vitamin A, Beta-Carotene 10,000 IU',
        'Vitamin A (with beta-carotene) 5000 IU',
        'Vitamin A và beta-caroten 5000 IU',
        'Vitamin A 5000 IU 100% (from Betatene(R) mixed carotenoids & vitamin A palmitate)',
      ]) {
        _expectUnknown([row]);
      }
    });

    test('mọi cặp nguồn trong thư viện DSLD, hai thứ tự, các cách nối', () {
      const preformed = [
        'Vitamin A Acetate', 'Vitamin A Palmitate', 'Retinyl Acetate', 'Retinyl Palmitate', 'Retinol', //
        'Retinol Palmitate', 'Fish Liver Oil', 'Cod Liver Oil', 'Fish Oil complex', 'Acetate', 'Palmitate',
      ];
      const carotene = [
        'Beta-Carotene', 'natural Beta-Carotene', 'Betatene', 'Betatene(R) mixed carotenoids', //
        'Beta-Carotene, Mixed Carotenoids', 'Beta-Carotene, D. salina', 'Alpha-Carotene, Beta-Carotene',
      ];
      for (final p in preformed) {
        for (final c in carotene) {
          for (final join in [', ', ' and ', ' & ', '; ', '/', ' + ', ' with ']) {
            _expectUnknown(['Vitamin A (as $c$join$p) 3000 mcg RAE 333%']);
            _expectUnknown(['Vitamin A (as $p$join$c) 3000 mcg RAE 333%']);
          }
        }
      }
    });

    test('nhãn chỉ ghi phần beta-caroten: phần còn lại có thể là retinol', () {
      for (final row in [
        'Vitamin A (43% as beta-carotene) 3500 IU', // 211362
        'Vitamin A 2,500 U (40% as Beta-Carotene)', // 178643
        'Vitamin A (P0% as beta-carotene) 3500 IU',
        'Vitamin A (as 50% beta-carotene) 3500 IU',
        'Vitamin A (beta-carotene 40%) 3500 IU',
        'Vitamin A 43% as beta-carotene) 3500 IU',
        'Vitamin A (5,000 IU as beta-carotene) 10,000 IU',
        'Vitamin A 10,000 IU (5,000 IU as beta-carotene)',
        'Vitamin A 3,500 |U 70% 70 Phospharus 50 my 3 5% (29% as Beta-Carotene) lodine 150 mcg 107% 100%', // 26008
      ]) {
        expect(_forms([row]).first, NutrientForm.unknown, reason: row);
      }
    });

    test('chữ cạnh beta-caroten bị OCR đọc hỏng', () {
      for (final row in [
        'VitaminA (vitomin A palmitate ond beta carotene).2700 IU*34%', // 264494
        'Vitamin A (as beta-carotene and vitamin A palnitate) 5000 IU',
        'Vitamin A (as beta-carotene and vitomin A odmitute) 5000 IU',
        'Vitamin A (All-trans retiyl palmitate and 50% as Beta Carotene) 5000 IU',
        'Vitamin A (as Beta Carotene and rctinvl accfafe) 5000 IU',
        'Vitamin A las Beta Carotene and 11% Vitamin A Palmitate) 5000 IU',
        'Vitamin A [25% as Vitamin AAcetate/75% (7,500 IU] as beta-carotene) 10,000 IU',
      ]) {
        _expectUnknown([row]);
      }
    });

    test('phần nêu dạng tràn xuống hàng dưới, hay hàng dưới nêu thêm nguồn khác', () {
      for (final rows in [
        ['Vitamin A (as beta-carotene and 900 mcg RAE 100%', 'vitamin A palmitate)'],
        ['Vitamin A (as beta-carotene, 900 mcg RAE 100%', 'retinyl acetate) Vitamin B6 (as pyridoxine HCl) 2 mg'],
        ['Vitamin A (75% as natural beta-carotene and 25% as 900 mcg RAE', 'retinyl', 'acetate)'],
        ['Vitamin A (as vitamin A acetate', 'and beta-carotene) 900 mcg RAE 100%'],
        ['Vitamin A (as vitamin A acetate', 'and beta-carotene)', '900 mcg RAE 100%'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100%', '(and vitamin A palmitate)'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100%', 'and retinyl acetate'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE', '(as 1500 IU vitamin A palmitate)'],
        // Hàng dưới mất hay đọc hỏng: chữ nối còn treo cho biết phần nêu dạng chưa hết.
        ['Vitamin A (as beta-carotene and 900 mcg RAE 100%', 'Vitamin C (as ascorbic acid) 60 mg'],
        ['Vitamin A (as beta-carotene, 900 mcg RAE 100%'],
        ['Vitamin A as beta-carotene & 900 mcg RAE 100%'],
        // Hàng có lượng không nêu dạng: hàng dưới phải nêu trọn, trong ngoặc của chính nó.
        ['Vitamin A 900 mcg RAE 100%', '(as beta-carotene and', 'vitamin A palmitate)'],
        ['Vitamin A 900 mcg RAE 100%', '(as beta-carotene)', '(and vitamin A palmitate)'],
        ['Vitamin A 900 mcg RAE 100%', '(as beta-carotene'],
        ['Vitamin A 900 mcg RAE 100% 40%', 'as beta-carotene)'],
        ['Vitamin A 900 mcg RAE 100%', '40% (as beta-carotene)'],
        ['Vitamin A 900 mcg RAE 100%', 'Palmitate (as beta-carotene)'],
        ['Vitamin A 900 mcg RAE 100%', '(as beta-carotene) 300 mcg RAE'],
      ]) {
        expect(_forms(rows).first, NutrientForm.unknown, reason: rows.join(' / '));
      }
    });

    test('ngắt hàng ở bất kỳ chỗ nào trong phần nêu dạng: không bao giờ thành beta-caroten', () {
      const below = ['Vitamin C (as ascorbic acid) 60 mg 67%', 'Vitamin E (as d-alpha tocopheryl acetate) 15 mg 100%'];
      const amount = '3000 mcg RAE 333%';
      const b6 = 'Vitamin B6 (as pyridoxine HCl) 2 mg 118%';
      for (final group in [
        '(as beta-carotene and vitamin A acetate)',
        '(as retinyl palmitate, natural, mixed carotenoids, beta-carotene)',
        '(from Betatene(R) mixed carotenoids & vitamin A palmitate)',
        '(40% as beta-carotene and 60% as vitamin A palmitate)',
        '(40% as natural beta-carotene from D. salina)',
        '(5,000 IU as beta-carotene)',
      ]) {
        final words = group.split(' ');
        for (var cut = 1; cut < words.length; cut++) {
          final a = words.sublist(0, cut).join(' ');
          final b = words.sublist(cut).join(' ');
          for (final rows in [
            ['Vitamin A $a $amount', b],
            ['Vitamin A $a', '$b $amount'],
            ['Vitamin A $a', b, amount],
            ['Vitamin A $amount $a', b],
            // Hai cột: hàng của chất khác chen giữa hay ghép vào.
            ['Vitamin A $a $amount', '$b $b6'],
            ['Vitamin A $a $amount $b6', b],
            ['Vitamin A $a $amount', b6, b],
            // Hàng có lượng không nêu dạng, cả phần đó ở hai hàng dưới.
            ['Vitamin A $amount', a, b],
            ['Vitamin A $amount', '$a $b6', b],
            ['Vitamin A $amount', a, b6, b],
          ]) {
            expect(_forms([...rows, ...below]), isNot(contains(NutrientForm.betaCarotene)), reason: rows.join(' / '));
          }
        }
      }
    });

    test('chữ "beta" của chất khác, hay beta-caroten có lượng riêng, không nêu dạng của vitamin A', () {
      for (final row in [
        'Vitamin A 900 mcg RAE 100% Beta-Alanine 1000 mg',
        'Vitamin A 900 mcg RAE, Beta Glucan 100 mg',
        'Vitamin A 900 mcg RAE 100% Beta-Sitosterol',
        'Vitamin A 5000 IU, Beta-Carotene 3000 mcg RAE',
        'Vitamin A 5000 IU Beta-Carotene 3000 mcg RAE',
      ]) {
        expect(_forms([row]).first, NutrientForm.unknown, reason: row);
      }
    });
  });

  group('nhãn nói rõ chỉ có beta-caroten: không tính vào giới hạn', () {
    test('các cách ghi thường gặp', () {
      for (final row in [
        'Vitamin A (as beta-carotene) 900 mcg RAE 100%',
        'Vitamin A (100% as beta carotene) 14,320 IU 286%', // 17019
        'Vitamin A (100% from beta carotene) ...3000 mcg RAE (10,000 IU) .... 333%', // 320533
        'Vitamin A (as 100% Natural Beta Carotene from D.salina) 5000 IU 100%', // 56187
        'Vitamin A (as beta-carotene) .... 5,000 IU 100%', // 54049
        'Vitamin A (as beta carotene) (250 IU) 75 mcq 8%', // 327515
        'Vitamin A (Beta Carotene)....11,000 IU', // 274300
        'Vitamin A (beta carotene with carrot) 525 mcg RAE', // 272485
        'Vitamin A (as beta-carotene, mixed carotenoids) 1500 mcg RAE',
        'Vitamin A (as Betatene(R) natural mixed carotenoids) 1500 mcg RAE',
        'Vitamin A 5000 IU 50% (as beta-carotene)',
        'Vitamin A 3000 mcg RAE as beta-carotene',
        'Vitamin A as beta-carotene 3000 mcg RAE',
        'Vitamin A: beta-carotene 3000 mcg RAE',
        'Beta-Carotene 3000 mcg RAE',
        'Natural Beta Carotene, 25,000 IU',
        'Vitamin A (dạng beta-caroten tự nhiên) 800 mcg',
      ]) {
        _expectBeta([row]);
      }
    });

    test('OCR đọc hỏng tên hay ngoặc, chữ caroten còn rõ', () {
      for (final row in [
        'Vanin A [as beta carotene) 1.260 1U 25%', // 255758
        'min A (100% as beta carotene) 8,3331U 167%|', // 277388
        'amin A (as beta carotene) 1500 mcg RAE 167% Calcium (as calcium citrate, dicalcium phosphate 150 mg I28%', // 328343
        'mcg (from 500 IU as Natural Beta Carotene)', // 255926
        'Vitamin A las beta-carotene) 900 mcg RAE 100%',
        'Vitamin A (as beta-carotone) 900 mcg RAE 100%',
        'Vitamin A (as beta-carotene 900 mcg RAE 100%',
      ]) {
        expect(_forms([row]).first, NutrientForm.betaCarotene, reason: row);
      }
    });

    test('phần nêu dạng tràn xuống hàng dưới mà vẫn chỉ có beta-caroten', () {
      _expectBeta(['Vitamin A (as natural beta- 900 mcg RAE 50%', 'carotene from Dunaliella salina)']);
      _expectBeta(['Vitamin A (as beta-carotene)', '900 mcg RAE 100%']);
      _expectBeta(['Vitamin A 835 IU 17% 1,670 IU 33%', '(as Beta-Carotene)', 'Sodium 0 mg <1% 5 mg <1%']); // 63128
      _expectBeta(['Vitamin A 900 mcg RAE 100%', '(as natural beta-carotene', 'from D. salina)']);
    });

    test('acetate, palmitate của chất khác ở cột bên cạnh hay hàng dưới không làm đổi dạng', () {
      for (final rows in [
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100% Vitamin E (as d-alpha tocopheryl acetate) 15 mg 100%'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100%', 'Vitamin C (as ascorbyl palmitate) 90 mg 100%'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100%', '(as d-alpha tocopheryl acetate) 15 mg 100%'],
        // OCR mất dấu đóng ngoặc: ngoặc đóng ở hàng dưới là của vitamin E.
        ['Vitamin A (as beta-carotene 900 mcg RAE 100%', 'Vitamin E as d-alpha tocopheryl acetate) 15 mg 100%'],
        ['Vitamin A (as beta-carotene) 900 mcg RAE 100%', 'Vitamin A (as retinyl palmitate) 300 mcg RAE 33%'],
      ]) {
        expect(_forms(rows).first, NutrientForm.betaCarotene, reason: rows.join(' / '));
      }
    });
  });

  test('chỉ có retinol: giữ như trước', () {
    expect(_forms(['Vitamin A (as retinyl palmitate) 900 mcg RAE']), [NutrientForm.retinol]);
    expect(_forms(['Vitamin A (as vitamin A palmitate) 900 mcg RAE']), [NutrientForm.unknown]);
    expect(_forms(['Beta-carotene 3000 mcg RAE, Retinyl palmitate 500 mcg RAE']), [
      NutrientForm.betaCarotene,
      NutrientForm.retinol,
    ]);
  });
}
