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

  /// Số còn lại gợi ý cho hộp đầu: số lượng tịnh trên nhãn khi đơn vị của nó là viên như đơn vị đếm gợi ý (đặc tả
  /// ux-thao-tac-2026-12-18, mục 6); null khi không khớp (mL, g, oz…) hay nhãn không ghi.
  final double? suggestedBoxRemaining;
  final List<EditableIngredient> ingredients;

  /// Khẩu phần theo thìa hoặc muỗng, không ghi số gam.
  bool get servingNeedsInput => suggestedUnitsPerServing == null;

  const DsldMappedProduct({
    required this.displayName,
    required this.barcode,
    required this.suggestedCountUnit,
    required this.suggestedUnitsPerServing,
    required this.ingredients,
    this.suggestedBoxRemaining,
  });
}

/// Hàng của DSLD nêu vi chất bằng cách nào, xếp từ rõ tới kém. Hàng kém rõ hơn bên cạnh hàng của chính chất thường là phần
/// hay nguồn của cùng lượng đó (xem [DsldIngredientMapper.mapProduct]).
enum _NamedBy {
  /// Tên của chất: "Vitamin C", "Niacinamide", "Magnesium Oxide".
  nutrient,

  /// Tên thương mại, trường dạng ghi tên của chất: "PureWay-C" dạng "Vitamin C".
  brand,

  /// Tên một dạng: "Nicotinic Acid", "Folinic Acid".
  formName,

  /// Tên của cả hợp chất: tên thương mại mà trường dạng chỉ ghi hợp chất ("Magtein" dạng "Magnesium L-Threonate"), muối
  /// của một dạng ("Calcium Folinate").
  compound,

  /// Hợp chất hay hỗn hợp có chữ của chất mà DSLD không xếp vào vitamin, khoáng: "Calcium HMB".
  other,
}

typedef _MappedRow = ({DsldFact fact, EditableIngredient line, _NamedBy namedBy});

class DsldIngredientMapper {
  DsldIngredientMapper._();

  /// Số, kể cả số thập phân thiếu số 0 đầu như `.46` (cách ghi của DSLD).
  static const _num = r'(?:\d+(?:[.,]\d+)?|[.,]\d+)';
  static final _servingNumRe = RegExp('^($_num)');
  static final _spoonRe = RegExp(r'teaspoon|tablespoon|\btsp\b|\btbsp\b|scoop');
  static final _gramsRe = RegExp('(?<![\\d.,])($_num)\\s*(?:g|grams?)(?![a-z])');
  static final _mlRe = RegExp('(?<![\\d.,])($_num)\\s*(?:ml|milliliters?)(?![a-z])');
  static final _gramRangeRe = RegExp('$_num\\s*(?:g|grams?)?\\s*[-–]\\s*$_num\\s*(?:g|grams?)(?![a-z])');
  static final _mlRangeRe = RegExp('$_num\\s*(?:ml)?\\s*[-–]\\s*$_num\\s*(?:ml|milliliters?)(?![a-z])');

  /// Số và chữ đứng đầu một khẩu phần, vd. `2 Vegetarian Capsule(s) [...]` → (2, `vegetarian capsule`).
  static final _leadRe = RegExp('^\\s*($_num)\\s*([^\\[;(]*)');

  /// Chữ đứng đầu chỉ thìa, muỗng, đơn vị thể tích hay khối lượng của Mỹ: khối lượng một khẩu phần chỉ lấy từ phần mô
  /// tả (đúng một số gam hoặc mL, không phải khoảng).
  static const _measureWords = [
    'tsp', 'tbsp', 'teaspoon', 'tablespoon', 'scoop', 'oz', 'ounce', 'cup', 'can', 'bottle', 'dropper', //
  ];

  static const _pillUnits = {CountUnit.tablet, CountUnit.capsule, CountUnit.softgel};

  static DsldMappedProduct mapProduct(DsldProductDetail detail, ReferencePack pack) {
    final brand = detail.brandName.trim();
    final name = detail.productName.trim();
    final displayName = brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase()) ? '$brand $name' : name;

    final servingInfo = _parseServing(detail.servingSize, detail.supplementForm);
    final lines = <EditableIngredient>[];

