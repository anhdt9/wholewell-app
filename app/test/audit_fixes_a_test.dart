// Sửa lỗi kiểm toán 02/12/2026, phần A (docs/specs/audit-fixes-2026-12.md): số liệu khi nhập nhãn bổ sung và món, đi
// qua đường nhập thật (chữ nhãn hoặc dữ liệu DSLD → dòng thành phần đã lưu → dòng nhật ký, lượng tính giới hạn).
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';
import 'package:wholewell/ui/food/view_models/label_food_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import 'helpers/pump_app.dart';

/// Lưu các dòng (như bấm Xác nhận) vào một sản phẩm rồi lấy dòng nhật ký của một khẩu phần.
Future<List<IntakeLine>> _savedDoseLines(List<EditableIngredient> lines) async {
  final journal = InMemoryJournalRepository();
  final pid = await journal.addProduct('Thử', CountUnit.tablet, 1);
  await journal.saveProductIngredients(pid, [
    for (final l in lines)
      SupplementIngredientHelper.toDraft(
        testPack,
        nutrientId: l.nutrientId,
        freeName: l.freeName,
        form: l.form,
        labelAmount: l.labelAmount,
        labelUnit: l.labelUnit!,
        isCompound: l.isCompound,
        origin: l.origin,
        confirmed: true,
        folicAcidUg: l.folicAcidUg,
      ),
  ]);
  final detail = await journal.productDetail(pid);
  return doseLinesFromIngredients(testPack, detail.ingredients, 1);
}

Future<List<IntakeLine>> _fromLabel(String line) => _savedDoseLines([
  for (final p in SupplementLabelParser.parseLines([line])) EditableIngredient.fromParsed(p),
]);

/// Chữ OCR [ocr] và gợi ý AI [aiIngredients] qua bước hợp nhất của màn quét, rồi lưu như bấm Xác nhận.
Future<List<IntakeLine>> _fromAi(List<String> ocr, List<Map<String, Object>> aiIngredients) {
  final ai = SupplementLabelParser.parseAiJson(jsonEncode({'ingredients': aiIngredients}), ocr)!;
  final merged = SupplementLabelParser.crossCheckAi(ai, SupplementLabelParser.parsePackage(ocr), ocr);
  return _savedDoseLines([for (final p in merged.ingredients) EditableIngredient.fromParsed(p)]);
}

double _sum(List<IntakeLine> lines, String nutrientId, {bool ul = false}) =>
    lines.fold(0.0, (s, l) => s + ((ul ? l.ulAmounts : l.amounts)?[nutrientId] ?? 0));

DsldFact _fact(String ing, String amount, String unit, String group, {String cat = 'vitamin'}) =>
    DsldFact(ingredient: ing, category: cat, amount: amount, unit: unit, dvPercent: '', dvGroup: group);

DsldProductDetail _dsld({String serving = '1 Tablet(s)', String form = 'Tablet', List<DsldFact> facts = const []}) =>
    DsldProductDetail(
      dsldId: 1,
      barcode: '',
      productName: 'Thử',
      brandName: '',
      servingSize: serving,
      supplementForm: form,
      netContents: '',
      suggestedUse: '',
      otherIngredients: '',
      facts: facts,
    );

const _adult = 'Adults and children 4 or more years of age';
const _child = 'Children less than 4 years of age';

