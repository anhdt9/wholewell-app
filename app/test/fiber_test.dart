// Chất xơ (docs/specs/fiber.md).
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/common/data_viz.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import 'helpers/pump_app.dart';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('đọc nhãn bổ sung', () {
    test('"Dietary Fiber 5 g" thành chất xơ 5 g', () {
      final parsed = SupplementLabelParser.parseLines(const ['Dietary Fiber 5 g', 'Vitamin C 60 mg']);
      final fiber = parsed.singleWhere((p) => p.nutrientId == 'fiber');
      expect((fiber.amount, fiber.unit), (5.0, LabelUnit.g));
      expect(parsed.where((p) => p.nutrientId == 'vitC'), hasLength(1));
    });

    test('dòng tổng và dòng con: chỉ giữ dòng tổng', () {
      final parsed = SupplementLabelParser.parseLines(const ['Dietary Fiber 6 g', 'Soluble Fiber 4 g']);
      final fiber = parsed.where((p) => p.nutrientId == 'fiber').toList();
      expect(fiber, hasLength(1));
      expect(fiber.single.amount, 6);
    });

    test('"Chất xơ 3 g" thành chất xơ 3 g', () {
      final parsed = SupplementLabelParser.parseLines(const ['Chất xơ 3 g']);
      expect(parsed.singleWhere((p) => p.nutrientId == 'fiber').amount, 3);
    });

    test('DSLD: fact "Dietary Fiber 5 g" thành thành phần chất xơ 5 g', () {
      const detail = DsldProductDetail(
        dsldId: 1,
        barcode: '000',
        productName: 'Psyllium',
        brandName: 'Brand',
        servingSize: '1 Scoop',
        supplementForm: 'Powder',
        netContents: '30',
        suggestedUse: '',
        otherIngredients: '',
        facts: [
          DsldFact(
            ingredient: 'Dietary Fiber',
            category: 'fiber',
            amount: '5',
            unit: 'Gram(s)',
            dvPercent: '',
            dvGroup: '',
          ),
        ],
      );
      final mapped = DsldIngredientMapper.mapProduct(detail, pack);
      final fiber = mapped.ingredients.singleWhere((l) => l.nutrientId == 'fiber');
      expect((fiber.labelAmount, fiber.labelUnit), (5.0, LabelUnit.g));
    });
  });

  test('nhãn thực phẩm: chất xơ 4 g/100 g, dùng 50 g thì ghi 2 g; xem trước có 2 g', () {
    final built = LabelFoodBuilder.build(
      LabelFoodDraft(
        name: 'Bánh yến mạch',
        meal: Meal.breakfast,
        at: DateTime(2026, 12, 1, 7),
        labelBasisQty: 100,
        labelBasisUnit: 'g',
        usedQty: 50,
        carbG: 60,
        fiberG: 4,
      ),
      pack: pack,
    );
    final fiber = built.entryInput.lines.where((l) => l.nutrientId == 'fiber').single;
    expect(fiber.amounts['fiber'], 2);
    final preview = LabelFoodBuilder.previewFromLines(built.entryInput.lines, sugarKnown: false);
    expect(preview.fiber, 2);
  });

  testWidgets(
    'Hôm nay: chất xơ là dòng cuối bảng đạm, béo, carb (gam, mức ước tính, trạng thái); cộng thực phẩm và bổ sung; '
    'không theo bộ lọc; chạm mở Chi tiết chất',
    (tester) async {
      final state = testApp(pack: pack, repo: InMemoryJournalRepository());
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(
        const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
      );
      addTearDown(state.dispose);
      await state.addItem(
        const IntakeItem(
          label: 'Yến mạch',
          source: IntakeSource.food,
          meal: MealSlot.breakfast,
          nutrients: {'energyKcal': 300, 'protein': 10, 'fat': 5, 'carbohydrate': 50, 'fiber': 10},
        ),
      );
      await state.recordDose('Bột chất xơ', const [
        IntakeLine(nutrientId: 'fiber', source: IntakeSource.supplement, amounts: {'fiber': 5}),
      ]);

      // Màn cao để cả thẻ Năng lượng và danh sách vi chất cùng được dựng (danh sách lười).
      await tester.binding.setSurfaceSize(const Size(480, 6000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final row = find.text('Chất xơ');
      expect(row, findsOneWidget);
      // Cùng bảng với đạm, béo, carb (chủ dự án chọn 07/12/2026): lượng, mức ước tính (nữ 19–50: 25 g), trạng thái.
      final table = find.ancestor(of: row, matching: find.byType(Table));
      expect(table, findsOneWidget);
      expect(find.descendant(of: table, matching: find.text('15 g')), findsOneWidget);
      expect(find.descendant(of: table, matching: find.text('≥ 25 g')), findsOneWidget);
      expect(find.descendant(of: table, matching: find.text('Carb')), findsOneWidget);
      expect(tester.getTopLeft(row).dy, greaterThan(tester.getTopLeft(find.text('Carb')).dy), reason: 'dưới carb');
      expect(tester.getTopLeft(row).dx, tester.getTopLeft(find.text('Carb')).dx, reason: 'bốn tên thẳng lề trái');
      final box = find.byKey(const ValueKey('fiber-swatch'));
      expect(tester.getSize(box), tester.getSize(find.byType(ShareSwatch).first), reason: 'ô rỗng cùng cỡ ô màu');
      expect(tester.getTopLeft(box).dx, tester.getTopLeft(find.byType(ShareSwatch).first).dx);
      expect(find.text('Chất xơ tính theo gam, so với mức ước tính.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Chất xơ 15 g, mức ước tính từ 25 g, Thấp hơn')), findsOneWidget);
      // Thẻ Năng lượng nằm dưới danh sách vitamin (bố cục ba phần, chủ dự án chọn 08/12/2026).
      expect(tester.getTopLeft(row).dy, greaterThan(tester.getTopLeft(find.text('Vitamin và khoáng chất')).dy));

      // Bộ lọc "Vượt giới hạn an toàn" không ẩn chất xơ (nằm ở thẻ Năng lượng).
      await tester.ensureVisible(find.text('Vượt giới hạn an toàn'));
      await tester.tap(find.text('Vượt giới hạn an toàn'));
      await tester.pumpAndSettle();
      expect(find.text('Chất xơ', skipOffstage: false), findsOneWidget);

      // Chạm dòng chất xơ: Chi tiết chất. Màn về cỡ điện thoại trước khi chuyển màn (ảnh chụp hiệu ứng chuyển màn của
      // màn 6000 dp quá lớn để vẽ trong test).
      await tester.binding.setSurfaceSize(const Size(480, 1600));
      await tester.pumpAndSettle();
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(NutrientDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
