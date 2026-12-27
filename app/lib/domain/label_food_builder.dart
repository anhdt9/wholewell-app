/// Dựng dữ liệu món "Nhập theo nhãn", kiểm hợp lý đơn vị và lưu `custom_foods`.
library;

import 'dart:math' as math;

import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

/// Tóm tắt dinh dưỡng xem trước cho màn chọn/sửa khẩu phần.
class FoodPortionPreview {
  /// null (cũng như [protein], [fat], [carb]): món chưa có số này (nhãn bỏ trống, nguồn không ghi), khác 0.
  final double? kcal;
  final double? protein;
  final double? fat;
  final double? carb;

  /// Chất xơ (g); 0 khi món không có số liệu.
  final double fiber;
  final double addedSugar;
  final double? totalSugar;
  final bool sugarKnown;

  /// Các số mới chỉ là phần đã biết (`energyKcal`, `protein`, `fat`, `carbohydrate`): món nhà nấu có nguyên liệu thiếu
  /// số, màn ghi "ít nhất".
  final Set<String> partial;

  /// Có số đang hiện trên màn mới chỉ là phần đã biết; [hideCalories]: màn đang ẩn số calo.
  bool showsPartial({required bool hideCalories}) => partial.any((id) => id != 'energyKcal' || !hideCalories);

  /// Dòng chất của món với khẩu phần này (để báo trước vượt giới hạn an toàn).
  final List<IntakeLine> lines;

  const FoodPortionPreview({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carb,
    this.fiber = 0,
    required this.addedSugar,
    this.totalSugar,
    required this.sugarKnown,
    this.partial = const {},
    this.lines = const [],
  });
}

/// Cách người dùng chọn nhập Folate / Axit folic trên nhãn bao bì.
enum LabelFolateMode {
  /// Nhãn ghi riêng `Axit folic` (µg).
  folicAcidOnly,

  /// Nhãn ghi `Folate tổng (µg đã quy đổi)` kèm `(x µg axit folic)`.
  folateWithFolicAcid,

  /// Nhãn ghi `Folate` không tách riêng, dùng đơn vị + nguồn người dùng chọn.
  folateGeneral,
}

/// Một dòng vi chất người dùng thêm trên màn Nhập theo nhãn.
class LabelMicroEntry {
  final String nutrientId;
  final double labelAmount;
  final LabelUnit unit;
  final String form;
  final LabelFolateMode? folateMode;

  /// Dùng khi [folateMode] == [LabelFolateMode.folateWithFolicAcid].
  final double? secondaryFolicAcidUg;

  const LabelMicroEntry({
    required this.nutrientId,
    required this.labelAmount,
    required this.unit,
    this.form = NutrientForm.unknown,
    this.folateMode,
    this.secondaryFolicAcidUg,
  });
}

/// Cảnh báo nghi sai đơn vị (> 100% giới hạn an toàn hoặc > 10x mức khuyến nghị/ước tính).
class UnitPlausibilityWarning {
  final String nutrientId;
  final String nutrientNameVi;
  final double displayAmount;
  final String displayUnit;

  const UnitPlausibilityWarning({
    required this.nutrientId,
    required this.nutrientNameVi,
    required this.displayAmount,
    required this.displayUnit,
  });
}

/// Hai số trên nhãn không thể cùng đúng (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 5).
enum LabelConflictKind {
  /// Đường bổ sung lớn hơn đường tổng.
  addedOverTotalSugar,

  /// Đường tổng lớn hơn carb.
  totalSugarOverCarb,

  /// Đường bổ sung lớn hơn carb, khi trống đường tổng.
  addedSugarOverCarb,

  /// Axit folic nhiều hơn tổng folate.
  folicAcidOverFolate,
}

/// Một chỗ mâu thuẫn: [part] (phần) lớn hơn [whole] (tổng), đúng số người dùng nhập. Đường và carb theo g; axit folic
/// theo µg, tổng folate theo µg DFE.
class LabelConflict {
  const LabelConflict(this.kind, {required this.part, required this.whole});

