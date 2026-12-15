// DSLD: dòng chất trùng.
// (Tách từ `audit_logic_dsld_backup_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../../helpers/pump_app.dart';

const _adult = 'Adults and children 4 or more years of age';

DsldFact _fact(String ing, String amount, String unit, {String cat = 'mineral'}) =>
    DsldFact(ingredient: ing, category: cat, amount: amount, unit: unit, dvPercent: '', dvGroup: _adult);

/// Cùng cấu trúc sản phẩm DSLD 2955: một nhóm đối tượng, 2 viên một khẩu phần, hai dòng canxi và hai dòng vitamin D.
DsldProductDetail _like2955() => DsldProductDetail(
  dsldId: 2955,
  barcode: '',
  productName: 'Thử 2955',
  brandName: '',
  servingSize: '2 Capsule(s)',
  supplementForm: 'Capsule',
  netContents: '',
  suggestedUse: '',
  otherIngredients: '',
  facts: [
    _fact('Calcium', '400', 'mg'),
    _fact('Calcium', '1200', 'mg'),
    _fact('Vitamin D', '133', 'IU', cat: 'vitamin'),
    _fact('Vitamin D', '400', 'IU', cat: 'vitamin'),
    _fact('Magnesium', '100', 'mg'),
  ],
);

ConfirmIngredientsViewModel _confirm(List<EditableIngredient> lines) {
  final vm = ConfirmIngredientsViewModel(
    settings: testApp().settingsRepository,
    pack: testPack,
    initialLines: lines,
    fromDsld: true,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Lưu các dòng như bấm Xác nhận rồi ghi 1 khẩu phần: dòng chất của lần uống.
Future<List<IntakeLine>> _oneServing(List<EditableIngredient> lines) async {
  final journal = memoryJournalRepository();
  final pid = await journal.addProduct('Thử', CountUnit.capsule, 2);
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
  return doseLinesFromIngredients(testPack, (await journal.productDetail(pid)).ingredients, 1);
}

double _sum(List<IntakeLine> lines, String id, {bool ul = false}) =>
    lines.fold(0.0, (s, l) => s + ((ul ? (l.ulAmounts ?? l.amounts) : l.amounts)[id] ?? 0));

int _indexOf(ConfirmIngredientsViewModel vm, String id, double amount) =>
    vm.lines.indexWhere((l) => l.nutrientId == id && l.labelAmount == amount);

void main() {
  group('Mục 3: dòng chất trùng', () {
    test(
      'Xác nhận tất cả để lại 4 dòng trùng; xóa dòng thừa thì dòng còn lại chọn được; ghi 1 khẩu phần đúng 400 mg',
      () async {
        final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
        vm.setAllConfirmed(true);
        final flagged = [
          for (final l in vm.lines)
            if (vm.reviewReason(l) == IngredientReviewReason.duplicateNutrient) (l.nutrientId, l.labelAmount),
        ];
        expect(flagged, unorderedEquals([('calcium', 400.0), ('calcium', 1200.0), ('vitD', 133.0), ('vitD', 400.0)]));
        expect(vm.lines.where((l) => l.confirmed).map((l) => l.nutrientId), ['magnesium']);
        expect(vm.allConfirmed, isFalse);

        vm.removeLine(_indexOf(vm, 'calcium', 1200));
        vm.removeLine(_indexOf(vm, 'vitD', 133));
        expect(vm.reviewCount, 0);
        vm.setAllConfirmed(true);
        expect(vm.allConfirmed, isTrue);

        final lines = await _oneServing(vm.lines);
        expect(_sum(lines, 'calcium'), 400);
        expect(_sum(lines, 'calcium', ul: true), 400);
      },
    );

    test('sửa và xác nhận riêng từng dòng thì lưu được cả hai, lượng là tổng như hiện nay', () async {
      final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
      for (final (id, amount) in [('calcium', 400.0), ('calcium', 1200.0), ('vitD', 133.0), ('vitD', 400.0)]) {
        final i = _indexOf(vm, id, amount);
        final l = vm.lines[i];
        vm.saveLine(
          i,
          EditableIngredient(
            nutrientId: l.nutrientId,
            form: l.form,
            labelAmount: l.labelAmount,
            labelUnit: l.labelUnit,
            origin: l.origin,
            confirmed: true,
            duplicateReviewed: true,
          ),
        );
      }
      vm.setAllConfirmed(true);
      expect(vm.allConfirmed, isTrue);
      expect(_sum(await _oneServing(vm.lines), 'calcium'), 1600);
    });

    test('khác dạng chất (vitamin A có sẵn và beta-caroten) không bị đánh dấu', () {
      final vm = _confirm([
        EditableIngredient(nutrientId: 'vitA', form: NutrientForm.retinol, labelAmount: 300, labelUnit: LabelUnit.ug),
        EditableIngredient(
          nutrientId: 'vitA',
          form: NutrientForm.betaCarotene,
          labelAmount: 600,
          labelUnit: LabelUnit.ugRae,
        ),
      ]);
      expect([for (final l in vm.lines) vm.reviewReason(l)], [null, null]);
    });

    testWidgets('màn: dòng trùng hiện lý do, ô chọn khóa', (tester) async {
      final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
      await pumpScreen(tester, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      expect(
        find.text('Nhãn có hai dòng cùng chất này. So với nhãn: xóa dòng thừa, hoặc bấm Sửa để xác nhận từng dòng.'),
        findsWidgets,
      );
    });
  });
}
