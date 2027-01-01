/// Hai khối của Chi tiết sản phẩm (thiết kế dung-nhu-nhan): "Theo nhãn" ghi đúng khẩu phần, lượng, đơn vị in trên nhãn;
/// "Bạn uống" là lượng mỗi ngày theo lịch của riêng sản phẩm này.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/dose_result.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../view_models/product_detail_view_model.dart';

/// Số chất hiện sẵn của mỗi khối; còn lại mở bằng "Xem thêm".
const _shownNutrients = 5;

/// Khối "Bạn uống": số đơn vị mỗi ngày theo lịch và lượng từng chất, tính như màn Tổng các chất theo lịch. Chỉ ghi lượng,
/// không nói đủ hay thiếu.
class ProductUsageCard extends StatelessWidget {
  const ProductUsageCard({super.key, required this.use, required this.countUnit, required this.pack});

  final ProductDayUse use;
  final CountUnit countUnit;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final units = NutrientUnits.of(context);
    String amount(ScheduleTotal t) {
      if (!(t.amount > 0)) return l10n.totalsUnknown;
      final text = scheduleTotalAmount(units, pack, t);
      return t.atLeast ? l10n.totalsAtLeast(text) : text;
    }

    return GroupCard(
      dividerInset: GroupCard.textRowTextInset,
      children: [
        _Line(
          title: use.varies ? l10n.productMaxDay : l10n.productPerDay,
          value: '${fmt(use.units)}\u00a0${l10n.countUnit(countUnit)}',
        ),
        if (use.totals.isNotEmpty)
          _NutrientRows([
            for (final t in use.totals)
              _Line(key: ValueKey('usage-${t.key}'), title: scheduleTotalName(l10n, pack, t), value: amount(t)),
          ]),
      ],
    );
  }
}

/// Khối "Theo nhãn": khẩu phần, các chất với số và đơn vị in trên nhãn, bảng đầy đủ, cách dùng, thành phần khác.
/// [fishOil] là dòng EPA + DHA của dầu cá, nếu có.
class ProductLabelCard extends StatelessWidget {
  const ProductLabelCard({super.key, required this.detail, required this.viewModel, this.fishOil});