  final LabelConflictKind kind;
  final double part;
  final double whole;
}

/// Dạng của dòng tổng folate lưu ở món đã lưu khi axit folic trên nhãn nhiều hơn tổng: dòng này là cả tổng, còn lượng axit
/// folic (dòng `folicAcid` kèm theo) chỉ để so giới hạn, không cộng thêm vào tổng.
const _totalFolateForm = 'label_total_folate';

/// Dữ liệu thô trên màn Nhập theo nhãn cho một khẩu phần đã dùng.
class LabelFoodDraft {
  final String name;
  final Meal meal;
  final DateTime at;
  final double labelBasisQty;
  final String labelBasisUnit;
  final double usedQty;

  final double? energyKcal;
  final double? proteinG;
  final double? fatG;
  final double? carbG;
  final double? fiberG;
  final double? totalSugarG;

  /// `null` nghĩa là bỏ trống ("chưa rõ đường bổ sung"); `0.0` nghĩa là nhãn ghi 0 g.
  final double? addedSugarG;
  final double? sodiumMg;
  final List<LabelMicroEntry> micros;

  const LabelFoodDraft({
    required this.name,
    required this.meal,
    required this.at,
    required this.labelBasisQty,
    required this.labelBasisUnit,
    required this.usedQty,
    this.energyKcal,
    this.proteinG,
    this.fatG,
    this.carbG,
    this.fiberG,
    this.totalSugarG,
    this.addedSugarG,
    this.sodiumMg,
    this.micros = const [],
  });

  double get scale => usedQty / labelBasisQty;
}

class BuiltLabelFood {
  final FoodEntryInput entryInput;
  final CustomFoodInput customFoodInput;
  final List<UnitPlausibilityWarning> warnings;

  const BuiltLabelFood({required this.entryInput, required this.customFoodInput, required this.warnings});
}

class LabelFoodBuilder {
  LabelFoodBuilder._();

  static const _macroLabels = <(String id, double? Function(LabelFoodDraft d) get, String unit)>[
    ('energyKcal', _getEnergy, 'kcal'),
    ('protein', _getProtein, 'g'),
    ('fat', _getFat, 'g'),
    ('carbohydrate', _getCarb, 'g'),
    ('fiber', _getFiber, 'g'),
    ('sodium', _getSodium, 'mg'),
  ];

  static double? _getEnergy(LabelFoodDraft d) => d.energyKcal;
  static double? _getProtein(LabelFoodDraft d) => d.proteinG;
  static double? _getFat(LabelFoodDraft d) => d.fatG;
  static double? _getCarb(LabelFoodDraft d) => d.carbG;
  static double? _getFiber(LabelFoodDraft d) => d.fiberG;
  static double? _getSodium(LabelFoodDraft d) => d.sodiumMg;

  static IntakeSource sourceForLabelMicro(LabelMicroEntry m) {
    if (m.nutrientId == 'niacin' || m.nutrientId == 'vitE' || m.nutrientId == 'folicAcid') {
      return IntakeSource.fortified;
    }
    if (m.nutrientId == 'folate') {
      if (m.folateMode == LabelFolateMode.folicAcidOnly || m.form == NutrientForm.folicAcid) {
        return IntakeSource.fortified;
      }
      if (m.folateMode == LabelFolateMode.folateWithFolicAcid) {
        // Bỏ trống ô axit folic: chưa biết phần axit folic nên tính giới hạn theo cách thận trọng nhất (rà soát dinh dưỡng
        // thể thao 11/12/2026, mục 3); số 0 người dùng gõ vẫn nghĩa là không có axit folic.
        return m.secondaryFolicAcidUg == null ? IntakeSource.fortified : IntakeSource.food;
      }
    }
    return IntakeSource.food;
  }

