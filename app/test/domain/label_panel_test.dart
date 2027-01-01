// Các hàng trên nhãn và lượng uống mỗi ngày của một sản phẩm (docs/specs/dung-nhu-nhan.md).
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/label_panel.dart';
import 'package:wholewell/domain/label_serving.dart';
import 'package:wholewell/domain/product_day_use.dart';
import 'package:wholewell/domain/use_cases/schedule_totals_use_case.dart';

import '../../testing/label_serving_samples.dart';
import '../helpers/pump_app.dart';

const _adults = 'Adults and children 4 or more years of age';

DsldFact _fact(
  String name,
  String amount,
  String unit, {
  String form = '',
  int level = 0,
  String group = '',
  bool sameRow = false,
  String serving = '',
  String percent = '',
}) => DsldFact(
  ingredient: name,
  category: 'other',
  amount: amount,
  unit: unit,
  dvGroup: group,
  form: form,
  level: level,
  sameRow: sameRow,
  serving: serving,
  percent: percent,
);

DsldProductDetail _label(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 1,
  barcode: '1',
  productName: 'P',
  brandName: 'B',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  suggestedUse: '',
  otherIngredients: '',
  facts: facts,
);

ProductDayUse? _use(List<Schedule> schedules, {double unitsPerServing = 1}) => productDayUse(
  testPack,
  summary: ProductSummary(
    product: Product(1, 'Canxi', CountUnit.capsule, unitsPerServing),
    validRemaining: 0,
    expiredRemaining: 0,
    nearestExpiryMonth: null,
    estimatedDaysLeft: null,
    isLowStock: false,
  ),
  ingredients: savedIngredientsOf(calciumLabel(), testPack),
  schedules: schedules,
  today: '2027-01-04',
);

