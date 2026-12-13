// Dạng trên nhãn từ thư viện DSLD (đặc tả label-reading-accuracy mục 3, PR 2b): quét mã vạch ra luôn dạng; dạng chỉ để
// xem, không đổi cách tính. Đọc bản ghi thật trong thư viện đóng gói.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../helpers/pump_app.dart';

DsldProductDetail _product(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 1,
  barcode: '000000000000',
  productName: 'Thử',
  brandName: 'Hãng',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  netContents: '30 Tablet(s)',
  suggestedUse: '',
  otherIngredients: '',
  facts: facts,
);

DsldFact _fact(String ingredient, String amount, String unit, {String form = ''}) => DsldFact(
  ingredient: ingredient,
  category: 'vitamin',
  amount: amount,
  unit: unit,
  dvPercent: '',
  dvGroup: 'Adults and children 4 or more years of age',
  form: form,
);

void main() {
  late SqliteDsldLibraryRepository lib;
  late Directory dir;

  setUpAll(() async {
    final manifest = jsonDecode(File('assets/dsld_library_manifest.json').readAsStringSync()) as Map<String, Object?>;
    dir = Directory.systemTemp.createTempSync('ww_dsld_form_');
    final path = '${dir.path}/dsld.db';
    await File('assets/dsld_library.db.gz').openRead().transform(gzip.decoder).pipe(File(path).openWrite());
    lib = await SqliteDsldLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: manifest['dbSha256']! as String,
    );
  });

  tearDownAll(() {
    lib.close();
    dir.deleteSync(recursive: true);
  });

  test('mã 016500557647 (Citracal Maximum Plus): mỗi dòng có dạng của DSLD, cách tính như cũ', () async {
    final detail = (await lib.findByBarcode('016500557647')).single;
    final m = DsldIngredientMapper.mapProduct(detail, testPack);
    final byId = {for (final i in m.ingredients) i.nutrientId: i};
    expect(byId['vitD']!.labelForm, 'Cholecalciferol');
    expect(byId['zinc']!.labelForm, 'Zinc Oxide');
    final calcium = byId['calcium']!;
    expect(calcium.labelForm, 'Calcium Citrate');
    // DSLD ghi lượng nguyên tố: dạng chỉ để xem, không thành hợp chất.
    expect((calcium.labelAmount, calcium.isCompound, calcium.form), (650.0, false, NutrientForm.unknown));
    expect(byId['sodium']!.labelForm, isNull);
  });

  test('dạng rỗng thì null; dài quá thì cắt theo độ dài tối đa của ô dạng', () {
    final long = List.filled(30, 'Ascorbyl Palmitate').join(', ');
    final m = DsldIngredientMapper.mapProduct(
      _product([_fact('Vitamin C', '90', 'mg', form: long), _fact('Vitamin B12', '6', 'mcg', form: '  ')]),
      testPack,
    );
    final c = m.ingredients.singleWhere((i) => i.nutrientId == 'vitC');
    expect(c.labelForm!.length, lessThanOrEqualTo(labelFormMaxLength));
    expect(long.startsWith(c.labelForm!), isTrue);
    expect(m.ingredients.singleWhere((i) => i.nutrientId == 'vitB12').labelForm, isNull);
  });
}