  static String unitWireName(LabelUnit u) => switch (u) {
    LabelUnit.g => 'g',
    LabelUnit.mg => 'mg',
    LabelUnit.ug => 'ug',
    LabelUnit.iu => 'iu',
    LabelUnit.ugRae => 'ug_RAE',
    LabelUnit.ugDfe => 'ug_DFE',
    LabelUnit.mgNe => 'mg_NE',
  };

  /// Đọc tên đơn vị đã lưu; `null` khi không đọc được (không đoán `mg`).
  static LabelUnit? unitFromWire(String s) => switch (s) {
    'g' => LabelUnit.g,
    'mg' => LabelUnit.mg,
    'ug' => LabelUnit.ug,
    'iu' => LabelUnit.iu,
    'ug_RAE' || 'ugRae' => LabelUnit.ugRae,
    'ug_DFE' || 'ugDfe' => LabelUnit.ugDfe,
    'mg_NE' || 'mgNe' => LabelUnit.mgNe,
    _ => null,
  };

  static BuiltLabelFood build(
    LabelFoodDraft draft, {
    required ReferencePack pack,
    Profile? profile,
    String? customFoodRef,
  }) {
    if (draft.labelBasisQty <= 0) {
      throw ArgumentError.value(draft.labelBasisQty, 'labelBasisQty', 'Phải > 0');
    }
    if (draft.usedQty <= 0) {
      throw ArgumentError.value(draft.usedQty, 'usedQty', 'Phải > 0');
    }
    final scale = draft.scale;
    final intakeLines = <IntakeLine>[];
    final customLines = <CustomFoodLine>[];
    final converter = UnitConverter(pack);

    for (final (id, getter, unit) in _macroLabels) {
      final raw = getter(draft);
      // Số 0 gõ vào ô năng lượng, đạm, béo, bột đường được giữ: 0 khác bỏ trống ("chưa rõ"; audit-ux-2026-12-04, mục 3).
      if (raw == null || raw < 0 || (raw == 0 && !mainFoodAmounts.contains(id))) continue;
      intakeLines.add(
        IntakeLine(
          nutrientId: id,
          source: IntakeSource.food,
          labelAmount: raw,
          labelUnit: unit,
          amounts: {id: raw * scale},
        ),
      );
      customLines.add(CustomFoodLine(nutrientId: id, labelAmount: raw, labelUnit: unit, source: IntakeSource.food));
    }

    // Đường tổng chỉ lưu vào custom_food_lines nếu cần, hoặc không đưa vào engine;
    // để khớp quy ước custom_food_lines cũng giữ lại tổng đường trên nhãn nếu > 0.
    if (draft.totalSugarG != null && draft.totalSugarG! > 0) {
      customLines.add(
        CustomFoodLine(
          nutrientId: 'totalSugar',
          labelAmount: draft.totalSugarG!,
          labelUnit: 'g',
          source: IntakeSource.food,
        ),
      );
    }

    // Quy tắc Đường bổ sung: nhập 0 => ghi 0 (addedSugarKnown = true); bỏ trống => không ghi (false).
    final addedSugar = draft.addedSugarG;
    final addedSugarKnown = addedSugar != null;
    if (addedSugar != null) {
      intakeLines.add(
        IntakeLine(
          nutrientId: 'addedSugar',
          source: IntakeSource.food,
          labelAmount: addedSugar,
          labelUnit: 'g',
          amounts: {'addedSugar': addedSugar * scale},
        ),
      );
      customLines.add(
        CustomFoodLine(nutrientId: 'addedSugar', labelAmount: addedSugar, labelUnit: 'g', source: IntakeSource.food),
      );
    }

    final dfeFactor = pack.folicAcidToDfe;

    for (final m in draft.micros) {
      if (m.labelAmount <= 0) continue;

      if (m.nutrientId == 'folate' &&
          m.folateMode == LabelFolateMode.folateWithFolicAcid &&
          m.secondaryFolicAcidUg != null) {
        final totalDfe = m.labelAmount;
        final folicUg = m.secondaryFolicAcidUg!;
        if (folicUg * dfeFactor > totalDfe) {
          // Axit folic đổi ra nhiều hơn tổng (nhãn làm tròn, hoặc người dùng vẫn lưu số mâu thuẫn): giữ đúng tổng folate đã
          // nhập, không nâng; axit folic vẫn tính đủ vào giới hạn.
          intakeLines.add(_totalFolateLine(totalDfe, folicUg, scale));
          customLines
            ..add(
              CustomFoodLine(
                nutrientId: 'folate',
                form: _totalFolateForm,
                labelAmount: totalDfe,
                labelUnit: 'ug_DFE',
                source: IntakeSource.fortified,
              ),
            )
            ..add(
              CustomFoodLine(
                nutrientId: 'folicAcid',
                form: NutrientForm.folicAcid,
                labelAmount: folicUg,
                labelUnit: 'ug',
                source: IntakeSource.fortified,
              ),
            );
          continue;
        }
        final naturalDfe = totalDfe - folicUg * dfeFactor;

        if (folicUg > 0) {
          intakeLines.add(
            IntakeLine(
              nutrientId: 'folicAcid',
              source: IntakeSource.fortified,
              form: NutrientForm.folicAcid,
              labelAmount: folicUg,
              labelUnit: 'ug',
              amounts: {'folicAcid': folicUg * scale, 'folate': folicUg * dfeFactor * scale},
            ),
          );
          customLines.add(
            CustomFoodLine(
              nutrientId: 'folicAcid',
              form: NutrientForm.folicAcid,
              labelAmount: folicUg,
              labelUnit: 'ug',
              source: IntakeSource.fortified,
            ),
          );
        }
        if (naturalDfe > 0 || folicUg <= 0) {
          intakeLines.add(
            IntakeLine(
              nutrientId: 'folate',
              source: IntakeSource.food,
              form: NutrientForm.naturalFolate,
              labelAmount: naturalDfe,
              labelUnit: 'ug_DFE',
              amounts: {'folate': naturalDfe * scale},
            ),
          );
          customLines.add(
            CustomFoodLine(
              nutrientId: 'folate',
              form: NutrientForm.naturalFolate,
              labelAmount: naturalDfe,
              labelUnit: 'ug_DFE',
              source: IntakeSource.food,
            ),
          );
        }
        continue;
      }

      final src = sourceForLabelMicro(m);
      final conv = converter.convertIntakeLine(
        IntakeLineInput(
          nutrientId: m.nutrientId,
          source: src,
          form: m.form,
          amount: m.labelAmount,
          unit: m.unit,
          compoundKind: CompoundKind.elemental,
          secondaryFolicAcidUg: m.secondaryFolicAcidUg,
        ),
      );
      if (conv.amounts.isNotEmpty || (conv.ulAmounts != null && conv.ulAmounts!.isNotEmpty)) {
        intakeLines.add(
          IntakeLine(
            nutrientId: m.nutrientId,
            source: src,
            form: m.form,
            uncertain: conv.uncertain,
            labelAmount: m.labelAmount,
            labelUnit: unitWireName(m.unit),
            amounts: {for (final e in conv.amounts.entries) e.key: e.value * scale},
            ulAmounts: conv.ulAmounts == null
                ? null
                : {for (final e in conv.ulAmounts!.entries) e.key: e.value * scale},
          ),
        );
      }
      customLines.add(
        CustomFoodLine(
          nutrientId: m.nutrientId,
          form: m.form,
          labelAmount: m.labelAmount,
          labelUnit: unitWireName(m.unit),
          source: src,
        ),
      );
    }

    final warnings = checkPlausibility(intakeLines, pack: pack, profile: profile);

    return BuiltLabelFood(
      entryInput: FoodEntryInput(
        at: draft.at,
        meal: draft.meal,
        name: draft.name.trim(),
        foodRef: customFoodRef,
        portionUnit: draft.labelBasisUnit,
        portionQty: draft.usedQty,
        labelBasisQty: draft.labelBasisQty,
        labelBasisUnit: draft.labelBasisUnit,
        addedSugarKnown: addedSugarKnown,
        packVersion: pack.version,
        lines: List.unmodifiable(intakeLines),
      ),
      customFoodInput: CustomFoodInput(
        name: draft.name.trim(),
        portionUnit: draft.labelBasisUnit,
        labelBasisQty: draft.labelBasisQty,
        labelBasisUnit: draft.labelBasisUnit,
        lines: List.unmodifiable(customLines),
      ),
      warnings: warnings,
    );
  }