    final (facts, differing) = _factsForAdults(detail.facts);
    final mapped = <_MappedRow>[
      for (final (i, f) in facts.indexed)
        // Thư viện gán dạng của hàng đầu cho các hàng trùng tên liền sau (316402: "Albion" 200 µg selen ghi dạng "Zinc"),
        // nên chỉ tin trường dạng của hàng đầu.
        ?_mapFact(f, pack, ownForm: i == 0 || _nameKey(facts[i - 1]) != _nameKey(f)),
    ];
    // Các hàng ghi lượng của chính chất.
    final amounts = <String, List<_MappedRow>>{};
    for (final m in mapped) {
      if (_countedAs(m.line.nutrientId) case final id?
          when _nutrientCategories.contains(_category(m.fact)) &&
              !m.line.compoundNameOnly &&
              (m.line.labelAmount ?? 0) > 0 &&
              m.line.labelUnit != null) {
        (amounts[id] ??= []).add(m);
      }
    }
    var seenFiber = false;
    for (final row in mapped) {
      final (:fact, :line, namedBy: _) = row;
      // Hàng của chính chất ghi lượng có trong cả khẩu phần (21 CFR 101.36(b)(2)(ii)(B)), kể cả phần nằm trong hỗn hợp
      // (101.36(c)(1)), nên hàng khác mang tên chất đó không cộng thêm: tổng của hỗn hợp ("Velositol Amylopectin
      // Chromium Complex 2 g" bên cạnh "Chromium 1000 mcg") bỏ như các tiêu đề hỗn hợp khác, hợp chất ("Calcium HMB
      // 1.5 g" bên cạnh "Calcium 330 mg", "Phosphatidylcholine 25 mg" bên cạnh "Choline 41 mg") là chất khác.
      if (amounts[_countedAs(line.nutrientId)] case final own?) {
        if (_category(fact) == 'blend' && own.any(_isStated)) continue;
        if (_withinAmountOf(own, row)) {
          if (line.labelAmount == null || line.labelUnit == null) continue;
          line
            ..nutrientId = null
            ..freeName = fact.ingredient.trim()
            ..form = NutrientForm.unknown
            ..compoundNameOnly = false
            ..labelForm = _labelForm(fact.form);
        }
      }
      // Dòng tổng ("Dietary Fiber") và dòng con ("Soluble Fiber"): chỉ giữ dòng chất xơ đầu tiên như bộ đọc nhãn
      // (dòng tổng đứng trước theo 21 CFR 101.9), để không cộng hai lần (rà soát chất lượng 08/12/2026, mục 5).
      if (line.nutrientId == 'fiber') {
        if (seenFiber) continue;
        seenFiber = true;
      }
      if (differing.contains(_ingredientKey(fact))) line.groupsDiffer = true;
      lines.add(line);
    }
    _foldFolicAcidIntoFolate(lines);
    _betaCaroteneOfTotal(lines);
    // Mọi nhóm giá trị hằng ngày, không chỉ nhóm người lớn: có nhãn ghi axit folic ở nhóm khác (DSLD 214418).
    _methylFolateFromLabelForm(
      lines,
      folicAcidOnLabel: detail.facts.any((f) => _folicAcidRe.hasMatch('${f.ingredient} ${f.form}'.toLowerCase())),
    );