void main() {
  group('A1 số có dấu phân cách', () {
    test('kiểm lại f2ccbf7: số thiếu số 0 đầu (.025 mg, ,025 mg) là 25 µg, không cần kiểm', () async {
      for (final label in ['Vitamin D .025 mg', 'Vitamin D ,025 mg']) {
        final parsed = SupplementLabelParser.parseLines([label]).single;
        expect((parsed.amount, parsed.unit, parsed.ambiguousAmount), (0.025, LabelUnit.mg, false), reason: label);
        expect(_sum(await _fromLabel(label), 'vitD'), closeTo(25, 1e-9), reason: label);
      }
    });

    test('tái kiểm: số nhiều nhóm hàng nghìn (1,234,567 và 1.000.000) đọc đủ, không cần kiểm, tới nhật ký', () async {
      for (final (label, amount) in [('Vitamin D 1,234,567 IU', 1234567.0), ('Vitamin D 1.000.000 IU', 1000000.0)]) {
        final parsed = SupplementLabelParser.parseLines([label]).single;
        expect((parsed.amount, parsed.unit, parsed.ambiguousAmount), (amount, LabelUnit.iu, false), reason: label);
        expect(_sum(await _fromLabel(label), 'vitD'), closeTo(amount * 0.025, 1e-6), reason: label);
      }
      // Nhiều dòng trên một dòng OCR: số của dòng sau không bị cắt mất chữ số đầu.
      final two = SupplementLabelParser.parseLines(['Vitamin D 1,000,000 IU, Vitamin C 1,250 mg']);
      expect([for (final p in two) (p.nutrientId, p.amount)], [('vitD', 1000000.0), ('vitC', 1250.0)]);
    });

    test('0.025 mg và 0,025 mg là 25 µg tới dòng nhật ký, không cần kiểm', () async {
      for (final label in ['Vitamin D 0.025 mg', 'Vitamin D 0,025 mg']) {
        final parsed = SupplementLabelParser.parseLines([label]).single;
        expect((parsed.amount, parsed.unit, parsed.ambiguousAmount), (0.025, LabelUnit.mg, false), reason: label);
        expect(_sum(await _fromLabel(label), 'vitD'), closeTo(25, 1e-9), reason: label);
      }
    });

    test('1.000 IU và 2,500 mcg đọc hàng nghìn nhưng phải kiểm; 500 mg không phải kiểm', () async {
      final a = SupplementLabelParser.parseLines(['Vitamin D 1.000 IU']).single;
      expect((a.amount, a.ambiguousAmount), (1000.0, true));
      final b = SupplementLabelParser.parseLines(['Biotin 2,500 mcg']).single;
      expect((b.amount, b.ambiguousAmount), (2500.0, true));
      final c = SupplementLabelParser.parseLines(['Vitamin C 500 mg']).single;
      expect(c.ambiguousAmount, isFalse);

      final vm = ConfirmIngredientsViewModel(
        settings: testApp().settingsRepository,
        pack: testPack,
        initialLines: [EditableIngredient.fromParsed(a)..confirmed = true],
      );
      addTearDown(vm.dispose);
      expect(vm.reviewReason(vm.lines.single), IngredientReviewReason.ambiguousNumber);
      expect(vm.allConfirmed, isFalse);
    });

    test('AI: số khớp chữ kiểu 1.000 trên ảnh thì dòng AI cũng phải kiểm', () {
      final ocr = ['Vitamin D 1.000 IU'];
      final ai = SupplementLabelParser.parseAiJson(
        '{"ingredients":[{"name":"Vitamin D","amount":1000,"unit":"IU"}]}',
        ocr,
      )!;
      final merged = SupplementLabelParser.crossCheckAi(ai, SupplementLabelParser.parsePackage(ocr), ocr);
      expect(merged.ingredients.single.ambiguousAmount, isTrue);
    });
  });

  group('A2 vitamin A theo dạng', () {
    test('chỉ beta / chỉ retinyl / cả hai: lượng tính giới hạn sau khi lưu', () async {
      final beta = await _fromLabel('Vitamin A (as beta-carotene) 900 mcg RAE');
      final retinyl = await _fromLabel('Vitamin A (as retinyl palmitate) 900 mcg RAE');
      final mixed = await _fromLabel('Vitamin A (as retinyl palmitate and beta-carotene) 5000 mcg RAE');
      expect(
        SupplementLabelParser.parseLines(['Vitamin A (as retinyl palmitate and beta-carotene) 5000 mcg RAE'])
            .single
            .form,
        NutrientForm.unknown,
      );
      expect(_sum(beta, 'retinol'), 0, reason: 'beta-caroten không tính vào giới hạn');
      expect(_sum(retinyl, 'retinol'), closeTo(900, 1e-9));
      expect(_sum(mixed, 'retinol'), closeTo(5000, 1e-9), reason: 'chưa rõ tỷ lệ: tính cả vào giới hạn');
    });

    test('tái kiểm: dấu phẩy giữa hai dạng không làm mất phần retinol (OCR)', () async {
      final lines = await _fromLabel('Vitamin A (as retinyl palmitate, beta-carotene) 5000 mcg RAE');
      expect(lines, hasLength(1));
      expect(_sum(lines, 'retinol'), closeTo(5000, 1e-9));
    });

    test(
      'tái kiểm: AI chỉ nhận beta-caroten mà ảnh ghi cả retinyl: vẫn tính 5.000 µg vào giới hạn sau khi lưu',
      () async {
        for (final ocr in [
          'Vitamin A (as retinyl palmitate and beta-carotene) 5000 mcg RAE',
          'Vitamin A (as retinyl palmitate, beta-carotene) 5000 mcg RAE',
        ]) {
          final lines = await _fromAi(
            [ocr],
            [
              {'name': 'Vitamin A', 'amount': 5000, 'unit': 'mcg RAE', 'form': 'beta-carotene'},
            ],
          );
          expect(_sum(lines, 'retinol'), closeTo(5000, 1e-9), reason: ocr);
        }
        // Ảnh chỉ ghi beta-caroten và AI cũng vậy: không tính vào giới hạn.
        final beta = await _fromAi(
          ['Vitamin A (as beta-carotene) 900 mcg RAE'],
          [
            {'name': 'Vitamin A', 'amount': 900, 'unit': 'mcg RAE', 'form': 'beta-carotene'},
          ],
        );
        expect(_sum(beta, 'retinol'), 0);
      },
    );

    test('kiểm lại f2ccbf7: hai dạng không có ngoặc, cách nhau dấu phẩy: OCR và AI đều tính 5.000 µg', () async {
      const ocr = 'Vitamin A as retinyl palmitate, beta-carotene 5000 mcg RAE';
      final lines = await _fromLabel(ocr);
      expect(lines, hasLength(1));
      expect(_sum(lines, 'retinol'), closeTo(5000, 1e-9));
      final ai = await _fromAi(
        [ocr],
        [
          {'name': 'Vitamin A', 'amount': 5000, 'unit': 'mcg RAE', 'form': 'beta-carotene'},
        ],
      );
      expect(_sum(ai, 'retinol'), closeTo(5000, 1e-9));
    });

    test('tái kiểm 03/12/2026: OCR ngắt dòng ngay sau "retinyl palmitate,": OCR và AI vẫn tính 5.000 µg', () async {
      for (final ocr in [
        ['Vitamin A (as retinyl palmitate,', 'beta-carotene) 5000 mcg RAE'],
        ['Vitamin A as retinyl palmitate,', 'beta-carotene 5000 mcg RAE'],
      ]) {
        final parsed = await _savedDoseLines([
          for (final p in SupplementLabelParser.parseLines(ocr)) EditableIngredient.fromParsed(p),
        ]);
        expect(_sum(parsed, 'retinol'), closeTo(5000, 1e-9), reason: '$ocr');
        final ai = await _fromAi(ocr, [
          {'name': 'Vitamin A', 'amount': 5000, 'unit': 'mcg RAE', 'form': 'beta-carotene'},
        ]);
        expect(_sum(ai, 'retinol'), closeTo(5000, 1e-9), reason: 'AI $ocr');
      }
    });

    test('tái kiểm 03/12/2026: hai lượng ghi riêng trên một dòng: chỉ 500 µg retinyl tính vào giới hạn', () async {
      for (final ocr in [
        'Vitamin A as beta-carotene 3000 mcg RAE, as retinyl palmitate 500 mcg RAE',
        'Beta-carotene 3000 mcg RAE, Retinyl palmitate 500 mcg RAE',
        'Vitamin A 3000 mcg RAE as beta-carotene, 500 mcg RAE as retinyl palmitate',
        'Vitamin A (as beta-carotene) 3000 mcg RAE, (as retinyl palmitate) 500 mcg RAE',
      ]) {
        final lines = await _fromLabel(ocr);
        expect(_sum(lines, 'retinol'), closeTo(500, 1e-9), reason: ocr);
        expect(_sum(lines, 'vitA'), closeTo(3500, 1e-9), reason: ocr);
        final ai = await _fromAi(
          [ocr],
          [
            {'name': 'Vitamin A', 'amount': 3000, 'unit': 'mcg RAE', 'form': 'beta-carotene'},
            {'name': 'Vitamin A', 'amount': 500, 'unit': 'mcg RAE', 'form': 'retinyl palmitate'},
          ],
        );
        expect(_sum(ai, 'retinol'), closeTo(500, 1e-9), reason: 'AI $ocr');
      }
      // Không tách được lượng nào thuộc dạng nào: vẫn tính thận trọng (không bao giờ ít hơn phần retinyl).
      final mixed = await _fromLabel('Vitamin A 3000 mcg RAE (as beta-carotene) 500 mcg RAE (as retinyl palmitate)');
      expect(_sum(mixed, 'retinol'), greaterThanOrEqualTo(500));
    });

    test('nhánh AI: hỗn hợp cũng là dạng chưa rõ', () {
      final ai = SupplementLabelParser.parseAiJson(
        '{"ingredients":[{"name":"Vitamin A","amount":5000,"unit":"mcg RAE", '
        '"form":"retinyl palmitate and beta-carotene"}]}',
        const [],
      )!;
      expect(ai.ingredients.single.form, NutrientForm.unknown);
    });
  });

  test('A3 folate kèm axit folic trong ngoặc: hai thứ tự chữ cho cùng một dòng, cùng lượng', () async {
    final a = await _fromLabel('Folate 680 mcg DFE (folic acid 400 mcg)');
    final b = await _fromLabel('Folate 680 mcg DFE (400 mcg folic acid)');
    for (final lines in [a, b]) {
      expect(lines, hasLength(1));
      expect(_sum(lines, 'folate'), closeTo(680, 1e-9));
    }
    expect(_sum(a, 'folicAcid'), closeTo(400, 1e-9), reason: 'phần giới hạn: axit folic suy ra từ DFE, không cộng đôi');
    expect(_sum(b, 'folicAcid'), _sum(a, 'folicAcid'));
  });

  test(
    'A3 tái kiểm: AI trả cả folate và axit folic trong ngoặc: hai thứ tự chữ, sau khi lưu bằng kết quả OCR',
    () async {
      final ocrOnly = await _fromLabel('Folate 680 mcg DFE (folic acid 400 mcg)');
      for (final ocr in ['Folate 680 mcg DFE (folic acid 400 mcg)', 'Folate 680 mcg DFE (400 mcg folic acid)']) {
        final lines = await _fromAi(
          [ocr],
          [
            {'name': 'Folate', 'amount': 680, 'unit': 'mcg DFE'},
            {'name': 'Folic acid', 'amount': 400, 'unit': 'mcg'},
          ],
        );
        expect(lines, hasLength(1), reason: ocr);
        expect(_sum(lines, 'folate'), closeTo(680, 1e-9), reason: ocr);
        expect(_sum(lines, 'folicAcid'), closeTo(_sum(ocrOnly, 'folicAcid'), 1e-9), reason: ocr);
      }
      // Kiểm lại f2ccbf7: OCR tách phần ngoặc sang dòng sau, hoặc đọc thêm một dòng rời "400 mcg".
      const bothAi = [
        {'name': 'Folate', 'amount': 680, 'unit': 'mcg DFE'},
        {'name': 'Folic acid', 'amount': 400, 'unit': 'mcg'},
      ];
      for (final ocr in [
        ['Folate 680 mcg DFE', '(400 mcg folic acid)'],
        ['Folate 680 mcg DFE', '(folic acid 400 mcg)'],
        ['Folate 680 mcg DFE (400 mcg folic acid)', '400 mcg'],
      ]) {
        for (final lines in [
          await _savedDoseLines([
            for (final p in SupplementLabelParser.parseLines(ocr)) EditableIngredient.fromParsed(p),
          ]),
          await _fromAi(ocr, bothAi),
        ]) {
          expect(lines, hasLength(1), reason: '$ocr');
          expect(_sum(lines, 'folate'), closeTo(680, 1e-9), reason: '$ocr');
          expect(_sum(lines, 'folicAcid'), closeTo(_sum(ocrOnly, 'folicAcid'), 1e-9), reason: '$ocr');
        }
      }
      // Axit folic ghi riêng một dòng nhãn (không phải trong ngoặc của dòng folate): vẫn là một dòng riêng.
      final separate = await _fromAi(
        ['Folate 680 mcg DFE', 'Folic acid 400 mcg'],
        [
          {'name': 'Folate', 'amount': 680, 'unit': 'mcg DFE'},
          {'name': 'Folic acid', 'amount': 400, 'unit': 'mcg'},
        ],
      );
      expect(separate, hasLength(2));
    },
  );

  test(
    'A3 tái kiểm 03/12/2026: nhãn làm tròn (1700 µg DFE, 1020 µg axit folic): lưu đúng 1.020 µg, một dòng',
    () async {
      for (final ocr in [
        ['Folate 1700 mcg DFE (1020 mcg folic acid)'],
        ['Folate 1700 mcg DFE (folic acid 1020 mcg)'],
        ['Folate 1700 mcg DFE (1.02 mg folic acid)'],
        ['Folate 1700 mcg DFE', '(1020 mcg folic acid)'],
      ]) {
        final parsed = SupplementLabelParser.parseLines(ocr);
        expect(parsed.single.folicAcidUg, closeTo(1020, 1e-9), reason: '$ocr');
        final saved = await _savedDoseLines([for (final p in parsed) EditableIngredient.fromParsed(p)]);
        expect(saved, hasLength(1), reason: '$ocr');
        expect(_sum(saved, 'folate'), closeTo(1700, 1e-9), reason: '$ocr');
        expect(_sum(saved, 'folicAcid'), closeTo(1020, 1e-9), reason: '$ocr');
        // AI trả cả hai, hoặc bỏ lượng axit folic: vẫn một dòng, 1.020 µg.
        for (final ai in [
          [
            {'name': 'Folate', 'amount': 1700, 'unit': 'mcg DFE'},
            if (ocr.first.contains('1.02 mg'))
              {'name': 'Folic acid', 'amount': 1.02, 'unit': 'mg'}
            else
              {'name': 'Folic acid', 'amount': 1020, 'unit': 'mcg'},
          ],
          [
            {'name': 'Folate', 'amount': 1700, 'unit': 'mcg DFE'},
          ],
        ]) {
          final lines = await _fromAi(ocr, ai);
          expect(lines, hasLength(1), reason: 'AI $ocr ${ai.length}');
          expect(_sum(lines, 'folicAcid'), closeTo(1020, 1e-9), reason: 'AI $ocr ${ai.length}');
        }
      }
      // Lượng vượt giới hạn 1.000 µg của người lớn: có cờ vượt.
      final p = testPack;
      final lines = await _fromLabel('Folate 1700 mcg DFE (1020 mcg folic acid)');
      final flags = UnitConverter(p).convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'folate',
          source: IntakeSource.supplement,
          form: NutrientForm.unknown,
          amount: 1700,
          unit: LabelUnit.ugDfe,
          secondaryFolicAcidUg: 1020,
        ),
      );
      expect(flags.amounts['folicAcid'], _sum(lines, 'folicAcid'));
      // Lưu rồi mở lại để sửa: còn số axit folic; đổi lượng thì bỏ (bảng sửa dòng).
      final journal = InMemoryJournalRepository();
      final pid = await journal.addProduct('Thử', CountUnit.tablet, 1);
      final draft = SupplementIngredientHelper.toDraft(
        testPack,
        nutrientId: 'folate',
        freeName: null,
        form: NutrientForm.unknown,
        labelAmount: 1700,
        labelUnit: LabelUnit.ugDfe,
        isCompound: false,
        origin: IngredientOrigin.ocr,
        confirmed: true,
        folicAcidUg: 1020,
      );
      await journal.saveProductIngredients(pid, [draft]);
      final again = EditableIngredient.fromSaved((await journal.productDetail(pid)).ingredients.single);
      expect(again.folicAcidUg, 1020);
      // Đổi sang µg axit folic thì số kèm không còn ý nghĩa.
      expect(SupplementIngredientHelper.folicAcidFor('folate', LabelUnit.ug, 1020), isNull);
    },
  );

  test('A4 Ghi một lần vitamin E 1.200 IU giữ mặc định: tính như nhãn không ghi (1.090,91 mg vào giới hạn)', () async {
    await withClock(Clock.fixed(DateTime(2026, 12, 2, 9)), () async {
      final doses = FakeSupplementDoseRepository();
      final vm = SupplementDoseViewModel(
        supplements: FakeSupplementRepository(),
        doses: doses,
        journalDay: FakeJournalDayRepository(),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 2)),
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      vm
        ..startOneOff()
        ..addLine('vitE');
      expect(vm.lines.single.eForm, OneOffVitEForm.unknown);
      vm.updateLine(vm.lines.single, (l) {
        l
          ..amountText = '1200'
          ..iu = true;
      });
      await vm.save.execute((amountText: '', name: '', expired: ExpiredBoxChoice.ask));
      final line = doses.manual.single.lines.single;
      expect(line.form, NutrientForm.unknown);
      expect(line.ulAmounts!['vitE'], closeTo(1090.909, 1e-3));

      // Cùng nhãn qua kho (dạng chưa rõ) cho cùng lượng tính giới hạn.
      final viaProduct = await _savedDoseLines([
        EditableIngredient(nutrientId: 'vitE', labelAmount: 1200, labelUnit: LabelUnit.iu, confirmed: true),
      ]);
      expect(viaProduct.single.ulAmounts!['vitE'], closeTo(line.ulAmounts!['vitE']!, 1e-9));
    });
  });

  group('A5 DSLD nhiều nhóm giá trị hằng ngày', () {
    test('2870: hai dòng vitamin C 90 mg (người lớn, trẻ dưới 4 tuổi) → một dòng 90 mg', () async {
      final m = DsldIngredientMapper.mapProduct(
        _dsld(
          facts: [
            _fact('Vitamin C', '90', 'mg', _adult),
            _fact('Vitamin C', '90', 'mg', _child),
            _fact('Zinc', '5', 'mg', _adult, cat: 'mineral'),
            _fact('Zinc', '3', 'mg', _child, cat: 'mineral'),
          ],
        ),
        testPack,
      );
      expect([for (final i in m.ingredients) (i.nutrientId, i.labelAmount)], [('vitC', 90.0), ('zinc', 5.0)]);
      expect(m.ingredients.every((i) => !i.groupsDiffer), isTrue);
      expect(_sum(await _savedDoseLines([for (final i in m.ingredients) i..confirmed = true]), 'vitC'), 90);
    });

    test('không có nhóm người lớn: gộp dòng trùng; khác lượng thì phải kiểm', () {
      final m = DsldIngredientMapper.mapProduct(
        _dsld(
          facts: [
            _fact('Vitamin C', '50', 'mg', _child),
            _fact('Vitamin C', '50', 'mg', 'Pregnant or lactating women'),
            _fact('Iron', '10', 'mg', _child, cat: 'mineral'),
            _fact('Iron', '27', 'mg', 'Pregnant or lactating women', cat: 'mineral'),
          ],
        ),
        testPack,
      );
      expect([for (final i in m.ingredients) (i.nutrientId, i.groupsDiffer)], [('vitC', false), ('iron', true)]);
      final vm = ConfirmIngredientsViewModel(
        settings: testApp().settingsRepository,
        pack: testPack,
        initialLines: [for (final i in m.ingredients) i..confirmed = true],
        fromDsld: true,
      );
      addTearDown(vm.dispose);
      expect(vm.reviewReason(vm.lines[1]), IngredientReviewReason.groupsDiffer);
    });
  });

  test('A6 khẩu phần theo thìa: không ghi gam thì để trống; có gam thì dùng số gam', () {
    final tsp = DsldIngredientMapper.mapProduct(
      _dsld(serving: '0.25 Teaspoon(s) [1/4 teaspoon]', form: 'Powder'),
      testPack,
    );
    expect((tsp.suggestedUnitsPerServing, tsp.servingNeedsInput), (null, true));
    final liquid = DsldIngredientMapper.mapProduct(_dsld(serving: '1 tsp [4-8 mL]', form: 'Liquid'), testPack);
    expect(liquid.servingNeedsInput, isTrue);
    final scoop = DsldIngredientMapper.mapProduct(_dsld(serving: '1 Scoop(s) [30 g]', form: 'Powder'), testPack);
    expect((scoop.suggestedCountUnit, scoop.suggestedUnitsPerServing), (CountUnit.g, 30.0));
    final tablet = DsldIngredientMapper.mapProduct(_dsld(serving: '2 Tablet(s)'), testPack);
    expect((tablet.suggestedCountUnit, tablet.suggestedUnitsPerServing), (CountUnit.tablet, 2.0));
  });

  test('A7 nhãn món: niacin chỉ chọn mg; mọi đơn vị còn lại đổi được (không lỗi khi lưu)', () async {
    final state = testApp();
    final vm = LabelFoodViewModel(
      food: state.foodRepository,
      settings: state.settingsRepository,
      viewedDay: state.viewedDay,
      pack: testPack,
      initialMeal: Meal.lunch,
    );
    addTearDown(vm.dispose);
    expect(vm.convertibleUnits('niacin', const [LabelUnit.mg, LabelUnit.ug]), [LabelUnit.mg]);
    for (final id in testPack.nutrients.keys) {
      final ok = vm.convertibleUnits(id, LabelUnit.values);
      final converter = UnitConverter(testPack);
      for (final u in ok) {
        converter.convertIntakeLine(IntakeLineInput(nutrientId: id, source: IntakeSource.food, amount: 1, unit: u));
      }
    }
  });

  group('A8 câu vẫn vượt giới hạn theo đơn vị đã chọn', () {
    Future<void> show(WidgetTester tester, {required bool iu}) async {
      final state = testApp();
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      if (!iu) await state.journal.setUiState(UiStateKeys.vitaminDUnit, 'ug');
      await pumpApp(
        tester,
        state,
        Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => presentFoodFeedback(
                ctx,
                feedback: const FoodLogFeedback(
                  summary: TextSummary('Đã ghi'),
                  stillOverUl: [StillOverUl('vitD', 125)],
                ),
                pack: testPack,
              ),
              child: const Text('Hiện'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Hiện'));
      await tester.pump();
    }

    testWidgets('bật IU: 5000 IU', (tester) async {
      await show(tester, iu: true);
      expect(find.textContaining('vẫn vượt giới hạn: 5000 IU'), findsOneWidget);
    });

    testWidgets('tắt IU: 125 µg', (tester) async {
      await show(tester, iu: false);
      expect(find.textContaining('vẫn vượt giới hạn: 125 µg'), findsOneWidget);
    });
  });
}