  /// Một dòng folate có cả tổng và phần axit folic, khi hai số không tách được thành phần tự nhiên và phần thêm vào.
  static IntakeLine _totalFolateLine(double totalDfe, double folicUg, double scale) => IntakeLine(
    nutrientId: 'folate',
    source: IntakeSource.fortified,
    form: NutrientForm.folicAcid,
    labelAmount: totalDfe,
    labelUnit: 'ug_DFE',
    amounts: {'folate': totalDfe * scale, 'folicAcid': folicUg * scale},
  );

  /// Các chỗ mâu thuẫn trong số người dùng nhập theo nhãn, theo thứ tự ô trên màn. Nhãn làm tròn từng dòng nên lệch tới 1
  /// đơn vị in trên nhãn (1 g, 1 µg axit folic) thì không nhắc. Ô trống không bị so.
  static List<LabelConflict> conflicts(LabelFoodDraft d, {required ReferencePack pack}) {
    final carb = d.carbG;
    final total = d.totalSugarG;
    final added = d.addedSugarG;
    bool over(double? part, double? whole) => part != null && whole != null && part - whole > 1 + 1e-9;
    // Hệ số 1,7 µg DFE cho 1 µg axit folic đã làm tròn một chữ số; nhãn đúng quy định vẫn in "400 µg DFE (240 µg axit
    // folic)", tức 1,67. Lấy cận dưới của số đã làm tròn (1,65) để không nhắc nhầm nhãn như vậy.
    final dfeFactor = pack.folicAcidToDfe - 0.05;
    return [
      if (over(total, carb)) LabelConflict(LabelConflictKind.totalSugarOverCarb, part: total!, whole: carb!),
      if (over(added, total))
        LabelConflict(LabelConflictKind.addedOverTotalSugar, part: added!, whole: total!)
      else if (total == null && over(added, carb))
        LabelConflict(LabelConflictKind.addedSugarOverCarb, part: added!, whole: carb!),
      for (final m in d.micros)
        if (m.folateMode == LabelFolateMode.folateWithFolicAcid)
          if (m.secondaryFolicAcidUg case final folic? when over(folic, m.labelAmount / dfeFactor))
            LabelConflict(LabelConflictKind.folicAcidOverFolate, part: folic, whole: m.labelAmount),
    ];
  }

