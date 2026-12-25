// Kiểm số đọc được với số % in trên nhãn (đặc tả label-reading-accuracy, mục 4; thiết kế: câu "Số này chưa khớp với %
// in trên nhãn"). Daily Value của FDA chỉ dùng để bắt số đọc sai.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/label_percent_check.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

List<ParsedIngredientLine> _parse(List<String> rows) => SupplementLabelParser.parseLines(rows);

({double percent, double implied})? _check(String id, double amount, LabelUnit unit, List<double> percents) =>
    LabelPercentCheck.check(testPack, nutrientId: id, amount: amount, unit: unit, percents: percents);

ConfirmIngredientsViewModel _confirm(List<EditableIngredient> lines) {
  final vm = ConfirmIngredientsViewModel(settings: testApp().settingsRepository, pack: testPack, initialLines: lines);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('bộ đọc giữ số % sau lượng', () {
    test('số % ngay sau lượng, sau phần ngoặc, sau dấu chấm dẫn', () {
      for (final (row, percents) in const [
        ('Thiamin 1.9 mg 158%', [158.0]),
        ('Vitamin D (as cholecalciferol) 25 mcg (1,000 IU) 125%', [125.0]),
        ('Vitamin B12 (as methylcobalamin) 500 mcg .......20,833%', [20833.0]),
        ('Folate 680 mcg DFE (400 mcg folic acid) 170%', [170.0]),
        ('Zinc 15 mg <1%', <double>[]),
        ('Zinc 15 mg', <double>[]),
      ]) {
        expect(_parse([row]).single.labelPercents, percents, reason: row);
      }
    });

    test('dấu % đọc thành chữ số: thêm cách đọc bỏ chữ số đó', () {
      expect(_parse(['Zinc (as Zinc Gluconate) 5 mg 459%']).single.labelPercents, [459, 45]);
      expect(_parse(['Calcium 133 mg 459']).single.labelPercents, [45, 459]);
      expect(_parse(['Iron 14 mg 70']).single.labelPercents, [70, 7]);
      expect(_parse(['Zinc 2 mg 1370']).single.labelPercents, [13, 1370, 137]);
      // Một chữ số đứng riêng có thể là chú thích, không phải %.
      expect(_parse(['Zinc 15 mg 2']).single.labelPercents, isEmpty);
    });

    test('hai chất trên một hàng: mỗi chất giữ số % của mình', () {
      final lines = _parse(['Vitamin A 3,500 IU 70% Phosphorus 50 mg 5%']);
      expect([for (final l in lines) l.nutrientId], ['vitA', 'phosphorus']);
      expect(
        [for (final l in lines) l.labelPercents],
        [
          [70.0],
          [5.0],
        ],
      );
    });

    test('µg DFE, µg RAE đọc hỏng vẫn ra đúng đơn vị', () {
      expect(_parse(['Folate 668 mca DEE 170%']).single.unit, LabelUnit.ugDfe);
      expect(_parse(['Folate (as 120 mcg folic acid) 200 mog DE 50%']).single.unit, LabelUnit.ugDfe);
      expect(_parse(['Vitamin A (as Retinyl Palmitate) 40 mcq RAE 4%']).single.unit, LabelUnit.ugRae);
    });

    test('cách đọc khác của cùng chữ số lượng', () {
      expect(_parse(['Riboflavin 65 mg 500%']).single.altAmounts, [0.65, 6.5]);
      expect(_parse(['Thiamin 225 mg 150%']).single.altAmounts, [0.225, 2.25, 22.5]);
      expect(_parse(['Manganese .5 mg 250%']).single.altAmounts, [5]);
      // Số tận cùng bằng 0, số đã có dấu thập phân, số có dấu hàng nghìn: không có cách đọc khác.
      expect(_parse(['Selenium 110 mcg 22%']).single.altAmounts, isEmpty);
      expect(_parse(['Riboflavin 6.5 mg 500%']).single.altAmounts, isEmpty);
      expect(_parse(['Vitamin A 3,500 IU 70%']).single.altAmounts, isEmpty);
    });

    test('cùng một hàng đọc hai lần chỉ còn một dòng', () {
      final lines = _parse(['Iodine 3,000 mcg (3 mg) 2,000%', 'Iodine 3,000 mcg (3 mg) 2,000%']);
      expect(lines, hasLength(1));
    });
  });

  group('so với Daily Value', () {
    test('mất dấu thập phân thì lệch, gợi ý lượng theo bảng hiện hành', () {
      final r = _check('thiamin', 19, LabelUnit.mg, [158])!;
      expect(r.percent, 158);
      expect(r.implied, closeTo(1.896, 1e-9));
      expect(_check('thiamin', 1.9, LabelUnit.mg, [158]), isNull);
    });

    test('nhãn cũ in % theo bảng trước năm 2016 thì không báo', () {
      expect(_check('biotin', 300, LabelUnit.ug, [100]), isNull);
      expect(_check('vitD', 400, LabelUnit.iu, [100]), isNull);
      expect(_check('vitE', 30, LabelUnit.iu, [100]), isNull);
      expect(_check('chromium', 120, LabelUnit.ug, [100]), isNull);
    });

    test('khớp một trong các cách đọc số % thì không báo', () {
      expect(_check('zinc', 5, LabelUnit.mg, [459, 45]), isNull);
      expect(_check('zinc', 50, LabelUnit.mg, [459, 45]), isNull);
      expect(_check('zinc', 0.5, LabelUnit.mg, [459, 45]), isNotNull);
    });

    test('không kiểm khi không so được', () {
      // Chất không có Daily Value; IU mà bảng không ghi IU; thiếu số %.
      expect(_check('boron', 100, LabelUnit.mg, [500]), isNull);
      expect(_check('vitK', 10000, LabelUnit.iu, [1]), isNull);
      expect(_check('zinc', 15, LabelUnit.mg, const []), isNull);
      // Axit folic so với Daily Value của folate.
      expect(_check('folicAcid', 4000, LabelUnit.ug, [100]), isNotNull);
    });

    test('chọn cách đọc khớp với %: chỉ khi lệch và đúng một cách đọc khớp chặt', () {
      ({double amount, double percent})? pick(String id, double amount, List<double> p, List<double> alts) =>
          LabelPercentCheck.pickReading(
            testPack,
            nutrientId: id,
            amount: amount,
            unit: LabelUnit.mg,
            percents: p,
            alternatives: alts,
          );
      expect(pick('riboflavin', 65, [500], [0.65, 6.5]), (amount: 6.5, percent: 500.0));
      expect(pick('thiamin', 19, [158], [0.19, 1.9]), (amount: 1.9, percent: 158.0));
      // Lượng đọc được đã khớp: giữ.
      expect(pick('thiamin', 1.9, [158], [0.19, 19]), isNull);
      // Không cách đọc nào khớp chặt: giữ số đọc được (dòng có câu gợi ý số ngụ ý).
      expect(pick('thiamin', 19, [500], [0.19, 1.9]), isNull);
      // Hai cách đọc cùng khớp (với hai cách đọc số %): không chọn.
      expect(pick('zinc', 450, [45, 409], [4.5, 45]), isNull);
      expect(pick('riboflavin', 65, [500], const []), isNull);
    });

    test('beta-caroten ghi khối lượng: đổi sang µg vitamin A rồi mới so với số %', () {
      const mass = NutrientForm.betaCaroteneMass;
      ({double percent, double implied})? check(double mg, double percent) => LabelPercentCheck.check(
        testPack,
        nutrientId: 'vitA',
        form: mass,
        amount: mg,
        unit: LabelUnit.mg,
        percents: [percent],
      );
      bool agrees(String form) => LabelPercentCheck.agrees(
        testPack,
        nutrientId: 'vitA',
        form: form,
        amount: 6,
        unit: LabelUnit.mg,
        percents: const [333],
      );
      // 6 mg beta-caroten là 3.000 µg vitamin A, 333% giá trị hằng ngày.
      expect(check(6, 333), isNull);
      expect((agrees(mass), agrees(NutrientForm.betaCarotene)), (true, false));
      // Số đọc sai: lượng gợi ý theo đơn vị của dòng, là khối lượng beta-caroten.
      expect(check(60, 333)!.implied, closeTo(5.994, 1e-9));
      expect(
        LabelPercentCheck.pickReading(
          testPack,
          nutrientId: 'vitA',
          form: mass,
          amount: 12,
          unit: LabelUnit.mg,
          percents: const [67],
          alternatives: const [0.12, 1.2],
        ),
        (amount: 1.2, percent: 67.0),
      );
    });

    test('khớp chặt (chỉ lệch do làm tròn %) mới coi là bằng chứng lượng đúng', () {
      bool agrees(String id, double amount, LabelUnit unit, List<double> p) =>
          LabelPercentCheck.agrees(testPack, nutrientId: id, amount: amount, unit: unit, percents: p);
      expect(agrees('zinc', 15, LabelUnit.mg, [136]), isTrue);
      expect(agrees('vitA', 12880, LabelUnit.iu, [258]), isTrue);
      // Trong 3 lần nhưng không khớp chặt: không đủ để biết lượng là của chất này.
      expect(agrees('zinc', 18, LabelUnit.mg, [100]), isFalse);
      expect(agrees('zinc', 15, LabelUnit.mg, const []), isFalse);
    });

    test('lượng và một cách đọc khác của cùng chữ số đều khớp số %: không biết cách nào đúng', () {
      bool compete(String id, double amount, List<double> p, List<double> alts) => LabelPercentCheck.readingsCompete(
        testPack,
        nutrientId: id,
        amount: amount,
        unit: LabelUnit.mg,
        percents: p,
        alternatives: alts,
      );
      // Nhãn "Iron 1.4 mg 7%", OCR "Iron 14 ma 70": 14 mg gần 70%, 1,4 mg khớp 7%.
      expect(compete('iron', 14, [70, 7], [0.14, 1.4]), isTrue);
      expect(
        LabelPercentCheck.agrees(
          testPack,
          nutrientId: 'iron',
          amount: 14,
          unit: LabelUnit.mg,
          percents: const [70, 7],
          alternatives: const [0.14, 1.4],
        ),
        isFalse,
      );
      // Số % có dấu %, chỉ một cách đọc khớp: không cạnh tranh.
      expect(compete('zinc', 15, [136], [0.15, 1.5]), isFalse);
      // Lượng lệch số %: để chọn cách đọc (pickReading), không phải cạnh tranh.
      expect(compete('thiamin', 19, [158], [0.19, 1.9]), isFalse);
      expect(compete('iron', 14, [70, 7], const []), isFalse);
    });
  });

  group('màn Xác nhận', () {
    EditableIngredient line(String id, double amount, LabelUnit unit, List<double> percents) => EditableIngredient(
      nutrientId: id,
      labelAmount: amount,
      labelUnit: unit,
      origin: IngredientOrigin.ocr,
      labelPercents: percents,
    );

    test('số lệch % là dòng cần kiểm, kèm số % và lượng ngụ ý làm tròn', () {
      final l = line('thiamin', 19, LabelUnit.mg, [158]);
      final vm = _confirm([l]);
      expect(vm.reviewReason(l), IngredientReviewReason.percentMismatch);
      expect(vm.percentMismatch(l), (percent: 158.0, implied: 1.9));
      expect(vm.reviewCount, 1);
    });

    test('đọc theo %: lấy cách đọc khớp, dòng vẫn cần kiểm', () {
      final l = line('riboflavin', 65, LabelUnit.mg, [500])..altAmounts = [0.65, 6.5];
      final vm = _confirm([l]);
      expect(l.labelAmount, 6.5);
      expect(l.readByPercent, 500);
      expect(vm.reviewReason(l), IngredientReviewReason.readByPercent);
      vm.saveLine(0, EditableIngredient(nutrientId: 'riboflavin', labelAmount: 6.5, labelUnit: LabelUnit.mg));
      expect(vm.reviewReason(vm.lines.single), isNull);
    });

    test('sửa dòng qua bảng Sửa dòng thì hết cần kiểm', () {
      final l = line('thiamin', 19, LabelUnit.mg, [158]);
      final vm = _confirm([l]);
      // Bảng Sửa dòng trả dòng mới không giữ số % (người dùng đã so với nhãn).
      vm.saveLine(0, EditableIngredient(nutrientId: 'thiamin', labelAmount: 19, labelUnit: LabelUnit.mg));
      expect(vm.reviewReason(vm.lines.single), isNull);
    });

    test('lượng khớp chặt với % thì bỏ dấu hàng không chắc và số mơ hồ', () {
      final row = line('zinc', 15, LabelUnit.mg, [136])..rowUncertain = true;
      final amb = line('vitA', 12880, LabelUnit.iu, [258])..ambiguousAmount = true;
      final noPercent = line('zinc', 15, LabelUnit.mg, const [])..rowUncertain = true;
      final vm = _confirm([row, amb]);
      expect(vm.reviewReason(row), isNull);
      expect(vm.reviewReason(amb), isNull);
      expect(_confirm([noPercent]).reviewReason(noPercent), IngredientReviewReason.rowUnclear);
    });

    test('hai cách đọc cùng khớp %: dòng cần kiểm như số thiếu dấu thập phân, sửa dòng thì hết', () {
      final l = line('iron', 14, LabelUnit.mg, [70, 7])..altAmounts = [0.14, 1.4];
      final vm = _confirm([l]);
      expect(l.labelAmount, 14);
      expect(vm.reviewReason(l), IngredientReviewReason.lostDecimal);
      vm.saveLine(0, EditableIngredient(nutrientId: 'iron', labelAmount: 1.4, labelUnit: LabelUnit.mg));
      expect(vm.reviewReason(vm.lines.single), isNull);
    });
  });

  testWidgets('màn Xác nhận và bảng Sửa dòng hiện câu số đọc theo % in trên nhãn', (tester) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    final screen = testConfirmIngredientsScreen(state, [
      EditableIngredient(
        nutrientId: 'riboflavin',
        labelAmount: 65,
        labelUnit: LabelUnit.mg,
        origin: IngredientOrigin.ocr,
        labelPercents: const [500],
        altAmounts: const [0.65, 6.5],
      ),
    ]);
    await pumpApp(tester, state, screen);
    expect(find.text('Số này đọc theo % in trên nhãn (500%): 6,5 mg. Bấm Sửa nếu khác nhãn.'), findsOneWidget);

    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(find.text('Số này đọc theo % in trên nhãn (500%): 6,5 mg. So với nhãn rồi bấm Xác nhận.'), findsOneWidget);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.textContaining('đọc theo % in trên nhãn'), findsNothing);
  });

  testWidgets('màn Xác nhận và bảng Sửa dòng hiện câu số lệch % in trên nhãn', (tester) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    final screen = testConfirmIngredientsScreen(state, [
      EditableIngredient(
        nutrientId: 'thiamin',
        labelAmount: 19,
        labelUnit: LabelUnit.mg,
        origin: IngredientOrigin.ocr,
        labelPercents: const [158],
      ),
    ]);
    await pumpApp(tester, state, screen);
    expect(
      find.text('Số này chưa khớp với % in trên nhãn (158%): theo đó khoảng 1,9 mg. Bấm Sửa để so với nhãn.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(
      find.text('Số này chưa khớp với % in trên nhãn (158%): theo đó khoảng 1,9 mg. So với nhãn rồi bấm Xác nhận.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.textContaining('chưa khớp với % in trên nhãn'), findsNothing);
  });
}
