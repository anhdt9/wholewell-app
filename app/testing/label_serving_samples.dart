/// Nhãn mẫu cho test "tính theo số viên thực uống" (docs/specs/so-vien-thuc-uong.md): 1 viên nang có 200 mg canxi và
/// 2,5 µg vitamin D.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_serving.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';

const calciumBarcode = '733739012340';

DsldProductDetail calciumLabel({String serving = '1 Capsule(s)', String calcium = '200', String? vitaminD = '2.5'}) =>
    DsldProductDetail(
      dsldId: 1,
      barcode: calciumBarcode,
      productName: 'Calcium Citrate with Vitamin D',
      brandName: 'Test',
      servingSize: serving,
      supplementForm: 'Capsule',
      suggestedUse: '',
      otherIngredients: '',
      facts: [
        DsldFact(ingredient: 'Calcium', category: 'mineral', amount: calcium, unit: 'mg', dvGroup: ''),
        if (vitaminD != null)
          DsldFact(ingredient: 'Vitamin D', category: 'vitamin', amount: vitaminD, unit: 'mcg', dvGroup: ''),
      ],
    );

DsldProductDetail creatineLabel({String serving = '2 Capsule(s)', String amount = '1500'}) => DsldProductDetail(
  dsldId: 2,
  barcode: '1',
  productName: 'Creatine',
  brandName: 'Test',
  servingSize: serving,
  supplementForm: 'Capsule',
  suggestedUse: '',
  otherIngredients: '',
  facts: [DsldFact(ingredient: 'Creatine Monohydrate', category: 'other', amount: amount, unit: 'mg', dvGroup: '')],
);

/// Dòng lưu của nhãn [label] như khi thêm sản phẩm từ thư viện và xác nhận mọi dòng.
List<IngredientDraft> draftsOf(DsldProductDetail label, ReferencePack pack) => [
  for (final l in DsldIngredientMapper.mapProduct(label, pack).ingredients)
    SupplementIngredientHelper.toDraft(
      pack,
      nutrientId: l.nutrientId,
      freeName: l.freeName,
      form: l.form,
      labelAmount: l.labelAmount,
      labelUnit: l.labelUnit!,
      isCompound: l.isCompound,
      origin: l.origin,
      confirmed: true,
      folicAcidUg: l.folicAcidUg,
      labelForm: l.labelForm,
    ),
];

List<ProductIngredient> savedIngredientsOf(DsldProductDetail label, ReferencePack pack) =>
    ingredientsOfDrafts(draftsOf(label, pack));