  /// Dựng [FoodEntryInput] từ [CustomFood] đã lưu khi người dùng chọn ăn với [usedQty].
  static FoodEntryInput entryFromCustomFood(
    CustomFood custom, {
    required double usedQty,
    required Meal meal,
    required DateTime at,
    required ReferencePack pack,
  }) {
    final converter = UnitConverter(pack);
    final scale = usedQty / custom.labelBasisQty;
    final intakeLines = <IntakeLine>[];
    // Tổng folate chờ dòng axit folic đi kèm (dòng ngay sau nó).
    double? totalFolate;

    for (final cl in custom.lines) {
      if (cl.nutrientId == 'totalSugar') continue;
      if (cl.form == _totalFolateForm) {
        totalFolate = cl.labelAmount;
        continue;
      }
      if (totalFolate != null) {
        intakeLines.add(_totalFolateLine(totalFolate, cl.labelAmount, scale));
        totalFolate = null;
        continue;
      }
      if (const {
        'energyKcal',
        'protein',
        'fat',
        'carbohydrate',
        'fiber',
        'addedSugar',
        'sodium',
      }.contains(cl.nutrientId)) {
        intakeLines.add(
          IntakeLine(
            nutrientId: cl.nutrientId,
            source: cl.source,
            labelAmount: cl.labelAmount,
            labelUnit: cl.labelUnit,
            amounts: {cl.nutrientId: cl.labelAmount * scale},
          ),
        );
        continue;
      }
      final unit = unitFromWire(cl.labelUnit);
      if (unit == null) {
        throw FormatException('Đơn vị đã lưu không đọc được', cl.labelUnit);
      }
      final conv = converter.convertIntakeLine(
        IntakeLineInput(
          nutrientId: cl.nutrientId,
          source: cl.source,
          form: cl.form ?? NutrientForm.unknown,
          amount: cl.labelAmount,
          unit: unit,
          compoundKind: CompoundKind.elemental,
        ),
      );
      if (conv.amounts.isNotEmpty || (conv.ulAmounts != null && conv.ulAmounts!.isNotEmpty)) {
        intakeLines.add(
          IntakeLine(
            nutrientId: cl.nutrientId,
            source: cl.source,
            form: cl.form,
            uncertain: conv.uncertain,
            labelAmount: cl.labelAmount,
            labelUnit: cl.labelUnit,
            amounts: {for (final e in conv.amounts.entries) e.key: e.value * scale},
            ulAmounts: conv.ulAmounts == null
                ? null
                : {for (final e in conv.ulAmounts!.entries) e.key: e.value * scale},
          ),
        );
      }
    }

    return FoodEntryInput(
      at: at,
      meal: meal,
      name: custom.name,
      foodRef: 'custom:${custom.id}',
      portionUnit: custom.labelBasisUnit,
      portionQty: usedQty,
      labelBasisQty: custom.labelBasisQty,
      labelBasisUnit: custom.labelBasisUnit,
      addedSugarKnown: custom.addedSugarKnown,
      packVersion: pack.version,
      lines: List.unmodifiable(intakeLines),
    );
  }

