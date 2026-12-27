// Số trên nhãn mâu thuẫn nhau (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 5): phép so, dung sai do nhãn làm tròn, và
// folate giữ đúng tổng đã nhập khi axit folic đổi ra nhiều hơn tổng.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/label_food_builder.dart';

import '../helpers/pump_app.dart';

LabelFoodDraft _draft({
  double? carb,
  double? total,
  double? added,
  (double dfe, double? folic)? folate,
  LabelFolateMode mode = LabelFolateMode.folateWithFolicAcid,
  double used = 100,
}) => LabelFoodDraft(
  name: 'Ngũ cốc',
  meal: Meal.breakfast,
  at: DateTime(2026, 12, 27, 8),
  labelBasisQty: 100,
  labelBasisUnit: 'g',
  usedQty: used,
  carbG: carb,
  totalSugarG: total,
  addedSugarG: added,
  micros: [
    if (folate case (final dfe, final folic))
      LabelMicroEntry(
        nutrientId: 'folate',
        labelAmount: dfe,
        unit: LabelUnit.ugDfe,
        folateMode: mode,
        secondaryFolicAcidUg: folic,
      ),
  ],
);

List<LabelConflictKind> _kinds(LabelFoodDraft d) => [
  for (final c in LabelFoodBuilder.conflicts(d, pack: testPack)) c.kind,
];

double _sum(List<IntakeLine> lines, String id) => lines.fold(0, (a, l) => a + (l.amounts[id] ?? 0));

void main() {
  test('đường và carb: đường bổ sung hơn đường tổng, đường hơn carb', () {
    final c = LabelFoodBuilder.conflicts(_draft(carb: 8, total: 2, added: 12), pack: testPack).single;
    expect((c.kind, c.part, c.whole), (LabelConflictKind.addedOverTotalSugar, 12.0, 2.0));
    expect(_kinds(_draft(carb: 8, total: 12, added: 3)), [LabelConflictKind.totalSugarOverCarb]);
    expect(_kinds(_draft(carb: 8, added: 12)), [LabelConflictKind.addedSugarOverCarb], reason: 'trống đường tổng');
    expect(_kinds(_draft(carb: 8, total: 12, added: 15)), [
      LabelConflictKind.totalSugarOverCarb,
      LabelConflictKind.addedOverTotalSugar,
    ]);
  });

  test('lệch tới 1 g là do nhãn làm tròn; ô trống không bị so', () {
    expect(_kinds(_draft(carb: 8, total: 9, added: 10)), isEmpty);
    expect(_kinds(_draft(carb: 8, total: 9.1)), [LabelConflictKind.totalSugarOverCarb]);
    expect(_kinds(_draft(total: 9, added: 9)), isEmpty);
    expect(_kinds(_draft(carb: 8)), isEmpty);
    expect(_kinds(_draft(added: 12)), isEmpty);
  });

  test('axit folic: nhãn làm tròn đúng quy định không bị nhắc; 400 µg DFE kèm 400 µg axit folic thì nhắc', () {
    for (final ok in [(400.0, 240.0), (200.0, 120.0), (665.0, 400.0), (680.0, 400.0), (680.0, 0.0), (400.0, null)]) {
      expect(_kinds(_draft(folate: ok)), isEmpty, reason: '$ok');
    }
    final c = LabelFoodBuilder.conflicts(_draft(folate: (400, 400)), pack: testPack).single;
    expect((c.kind, c.part, c.whole), (LabelConflictKind.folicAcidOverFolate, 400.0, 400.0));
    expect(_kinds(_draft(folate: (400, 250))), [LabelConflictKind.folicAcidOverFolate]);
    // Ô phần axit folic chỉ có ở cách ghi "Folate tổng (có tách axit folic)".
    expect(_kinds(_draft(folate: (400, 400), mode: LabelFolateMode.folateGeneral)), isEmpty);
  });

  test('vẫn lưu: tổng folate đúng số đã nhập, axit folic tính đủ vào giới hạn; theo lượng đã ăn', () {
    for (final (used, scale) in [(100.0, 1.0), (250.0, 2.5)]) {
      final lines = LabelFoodBuilder.build(
        _draft(folate: (400, 400), used: used),
        pack: testPack,
      ).entryInput.lines;
      expect(_sum(lines, 'folate'), closeTo(400 * scale, 1e-9));
      expect(_sum(lines, 'folicAcid'), closeTo(400 * scale, 1e-9));
      expect(lines.single.source, IntakeSource.fortified);
      expect((lines.single.labelAmount, lines.single.labelUnit), (400.0, 'ug_DFE'));
    }
  });

  test('nhãn làm tròn 400 µg DFE (240 µg axit folic): tổng vẫn là 400, không thành 408', () {
    final lines = LabelFoodBuilder.build(_draft(folate: (400, 240)), pack: testPack).entryInput.lines;
    expect(_sum(lines, 'folate'), closeTo(400, 1e-9));
    expect(_sum(lines, 'folicAcid'), closeTo(240, 1e-9));
  });

  test('món đã lưu dùng lại với lượng khác: tổng folate và axit folic như lần đầu, các chất sau folate không đổi', () {
    final base = _draft(folate: (400, 400));
    final built = LabelFoodBuilder.build(
      LabelFoodDraft(
        name: base.name,
        meal: base.meal,
        at: base.at,
        labelBasisQty: 100,
        labelBasisUnit: 'g',
        usedQty: 100,
        carbG: 20,
        micros: [
          ...base.micros,
          const LabelMicroEntry(nutrientId: 'vitC', labelAmount: 30, unit: LabelUnit.mg),
        ],
      ),
      pack: testPack,
    );
    final i = built.customFoodInput;
    final food = CustomFood(
      id: 1,
      name: i.name,
      portionUnit: i.portionUnit,
      labelBasisQty: i.labelBasisQty,
      labelBasisUnit: i.labelBasisUnit,
      createdAt: DateTime(2026, 12, 27),
      archived: false,
      lines: i.lines,
    );
    final again = LabelFoodBuilder.entryFromCustomFood(
      food,
      usedQty: 50,
      meal: Meal.lunch,
      at: DateTime(2026, 12, 27, 12),
      pack: testPack,
    ).lines;
    expect(_sum(again, 'folate'), closeTo(200, 1e-9));
    expect(_sum(again, 'folicAcid'), closeTo(200, 1e-9));
    expect(_sum(again, 'vitC'), closeTo(15, 1e-9));
  });

  test('giới hạn axit folic của ngày tính đủ 1.200 µg khi tổng folate trên nhãn chỉ ghi 1.200 µg DFE', () {
    const adult = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
    final built = LabelFoodBuilder.build(_draft(folate: (1200, 1200)), pack: testPack);
    final line = built.entryInput.lines.single;
    final flags = checkUlDay(testPack, adult, [
      IntakeItem(label: 'Ngũ cốc', source: line.source, nutrients: line.amounts),
    ]);
    expect([for (final f in flags) f.nutrientId], ['folicAcid']);
    expect(flags.single.amount, closeTo(1200, 1e-9));
  });
}
