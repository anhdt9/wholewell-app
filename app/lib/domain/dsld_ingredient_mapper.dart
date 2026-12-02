/// Chuyển đổi bản ghi [DsldProductDetail] từ NIH DSLD sang danh sách dòng xác nhận và gợi ý sản phẩm.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'models/editable_ingredient.dart';
import 'label_unit_text.dart';
import 'added_sugar.dart';
import 'supplement_label_parser.dart';

class DsldMappedProduct {
  final String displayName;
  final String barcode;
  final CountUnit suggestedCountUnit;

  /// Null khi nhãn ghi khẩu phần theo thìa hoặc muỗng mà không ghi số gam: người dùng tự nhập.
  final double? suggestedUnitsPerServing;
  final List<EditableIngredient> ingredients;
  final bool hasUnknownForm;

  /// Khẩu phần theo thìa hoặc muỗng, không ghi số gam.
  bool get servingNeedsInput => suggestedUnitsPerServing == null;

  const DsldMappedProduct({
    required this.displayName,
    required this.barcode,
    required this.suggestedCountUnit,
    required this.suggestedUnitsPerServing,
    required this.ingredients,
    required this.hasUnknownForm,
  });
}

class DsldIngredientMapper {
  DsldIngredientMapper._();

  static final _servingNumRe = RegExp(r'^(\d+(?:[.,]\d+)?)');
  static final _spoonRe = RegExp(r'teaspoon|tablespoon|\btsp\b|\btbsp\b|scoop');
  static final _gramsRe = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:g|grams?)(?![a-z])');

  static DsldMappedProduct mapProduct(DsldProductDetail detail, ReferencePack pack) {
    final brand = detail.brandName.trim();
    final name = detail.productName.trim();
    final displayName = brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase()) ? '$brand $name' : name;

    final servingInfo = _parseServing(detail.servingSize, detail.supplementForm);
    final lines = <EditableIngredient>[];
    var hasUnknownForm = false;

    final (facts, differing) = _factsForAdults(detail.facts);
    for (final f in facts) {
      final mapped = _mapFact(f, pack);
      if (mapped == null) continue;
      if (mapped.nutrientId != null && mapped.form == NutrientForm.unknown) {
        hasUnknownForm = true;
      }
      if (differing.contains(_ingredientKey(f))) mapped.groupsDiffer = true;
      lines.add(mapped);
    }

    return DsldMappedProduct(
      displayName: displayName,
      barcode: detail.barcode,
      suggestedCountUnit: servingInfo.$1,
      suggestedUnitsPerServing: servingInfo.$2,
      ingredients: lines,
      hasUnknownForm: hasUnknownForm,
    );
  }

  static String _ingredientKey(DsldFact f) => '${f.ingredient.trim().toLowerCase()}|${f.unit.trim().toLowerCase()}';

  /// Nhãn ghi lượng cho nhiều nhóm giá trị hằng ngày (`dvGroup`): mỗi chất lặp lại một dòng cho mỗi nhóm. Có đúng một
  /// nhóm người lớn (không mang thai, cho con bú, trẻ dưới 4 tuổi) thì chỉ lấy nhóm đó và các dòng không ghi nhóm.
  /// Không có thì gộp các dòng trùng chất, lượng, đơn vị; chất khác lượng giữa các nhóm giữ dòng đầu và trả khóa của nó
  /// để đánh dấu cần kiểm.
  static (List<DsldFact>, Set<String>) _factsForAdults(List<DsldFact> facts) {
    final groups = {
      for (final f in facts)
        if (f.dvGroup.trim().isNotEmpty) f.dvGroup.trim(),
    };
    if (groups.length < 2) return (facts, const {});
    final adult = [
      for (final g in groups)
        if (_isAdultGroup(g.toLowerCase())) g,
    ];
    if (adult.length == 1) {
      return (
        [
          for (final f in facts)
            if (f.dvGroup.trim().isEmpty || f.dvGroup.trim() == adult.single) f,
        ],
        const {},
      );
    }
    final kept = <DsldFact>[];
    final amountsByKey = <String, Set<String>>{};
    final seen = <String>{};
    for (final f in facts) {
      final key = _ingredientKey(f);
      (amountsByKey[key] ??= {}).add(f.amount.trim());
      if (seen.add(key)) kept.add(f);
    }
    return (
      kept,
      {
        for (final e in amountsByKey.entries)
          if (e.value.length > 1) e.key,
      },
    );
  }

  static bool _isAdultGroup(String g) =>
      g.contains('adult') &&
      !g.contains('pregnan') &&
      !g.contains('lactat') &&
      !g.contains('less than 4') &&
      !g.contains('infant');

  static (CountUnit, double?) _parseServing(String servingSize, String supplementForm) {
    final lower = '$servingSize $supplementForm'.toLowerCase();
    final CountUnit unit;
    if (lower.contains('softgel')) {
      unit = CountUnit.softgel;
    } else if (lower.contains('capsule') || lower.contains('veggie cap')) {
      unit = CountUnit.capsule;
    } else if (lower.contains('packet') || lower.contains('sachet')) {
      unit = CountUnit.sachet;
    } else if (lower.contains('gram') || lower.contains('powder') || lower.contains('scoop')) {
      unit = CountUnit.g;
    } else if (lower.contains('ml') || lower.contains('liquid')) {
      unit = CountUnit.ml;
    } else if (lower.contains('drop')) {
      unit = CountUnit.drop;
    } else {
      unit = CountUnit.tablet;
    }

    // Thìa, muỗng: chỉ dùng số gam ghi rõ; không có thì để người dùng nhập (không lấy số thìa làm số gam).
    if (_spoonRe.hasMatch(servingSize.toLowerCase())) {
      final g = _gramsRe.firstMatch(servingSize.toLowerCase());
      final grams = g == null ? null : double.tryParse(g.group(1)!.replaceAll(',', '.'));
      if (grams != null && grams.isFinite && grams > 0) return (CountUnit.g, grams);
      return (unit, null);
    }

    final m = _servingNumRe.firstMatch(servingSize.trim());
    final parsedUps = m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
    final ups = (parsedUps != null && parsedUps.isFinite && parsedUps > 0) ? parsedUps : 1.0;
    return (unit, ups);
  }

  static EditableIngredient? _mapFact(DsldFact f, ReferencePack pack) {
    final ing = f.ingredient.trim();
    if (ing.isEmpty) return null;
    final cat = f.category.trim().toLowerCase();
    // Bỏ qua dòng tiêu đề nhóm / calo / đường tổng nếu không phải vi chất cần theo dõi,
    // nhưng giữ vitamin, mineral, hoặc các chất có số lượng rõ ràng.
    // `%` là phần trăm giá trị hằng ngày, không phải lượng: bỏ cả lượng và đơn vị.
    final isPercent = f.unit.trim() == '%';
    final rawAmount = double.tryParse(f.amount.trim().replaceAll(',', '.'));
    final amount = (!isPercent && rawAmount != null && rawAmount.isFinite && rawAmount >= 0) ? rawAmount : null;
    // Đơn vị lạ để trống cho người dùng chọn theo nhãn, không lấy đơn vị chuẩn của chất.
    final unit = isPercent ? null : LabelUnitText.parse(f.unit);

    // Tận dụng SupplementLabelParser để ánh xạ tên chất + dạng.
    final fakeLine = '$ing ${f.amount} ${f.unit}'.trim();
    final parsed = SupplementLabelParser.parseLines([fakeLine]);
    final p = parsed.isNotEmpty ? parsed.first : null;
    final nutrientId =
        (p != null && p.nutrientId != null && (pack.nutrients.containsKey(p.nutrientId) || isAddedSugar(p.nutrientId)))
        ? p.nutrientId
        : null;

    if (nutrientId == null && (cat == 'blend' || amount == null || unit == null)) {
      return null;
    }

    return EditableIngredient(
      nutrientId: nutrientId,
      freeName: nutrientId == null ? ing : null,
      form: p?.form ?? NutrientForm.unknown,
      labelAmount: amount,
      labelUnit: unit,
      isCompound: p != null && p.compoundKind != CompoundKind.elemental,
      origin: IngredientOrigin.barcode,
      confirmed: false,
    );
  }
}