void main() {
  group('hàng của nhãn', () {
    test('mọi hàng, đúng thứ tự, chữ và số như nhãn; hàng app không tính cũng có', () {
      final rows = labelPanelRows(
        _label([
          _fact('Calories', '10', 'Calorie(s)'),
          _fact('Total Carbohydrates', '<1', 'Gram(s)'),
          _fact('Sugars', '', 'Gram(s)', level: 1),
          _fact('Vitamin D3', '2.5', 'mcg', form: 'Cholecalciferol'),
          _fact('Iron', '', '', percent: '8'),
          _fact('Proprietary Blend', '350', 'mg'),
          _fact('Ginger Root', '', '', level: 1),
          _fact('Mixed Tocopherols', '5', 'mg {alpha}-TE'),
        ]),
      );
      expect(
        [for (final r in rows) (r.name, r.amount, r.level)],
        [
          ('Calories', '10', 0),
          ('Total Carbohydrates', '<1\u00a0g', 0),
          ('Sugars', '0\u00a0g', 1),
          ('Vitamin D3', '2.5\u00a0mcg', 0),
          ('Iron', '8%', 0),
          ('Proprietary Blend', '350\u00a0mg', 0),
          ('Ginger Root', '', 1),
          ('Mixed Tocopherols', '5\u00a0mg alpha-TE', 0),
        ],
      );
      expect(rows[3].form, 'Cholecalciferol');
      expect(
        [
          for (final r in rows)
            if (r.isEnergy) r.name,
        ],
        ['Calories'],
      );
    });

    test('năng lượng nhận ra ở mọi cách ghi; hỗn hợp có chữ "Energy" thì không', () {
      final rows = labelPanelRows(
        _label([
          _fact('Calories from Fat', '5', '{Calories}'),
          _fact('Energy', '42', 'kJ'),
          _fact('Calories', '', ''),
          _fact('Total Carbohydrates', '5', '{Calories}'),
          _fact('Energy & Focus Matrix', '300', 'mg'),
          _fact('Calorie Burn Blend (Combination)', '200', 'mg'),
        ]),
      );
      expect([for (final r in rows) r.isEnergy], [true, true, true, false, false, false]);
    });

    test('nhiều cột khẩu phần: mỗi lượng một dòng; cùng lượng cho hai nhóm tuổi thì ghi một lần', () {
      final rows = labelPanelRows(
        _label([
          _fact('Zinc', '5', 'mg', serving: '1 Tablet(s)', group: _adults),
          _fact('Zinc', '10', 'mg', serving: '2 Tablet(s)', group: _adults, sameRow: true),
          _fact('Iron', '9', 'mg', group: _adults),
          _fact('Iron', '9', 'mg', group: 'Children under 4', sameRow: true),
          _fact('Calcium', '100', 'mg', group: 'Adults'),
          _fact('Calcium', '50', 'mg', group: 'Children', sameRow: true),
        ]),
      );
      expect(rows, hasLength(3));
      expect(rows[0].amounts, ['1 Tablet(s): 5\u00a0mg', '2 Tablet(s): 10\u00a0mg']);
      expect(rows[1].amount, '9\u00a0mg');
      expect(rows[1].amounts, isEmpty);
      expect(rows[2].amounts, ['Adults: 100\u00a0mg', 'Children: 50\u00a0mg']);
    });
  });

  group('hàng chưa có trong thành phần đang lưu', () {
    List<(String, String, int)> others(DsldProductDetail label, [List<ProductIngredient>? saved]) => [
      for (final r in otherLabelRows(label, saved ?? savedIngredientsOf(label, testPack), testPack))
        (r.name, r.amount, r.level),
    ];

    test('mọi chất của nhãn đã lưu: không còn hàng nào', () {
      expect(others(calciumLabel()), isEmpty);
    });

    test('chưa lưu, hay đã sửa khác nhãn: hàng của chất đó vẫn hiện', () {
      expect(others(calciumLabel(), const []), [('Calcium', '200\u00a0mg', 0), ('Vitamin D', '2.5\u00a0mcg', 0)]);
      final edited = savedIngredientsOf(calciumLabel(calcium: '250'), testPack);
      expect(others(calciumLabel(), edited), [('Calcium', '200\u00a0mg', 0)]);
    });

    test('hàng app không tính, chất nhãn chỉ ghi %, hỗn hợp có chất con không ghi lượng', () {
      final label = _label([
        _fact('Calories', '10', 'Calorie(s)'),
        _fact('Iron', '', '', percent: '8'),
        _fact('Magnesium', '100', 'mg'),
        _fact('Herbal Blend', '350', 'mg'),
        _fact('Ginger Root', '', '', level: 1),
      ]);
      expect(others(label), [
        ('Calories', '10', 0),
        ('Iron', '8%', 0),
        ('Herbal Blend', '350\u00a0mg', 0),
        ('Ginger Root', '', 1),
      ]);
    });

    test('một chất ghi hai lượng: giữ cả hàng, vì khối Theo nhãn chỉ có một lượng', () {
      final label = _label([
        _fact('Zinc', '5', 'mg', serving: '1 Tablet(s)'),
        _fact('Zinc', '10', 'mg', serving: '2 Tablet(s)', sameRow: true),
      ]);
      expect(others(label), [('Zinc', '', 0)]);
    });

    test('khẩu phần in trên nhãn chỉ hiện khi nói nhiều hơn số đang lưu', () {
      String? printed(String serving, double units, {CountUnit unit = CountUnit.capsule}) =>
          printedServingOf(calciumLabel(serving: serving), Product(1, 'P', unit, units), testPack);
      expect(printed('1 Capsule(s)', 1), isNull);
      expect(printed('2 Vegetarian Capsule(s)', 2), isNull);
      expect(printed('4 Capsule(s)', 1), '4 Capsule(s)');
      expect(printed('1 Scoop(s) [30 g]', 30, unit: CountUnit.g), '1 Scoop(s) [30 g]');
    });
  });

  group('phiên bản nhãn cùng mã vạch', () {
    final old = calciumLabel(serving: '4 Capsule(s)', calcium: '800', vitaminD: '10');
    final current = calciumLabel();
    final twice = calciumLabel(serving: '2 Capsule(s)');
    final saved = savedIngredientsOf(current, testPack);
    DsldProductDetail? pick(List<DsldProductDetail> labels, {double units = 1}) =>
        labelVersionOf(Product(1, 'Canxi', CountUnit.capsule, units), saved, labels, testPack);

    test('lấy bản trùng lượng; cùng lượng thì bản trùng số viên', () {
      expect(pick([old, current]), same(current));
      expect(pick([twice, current]), same(current));
      expect(pick([current, twice], units: 2), same(twice));
    });

    test('chỉ trùng lượng thì bản đó; không bản nào trùng thì bản đầu; không có nhãn thì null', () {
      expect(pick([old, current], units: 3), same(current));
      expect(pick([old, calciumLabel(calcium: '600')]), same(old));
      expect(pick([]), isNull);
    });
  });

  group('uống mỗi ngày', () {
    Map<String, double> amounts(ProductDayUse use) => {
      for (final t in use.totals) t.key: double.parse(t.amount.toStringAsFixed(6)),
    };

    test('nhãn 1 viên 200 mg, lịch 2 viên × 2 lần: 4 viên, 800 mg', () {
      final use = _use(const [
        Schedule(1, 1, 480, 2, '2026-12-01', null),
        Schedule(2, 1, 1200, 2, '2026-12-01', null),
      ])!;
      expect((use.units, use.varies), (4, false));
      expect(amounts(use), {'calcium': 800, 'vitD': 10});
    });

    test('nhãn cho 2 viên, lịch 1 viên: nửa lượng trên nhãn', () {
      final use = _use(const [Schedule(1, 1, 480, 0.5, '2026-12-01', null)], unitsPerServing: 2)!;
      expect(use.units, 1);
      expect(amounts(use), {'calcium': 100, 'vitD': 1.25});
    });

    test('các ngày khác nhau: ngày nhiều nhất, khớp màn Tổng các chất', () {
      final schedules = [
        const Schedule(1, 1, 480, 1, '2026-12-01', null),
        const Schedule(2, 1, 1200, 2, '2026-12-01', null, weekdays: 4),
      ];
      final use = _use(schedules)!;
      expect((use.units, use.varies), (3, true));
      expect(amounts(use), {'calcium': 600, 'vitD': 7.5});
      expect(use.totals.whereType<NutrientTotal>().every((t) => t.flag == null), isTrue, reason: 'không so giới hạn');
    });

    test('không có lịch trong 7 ngày, hay chỉ có lịch của sản phẩm khác: không có khối', () {
      expect(_use(const []), isNull);
      expect(_use(const [Schedule(1, 2, 480, 1, '2026-12-01', null)]), isNull);
      expect(_use(const [Schedule(1, 1, 480, 1, '2027-03-01', null)]), isNull);
    });
  });
}