  /// Ngưỡng nhắc nhầm đơn vị (specs/food-library.md, Câu hỏi 4):
  /// > 100% UL (chất có UL) hoặc > 10x RDA/AI (chất không UL).
  static List<UnitPlausibilityWarning> checkPlausibility(
    List<IntakeLine> lines, {
    required ReferencePack pack,
    Profile? profile,
  }) {
    final g = profile == null ? pack.groups.first.id : driGroupFor(pack, profile);
    final out = <UnitPlausibilityWarning>[];
    final totals = <String, double>{};
    for (final l in lines) {
      for (final e in l.amounts.entries) {
        totals[e.key] = (totals[e.key] ?? 0) + e.value;
      }
      if (l.ulAmounts != null) {
        for (final e in l.ulAmounts!.entries) {
          totals[e.key] = math.max(totals[e.key] ?? 0, e.value);
        }
      }
    }

    for (final e in totals.entries) {
      final def = pack.nutrients[e.key];
      if (def == null || def.group == 'macro') continue;
      final val = e.value;
      if (val <= 0) continue;

      final ulDef = def.ulKey != null ? pack.nutrients[def.ulKey!] : def;
      final ulVal = profile != null && ulDef != null ? ulFor(pack, profile, ulDef.id) : ulDef?.ul[g];
      final targetVal = def.target[g];

      var flagged = false;
      if (def.ulKey == null) {
        if (ulVal != null) {
          if (exceedsLimit(val, ulVal)) flagged = true;
        } else if (targetVal != null && val > 10 * targetVal) {
          flagged = true;
        }
      } else {
        // vitA -> retinol, folate -> folicAcid: nếu có phần UL sẽ do key UL kiểm;
        // nếu chỉ là dạng thực vật/tự nhiên không có key UL thì kiểm 10x RDA/AI.
        if (!totals.containsKey(def.ulKey) && targetVal != null && val > 10 * targetVal) {
          flagged = true;
        }
      }

      if (flagged) {
        out.add(
          UnitPlausibilityWarning(
            nutrientId: def.id,
            nutrientNameVi: def.nameVi,
            displayAmount: val,
            displayUnit: def.unit,
          ),
        );
      }
    }
    return out;
  }