    return DsldMappedProduct(
      displayName: displayName,
      barcode: detail.barcode,
      suggestedCountUnit: servingInfo.$1,
      suggestedUnitsPerServing: servingInfo.$2,
      suggestedBoxRemaining: boxCountFromNetContents(detail.netQuantity, detail.netUnit, servingInfo.$1),
      ingredients: lines,
    );
  }

  /// Bảng nhãn ghi lượng này là lượng của chất trong cả khẩu phần. Hàng con nằm trong hỗn hợp thì DSLD không ghi nhóm giá
  /// trị hằng ngày, và có thể chưa đủ: "Vitamin K2 Blend 180 mcg" gồm "Menaquinone-4 90 mcg" và "MenaQ7 90 mcg".
  static bool _isStated(_MappedRow row) => row.fact.dvGroup.trim().isNotEmpty;

  /// Lượng của hàng [row] đã nằm trong các hàng [amounts] của chính chất đó, nên không cộng thêm:
  /// - tên thương mại: khi hàng kia ghi nó là nguồn (322780: "Vitamin C 1000 mg" dạng "PureWay-C", rồi "PureWay-C 1111
  ///   mg"). Không thì là lượng riêng (320976: "MecobalActive 1000 mcg" và "Vitamin B12 1000 mcg" dạng khác);
  /// - tên một dạng: khi là hàng con ("Niacin 100 mg" rồi "Nicotinic Acid 15 mg"), không có nhóm giá trị hằng ngày riêng;
  /// - tên hợp chất: khi có hàng ghi rõ hơn, kể cả hàng con (332706: "Magtein 2000 mg" rồi "Magnesium 144 mg"), vì số là
  ///   khối lượng của cả hợp chất.
  static bool _withinAmountOf(List<_MappedRow> amounts, _MappedRow row) {
    final clearer = amounts.where((a) => a.namedBy.index < row.namedBy.index);
    return switch (row.namedBy) {
      _NamedBy.nutrient => false,
      _NamedBy.brand => clearer.any((a) => _isStated(a) && a.fact.form.toLowerCase().contains(_nameKey(row.fact))),
      _NamedBy.formName => !_isStated(row) && clearer.any(_isStated),
      _NamedBy.compound => clearer.isNotEmpty,
      _NamedBy.other => clearer.any(_isStated),
    };
  }

  /// DSLD ghi tổng folate theo µg DFE rồi một dòng con axit folic (µg) là phần của tổng đó, vd. nhãn 77038 "Folate
  /// 1360 mcg DFE" và "Folic Acid 800 mcg" (rà soát an toàn dinh dưỡng 11/12/2026, mục 1). Giữ hai dòng thì folate bị
  /// tính hai lần (2.720 µg DFE, 1.600 µg axit folic). Như bộ đọc nhãn ảnh: bỏ dòng axit folic khi tổng DFE đủ chứa nó
  /// (1 µg axit folic = 1,7 µg DFE, chừa 5% cho làm tròn) và ghi lượng axit folic vào dòng folate.
  static void _foldFolicAcidIntoFolate(List<EditableIngredient> lines) {
    final folate = lines
        .where(
          (l) =>
              l.nutrientId == 'folate' &&
              l.labelUnit == LabelUnit.ugDfe &&
              l.form == NutrientForm.unknown &&
              (l.labelAmount ?? 0) > 0,
        )
        .firstOrNull;
    if (folate == null) return;
    final dfe = folate.labelAmount!;
    for (final l in [...lines]) {
      if (l.nutrientId != 'folicAcid') continue;
      final ug = switch (l.labelUnit) {
        LabelUnit.ug => l.labelAmount,
        LabelUnit.mg => l.labelAmount == null ? null : l.labelAmount! * 1000,
        _ => null,
      };
      if (ug == null || ug * 1.7 > dfe * 1.05) continue;
      lines.remove(l);
      if ((folate.folicAcidUg ?? 0) < ug) folate.folicAcidUg = ug;
    }
  }

  /// Như bộ đọc nhãn: dòng beta-caroten ghi µg nằm trong tổng vitamin A của dòng khác thì con số là µg vitamin A
  /// ([SupplementLabelParser.betaCaroteneWithinTotal]).
  static void _betaCaroteneOfTotal(List<EditableIngredient> lines) {
    final vitaminA = [
      for (final l in lines)
        if (l.nutrientId == 'vitA') (line: l, form: l.form, amount: l.labelAmount, unit: l.labelUnit),
    ];
    for (final l in vitaminA) {
      final ug = l.amount;
      if (l.form != NutrientForm.betaCaroteneMass || l.unit != LabelUnit.ug || ug == null) continue;
      final others = [
        for (final o in vitaminA)
          if (!identical(o.line, l.line)) (form: o.form, amount: o.amount, unit: o.unit),
      ];
      if (SupplementLabelParser.betaCaroteneWithinTotal(ug, others)) l.line.form = NutrientForm.betaCarotene;
    }
  }

  /// DSLD ghi "Folate 680 mcg DFE" và dạng ở trường riêng ("L-5-Methyltetrahydrofolate, Calcium Salt"): tên dòng không
  /// nói dạng nên bộ đọc nhãn để chưa rõ. Trường dạng nói methylfolate, không kèm axit folic, và nhãn không nhắc axit
  /// folic ở đâu ([folicAcidOnLabel]) thì không tính vào giới hạn axit folic, như dòng ghi dạng trong tên (chủ dự án duyệt 11/12/2026;
  /// 893 sản phẩm DSLD, thử trên S24 23/12/2026). Ghi theo khối lượng vẫn chưa rõ, giới hạn tính thận trọng.
  static void _methylFolateFromLabelForm(List<EditableIngredient> lines, {required bool folicAcidOnLabel}) {
    if (folicAcidOnLabel || lines.any((l) => l.nutrientId == 'folicAcid')) return;
    for (final l in lines) {
      final labelForm = l.labelForm;
      if (l.nutrientId == 'folate' &&
          l.labelUnit == LabelUnit.ugDfe &&
          l.form == NutrientForm.unknown &&
          l.folicAcidUg == null &&
          labelForm != null &&
          SupplementLabelParser.isMethylFolateOnly(labelForm)) {
        l.form = NutrientForm.naturalFolate;
      }
    }
  }

  /// "Folic acid" (không khớp "Quatrefolic", tên thương mại của 5-MTHF).
  static final _folicAcidRe = RegExp(r'\bfolic\s+acid\b');

  static String _nameKey(DsldFact f) => f.ingredient.trim().toLowerCase();

  static String _ingredientKey(DsldFact f) => '${_nameKey(f)}|${f.unit.trim().toLowerCase()}';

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

  static double? _toNumber(String raw) {
    final v = double.tryParse(raw.replaceAll(',', '.'));
    return (v != null && v.isFinite && v > 0) ? v : null;
  }

  /// Số viên của một hộp mới từ số lượng tịnh [quantity] [unit] của nhãn, khi đơn vị là viên (viên nén, viên nang, viên
  /// nang mềm) và đơn vị đếm gợi ý [countUnit] cũng là viên, hoặc khi hai đơn vị trùng (gói). Đơn vị đo (mL, g, oz, lb)
  /// hay chữ lạ thì null: để người dùng nhập.
  static double? boxCountFromNetContents(double? quantity, String? unit, CountUnit countUnit) {
    if (quantity == null || quantity <= 0 || unit == null) return null;
    final u = _leadUnit(unit.toLowerCase());
    if (u == null || u == CountUnit.g || u == CountUnit.ml || u == CountUnit.drop) return null;
    if (u == countUnit || (_pillUnits.contains(u) && _pillUnits.contains(countUnit))) return quantity;
    return null;
  }

  /// Đơn vị đếm theo chữ đứng đầu khẩu phần; null khi chữ đó không phải đơn vị đếm (thìa, ounce, `mg`, chữ lạ).
  static CountUnit? _leadUnit(String word) {
    final w = word.trim();
    if (w.isEmpty) return null;
    if (w.contains('softgel') || w.contains('soft gel') || w.contains('soft-gel') || w.contains('softsule')) {
      return CountUnit.softgel;
    }
    if (_measureWords.any((m) => RegExp('\\b$m').hasMatch(w))) return null;
    if (RegExp(r'tablet|caplet|gumm|lozenge|\bpill|wafer|chew').hasMatch(w)) return CountUnit.tablet;
    if (w.contains('cap')) return CountUnit.capsule;
    if (RegExp(r'packet|sachet|\bpack\b|stick').hasMatch(w)) return CountUnit.sachet;
    if (RegExp(r'^(?:g|grams?|gram)$').hasMatch(w)) return CountUnit.g;
    if (RegExp(r'^(?:ml|milliliters?)$').hasMatch(w)) return CountUnit.ml;
    if (RegExp(r'^drops?$').hasMatch(w)) return CountUnit.drop;
    return null;
  }

  /// Tách các khẩu phần ghi cách nhau bằng `;` (không tách bên trong ngoặc), vd. `1 Capsule(s); 2 Capsule(s)`.
  static List<String> _servingParts(String lower) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      if (ch == '[' || ch == '(') depth++;
      if ((ch == ']' || ch == ')') && depth > 0) depth--;
      if (ch == ';' && depth == 0) {
        parts.add(lower.substring(start, i).trim());
        start = i + 1;
      }
    }
    parts.add(lower.substring(start).trim());
    return [
      for (final p in parts)
        if (p.isNotEmpty) p,
    ];
  }

  /// Khẩu phần gợi ý từ `serving_size` của DSLD (đặc tả audit-fixes-2026-12, A6). Số đứng đầu mỗi phần là khẩu phần;
  /// chữ đứng đầu là đơn vị. Chỉ điền khi xác định được đúng một lượng cho một khẩu phần; không thì để người dùng nhập
  /// (lượng sai làm trừ kho sai).
  static (CountUnit, double?) _parseServing(String servingSize, String supplementForm) {
    final lower = servingSize.toLowerCase().trim();
    final fallbackUnit = _keywordUnit(lower, supplementForm.toLowerCase());
    final leads = <(CountUnit, double)>{};
    var measureLead = false;
    for (final part in _servingParts(lower)) {
      // Phần đứng đầu là thìa, muỗng, ounce mà ghi khoảng gam hay mL (vd. `0.25 tsp [1.25-2.5 g]; 2.5 g`): không biết
      // một khẩu phần là bao nhiêu, kể cả khi phần khác ghi một số.
      if (_measureLead(part)) {
        if (_gramRangeRe.hasMatch(part)) return (CountUnit.g, null);
        if (_mlRangeRe.hasMatch(part)) return (CountUnit.ml, null);
      }
      final m = _leadRe.firstMatch(part);
      if (m == null) continue;
      final amount = _toNumber(m.group(1)!);
      final word = m.group(2)!.trim();
      if (amount == null) continue;
      if (word == 'mg') {
        leads.add((CountUnit.g, amount / 1000));
        continue;
      }
      final unit = _leadUnit(word);
      if (unit != null) {
        leads.add((unit, amount));
      } else if (_isMeasureWord(word)) {
        measureLead = true;
        // Thìa, muỗng, ounce: khối lượng hay thể tích ghi trong chính phần này là một cách ghi của khẩu phần.
        final grams = _singleAmount(part, _gramsRe, _gramRangeRe);
        final ml = grams == null ? _singleAmount(part, _mlRe, _mlRangeRe) : null;
        if (grams != null) leads.add((CountUnit.g, grams));
        if (ml != null) leads.add((CountUnit.ml, ml));
      }
    }
    if (leads.length == 1) {
      final (unit, amount) = leads.single;
      // Viên nén, viên nang, viên nang mềm: giữ loại viên theo dạng bào chế (vd. dạng "Softgel" ghi "1 Capsule(s)").
      if (_pillUnits.contains(unit) && _pillUnits.contains(fallbackUnit)) return (fallbackUnit, amount);
      return (unit, amount);
    }
    if (leads.length > 1) return (leads.first.$1, null);
    if (measureLead || _spoonRe.hasMatch(lower)) {
      final grams = _singleAmount(lower, _gramsRe, _gramRangeRe);
      if (grams != null) return (CountUnit.g, grams);
      final ml = _singleAmount(lower, _mlRe, _mlRangeRe);
      if (ml != null) return (CountUnit.ml, ml);
      return (fallbackUnit, null);
    }
    final m = _servingNumRe.firstMatch(lower);
    return (fallbackUnit, (m == null ? null : _toNumber(m.group(1)!)) ?? 1.0);
  }

  static bool _isMeasureWord(String word) => _measureWords.any((w) => RegExp('\\b$w').hasMatch(word));

  /// Phần khẩu phần đứng đầu là thìa, muỗng hay ounce (không phải đơn vị đếm, gam, mL).
  static bool _measureLead(String part) {
    final m = _leadRe.firstMatch(part);
    return m != null && _isMeasureWord(m.group(2)!.trim());
  }

  /// Lượng duy nhất theo [re] trong chuỗi; null khi không có, có nhiều số khác nhau, hoặc có khoảng (vd. `6-18 g`).
  static double? _singleAmount(String lower, RegExp re, RegExp rangeRe) {
    if (rangeRe.hasMatch(lower)) return null;
    final values = {for (final m in re.allMatches(lower)) ?_toNumber(m.group(1)!)};
    return values.length == 1 ? values.single : null;
  }

  /// Đơn vị theo từ khóa ở bất kỳ đâu trong khẩu phần và dạng bào chế; chỉ dùng khi chữ đứng đầu không cho biết.
  static CountUnit _keywordUnit(String lower, String form) {
    final text = '$lower $form';
    if (text.contains('softgel')) return CountUnit.softgel;
    if (text.contains('capsule') || text.contains('veggie cap')) return CountUnit.capsule;
    if (text.contains('packet') || text.contains('sachet')) return CountUnit.sachet;
    if (text.contains('gram') || text.contains('powder') || text.contains('scoop')) return CountUnit.g;
    if (text.contains('ml') || text.contains('liquid')) return CountUnit.ml;
    if (text.contains('drop')) return CountUnit.drop;
    return CountUnit.tablet;
  }

  static String _category(DsldFact f) => f.category.trim().toLowerCase();

  /// Axit folic và folate là một chất khi xét nhãn đã ghi riêng lượng của chất đó chưa.
  static String? _countedAs(String? nutrientId) => nutrientId == 'folicAcid' ? 'folate' : nutrientId;

  /// Nhóm mà NIH DSLD xếp hàng của chính vi chất. Hàng nhóm khác là chất khác, hợp chất hay hỗn hợp có tên vi chất.
  static const _nutrientCategories = {'vitamin', 'mineral', 'fiber', 'sugar'};

  /// Dòng xác nhận của hàng [f]. [ownForm]: trường dạng đúng là của hàng này.
  static _MappedRow? _mapFact(DsldFact f, ReferencePack pack, {required bool ownForm}) {
    final ing = f.ingredient.trim();
    if (ing.isEmpty) return null;
    final cat = _category(f);
    // Bỏ qua dòng tiêu đề nhóm / calo / đường tổng nếu không phải vi chất cần theo dõi,
    // nhưng giữ vitamin, mineral, hoặc các chất có số lượng rõ ràng.
    // `%` là phần trăm giá trị hằng ngày, không phải lượng: bỏ cả lượng và đơn vị.
    final isPercent = f.unit.trim() == '%';
    final rawAmount = double.tryParse(f.amount.trim().replaceAll(',', '.'));
    final amount = (!isPercent && rawAmount != null && rawAmount.isFinite && rawAmount >= 0) ? rawAmount : null;
    // Đơn vị lạ để trống cho người dùng chọn theo nhãn, không lấy đơn vị chuẩn của chất.
    var unit = isPercent ? null : LabelUnitText.parse(f.unit);

    // Tận dụng SupplementLabelParser để ánh xạ tên chất + dạng. DSLD ghi `;` thay dấu phẩy trong tên ("Chondroitin
    // Sulfate; Sodium", "Vitamin E; Natural"): bộ đọc nhãn tách hàng ở đó, nên bỏ đi. Ở tên hỗn hợp thì `;` ngăn các
    // chất, không phải một tên.
    // "Vitamin H" là biotin (NIH DSLD xếp vậy, xem 26/12/2026). Chỉ nhận ở chữ gõ sẵn: trên ảnh, đó là "Vitamin K" đọc sai.
    final name = (cat == 'blend' ? ing : ing.replaceAll(';', ' ')).replaceFirst(_vitaminHRe, 'Biotin');
    var fakeLine = '$name ${f.amount} ${f.unit}'.trim();
    var p = SupplementLabelParser.parseLines([fakeLine]).firstOrNull;
    // DSLD ghi nhầm đơn vị DFE cho chất khác (vd. 228111 "Vitamin D 50 mcg DFE", 36 sản phẩm): chữ "DFE" làm bộ đọc
    // nhãn xếp dòng thành folate, vitamin D mất khỏi giới hạn. Tên dòng là chất khác thì theo tên, đơn vị để trống cho
    // người dùng chọn theo nhãn (thử trên S24 23/12/2026).
    if (p?.nutrientId == 'folate' && unit == LabelUnit.ugDfe) {
      final withoutUnit = '$name ${f.amount}';
      final byName = SupplementLabelParser.parseLines([withoutUnit]).firstOrNull;
      if (byName != null && byName.nutrientId != null && byName.nutrientId != 'folate') {
        fakeLine = withoutUnit;
        p = byName;
        unit = null;
      }
    }
    // Hàng mà DSLD không xếp vào vitamin, khoáng thì tên phải đúng chữ: "Calcium" gõ sai vẫn nhận ở nhóm khoáng, còn cây
    // thuốc có tên gần giống thì là chất khác.
    final ofNutrientCategory = _nutrientCategories.contains(cat);
    if (p?.nutrientId case final id? when !ofNutrientCategory && !SupplementLabelParser.namesExactly(fakeLine, id)) {
      p = null;
    }
    final nutrientId =
        (p != null && p.nutrientId != null && (pack.nutrients.containsKey(p.nutrientId) || isAddedSugar(p.nutrientId)))
        ? p.nutrientId
        : null;

    if (nutrientId == null && (cat == 'blend' || amount == null || unit == null)) {
      return null;
    }
    if (nutrientId == null && ownForm && unit != LabelUnit.g) {
      if (_mapBrand(f, pack) case final row?) return row;
    }

    // Tên dòng là tên hợp chất ("Magnesium Oxide 500 mg") thì như nhãn đọc từ ảnh: dòng cần kiểm, và tên đó hiện ở chỗ
    // dạng trên nhãn; trường dạng của DSLD khi ấy thường trống hay chỉ là tên chất ("Zinc") (kiểm toán 24/12/2026, D04).
    final compoundNameOnly = p != null && p.compoundNameOnly;
    // Hàng nhóm khác có tên chất cũng cần kiểm và hiện tên trên nhãn, vì lượng có thể là của cả hợp chất hay hỗn hợp
    // ("Phosphatidylcholine", "EFA Fiber Blend"). Hợp chất có tỷ lệ trong gói thì đã tính theo tỷ lệ.
    final partOfOther =
        nutrientId != null &&
        !ofNutrientCategory &&
        p!.compoundKind == CompoundKind.elemental &&
        (compoundNameOnly ||
            (cat == 'blend' && nutrientId == 'fiber') ||
            !SupplementLabelParser.isOnlyNutrientName(ing, nutrientId));
    // Hàng con không ghi lượng ("Niacin 20 mg" rồi "Nicotinic Acid"): không phải chất thiếu lượng.
    final formName = nutrientId != null && SupplementLabelParser.isFormName(name, nutrientId);
    if (formName && (amount == null || unit == null)) return null;
    // Hàng "Beta-Carotene": tên dòng cũng là dạng của vitamin A.
    final nameIsForm =
        compoundNameOnly || p?.form == NutrientForm.betaCarotene || p?.form == NutrientForm.betaCaroteneMass;
    final line = EditableIngredient(
      nutrientId: nutrientId,
      freeName: nutrientId == null ? ing : null,
      form: p == null ? NutrientForm.unknown : _formOf(f, p),
      labelAmount: amount,
      labelUnit: unit,
      isCompound: p != null && p.compoundKind != CompoundKind.elemental,
      origin: IngredientOrigin.barcode,
      confirmed: false,
      compoundNameOnly: compoundNameOnly || partOfOther,
      labelForm: partOfOther && !compoundNameOnly
          ? _labelForm(ing)
          : (nameIsForm ? p?.labelForm : null) ??
                (formName || _vitaminHRe.hasMatch(ing) ? _nameAndForm(ing, f.form) : _labelForm(f.form)),
    );
    // "Calcium Folinate" ở nhóm khoáng: muối canxi của một dạng folate.
    final saltOfForm = formName && ofNutrientCategory && pack.nutrients[nutrientId]?.group != cat;
    return (
      fact: f,
      line: line,
      namedBy: partOfOther
          ? _NamedBy.other
          : saltOfForm
          ? _NamedBy.compound
          : formName
          ? _NamedBy.formName
          : _NamedBy.nutrient,
    );
  }

  static final _vitaminHRe = RegExp(r'^vitamin h\b', caseSensitive: false);

  /// Tên mà luật nhãn Mỹ dùng cho chính vi chất ở cột tên (21 CFR 101.9(c)(8)(iv), 101.36(b)(2)(i)).
  static final _ownNameRe = RegExp(
    r'^(?:vitamin (?:[a-e]|k|b-?\d{1,2}|d-?[23]|k-?[12])|thiamine?|riboflavin|niacin|folate|folic acid|biotin|'
    'pantothenic acid|choline|calcium|iron|magnesium|zinc|selenium|copper|iodine|phosphorus|potassium|manganese|'
    r'molybdenum|chromium|sodium|chloride|fluoride|boron|nickel|vanadium)$',
    caseSensitive: false,
  );

  /// Tên của chính chất mà cũng nói dạng, nên giữ ở chữ dạng hiện cho người dùng.
  static final _ownNameWithFormRe = RegExp(r'^vitamin (?:d-?[23]|k-?[12])$', caseSensitive: false);

  /// Hàng vitamin hay khoáng mà bộ đọc không biết tên (tên thương mại, tên lạ), nhưng trường dạng của DSLD ghi rõ là chất
  /// gì. Nhãn in "Vitamin C (as PureWay-C) 250 mg" thì DSLD ghi hàng "PureWay-C 250 mg" dạng "Vitamin C": đọc như hàng
  /// "Vitamin C" và hiện tên thương mại ở chỗ dạng. Null khi không chắc:
  /// - hàng không có nhóm giá trị hằng ngày: thường là khối lượng nguyên liệu;
  /// - các dạng nêu từ hai chất ("Calcium, Phosphorus"), hay chất của nhóm khác (hàng khoáng "Cobalt" dạng "Vitamin B12");
  /// - trường dạng không có tên của chính chất mà còn thành phần lạ, hay tên hàng là nửa kia của hợp chất ("Sulfur" dạng
  ///   "Magnesium Sulfate").
  static _MappedRow? _mapBrand(DsldFact f, ReferencePack pack) {
    final category = _category(f);
    if ((category != 'vitamin' && category != 'mineral') || f.dvGroup.trim().isEmpty) return null;
    if (_knownOtherRe.hasMatch(f.ingredient)) return null;
    final parts = [
      for (final p in f.form.split(','))
        if (p.trim().isNotEmpty) p.trim(),
    ];
    final ids = [for (final p in parts) SupplementLabelParser.nutrientNamed(p)];
    final nutrientId = ids.nonNulls.toSet().singleOrNull;
    if (nutrientId == null || pack.nutrients[nutrientId]?.group != category) return null;
    final own = parts.where(_ownNameRe.hasMatch).firstOrNull;
    if (own == null && (ids.contains(null) || parts.any((p) => _otherHalf(f.ingredient, p)))) return null;
    final readAs = own ?? parts.first;
    final row = _mapFact(
      DsldFact(
        ingredient: readAs,
        category: f.category,
        amount: f.amount,
        unit: f.unit,
        dvGroup: f.dvGroup,
        form: parts.where((p) => p != readAs).join(', '),
      ),
      pack,
      ownForm: false,
    );
    if (row == null || _countedAs(row.line.nutrientId) != _countedAs(nutrientId)) return null;
    row.line.labelForm = _nameAndForm(
      f.ingredient.trim(),
      parts.where((p) => !_ownNameRe.hasMatch(p) || _ownNameWithFormRe.hasMatch(p)).join(', '),
    );
    return (fact: f, line: row.line, namedBy: own != null ? _NamedBy.brand : _NamedBy.compound);
  }

  /// Tên đã nói rõ là chất khác, không phải tên thương mại.
  static final _knownOtherRe = RegExp('tocopher|tocotrien|nicotinamid|niacinamid', caseSensitive: false);

  /// [name] là phần còn lại của hợp chất [compound]: "Sulfur" của "Magnesium Sulfate", "Silicon" của "Calcium Silicate".
  static bool _otherHalf(String name, String compound) {
    final stem = RegExp('[a-z]{4}').firstMatch(name.toLowerCase())?[0];
    return stem != null && compound.toLowerCase().split(RegExp('[^a-z]+')).skip(1).any((w) => w.contains(stem));
  }

  /// Tên trên nhãn [name] kèm dạng [form] của DSLD: "Coenzyme B12, Dibencozide"; dạng đã có tên đó thì chỉ ghi dạng.
  static String? _nameAndForm(String name, String form) =>
      _labelForm(form.toLowerCase().contains(name.toLowerCase()) ? form : [name, if (form.isNotEmpty) form].join(', '));

  /// Chất mà app dùng dạng: vitamin A, E, folate (phần vào giới hạn an toàn, hệ số đổi IU và DFE), canxi (lời nhắc uống
  /// canxi carbonat cùng bữa), sắt (tên dạng ở nguồn của chất). Chất khác thì dạng chỉ là chữ để xem. Tên dòng phải là
  /// tên chất: "Quatrefolic" không phải axit folic dù trường dạng ghi vậy (đặc tả dsld-library, mục 5).
  static final _formMatters = {
    'vitA': RegExp(r'\bvitamin a\b', caseSensitive: false),
    'vitE': RegExp(r'\bvitamin e\b', caseSensitive: false),
    'folate': RegExp(r'\b(?:folate|vitamin b-?9|folacin)\b', caseSensitive: false),
    'calcium': RegExp(r'\bcalcium\b', caseSensitive: false),
    'iron': RegExp(r'\biron\b', caseSensitive: false),
  };

  /// Dạng để tính của dòng [f] mà tên và lượng đã đọc ra [p]. DSLD ghi dạng ở trường riêng, nên đọc lại cả dòng như nhãn
  /// in, vd. "Vitamin A (as Beta-Carotene) 7500 mcg RAE", bằng chính bộ đọc nhãn: cùng một nhãn thì mã vạch và ảnh cho
  /// cùng dạng (kiểm toán 24/12/2026, D02). Chỉ lấy dạng, và chỉ khi dòng vẫn đọc ra đúng chất, lượng, đơn vị như [p];
  /// không thì dạng chưa rõ, tính giới hạn thận trọng.
  static String _formOf(DsldFact f, ParsedIngredientLine p) {
    final name = f.ingredient.trim();
    final label = f.form.trim();
    if (p.form != NutrientForm.unknown || label.isEmpty) return p.form;
    if (!(_formMatters[p.nutrientId]?.hasMatch(name) ?? false)) return p.form;
    final form = SupplementLabelParser.parseLines(['$name (as $label) ${f.amount} ${f.unit}'])
        .where(
          (l) =>
              _countedAs(l.nutrientId) == _countedAs(p.nutrientId) &&
              l.amount == p.amount &&
              l.unit == p.unit &&
              l.compoundKind == p.compoundKind,
        )
        .firstOrNull
        ?.form;
    // Methylfolate còn phải xét cả nhãn, xem [_methylFolateFromLabelForm].
    return form == null || form == NutrientForm.naturalFolate ? NutrientForm.unknown : form;
  }

  /// Dạng trên nhãn từ DSLD, đúng chữ để xem; rỗng thì null, dài quá thì cắt như ô "Dạng trên nhãn".
  static String? _labelForm(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    return t.length > labelFormMaxLength ? t.substring(0, labelFormMaxLength).trimRight() : t;
  }
}
