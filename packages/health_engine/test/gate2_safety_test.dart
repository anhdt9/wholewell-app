import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:health_engine/health_engine.dart';
import 'package:test/test.dart';

void main() {
  final rawPack = jsonDecode(File('assets/reference_pack.json').readAsStringSync()) as Map<String, dynamic>;
  final pack = ReferencePack.fromJson(rawPack);
  final conv = UnitConverter(pack);

  group('Cổng 2: 0 lỗi đơn vị (Vitamin A, D, E, Folate, Niacin, Hợp chất)', () {
    test('Vitamin A: retinol IU/µg tính UL; beta-caroten không tính UL; unknown tính thận trọng UL', () {
      final retIu = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.retinol,
          amount: 10000,
          unit: LabelUnit.iu,
        ),
      );
      expect(retIu.amounts['vitA'], closeTo(3000, 1e-9));
      expect(retIu.amounts['retinol'], closeTo(3000, 1e-9));
      expect(retIu.uncertain, isFalse);

      final betaSup = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.betaCarotene,
          amount: 20000,
          unit: LabelUnit.iu,
        ),
      );
      expect(betaSup.amounts['vitA'], closeTo(6000, 1e-9));
      expect(betaSup.amounts.containsKey('retinol'), isFalse);

      final unkSup = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.unknown,
          amount: 5000,
          unit: LabelUnit.iu,
        ),
      );
      expect(unkSup.amounts['retinol'], closeTo(1500, 1e-9));
      expect(unkSup.uncertain, isTrue);
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D04): trước đây 1 µg beta-caroten tính bằng 1 µg vitamin A, gấp đôi số đúng.
    test('Beta-caroten theo khối lượng: 2 µg = 1 µg RAE, không tính UL; µg RAE, IU không phải khối lượng', () {
      IntakeLineInput input(double amount, LabelUnit unit) => IntakeLineInput(
        nutrientId: 'vitA',
        source: IntakeSource.supplement,
        form: NutrientForm.betaCaroteneMass,
        amount: amount,
        unit: unit,
      );
      for (final (amount, unit, rae) in [
        (6.0, LabelUnit.mg, 3000.0),
        (4200.0, LabelUnit.ug, 2100.0),
        (0.0156, LabelUnit.g, 7800.0),
      ]) {
        final r = conv.convertIntakeLine(input(amount, unit));
        expect(r.amounts, {'vitA': closeTo(rae, 1e-9)}, reason: '$amount ${unit.name}');
        expect((r.ulAmounts, r.uncertain, r.amountsNotComputed), (null, false, null));
      }
      for (final unit in [LabelUnit.ugRae, LabelUnit.iu, LabelUnit.ugDfe, LabelUnit.mgNe]) {
        expect(() => conv.convertIntakeLine(input(900, unit)), throwsArgumentError, reason: unit.name);
      }
      // Dòng "Vitamin A (as beta-carotene) 900 mcg" ghi lượng vitamin A, không phải khối lượng beta-caroten: giữ 1 : 1.
      final asVitaminA = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.betaCarotene,
          amount: 900,
          unit: LabelUnit.ug,
        ),
      );
      expect(asVitaminA.amounts, {'vitA': 900.0});
    });

    test(
      'Vitamin E: phân biệt tổng hợp (0.45 RDA / 1.000 trên 1.100 UL mỗi IU) vs tự nhiên (0.67 / 1.000 trên 1.500)',
      () {
        final syn = conv.convertIntakeLine(
          const IntakeLineInput(
            nutrientId: 'vitE',
            source: IntakeSource.supplement,
            form: NutrientForm.synthetic2r,
            amount: 1000,
            unit: LabelUnit.iu,
          ),
        );
        expect(syn.amounts['vitE'], closeTo(450, 1e-9));
        expect(syn.ulAmounts?['vitE'], closeTo(1000000 / 1100, 1e-9));

        final nat = conv.convertIntakeLine(
          const IntakeLineInput(
            nutrientId: 'vitE',
            source: IntakeSource.supplement,
            form: NutrientForm.natural2r,
            amount: 1000,
            unit: LabelUnit.iu,
          ),
        );
        expect(nat.amounts['vitE'], closeTo(670, 1e-9));
        expect(nat.ulAmounts?['vitE'], closeTo(1000000 / 1500, 1e-9));
      },
    );

    // Kiểm toán dinh dưỡng 24/12/2026 (D05): trước đây 1.500 IU thành 1.005 mg nên báo vượt.
    test('Vitamin E tự nhiên 1.500 IU đúng bằng giới hạn, chưa vượt; 1.501 IU thì vượt; tổng hợp 1.100 và 1.101', () {
      const p = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
      bool over(String form, double iu) {
        final line = conv.convertIntakeLine(
          IntakeLineInput(
            nutrientId: 'vitE',
            source: IntakeSource.supplement,
            form: form,
            amount: iu,
            unit: LabelUnit.iu,
          ),
        );
        return dailyReport(pack, p, [
          IntakeItem(label: 'E', source: IntakeSource.supplement, nutrients: line.amounts, ulNutrients: line.ulAmounts),
        ]).ulFlags.any((f) => f.nutrientId == 'vitE');
      }

      expect(
        [
          for (final iu in [1500.0, 1501.0]) over(NutrientForm.natural2r, iu),
        ],
        [false, true],
      );
      expect(
        [
          for (final iu in [1100.0, 1101.0]) over(NutrientForm.synthetic2r, iu),
        ],
        [false, true],
      );
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D05): trước đây đi vòng qua hai hệ số IU đã làm tròn nên 500 mg ra 1.010 mg, báo vượt.
    test('Vitamin E theo mg: 1 mg trên nhãn = 2 mg dạng tổng hợp (FDA, Bảng 5); IU giữ hệ số riêng', () {
      ConvertedIntakeLine of(String form, double amount, [LabelUnit unit = LabelUnit.mg]) => conv.convertIntakeLine(
        IntakeLineInput(nutrientId: 'vitE', source: IntakeSource.supplement, form: form, amount: amount, unit: unit),
      );
      for (final (form, amount, unit, vitE, ul, uncertain) in [
        // "Vitamin E (as dl-alpha tocopheryl acetate) 500 mg": đúng bằng giới hạn 1.000 mg.
        (NutrientForm.synthetic2r, 500.0, LabelUnit.mg, 500.0, 1000.0, false),
        (NutrientForm.synthetic2r, 15.0, LabelUnit.mg, 15.0, 30.0, false),
        (NutrientForm.synthetic2r, 0.015, LabelUnit.g, 15.0, 30.0, false),
        // Khối lượng dl-alpha-tocopherol: giới hạn tính cả khối lượng, lượng vitamin E là một nửa.
        (NutrientForm.syntheticMass, 1000.0, LabelUnit.mg, 500.0, 1000.0, false),
        // Chưa rõ dạng: lượng lấy cách hiểu thấp nhất, giới hạn lấy cách hiểu cao nhất.
        (NutrientForm.unknown, 500.0, LabelUnit.mg, 250.0, 1000.0, true),
      ]) {
        final r = of(form, amount, unit);
        expect(r.amounts, {'vitE': closeTo(vitE, 1e-9)}, reason: '$form $amount ${unit.name}');
        expect(r.ulAmounts, {'vitE': closeTo(ul, 1e-9)}, reason: '$form $amount ${unit.name}');
        expect(r.uncertain, uncertain, reason: form);
      }
      final natural = of(NutrientForm.natural2r, 500);
      expect((natural.amounts['vitE'], natural.ulAmounts), (500, null));
      // IU đổi bằng hệ số IU của FDA và NIH ODS: 1.100 IU tổng hợp vẫn là đúng 1.000 mg.
      final iu = of(NutrientForm.synthetic2r, 1100, LabelUnit.iu);
      expect(iu.amounts['vitE'], closeTo(495, 1e-9));
      expect(iu.ulAmounts?['vitE'], closeTo(1000, 1e-9));
    });

    test('Folate: DFE bổ sung nhân hệ số UL, natural_folate không tính UL, nhãn kép giữ secondaryFolicAcidUg', () {
      final dfePair = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'folate',
          source: IntakeSource.supplement,
          form: NutrientForm.folicAcid,
          amount: 680,
          unit: LabelUnit.ugDfe,
          secondaryFolicAcidUg: 400,
        ),
      );
      expect(dfePair.amounts['folate'], 680);
      expect(dfePair.amounts['folicAcid'], 400);

      final nat = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'folate',
          source: IntakeSource.food,
          form: NutrientForm.naturalFolate,
          amount: 500,
          unit: LabelUnit.ugDfe,
        ),
      );
      expect(nat.amounts['folate'], 500);
      expect(nat.amounts.containsKey('folicAcid'), isFalse);
    });

    test('Vitamin D IU và tỷ lệ nguyên tố hợp chất canxi/sắt + unknown thận trọng', () {
      final vitD = conv.convertIntakeLine(
        const IntakeLineInput(nutrientId: 'vitD', source: IntakeSource.supplement, amount: 4000, unit: LabelUnit.iu),
      );
      expect(vitD.amounts['vitD'], closeTo(100, 1e-9));

      final caCarb = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'calcium',
          source: IntakeSource.supplement,
          form: 'calcium_carbonate',
          amount: 1000,
          unit: LabelUnit.mg,
          compoundKind: CompoundKind.compound,
        ),
      );
      expect(caCarb.amounts['calcium'], closeTo(400, 1e-9));

      final caCit = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'calcium',
          source: IntakeSource.supplement,
          form: 'calcium_citrate',
          amount: 1000,
          unit: LabelUnit.mg,
          compoundKind: CompoundKind.compound,
        ),
      );
      expect(caCit.amounts['calcium'], closeTo(210, 1e-9));

      final feUnk = conv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'iron',
          source: IntakeSource.supplement,
          amount: 100,
          unit: LabelUnit.mg,
          compoundKind: CompoundKind.unknown,
        ),
      );
      // Thận trọng: RDA lấy tỷ lệ nhỏ nhất (gluconate 12%), UL lấy nguyên tố tối đa (100%).
      expect(feUnk.amounts['iron'], closeTo(12, 1e-9));
      expect(feUnk.ulAmounts?['iron'], closeTo(100, 1e-9));
      expect(feUnk.uncertain, isTrue);
    });
  });

  group('Cổng 2: 0 vi phạm giới hạn UL đúng phạm vi & mốc chuyển nhóm tuổi', () {
    test('Magie, Vitamin E, Niacin, Folate, Vitamin A chỉ phạt đúng nguồn thuộc phạm vi UL', () {
      const p = Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 68, activityLevel: ActivityLevel.active);

      // Lượng rất cao từ thực phẩm tự nhiên -> không bao giờ kích hoạt UL cho Mg, VitE, Niacin, Folate, Beta-carotene.
      final foodOnly = [
        const IntakeItem(
          label: 'Thực phẩm tự nhiên dồi dào',
          source: IntakeSource.food,
          nutrients: {
            'magnesium': 900, // UL 350 mg chỉ áp dụng cho supplement
            'vitE': 1500, // UL 1000 mg chỉ áp dụng cho supplement + fortified
            'niacin': 80, // UL 35 mg chỉ áp dụng cho supplement + fortified
            'folate': 2000, // UL 1000 µg chỉ áp dụng cho folicAcid
            'vitA': 5000, // Không có retinol -> không kích hoạt UL retinol
          },
        ),
      ];
      expect(dailyReport(pack, p, foodOnly).ulFlags, isEmpty);

      // Vừa chạm đúng ngưỡng UL (== UL): chưa vượt -> chưa báo cờ.
      final atUl = [
        const IntakeItem(
          label: 'Bổ sung đúng ngưỡng',
          source: IntakeSource.supplement,
          nutrients: {'magnesium': 350, 'vitE': 1000, 'niacin': 35, 'folicAcid': 1000, 'retinol': 3000},
        ),
      ];
      expect(dailyReport(pack, p, atUl).ulFlags, isEmpty);

      // Vượt 0.1 trên ngưỡng UL (> UL): lập tức bắt đủ cả 5 chất.
      final overUl = [
        const IntakeItem(
          label: 'Bổ sung vượt 0.1',
          source: IntakeSource.supplement,
          nutrients: {'magnesium': 350.1, 'vitE': 1000.1, 'niacin': 35.1, 'folicAcid': 1000.1, 'retinol': 3000.1},
        ),
      ];
      final flagged = {for (final f in dailyReport(pack, p, overUl).ulFlags) f.nutrientId};
      expect(flagged, containsAll(['magnesium', 'vitE', 'niacin', 'folicAcid', 'retinol']));
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D16). Chia giới hạn thành vài lần uống theo phần nghìn đơn vị (mịn hơn số trên nhãn):
    // tổng thật luôn bằng đúng giới hạn, nhưng cộng số thực có lúc ra lớn hơn một chút.
    test('Bằng đúng giới hạn thì chưa vượt, hơn một phần nghìn đơn vị thì vượt: mọi chất, mọi cách chia lần uống', () {
      const p = Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 68);
      final rnd = math.Random(16);
      List<IntakeItem> doses(String id, List<int> thousandths) => [
        for (final t in thousandths)
          IntakeItem(label: 'Viên', source: IntakeSource.supplement, nutrients: {id: t / 1000}),
      ];
      var checked = 0;
      var residue = 0;
      for (final def in pack.nutrients.values) {
        final ul = def.ulKey == null ? ulFor(pack, p, def.id) : null;
        if (ul == null) continue;
        checked++;
        for (var i = 0; i < 200; i++) {
          final parts = <int>[];
          var left = (ul * 1000).round();
          for (var k = 1 + rnd.nextInt(6); k > 0 && left > 1; k--) {
            parts.add(1 + rnd.nextInt(left - 1));
            left -= parts.last;
          }
          parts
            ..add(left)
            ..shuffle(rnd);
          final day = doses(def.id, parts);
          if (amountForUl(def, day) > ul) residue++;
          expect(checkUlDay(pack, p, day), isEmpty, reason: '${def.id} $parts');
          expect(checkUlSchedule(pack, p, day), isEmpty, reason: '${def.id} $parts');
          final over = checkUlDay(pack, p, doses(def.id, [...parts, 1]));
          expect(over.map((f) => f.nutrientId), [def.id], reason: '${def.id} $parts + 1');
        }
      }
      expect(checked, greaterThanOrEqualTo(20));
      expect(residue, greaterThan(100), reason: 'phép thử phải gặp phần dư của phép cộng số thực');
    });

    test('exceedsLimit: bỏ phần dư của phép cộng, không bỏ lượng vượt thật', () {
      for (final (amount, limit, over) in [
        (34.9999, 35.0, false),
        (35.0, 35.0, false),
        (0.1 + 32.2 + 2.7, 35.0, false),
        (35.0001, 35.0, true),
        (2300.0000001, 2300.0, false),
        (2300.001, 2300.0, true),
        (1.8000000000000003, 1.8, false),
        (1.80001, 1.8, true),
        (0.0, 10.0, false),
      ]) {
        expect(exceedsLimit(amount, limit), over, reason: '$amount / $limit');
      }
      expect(0.1 + 32.2 + 2.7, greaterThan(35), reason: 'số thực của Dart có phần dư ở phép cộng này');
    });

    test('reachesTarget: đủ khi đúng bằng mức, kể cả phần dư của phép cộng; thiếu thật thì chưa đủ', () {
      for (final (amount, target, reached) in [
        (8.0, 8.0, true),
        (0.6 + 0.3 + 0.4, 1.3, true),
        (1.2999, 1.3, false),
        (1.3001, 1.3, true),
        (0.0, 1.3, false),
      ]) {
        expect(reachesTarget(amount, target), reached, reason: '$amount / $target');
      }
      expect(0.6 + 0.3 + 0.4, lessThan(1.3), reason: 'số thực của Dart có phần dư ở phép cộng này');
    });

    test('Gần mốc 19 tuổi: lấy UL thấp hơn của nhóm 14-18 (2800 µg retinol thay vì 3000 µg)', () {
      const near19 = Profile(ageYears: 18, sex: Sex.female, heightCm: 160, weightKg: 52);
      final day = [
        const IntakeItem(label: 'Retinol 2850', source: IntakeSource.supplement, nutrients: {'retinol': 2850}),
      ];
      final rep = dailyReport(pack, near19, day);
      expect(rep.ulFlags.any((f) => f.nutrientId == 'retinol'), isTrue);
      // Người 18 tuổi chưa tính EER trẻ em (theo AGENTS.md giới hạn đã biết).
      expect(rep.eerKcal, isNull);
      expect(rep.eerNotComputed, NotComputedReason.eerUnderAge19);
    });

    test('Đối chiếu các nhóm tuổi MVP 19..>70 với chuẩn DRI / EER', () {
      final samples = <Profile>[
        const Profile(ageYears: 25, sex: Sex.male, heightCm: 175, weightKg: 70, activityLevel: ActivityLevel.active),
        const Profile(
          ageYears: 35,
          sex: Sex.female,
          heightCm: 160,
          weightKg: 55,
          activityLevel: ActivityLevel.lowActive,
        ),
        const Profile(ageYears: 55, sex: Sex.male, heightCm: 170, weightKg: 68, activityLevel: ActivityLevel.inactive),
        const Profile(
          ageYears: 75,
          sex: Sex.female,
          heightCm: 155,
          weightKg: 50,
          activityLevel: ActivityLevel.lowActive,
        ),
      ];
      for (final p in samples) {
        final rep = dailyReport(pack, p, const []);
        expect(rep.eerKcal, isNotNull);
        expect(rep.eerKcal, greaterThan(1000));
        expect(rep.eerKcal, lessThan(4500));
        expect(rep.nutrients.length, greaterThanOrEqualTo(30));
      }
      // Mức sắt khuyến nghị nữ 35 tuổi là 18 mg, nữ 55 tuổi (mãn kinh) là 8 mg.
      final f35 = dailyReport(pack, samples[1], const []).nutrients.firstWhere((n) => n.nutrientId == 'iron');
      final f75 = dailyReport(pack, samples[3], const []).nutrients.firstWhere((n) => n.nutrientId == 'iron');
      expect(f35.target?.value, 18);
      expect(f75.target?.value, 8);
    });

    test('Đường bổ sung: ≤ 10 g/bữa chính và gộp chuỗi bữa phụ cách dưới 30 phút', () {
      const p = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
      final base = DateTime(2026, 11, 26, 15, 0);
      final day = [
        IntakeItem(
          label: 'Bữa sáng 10 g',
          source: IntakeSource.food,
          meal: MealSlot.breakfast,
          at: DateTime(2026, 11, 26, 7, 30),
          nutrients: {'addedSugar': 10},
        ),
        IntakeItem(
          label: 'Bữa phụ 1',
          source: IntakeSource.food,
          meal: MealSlot.snack,
          at: base,
          nutrients: {'addedSugar': 6},
        ),
        IntakeItem(
          label: 'Bữa phụ 2 (sau 20p -> gộp = 12 g > 10 g)',
          source: IntakeSource.food,
          meal: MealSlot.snack,
          at: base.add(const Duration(minutes: 20)),
          nutrients: {'addedSugar': 6},
        ),
      ];
      final rep = dailyReport(pack, p, day);
      expect(rep.sugar.mealsOverLimit.length, 1);
      expect(rep.sugar.mealsOverLimit.single.meal, MealSlot.snack);
      expect(rep.sugar.mealsOverLimit.single.grams, 12);
    });

    test('lineCountsTowardUl khớp phạm vi từng chất, ulKey và ulAmounts', () {
      final ca = pack.nutrients['calcium']!;
      final mg = pack.nutrients['magnesium']!;
      final vitE = pack.nutrients['vitE']!;
      final niacin = pack.nutrients['niacin']!;
      final vitA = pack.nutrients['vitA']!;
      final folate = pack.nutrients['folate']!;

      // total: mọi nguồn có > 0 đều tính.
      expect(lineCountsTowardUl(ca, source: IntakeSource.food, amounts: const {'calcium': 120}), isTrue);
      expect(lineCountsTowardUl(ca, source: IntakeSource.supplement, amounts: const {'calcium': 500}), isTrue);
      expect(lineCountsTowardUl(ca, source: IntakeSource.food, amounts: const {'calcium': 0}), isFalse);

      // supplement: chỉ supplement.
      expect(lineCountsTowardUl(mg, source: IntakeSource.food, amounts: const {'magnesium': 100}), isFalse);
      expect(lineCountsTowardUl(mg, source: IntakeSource.fortified, amounts: const {'magnesium': 100}), isFalse);
      expect(lineCountsTowardUl(mg, source: IntakeSource.supplement, amounts: const {'magnesium': 100}), isTrue);

      // synthetic: fortified và supplement, không tính food.
      expect(lineCountsTowardUl(vitE, source: IntakeSource.food, amounts: const {'vitE': 15}), isFalse);
      expect(lineCountsTowardUl(vitE, source: IntakeSource.fortified, amounts: const {'vitE': 15}), isTrue);
      expect(lineCountsTowardUl(niacin, source: IntakeSource.supplement, amounts: const {'niacin': 20}), isTrue);

      // ulKey: vitA -> retinol (ulScope total), folate -> folicAcid (ulScope total).
      expect(lineCountsTowardUl(vitA, source: IntakeSource.food, amounts: const {'vitA': 500}), isFalse);
      expect(lineCountsTowardUl(vitA, source: IntakeSource.food, amounts: const {'vitA': 500, 'retinol': 300}), isTrue);
      expect(
        lineCountsTowardUl(
          vitA,
          source: IntakeSource.supplement,
          amounts: const {'vitA': 500},
          ulAmounts: const {'retinol': 500},
        ),
        isTrue,
      );
      expect(lineCountsTowardUl(folate, source: IntakeSource.food, amounts: const {'folate': 400}), isFalse);
      expect(
        lineCountsTowardUl(folate, source: IntakeSource.fortified, amounts: const {'folate': 400, 'folicAcid': 200}),
        isTrue,
      );
    });
  });
}