  /// Số không có dòng nào là "chưa rõ" (null) hay 0 theo [foodAmountKnown]; [fromLabel]: món nhập theo nhãn.
  static FoodPortionPreview previewFromLines(
    List<IntakeLine> lines, {
    required bool sugarKnown,
    double? totalSugar,
    bool fromLabel = false,
  }) {
    double sum(String key) => lines.fold(0, (s, l) => s + (l.amounts[key] ?? 0));
    bool has(String key) => lines.any((l) => l.amounts.containsKey(key));
    bool known(String key) => foodAmountKnown(lines, key, fromLabel: fromLabel);
    double? amount(String key) => has(key) || known(key) ? sum(key) : null;
    return FoodPortionPreview(
      kcal: amount('energyKcal'),
      protein: amount('protein'),
      fat: amount('fat'),
      carb: amount('carbohydrate'),
      fiber: sum('fiber'),
      addedSugar: sum('addedSugar'),
      totalSugar: totalSugar,
      sugarKnown: sugarKnown,
      partial: {
        for (final key in mainFoodAmounts)
          if (has(key) && !known(key)) key,
      },
      lines: lines,
    );
  }

  static FoodPortionPreview previewCustomFood(
    CustomFood cus, {
    required double qty,
    required Meal meal,
    required DateTime at,
    required ReferencePack pack,
  }) {
    final input = entryFromCustomFood(cus, usedQty: qty, meal: meal, at: at, pack: pack);
    double? totalSugar;
    for (final cl in cus.lines) {
      if (cl.nutrientId == 'totalSugar') {
        totalSugar = (totalSugar ?? 0) + cl.labelAmount * (qty / cus.labelBasisQty);
      }
    }
    return previewFromLines(input.lines, sugarKnown: cus.addedSugarKnown, totalSugar: totalSugar, fromLabel: true);
  }

  static FoodPortionPreview previewLibraryFood(
    FoodDetail f, {
    required double grams,
    required ReferencePack pack,
    FoodLibraryRepository? foodLibrary,
  }) {
    final lines = foodLibrary?.computeLines(f, grams, pack: pack) ?? computeFoodIntakeLines(f, grams, pack: pack);
    final rawTs = f.displayAmountPer100g('totalSugar');
    final totalSugar = rawTs == null ? null : rawTs * (grams / 100.0);
    return previewFromLines(lines, sugarKnown: f.addedSugarKnown, totalSugar: totalSugar);
  }

  /// Calo của món đã ghi với khẩu phần mới; null khi món chưa có số năng lượng. `partial`: mới chỉ là phần đã biết.
  static ({double kcal, bool partial})? previewEditEntryKcal(
    FoodEntry entry, {
    required double qty,
    required String unitLabel,
    FoodDetail? libraryDetail,
  }) {
    if (libraryDetail != null) {
      final grams = libraryDetail.gramsForPortion(unitLabel, qty);
      if (grams != null) {
        final per100 = libraryDetail.displayAmountPer100g('energyKcal');
        if (per100 == null) return null;
        return (kcal: per100 * (grams / 100.0), partial: !libraryDetail.knows('energyKcal'));
      }
    }
    final baseKcal = entry.energyKcal;
    if (baseKcal == null) return null;
    return (kcal: baseKcal * (qty / entry.portionQty), partial: !entry.energyKnown);
  }
}
