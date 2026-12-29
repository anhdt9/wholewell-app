// Thư viện DSLD thật: khẩu phần và dòng chất sau khi ánh xạ.
// (Đổi tên từ `audit_recheck_dsld_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
// Tái kiểm 02/12/2026 tại 2462660 (docs/audit-2026-12-02-2462660.md), A5 và A6: đọc bản ghi thật trong thư viện DSLD
// đóng gói (kiểm SHA-256 theo manifest, đọc bằng repository của app), không dựng dữ liệu tay.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';

import '../../helpers/pump_app.dart';

void main() {
  late SqliteDsldLibraryRepository lib;
  late Database raw;
  late Directory dir;

  setUpAll(() async {
    final manifest = jsonDecode(File('assets/dsld_library_manifest.json').readAsStringSync()) as Map<String, Object?>;
    dir = Directory.systemTemp.createTempSync('ww_dsld_real_');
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

  Future<DsldMappedProduct> mapped(int id) async {
    final d = await lib.getDetail(id);
    expect(d, isNotNull, reason: 'DSLD $id có trong thư viện');
    return DsldIngredientMapper.mapProduct(d!, testPack);
  }

  Future<(String, CountUnit, double?)> serving(int id) async {
    final d = (await lib.getDetail(id))!;
    final m = DsldIngredientMapper.mapProduct(d, testPack);
    return (d.servingSize, m.suggestedCountUnit, m.suggestedUnitsPerServing);
  }

  // Đặc tả ux-thao-tac-2026-12-18, mục 6.
  test('số lượng tịnh: 150 viên nang chay điền sẵn hộp đầu; chai 2.5 fl. Oz. thì để trống', () async {
    final pill = (await lib.getDetail(337165))!;
    expect((pill.netQuantity, pill.netUnit), (150, 'Veggie Capsule(s)'));
    expect((await mapped(337165)).suggestedBoxRemaining, 150);
    final liquid = (await lib.getDetail(550))!;
    expect(liquid.netUnit, 'fl. Oz.');
    expect((await mapped(550)).suggestedBoxRemaining, isNull);
  });

  group('A6 khẩu phần từ bản ghi thật', () {
    test('số thập phân thiếu số 0 (`.46 g`, `.75 g`): đọc đúng phần thập phân', () async {
      expect(await serving(4518), ('0.25 tsp [.46 g]', CountUnit.g, 0.46));
      for (final id in [27785, 27787]) {
        expect(await serving(id), ('0.25 tsp [.75 g]', CountUnit.g, 0.75));
      }
      expect(await serving(56107), ('0.25 tsp [approx. .75 g]', CountUnit.g, 0.75));
    });

    test('khoảng và nhiều lượng (`6-18 g; 12 g SS`): không điền, người dùng nhập', () async {
      final (text, _, ups) = await serving(26736);
      expect(text, '1 Tbsp [6-18 g; 12 g SS]');
      expect(ups, isNull);
      expect((await mapped(26736)).servingNeedsInput, isTrue);
    });

    test('bột, nước mà số đứng đầu đếm lần xịt, lần bơm, miligam: không lấy làm số mL, số gam', () async {
      for (final (id, text, unit, units) in const <(int, String, CountUnit, double?)>[
        (53439, '8 Spray(s)', CountUnit.ml, null),
        (258256, '1 Pump(s) [2 mL]', CountUnit.ml, null), // lượng chất là của 4 lần bơm
        (326089, '7 Spray(s) [0.03 fl.oz / 0.98 mL]', CountUnit.ml, 0.98),
        (321550, '6 Spray(s) [approx. .16 mL/spray]', CountUnit.ml, null), // lượng của một lần xịt
        (248552, '4 Pump(s) [2 mL]', CountUnit.ml, null), // lượng chất ghi cho 1 và 4 lần bơm
        (75661, '1 Tea Bag(s) [Makes 8 fl oz 240 ml]', CountUnit.ml, null), // ấm trà pha ra
        (330391, '50 Milligram(s)', CountUnit.g, 0.05),
        (330731, '1500 Milligram(s) [about 1/2 tsp]', CountUnit.g, 1.5),
      ]) {
        expect(await serving(id), (text, unit, units), reason: 'DSLD $id');
      }
      expect((await mapped(53439)).servingNeedsInput, isTrue);
    });

    test('kiểm lại f2ccbf7: phần đầu ghi khoảng thì không lấy lượng ở phần sau', () async {
      final (text13892, _, ups13892) = await serving(13892);
      expect((text13892, ups13892), ('0.25 tsp [1.25-2.5 g]; 2.5 g [1/2 teaspoon]', null));
      final (text, _, ups) = await serving(26281);
      expect((text, ups), ('0.75 tsp [(3.2-5.4 mL)]; 5.4 mL', null));
      expect((await mapped(13892)).servingNeedsInput, isTrue);
    });
  });

  test('A6 rà cả thư viện: đơn vị theo chữ đứng đầu, không lấy số gam, mL, giọt làm số gói hay số viên', () async {
    // Mỗi hàng: (mẫu khẩu phần, đơn vị phải ra).
    final cases = <(String, CountUnit)>[
      ('% Gram(s) [1 packet]', CountUnit.g),
      ('% Drop(s)', CountUnit.drop),
      ('% mL [1 packet]', CountUnit.ml),
      ('% Tablet(s) [1 packet]', CountUnit.tablet),
      ('% Tablet(s) [1 scoop]', CountUnit.tablet),
    ];
    for (final (pattern, unit) in cases) {
      final hits = [
        for (final r in raw.select('SELECT dsld_id FROM products WHERE serving_size LIKE ? LIMIT 20', [pattern]))
          r['dsld_id'] as int,
      ];
      expect(hits, isNotEmpty, reason: pattern);
      for (final id in hits) {
        final (printed, u, ups) = await serving(id);
        final amountServing = (await lib.getDetail(id))!.amountServing;
        final text = amountServing.isEmpty ? printed : amountServing;
        final lead = double.parse(RegExp(r'^[\d.]+').firstMatch(text)!.group(0)!);
        expect((u, ups), (unit, lead), reason: 'DSLD $id "$text"');
      }
    }
  });

  test('A5 DSLD 2870 thật: một dòng vitamin C 90 mg', () async {
    final m = await mapped(2870);
    final vitC = m.ingredients.where((i) => i.nutrientId == 'vitC').toList();
    expect(vitC, hasLength(1));
    expect((vitC.single.labelAmount, vitC.single.labelUnit?.name), (90.0, 'mg'));
  });

  // Đặc tả dsld-library, mục 6 (kiểm toán 24/12/2026, D03). Mỗi số đã đối chiếu với nhãn gốc của NIH DSLD.
  group('mỗi chất của nhãn tính một lần', () {
    Future<List<EditableIngredient>> lines(int id, String nutrientId) async => [
      for (final l in (await mapped(id)).ingredients)
        if (l.nutrientId == nutrientId) l,
    ];

    test('khẩu phần là của các lượng trong bảng, không phải khẩu phần nhãn in đầu tiên', () async {
      for (final (id, printed, unit, units) in const [
        (253002, '1 Tablet(s)', CountUnit.tablet, 3.0),
        (288344, '2 Capsule(s)', CountUnit.capsule, 4.0),
        (332706, '2 Capsule(s)', CountUnit.capsule, 4.0),
      ]) {
        expect(await serving(id), (printed, unit, units), reason: 'DSLD $id');
      }
    });

    test('nhãn nhiều cột: một cột, là cột của người lớn, không cộng các cột', () async {
      for (final (id, units, nutrientId, amount) in const [
        (322511, 4.0, 'magnesium', 336.0), // cột kia: 1 viên cho trẻ 4-12 tuổi
        (326761, 4.0, 'magnesium', 400.0),
        (293904, 2.0, 'vitB6', 3.0),
        (19141, 1.0, 'vitC', 60.0), // cột kia: nửa viên cho trẻ 2-3 tuổi
        (204161, 1.0, 'vitC', 60.0),
        (272203, 2.0, 'vitC', 20.0),
        (7445, 1.0, 'folicAcid', 400.0),
        (273588, 4.0, 'magnesium', 126.0),
        // Một muỗng; cột kia là hai muỗng, hay pha với sữa.
        (63986, 13.0, 'vitA', 835.0),
        (47584, 28.33, 'calcium', 87.0),
        (268422, 285.0, 'calcium', 200.0),
        (328370, 12.5, 'sodium', 50.0),
      ]) {
        expect((await mapped(id)).suggestedUnitsPerServing, units, reason: 'DSLD $id');
        final line = (await lines(id, nutrientId)).single;
        expect((line.labelAmount, line.groupsDiffer), (amount, false), reason: 'DSLD $id $nutrientId');
      }
    });

    test('bộ hai loại viên uống cùng nhau: đủ chất của cả hai, người dùng nhập số viên', () async {
      final kit = await mapped(19028); // viên vitamin và viên DHA
      expect([for (final l in kit.ingredients) l.nutrientId ?? l.freeName], containsAll(['vitC', 'iron']));
      expect(kit.ingredients.where((l) => '${l.freeName}'.contains('Docosahexaenoic')), isNotEmpty);
      expect(kit.servingNeedsInput, isTrue);
    });

    test('hàng con, khối lượng của hợp chất, hàng gõ hai lần không cộng thêm', () async {
      for (final (id, nutrientId, amount, unit) in const [
        (41511, 'vitB6', 6.6, LabelUnit.mg),
        (301064, 'vitD', 25.0, LabelUnit.ug),
        (301064, 'vitE', 67.0, LabelUnit.mg),
        (22206, 'calcium', 400.0, LabelUnit.mg),
        (22206, 'magnesium', 200.0, LabelUnit.mg),
        (20255, 'magnesium', 50.0, LabelUnit.mg),
        (299037, 'magnesium', 72.0, LabelUnit.mg),
        (332706, 'magnesium', 144.0, LabelUnit.mg),
        (295238, 'magnesium', 63.0, LabelUnit.mg),
        (309321, 'calcium', 95.0, LabelUnit.mg),
        (309359, 'calcium', 62.0, LabelUnit.mg),
        (264228, 'potassium', 45.0, LabelUnit.mg),
        (326391, 'choline', 200.0, LabelUnit.mg),
        (82195, 'vitC', 216.0, LabelUnit.mg),
        (280187, 'thiamin', 30.0, LabelUnit.mg),
        (232781, 'chromium', 200.0, LabelUnit.ug),
      ]) {
        final line = (await lines(id, nutrientId)).single;
        expect(
          (line.labelAmount, line.labelUnit, line.isCompound),
          (amount, unit, false),
          reason: 'DSLD $id $nutrientId',
        );
      }
    });

    test('phần tính vào giới hạn an toàn: axit folic, retinol', () async {
      for (final (id, nutrientId, amount, unit, folicAcidUg) in const [
        (265727, 'folicAcid', 400.0, LabelUnit.ug, null),
        (242426, 'folate', 666.0, LabelUnit.ugDfe, 400.0),
        (81932, 'folate', 1667.0, LabelUnit.ugDfe, 1000.0),
        (276451, 'folate', 400.0, LabelUnit.ugDfe, null), // hàng axit folic gõ nhầm "120 mg"
      ]) {
        final line = [...await lines(id, 'folate'), ...await lines(id, 'folicAcid')].single;
        expect(
          (line.nutrientId, line.labelAmount, line.labelUnit, line.folicAcidUg),
          (nutrientId, amount, unit, folicAcidUg),
          reason: 'DSLD $id',
        );
      }
      expect(
        [for (final l in await lines(274189, 'vitA')) (l.labelAmount, l.labelUnit, l.form)],
        [(4000.0, LabelUnit.iu, NutrientForm.betaCarotene), (1500.0, LabelUnit.iu, NutrientForm.retinol)],
      );
    });

    test('nhãn ghi hai lượng riêng của một chất thì vẫn là hai dòng', () async {
      for (final (id, nutrientId, amounts) in const [
        (174904, 'iodine', [7.5, 5.0]),
        (264178, 'iron', [40.0, 10.0]),
        (320976, 'vitB12', [1000.0, 1000.0]),
        (246725, 'niacin', [20.0, 380.0]),
        (256591, 'niacin', [50.0, 10.0]),
        (182976, 'vitD', [120.0, 120.0]),
        (321354, 'vitK', [7.5, 7.5]),
        (80666, 'vitK', [1820.0, 200.0, 180.0]),
      ]) {
        expect([for (final l in await lines(id, nutrientId)) l.labelAmount], amounts, reason: 'DSLD $id');
      }
    });

    test('hàng trùng tên liền nhau có dạng của chính nó', () async {
      expect([for (final l in await lines(182976, 'vitD')) l.labelForm], ['Ergocalciferol', 'Cholecalciferol']);
      expect((await lines(316402, 'selenium')).single.labelForm, 'Albion');
    });
  });
}
