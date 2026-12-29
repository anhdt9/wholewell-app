/// Dựng lại bảng thành phần của nhãn từ các dòng của NIH DSLD (đặc tả dsld-library, mục 6).
///
/// DSLD ghi mỗi hàng của nhãn thành nhiều dòng: một dòng cho mỗi cột khẩu phần ("1 viên", "2 viên"), mỗi nhóm giá trị
/// hằng ngày (người lớn, trẻ dưới 4 tuổi). Cộng mọi dòng thì một chất bị tính hai, ba lần.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';

import 'label_unit_text.dart';
import 'supplement_label_parser.dart';

/// Một hàng của nhãn, với một lượng.
class DsldLabelRow {
  const DsldLabelRow(this.fact, {this.parent, this.amountsDiffer = false});

  final DsldFact fact;

  /// Hàng phía trên mà hàng này thụt vào dưới, là một phần của hàng đó; null khi là hàng chính.
  final DsldLabelRow? parent;

  /// Nhãn ghi nhiều lượng khác nhau cho hàng này mà không biết lượng nào của người lớn; [fact] là lượng nhỏ nhất.
  final bool amountsDiffer;

  /// Hàng này nằm dưới hàng [other], ở cấp nào cũng được.
  bool isUnder(DsldLabelRow other) {
    for (var row = parent; row != null; row = row.parent) {
      if (identical(row, other)) return true;
    }
    return false;
  }
}

class DsldLabelTable {
  const DsldLabelTable._(this.serving, this.rows);

  /// Khẩu phần mà các lượng tính theo, viết như cột "Serving Size" của DSLD.
  final String serving;

  final List<DsldLabelRow> rows;

  factory DsldLabelTable.of(DsldProductDetail detail) {
    final printed = <List<DsldFact>>[];
    for (final f in detail.facts) {
      f.sameRow && printed.isNotEmpty ? printed.last.add(f) : printed.add([f]);
    }
    final columns = _columnsToTake(detail);
    final serving = columns.length == 1 && columns.single.isNotEmpty ? columns.single : detail.amountServing;
    return DsldLabelTable._(serving.isNotEmpty ? serving : detail.servingSize, [
      for (final column in columns) ..._rowsOf(printed, column, first: column == columns.first),
    ]);
  }

  /// Cột khẩu phần để lấy lượng; chữ rỗng khi bảng chỉ có một cột. Các cột thường là nhiều cách uống cùng một thứ ("1
  /// viên", "2 viên"): lấy một cột, là cột của người lớn, rồi cột ghi "từ 4 tuổi trở lên", rồi cột ghi nhiều vi chất nhất,
  /// rồi khẩu phần nhãn in, rồi khẩu phần nhỏ nhất. Mỗi cột là một loại viên của một bộ uống cùng nhau thì lấy mọi cột
  /// ([_areKit]).
  static List<String> _columnsToTake(DsldProductDetail detail) {
    final amounts = <String, Map<String, double>>{};
    final nutrients = <String, Set<String>>{};
    // Số dòng so với giá trị hằng ngày của người lớn, của nhóm khác.
    final groups = <String, (int, int)>{};
    for (final f in detail.facts) {
      if (f.serving.isEmpty) continue;
      final ofColumn = amounts[f.serving] ??= {};
      if (_size(f) case final size when size > 0 && size.isFinite) ofColumn[_substance(f)] ??= size;
      // Lượng 0 thì DSLD để trống số mà vẫn ghi đơn vị; chất không có trong cột thì trống cả hai.
      if (_hasAmount(f) || f.unit.trim().isNotEmpty) {
        final ids = nutrients[f.serving] ??= {};
        if (SupplementLabelParser.nutrientNamed(f.ingredient) case final id?) ids.add(id);
      }
      final (adults, others) = groups[f.serving] ?? (0, 0);
      groups[f.serving] = (adults + (_isAdult(f) ? 1 : 0), others + (_isOtherGroup(f) ? 1 : 0));
    }
    final columns = amounts.keys.toList();
    if (columns.length < 2) return [columns.firstOrNull ?? ''];
    for (final (i, a) in columns.indexed) {
      if (columns.skip(i + 1).any((b) => _areKit(a, amounts[a]!, b, amounts[b]!))) return columns;
    }
    final printed = '; ${detail.servingSize}';
    int compare(String a, String b) => [
      _adultRank(a, groups[a]!) - _adultRank(b, groups[b]!),
      (_openAgeRe.hasMatch(a) ? 0 : 1) - (_openAgeRe.hasMatch(b) ? 0 : 1),
      (nutrients[b]?.length ?? 0) - (nutrients[a]?.length ?? 0),
      (printed.contains('; $a') ? 0 : 1) - (printed.contains('; $b') ? 0 : 1),
      _leadNumber(a).compareTo(_leadNumber(b)),
    ].firstWhere((c) => c != 0, orElse: () => 0);
    return [columns.reduce((a, b) => compare(b, a) < 0 ? b : a)];
  }