  final ProductDetail detail;
  final ProductDetailViewModel viewModel;
  final Widget? fishOil;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final product = detail.product;
    final label = viewModel.label;
    final panel = viewModel.labelPanel;
    return GroupCard(
      dividerInset: GroupCard.textRowTextInset,
      children: [
        _Line(
          title: l10n.productServingRow,
          value: '${editableNumber(product.unitsPerServing)}\u00a0${l10n.countUnit(product.countUnit)}',
        ),
        if (detail.ingredients.isEmpty)
          _Line(title: l10n.productNoIngredients)
        else
          _NutrientRows([
            for (final (i, ing) in detail.ingredients.indexed)
              _Line(
                key: ValueKey('label-$i'),
                title: _name(l10n, ing),
                subtitle: [?_form(l10n, ing), ?_appCounts(l10n, NutrientUnits.of(context), ing)].join('\n'),
                value: _labelAmount(ing) ?? _appAmount(NutrientUnits.of(context), ing),
              ),
          ]),
        ?fishOil,
        if (label != null && panel.isNotEmpty)
          ExpandRow(
            title: l10n.productLabelPanel,
            children: [
              if (_printedServing(label) case final serving when serving.isNotEmpty)
                _Line(title: l10n.productServingRow, value: serving),
              for (final r in panel)
                _Line(
                  title: r.name,
                  subtitle: [if (r.form.isNotEmpty) r.form, ...r.amounts].join('\n'),
                  value: r.amount.isEmpty ? null : r.amount,
                  level: r.level,
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        if (label != null && label.suggestedUse.isNotEmpty)
          _LabelText(title: l10n.productSuggestedUse, text: label.suggestedUse),
        if (label != null && label.otherIngredients.isNotEmpty)
          _LabelText(title: l10n.productOtherIngredients, text: label.otherIngredients),
      ],
    );
  }

  /// Khẩu phần mà các lượng của bảng tính theo.
  static String _printedServing(DsldProductDetail label) =>
      label.amountServing.isNotEmpty ? label.amountServing : label.servingSize;

  String _name(AppLocalizations l10n, ProductIngredient ing) => switch (ing.nutrientId) {
    final id? => l10n.ingredientNutrientName(viewModel.pack, id),
    null => ing.freeName ?? l10n.ingredientOther,
  };

  /// Dạng của chất: chữ in trên nhãn, không có thì tên dạng của app.
  String? _form(AppLocalizations l10n, ProductIngredient ing) {
    final id = ing.nutrientId;
    if (ing.labelForm != null || id == null) return ing.labelForm;
    if (ing.form == NutrientForm.unknown) return ing.isCompound ? l10n.ingredientUnknownForm : null;
    // "Axit folic (dạng tổng hợp)": tên chất đã là tên dạng.
    if (id == 'folicAcid') return null;
    return viewModel.pack.compoundMeta[id]?[ing.form]?.nameVi ?? l10n.vitaminFormName(ing.form);
  }

  /// Số đúng như nhãn, không làm tròn.
  static String? _labelAmount(ProductIngredient ing) => switch ((ing.labelAmount, ing.labelUnit)) {
    (final amount?, final unit?) => '${editableNumber(amount)}\u00a0${unitLabel(unit).replaceAll(' ', '\u00a0')}',
    _ => null,
  };

  /// Lượng app dùng để tính, theo đơn vị người dùng chọn xem.
  String? _appAmount(NutrientUnits units, ProductIngredient ing) => switch ((ing.amountPerServing, ing.unit)) {
    (final amount?, final unit?) => switch (ing.nutrientId) {
      final id? when viewModel.pack.nutrients.containsKey(id) => units.withUnit(viewModel.pack, id, amount),
      _ => '${fmt(amount)}\u00a0${unitLabel(unit)}',
    },
    _ => null,
  };

  /// "App tính: 10 µg"; null khi app dùng đúng số in trên nhãn (kể cả khi chỉ khác cách gọi đơn vị, mg và mg NE).
  String? _appCounts(AppLocalizations l10n, NutrientUnits units, ProductIngredient ing) {
    final label = _labelAmount(ing);
    final app = _appAmount(units, ing);
    final id = ing.nutrientId;
    if (label == null || app == null || id == null || label == app) return null;
    final (a, b) = (ing.labelAmount!, ing.amountPerServing!);
    String base(String unit) => unitLabel(unit).split(' ').first;
    if (base(ing.labelUnit!) == base(ing.unit!) && (a - b).abs() <= 1e-6 * a) return null;
    final text = ing.isCompound
        ? l10n.productAppCountsOf(app, nameInSentence(_name(l10n, ing)))
        : l10n.productAppCounts(app);
    // Vitamin E nhãn không ghi tự nhiên hay tổng hợp: app tính như dạng tổng hợp (thận trọng).
    return id == 'vitE' && ing.form == NutrientForm.unknown ? '$text · ${l10n.ingredientVitEUnknownForm}' : text;
  }
}

/// Một dòng số liệu; trình đọc màn hình đọc tên, lượng, dòng phụ thành một mục. [level] từ 1: hàng con thụt vào.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.title, this.subtitle, this.value, this.level = 0});

  final String title;
  final String? subtitle;
  final String? value;
  final int level;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListSubRow(
      title: title,
      subtitle: subtitle,
      value: value,
      indent: GroupCard.textRowTextInset + level * AppSpacing.md,
    ),
  );
}

/// Các chất của một khối: [_shownNutrients] chất đầu, rồi "Xem thêm {n} chất" mở tại chỗ.
class _NutrientRows extends StatefulWidget {
  const _NutrientRows(this.rows);

  final List<Widget> rows;

  @override
  State<_NutrientRows> createState() => _NutrientRowsState();
}

class _NutrientRowsState extends State<_NutrientRows> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = widget.rows;
    final hidden = _all ? 0 : rows.length - _shownNutrients;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...hidden > 0 ? rows.take(_shownNutrients) : rows,
        if (hidden > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _all = true),
              icon: const Icon(AppIcons.chevronDown),
              label: Text(l10n.productMoreNutrients(hidden)),
            ),
          ),
      ],
    );
  }
}

/// Đoạn chữ trên nhãn (cách dùng, thành phần khác) thu gọn được.
class _LabelText extends StatelessWidget {
  const _LabelText({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => ExpandRow(
    title: title,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Text(text),
      ),
    ],
  );
}
