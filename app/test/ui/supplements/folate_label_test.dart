// Folate trên nhãn: axit folic là phần của tổng DFE (DSLD, bộ đọc chữ, món theo nhãn).
// (Đổi tên từ `audit_an_toan_2026_12_11_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
// Rà soát an toàn dinh dưỡng và rà soát dinh dưỡng thể thao ngày 11/12/2026: các lỗi sửa không đổi giao diện. Đọc bản
// ghi thật trong thư viện DSLD đóng gói, không dựng dữ liệu tay.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../../helpers/pump_app.dart';

void main() {
  late SqliteDsldLibraryRepository lib;
  late Database raw;
  late Directory dir;

  setUpAll(() async {
    final manifest = jsonDecode(File('assets/dsld_library_manifest.json').readAsStringSync()) as Map<String, Object?>;
    dir = Directory.systemTemp.createTempSync('ww_dsld_folate_');
    final path = '${dir.path}/dsld.db';
    final out = File(path).openWrite();
    await File('assets/dsld_library.db.gz').openRead().transform(gzip.decoder).pipe(out);
    lib = await SqliteDsldLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: manifest['dbSha256']! as String,
    );
    raw = sqlite3.open(path, mode: OpenMode.readOnly);
  });

  tearDownAll(() {
    raw.close();
    lib.close();
    dir.deleteSync(recursive: true);
  });

  group('folate DSLD: dòng axit folic là phần của tổng DFE (rà soát an toàn, mục 1)', () {
    test(
      'nhãn 77038: một dòng folate 1.360 µg DFE kèm 800 µg axit folic; giới hạn tính 800, không phải 1.600',
      () async {
        final m = DsldIngredientMapper.mapProduct((await lib.getDetail(77038))!, testPack);
        expect(m.ingredients.where((i) => i.nutrientId == 'folicAcid'), isEmpty);
        final folate = m.ingredients.singleWhere((i) => i.nutrientId == 'folate');
        expect((folate.labelAmount, folate.labelUnit, folate.folicAcidUg), (1360.0, LabelUnit.ugDfe, 800.0));

        final line = SupplementIngredientHelper.convertLine(
          testPack,
          nutrientId: folate.nutrientId,
          form: folate.form,
          amount: folate.labelAmount!,
          unit: folate.labelUnit!,
          isCompound: folate.isCompound,
          folicAcidUg: folate.folicAcidUg,
        );
        expect(line.amounts['folate'], 1360);
        expect(line.amounts['folicAcid'], 800);
      },
    );

    test('mọi nhãn có tổng folate DFE đủ chứa dòng axit folic: không còn dòng axit folic riêng', () async {
      final ids = [
        for (final r in raw.select('''
          SELECT DISTINCT a.dsld_id FROM facts a JOIN facts b ON a.dsld_id = b.dsld_id
          WHERE a.ingredient = 'Folate' AND lower(a.unit) = 'mcg dfe'
            AND b.ingredient = 'Folic Acid' AND lower(b.unit) = 'mcg'
            AND CAST(b.amount AS REAL) > 0 AND CAST(b.amount AS REAL) * 1.7 <= CAST(a.amount AS REAL) * 1.05
          LIMIT 200'''))
          r['dsld_id'] as int,
      ];
      expect(ids, isNotEmpty);
      for (final id in ids) {
        final m = DsldIngredientMapper.mapProduct((await lib.getDetail(id))!, testPack);
        final folate = m.ingredients.where((i) => i.nutrientId == 'folate' && i.labelUnit == LabelUnit.ugDfe);
        if (folate.length != 1 || folate.single.form != NutrientForm.unknown) continue;
        expect(m.ingredients.where((i) => i.nutrientId == 'folicAcid'), isEmpty, reason: 'DSLD $id');
        expect(folate.single.folicAcidUg, isNotNull, reason: 'DSLD $id');
      }
    });

    test(
      'dòng DSLD methylfolate ghi µg DFE (Metafolin, Quatrefolic…): dạng folate tự nhiên, không vào giới hạn',
      () async {
        final ids = [
          for (final r in raw.select('''
          SELECT DISTINCT dsld_id FROM facts
          WHERE lower(unit) = 'mcg dfe' AND CAST(amount AS REAL) > 0
            AND (lower(ingredient) LIKE '%metafolin%' OR lower(ingredient) LIKE '%quatrefolic%'
              OR lower(ingredient) LIKE '%methylfolate%')
            AND lower(ingredient) NOT LIKE '%folic acid%'
          LIMIT 100'''))
            r['dsld_id'] as int,
        ];
        expect(ids, isNotEmpty);
        for (final id in ids) {
          final m = DsldIngredientMapper.mapProduct((await lib.getDetail(id))!, testPack);
          final dfe = [
            for (final i in m.ingredients)
              if (i.labelUnit == LabelUnit.ugDfe) i,
          ];
          final methyl = dfe.where((i) => i.nutrientId == 'folate' && i.form == NutrientForm.naturalFolate);
          // Nhãn đã ghi tổng ở hàng "Folate" thì hàng methylfolate là một phần của tổng đó, không cộng thêm (đặc tả
          // dsld-library, mục 6): tên đưa vào chỗ dạng của tổng (278676: tổng 1.700, axit folic 680, methylfolate 1.020 µg
          // DFE), hay là chất khác khi DSLD xếp vào nhóm khác (230789: tổng 2.000, "Quatrefolic" 1.000 µg DFE). DSLD có
          // khi ghi tổng thiếu chữ DFE (307154).
          final folate = dfe.where((i) => i.nutrientId == 'folate');
          // 273343: hai hàng ngang nhau, mỗi hàng một số %.
          expect(folate, hasLength(id == 273343 ? 2 : lessThan(2)), reason: 'DSLD $id');
          final inTotalForm = folate.where((i) => (i.labelForm ?? '').contains('Methylfolate'));
          final notAdded = dfe.where((i) => i.nutrientId == null);
          for (final i in notAdded) {
            final inTotal = m.ingredients.any(
              (f) =>
                  f.nutrientId == 'folate' &&
                  (f.labelUnit == LabelUnit.ugDfe || f.labelUnit == LabelUnit.ug) &&
                  f.labelAmount! >= i.labelAmount!,
            );
            expect(inTotal, isTrue, reason: 'DSLD $id');
          }
          expect([...methyl, ...inTotalForm, ...notAdded], isNotEmpty, reason: 'DSLD $id');
        }
      },
    );
  });
  group('folate DSLD: dạng methylfolate ở trường dạng, tên dòng chỉ ghi "Folate" (thử trên S24 23/12/2026)', () {
    ConvertedIntakeLine convert(EditableIngredient l) => UnitConverter(testPack).convertIntakeLine(
      IntakeLineInput(
        nutrientId: l.nutrientId,
        source: IntakeSource.supplement,
        form: l.form,
        amount: l.labelAmount!,
        unit: l.labelUnit!,
      ),
    );

    test(
      'Life Extension BioActive Complete B-Complex (232592): 680 µg DFE 5-MTHF, không vào giới hạn axit folic',
      () async {
        final m = DsldIngredientMapper.mapProduct((await lib.getDetail(232592))!, testPack);
        final folate = m.ingredients.singleWhere((i) => i.nutrientId == 'folate');
        expect(folate.labelForm, contains('Methyltetrahydrofolate'));
        expect(
          (folate.labelAmount, folate.labelUnit, folate.form),
          (680.0, LabelUnit.ugDfe, NutrientForm.naturalFolate),
        );
        final c = convert(folate);
        expect(c.amounts['folate'], closeTo(680, 1e-9));
        expect(c.amounts['folicAcid'] ?? 0, 0);
      },
    );

    test('mọi nhãn chỉ có methylfolate ở trường dạng, không có dòng axit folic: dạng folate tự nhiên', () async {
      final ids = [
        for (final r in raw.select('''
          SELECT DISTINCT dsld_id FROM facts a
          WHERE a.ingredient = 'Folate' AND lower(a.unit) = 'mcg dfe' AND CAST(a.amount AS REAL) > 0
            AND (lower(a.form) LIKE '%methyltetrahydrofol%' OR lower(a.form) LIKE '%methylfolate%')
            AND lower(a.form) NOT LIKE '%folic acid%'
            AND NOT EXISTS (SELECT 1 FROM facts b WHERE b.dsld_id = a.dsld_id
              AND lower(b.ingredient || ' ' || b.form) LIKE '%folic acid%')
          LIMIT 200'''))
          r['dsld_id'] as int,
      ];
      expect(ids.length, greaterThan(50));
      for (final id in ids) {
        final m = DsldIngredientMapper.mapProduct((await lib.getDetail(id))!, testPack);
        final folate = m.ingredients.where((i) => i.nutrientId == 'folate' && i.labelUnit == LabelUnit.ugDfe);
        expect(folate, isNotEmpty, reason: 'DSLD $id');
        for (final f in folate) {
          expect(f.form, NutrientForm.naturalFolate, reason: 'DSLD $id ${f.labelForm}');
        }
      }
    });

    test(
      'DSLD ghi nhầm "Vitamin D 50 mcg DFE" (228111): dòng vitamin D, đơn vị để trống, không thành folate',
      () async {
        final m = DsldIngredientMapper.mapProduct((await lib.getDetail(228111))!, testPack);
        final d = m.ingredients.singleWhere((i) => i.nutrientId == 'vitD');
        expect((d.labelAmount, d.labelUnit), (50.0, null));
        final folate = m.ingredients.where((i) => i.nutrientId == 'folate' && i.labelUnit == LabelUnit.ugDfe);
        expect(folate.single.form, NutrientForm.naturalFolate);
      },
    );

    test(
      'trường dạng methylfolate nhưng sản phẩm có dòng axit folic: giữ cách tính cũ (gộp hoặc thận trọng)',
      () async {
        for (final id in [183842, 214418, 214432]) {
          final m = DsldIngredientMapper.mapProduct((await lib.getDetail(id))!, testPack);
          for (final f in m.ingredients.where((i) => i.nutrientId == 'folate')) {
            expect(f.form, isNot(NutrientForm.naturalFolate), reason: 'DSLD $id');
          }
        }
      },
    );
  });
  group('folate ghi theo khối lượng (rà soát dinh dưỡng thể thao, mục 1)', () {
    ConvertedIntakeLine parsed(String label) {
      final p = SupplementLabelParser.parseLines([label]).single;
      return UnitConverter(testPack).convertIntakeLine(
        IntakeLineInput(
          nutrientId: p.nutrientId,
          source: IntakeSource.supplement,
          form: p.form,
          amount: p.amount!,
          unit: p.unit!,
        ),
      );
    }

    test('"Folate (as folic acid) 400 mcg" là axit folic: 680 DFE, 400 µg vào giới hạn', () {
      final p = SupplementLabelParser.parseLines(['Folate (as folic acid) 400 mcg']).single;
      expect(p.nutrientId, 'folate');
      expect(p.form, NutrientForm.folicAcid);
      final c = parsed('Folate (as folic acid) 400 mcg');
      expect(c.amounts['folate'], closeTo(680, 1e-9));
      expect(c.amounts['folicAcid'], closeTo(400, 1e-9));
      expect(c.uncertain, isFalse);
    });

    test('"Folate 400 mcg" chưa rõ dạng: 400 µg vào giới hạn (thận trọng), đánh dấu chưa chắc', () {
      final c = parsed('Folate 400 mcg');
      expect(c.amounts['folate'], closeTo(400, 1e-9));
      expect(c.amounts['folicAcid'], closeTo(400, 1e-9));
      expect(c.uncertain, isTrue);
    });

    test('methylfolate ghi µg DFE, không kèm axit folic: qua bộ đọc nhãn, không vào giới hạn axit folic', () {
      for (final label in [
        'Folate 400 mcg DFE (as methylfolate)',
        'Folate 680 mcg DFE (as L-5-MTHF)',
        'Folate 400 mcg DFE (as (6S)-5-methyltetrahydrofolic acid, glucosamine salt)',
        'Metafolin 400 mcg DFE',
        'Quatrefolic 680 mcg DFE',
      ]) {
        final p = SupplementLabelParser.parseLines([label]).single;
        expect(p.nutrientId, 'folate', reason: label);
        expect(p.form, NutrientForm.naturalFolate, reason: label);
        final c = parsed(label);
        expect(c.amounts['folicAcid'], isNull, reason: label);
        expect(c.amounts['folate'], greaterThan(0), reason: label);
      }
    });

    test('methylfolate kèm axit folic, hoặc ghi theo khối lượng: giữ cách tính thận trọng', () {
      // Kèm axit folic: lượng axit folic trong ngoặc vào giới hạn.
      final mixed = SupplementLabelParser.parseLines(['Folate 1360 mcg DFE (as methylfolate and 400 mcg folic acid)'])
          .single;
      expect(mixed.form, isNot(NutrientForm.naturalFolate));
      // Theo khối lượng: chưa có hệ số đổi sang DFE có nguồn, cả lượng vào giới hạn, đánh dấu chưa chắc.
      for (final label in ['L-Methylfolate 400 mcg', 'L-5-MTHF 400 mcg', 'Folate (as L-methylfolate) 400 mcg']) {
        final p = SupplementLabelParser.parseLines([label]).single;
        expect(p.nutrientId, 'folate', reason: label);
        expect(p.form, NutrientForm.unknown, reason: label);
        final c = parsed(label);
        expect(c.amounts['folicAcid'], closeTo(400, 1e-9), reason: label);
        expect(c.uncertain, isTrue, reason: label);
      }
    });
  });

  group('món theo nhãn, folate có axit folic (rà soát dinh dưỡng thể thao, mục 3)', () {
    List<IntakeLine> build(double? folicUg) => LabelFoodBuilder.build(
      LabelFoodDraft(
        name: 'Ngũ cốc',
        meal: Meal.breakfast,
        at: DateTime(2026, 12, 11, 8),
        labelBasisQty: 100,
        labelBasisUnit: 'g',
        usedQty: 100,
        micros: [
          LabelMicroEntry(
            nutrientId: 'folate',
            labelAmount: 680,
            unit: LabelUnit.ugDfe,
            folateMode: LabelFolateMode.folateWithFolicAcid,
            secondaryFolicAcidUg: folicUg,
          ),
        ],
      ),
      pack: testPack,
    ).entryInput.lines;

    double sum(List<IntakeLine> lines, String id, IntakeSource src) =>
        lines.where((l) => l.source == src).fold(0, (a, l) => a + (l.amounts[id] ?? 0));

    test('bỏ trống ô axit folic: tính thận trọng, cả 680 DFE coi như 400 µg axit folic', () {
      final lines = build(null);
      expect(sum(lines, 'folate', IntakeSource.fortified), closeTo(680, 1e-9));
      expect(sum(lines, 'folicAcid', IntakeSource.fortified), closeTo(400, 1e-9));
      expect(lines.single.uncertain, isTrue);
    });

    test('gõ 0 µg axit folic: toàn bộ là folate tự nhiên, không vào giới hạn', () {
      final lines = build(0);
      expect(sum(lines, 'folicAcid', IntakeSource.fortified), 0);
      expect(sum(lines, 'folate', IntakeSource.food), closeTo(680, 1e-9));
    });

    test('gõ 200 µg axit folic: 200 vào giới hạn, phần còn lại là folate tự nhiên', () {
      final lines = build(200);
      expect(sum(lines, 'folicAcid', IntakeSource.fortified), closeTo(200, 1e-9));
      expect(sum(lines, 'folate', IntakeSource.food), closeTo(340, 1e-9));
    });
  });
}