  /// Thứ tự ưu tiên cho người lớn của cột [serving], nhỏ hơn thì lấy trước: cột ghi "Adults"; cột mà hơn nửa số dòng so
  /// với giá trị hằng ngày của người lớn; cột ghi cho trẻ em ("Children Ages 4 to 12") hay cho cả trẻ dưới 4 tuổi ("1-8
  /// years"); cột không có dòng nào của người lớn.
  static int _adultRank(String serving, (int, int) groups) {
    final text = serving.toLowerCase();
    final (adults, others) = groups;
    if (text.contains('adult')) return 0;
    if (adults == 0) return 3;
    return adults > others && !_childRe.hasMatch(text) ? 1 : 2;
  }

  static final _childRe = RegExp('child|kid|infant|toddler');

  /// "Ages 4+", "4 years of age and older"; không khớp một khoảng tuổi ("2 & 3 years of age").
  static final _openAgeRe = RegExp(
    r'\d *(?:\+|(?:(?:years?|yrs?|of|age|old|months) *)*(?:and|&|or) *(?:older|up|over|above|more))',
    caseSensitive: false,
  );

  /// Hai cột [a], [b] là hai loại viên của một bộ: không có chất nào chung (DSLD 19028: 1 viên nén vitamin và 1 viên DHA),
  /// hay lượng các chất chung không theo một tỷ lệ (DSLD 207148: gói trắng và gói màu uống trong ngày). Bột pha cũng
  /// không theo một tỷ lệ, vì có cột tính cả sữa, nên cột ghi theo gam hay mL thì chỉ xét ý đầu.
  static bool _areKit(String a, Map<String, double> ofA, String b, Map<String, double> ofB) {
    if (ofA.isEmpty || ofB.isEmpty) return false;
    final ratios = [
      for (final MapEntry(:key, :value) in ofA.entries)
        if (ofB[key] case final other?) other / value,
    ]..sort();
    if (ratios.isEmpty) return true;
    if (_weighedRe.hasMatch(a) || _weighedRe.hasMatch(b)) return false;
    final median = ratios[ratios.length ~/ 2];
    return ratios.where((r) => (r / median - 1).abs() > 0.35).length * 2 > ratios.length;
  }

  static final _weighedRe = RegExp(r'^[\d.]+ (?:g|gram|ml)\b', caseSensitive: false);

