// Thư viện DSLD thật: khẩu phần và dòng chất sau khi ánh xạ.
// (Đổi tên từ `audit_recheck_dsld_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
// Tái kiểm 02/12/2026 tại 2462660 (docs/audit-2026-12-02-2462660.md), A5 và A6: đọc bản ghi thật trong thư viện DSLD
// đóng gói (kiểm SHA-256 theo manifest, đọc bằng repository của app), không dựng dữ liệu tay.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';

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
        final (text, u, ups) = await serving(id);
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
}