  /// Các hàng [printed] của cột [column]. Dòng không ghi khẩu phần thuộc cột lấy đầu tiên ([first]).
  ///
  /// Hàng chỉ ghi nhóm khác (trẻ dưới 4 tuổi, mang thai) thì bỏ, cùng các hàng con, khi chất đó đã có hàng của người
  /// lớn; không có thì vẫn là lượng của khẩu phần này.
  static List<DsldLabelRow> _rowsOf(List<List<DsldFact>> printed, String column, {required bool first}) {
    final ofAdults = {
      for (final f in printed.expand((row) => row))
        if ((f.serving == column || f.serving.isEmpty) && _isAdult(f) && _hasAmount(f)) _substance(f),
    };
    final rows = <DsldLabelRow>[];
    // Các hàng phía trên mà hàng đang xét thụt vào dưới; `row` null khi hàng đó không lấy.
    final above = <({int level, DsldLabelRow? row, bool ofOthers})>[];
    for (final all in printed) {
      above.removeWhere((r) => r.level >= all.first.level);
      final parent = above.lastOrNull;
      final facts = [
        for (final f in all)
          if (f.serving == column || (f.serving.isEmpty && first && (parent == null || parent.row != null))) f,
      ];
      final ofOthers =
          (parent?.ofOthers ?? false) ||
          (facts.isNotEmpty && facts.every(_isOtherGroup) && ofAdults.contains(_substance(facts.first)));
      DsldLabelRow? row;
      if (facts.isNotEmpty && !ofOthers) {
        final (fact, amountsDiffer) = _amountToTake(facts);
        row = DsldLabelRow(fact, parent: above.map((r) => r.row).nonNulls.lastOrNull, amountsDiffer: amountsDiffer);
        if (_typedTwice(rows.lastOrNull, row)) {
          row = rows.last;
        } else {
          rows.add(row);
        }
      }
      above.add((level: all.first.level, row: row, ofOthers: ofOthers));
    }
    return rows;
  }

  /// DSLD gõ một hàng vi chất hai lần liền nhau (280187: "Thiamine 30 mg" dạng "Thiamine Mononitrate").
  static bool _typedTwice(DsldLabelRow? last, DsldLabelRow row) =>
      last != null &&
      _hasAmount(row.fact) &&
      identical(last.parent, row.parent) &&
      _rowText(last.fact) == _rowText(row.fact) &&
      SupplementLabelParser.nutrientNamed(row.fact.ingredient) != null;

  static String _rowText(DsldFact f) =>
      [f.ingredient, f.amount, f.unit, f.form, f.serving].map((t) => t.trim().toLowerCase()).join('|');

  /// Lượng của người lớn; còn nhiều lượng khác nhau (pha với nước, pha với sữa) thì lượng nhỏ nhất, và true để đánh dấu.
  static (DsldFact, bool) _amountToTake(List<DsldFact> facts) {
    final known = facts.where(_hasAmount).toList();
    // Không ghi lượng: dòng của người lớn, để số % (nếu có) là của người lớn.
    if (known.isEmpty) return (facts.where(_isAdult).firstOrNull ?? facts.first, false);
    final adult = known.where(_isAdult).toList();
    final left = adult.isEmpty ? known : adult;
    return (
      left.reduce((a, b) => _size(b) < _size(a) ? b : a),
      {for (final f in left) '${f.amount.trim()} ${f.unit.trim()}'}.length > 1,
    );
  }

  /// Vi chất mà tên hàng nêu; chất khác thì là tên hàng.
  static String _substance(DsldFact f) =>
      SupplementLabelParser.nutrientNamed(f.ingredient) ?? f.ingredient.trim().toLowerCase();

  static bool _hasAmount(DsldFact f) => f.amount.trim().isNotEmpty;

  /// Lượng để so trong một nhãn; vô cùng khi không đọc ra số hay đơn vị.
  static double _size(DsldFact f) =>
      (double.tryParse(f.amount.trim()) ?? double.infinity) *
      switch (LabelUnitText.parse(f.unit)) {
        LabelUnit.g => 1000000,
        LabelUnit.mg || LabelUnit.mgNe => 1000,
        null => double.infinity,
        _ => 1,
      };

  static double _leadNumber(String serving) =>
      double.tryParse(RegExp(r'^\s*([\d.]+)').firstMatch(serving)?[1] ?? '') ?? double.infinity;

  static bool _isAdult(DsldFact f) {
    final g = f.dvGroup.toLowerCase();
    return g.contains('adult') &&
        !g.contains('pregnan') &&
        !g.contains('lactat') &&
        !g.contains('less than 4') &&
        !g.contains('infant');
  }

  static bool _isOtherGroup(DsldFact f) => f.dvGroup.trim().isNotEmpty && !_isAdult(f);
}
