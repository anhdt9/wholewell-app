/// Thẻ Nước uống ở Hôm nay (đặc tả water-quick-add).
library;

import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        ContainerBoxParentData,
        ContainerRenderObjectMixin,
        PaintingContext,
        RenderBox,
        RenderBoxContainerDefaultsMixin;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';

/// Ô biểu tượng nước, tên cùng đuôi lịch và mũi tên; lượng đã uống và hai nút ghi nhanh (+50 ml, Khác…) nằm chung hàng
/// thứ 2 (cách nhau 30 dp, chật thì nút xuống dưới số); dòng tham chiếu hoặc giờ uống đang tới ở hàng cuối (đặc tả
/// water-quick-add, water-reference).
class WaterCard extends StatelessWidget {
  final double totalMl;
  final bool hasEntries;
  final bool isToday;

  /// Chạm thẻ (trừ các nút): mở thời gian biểu uống nước (đặc tả water-schedule).
  final VoidCallback onOpen;

  /// Đuôi tiêu đề cạnh mũi tên khi thời gian biểu đang bật ("Lần tới 13:00", "Đã uống 7/8"); null thì không có.
  final String? tail;

  /// Giờ uống nước đang tới: dòng "Đến giờ … · … ml" và nút "Đã uống" thay dòng tham chiếu; null thì không có.
  final WaterCardDue? due;

  /// Mức tham chiếu tổng nước (L/ngày); null thì không hiện dòng tham chiếu.
  final double? referenceLiters;

  const WaterCard({
    super.key,
    required this.totalMl,
    required this.hasEntries,
    required this.isToday,
    required this.onOpen,
    this.tail,
    this.due,
    this.referenceLiters,
    this.onQuickAdd,
    this.onOtherAmount,
  });

  /// "+50 ml" và "Khác…" (chỉ hôm nay); null thì không có hàng nút.
  final VoidCallback? onQuickAdd;
  final VoidCallback? onOtherAmount;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final l10n = AppLocalizations.of(context);
    final unit = l10n.todayWaterTotal('').trim();

    final longest = BigNumber.sizeOf(context, fmtWaterMl(8888), unit: unit);
    final amount = ConstrainedBox(
      // Chừa chỗ cho bốn chữ số kể cả khi chưa ghi: chạm ghi nhanh liền tay thì nút và cỡ thẻ vẫn như cũ.
      constraints: BoxConstraints(minWidth: longest.width, minHeight: longest.height),
      child: AnimatedSwitcher(
        duration: Durations.short4,
        layoutBuilder: (current, previous) =>
            Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
        child: hasEntries
            ? BigNumber(fmtWaterMl(totalMl), unit: unit, key: ValueKey(totalMl.round()))
            : Text(
                l10n.todayWaterNone,
                key: const ValueKey('none'),
                style: t.bodyLarge?.copyWith(color: ds.textSecondary),
              ),
      ),
    );
    // Ghi nhanh: một chạm 50 ml (chạm nhiều lần thì cộng dồn), hoặc một lượng khác (đặc tả water-quick-add).
    final quickAdd = onQuickAdd;
    final buttons = quickAdd == null
        ? null
        : RowActions(
            padding: EdgeInsets.zero,
            children: [
              // Dấu cộng là chữ, không phải biểu tượng: đủ chỗ để nút cùng hàng với lượng bốn chữ số ở màn 360 dp.
              FilledButton.tonal(
                onPressed: quickAdd,
                child: Text(
                  l10n.waterQuickAdd(waterQuickMl.round()),
                  semanticsLabel: l10n.waterQuickAddSemantics(waterQuickMl.round()),
                ),
              ),
              OutlinedButton(onPressed: onOtherAmount, child: Text(l10n.waterQuickOther)),
            ],
          );

    final grey = tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textSecondary));
    final tail = this.tail;
    final due = this.due;
    // Hôm nay chạm thân thẻ mở thời gian biểu uống nước (đặc tả water-schedule; Ghi nước có chọn giờ vào bằng ＋ → Nước).
    // Ngày khác hôm nay: không chạm được, ghi nước qua nút Sửa (ui-fixes-batch-2, mục 2).
    return AppCard(
      onTap: isToday ? onOpen : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(AppDuotone.water, tone: ds.series4),
          const SizedBox(width: AppSize.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Đuôi cạnh mũi tên; chữ lớn không đủ chỗ thì đuôi xuống dòng dưới tên, tên không bị bẻ giữa từ.
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        children: [
                          Text(l10n.todayWaterTitle, style: t.titleSmall),
                          if (tail != null) Text(tail, style: grey),
                        ],
                      ),
                    ),
                    if (isToday) ...[const SizedBox(width: AppSpacing.xs), const Chevron()],
                  ],
                ),
                // Nút ghi nhanh cách lượng tối đa 30 dp (chủ dự án yêu cầu 19/12/2026); tự co nhẹ khoảng cách khi màn hẹp để vẫn giữ một hàng.
                _WaterAmountActionsRow(
                  amount: amount,
                  actions: buttons,
                  preferredSpacing: _waterQuickAddGap,
                  minSpacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                ),
                // Chỉ tham khảo: không thanh, không phần trăm. Nước đã uống từ 90% mức tham chiếu thì dấu tích xanh ở đầu
                // dòng, chữ cùng màu (chủ dự án 09/12/2026). Mức gồm cả nước trong thức ăn, nên riêng nước uống đã tới
                // 90% thì tổng đã đủ; không có cảnh báo khi uống nhiều vì NASEM không đặt giới hạn cho nước.
                if (due != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Semantics(
                          label: l10n.waterDueSemantics(due.time, due.ml),
                          excludeSemantics: true,
                          child: Text.rich(
                            TextSpan(
                              text: l10n.waterDueAt(due.time),
                              children: [TextSpan(text: ' · ${l10n.todayWaterTotal(due.ml)}', style: grey)],
                            ),
                            style: tabularNumberStyle(t.labelMedium?.copyWith(color: ds.series4.text)),
                          ),
                        ),
                        RowActions(
                          padding: EdgeInsets.zero,
                          children: [
                            FilledButton(
                              onPressed: due.onTake,
                              child: BusyLabel(l10n.doseTaken, busy: due.busy),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else if (referenceLiters case final l?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: _ReferenceLine(text: l10n.todayWaterReference(fmt(l)), near: nearReference(totalMl, l)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Khoảng cách từ khối lượng nước tới cặp nút ghi nhanh (+50 ml, Khác…).
const double _waterQuickAddGap = 30;

/// Đặt lượng nước và cụm nút ghi nhanh trên cùng một hàng với khoảng cách [preferredSpacing]; tự thu khoảng cách về tới
/// [minSpacing] trên màn hẹp (như 360 dp) và chỉ xuống hàng khi thực sự không đủ chỗ (như cỡ chữ 200%).
class _WaterAmountActionsRow extends MultiChildRenderObjectWidget {
  _WaterAmountActionsRow({
    required Widget amount,
    Widget? actions,
    required this.preferredSpacing,
    required this.minSpacing,
    required this.runSpacing,
  }) : super(children: [amount, ?actions]);

  final double preferredSpacing;
  final double minSpacing;
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWaterAmountActionsRow(
    preferredSpacing: preferredSpacing,
    minSpacing: minSpacing,
    runSpacing: runSpacing,
    textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderWaterAmountActionsRow renderObject) {
    renderObject
      ..preferredSpacing = preferredSpacing
      ..minSpacing = minSpacing
      ..runSpacing = runSpacing
      ..textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}

class _WaterRowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderWaterAmountActionsRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WaterRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WaterRowParentData> {
  _RenderWaterAmountActionsRow({
    required double preferredSpacing,
    required double minSpacing,
    required double runSpacing,
    required TextDirection textDirection,
  }) : _preferredSpacing = preferredSpacing,
       _minSpacing = minSpacing,
       _runSpacing = runSpacing,
       _textDirection = textDirection;

  double _preferredSpacing;
  double get preferredSpacing => _preferredSpacing;
  set preferredSpacing(double value) {
    if (_preferredSpacing == value) return;
    _preferredSpacing = value;
    markNeedsLayout();
  }

  double _minSpacing;
  double get minSpacing => _minSpacing;
  set minSpacing(double value) {
    if (_minSpacing == value) return;
    _minSpacing = value;
    markNeedsLayout();
  }

  double _runSpacing;
  double get runSpacing => _runSpacing;
  set runSpacing(double value) {
    if (_runSpacing == value) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WaterRowParentData) {
      child.parentData = _WaterRowParentData();
    }
  }

  double? _singleLineGap(double maxWidth, double amountWidth, double actionsWidth) {
    if (!maxWidth.isFinite) return _preferredSpacing;
    final available = maxWidth - amountWidth - actionsWidth;
    if (available < _minSpacing) return null;
    return available.clamp(_minSpacing, _preferredSpacing);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final amount = firstChild;
    if (amount == null) return constraints.constrain(Size.zero);
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth, maxHeight: constraints.maxHeight);
    final amountSize = amount.getDryLayout(childConstraints);
    final actions = childAfter(amount);
    if (actions == null) return constraints.constrain(amountSize);
    final actionsSize = actions.getDryLayout(childConstraints);
    final gap = _singleLineGap(constraints.maxWidth, amountSize.width, actionsSize.width);
    if (gap != null) {
      final height = amountSize.height > actionsSize.height ? amountSize.height : actionsSize.height;
      return constraints.constrain(Size(amountSize.width + gap + actionsSize.width, height));
    }
    final width = amountSize.width > actionsSize.width ? amountSize.width : actionsSize.width;
    return constraints.constrain(Size(width, amountSize.height + _runSpacing + actionsSize.height));
  }

  @override
  void performLayout() {
    final amount = firstChild;
    if (amount == null) {
      size = constraints.constrain(Size.zero);
      return;
    }
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth, maxHeight: constraints.maxHeight);
    amount.layout(childConstraints, parentUsesSize: true);
    final amountSize = amount.size;
    final amountData = amount.parentData! as _WaterRowParentData;
    final actions = childAfter(amount);
    if (actions == null) {
      size = constraints.constrain(amountSize);
      amountData.offset = _textDirection == TextDirection.rtl ? Offset(size.width - amountSize.width, 0) : Offset.zero;
      return;
    }
    actions.layout(childConstraints, parentUsesSize: true);
    final actionsSize = actions.size;
    final actionsData = actions.parentData! as _WaterRowParentData;
    final gap = _singleLineGap(constraints.maxWidth, amountSize.width, actionsSize.width);
    if (gap != null) {
      final height = amountSize.height > actionsSize.height ? amountSize.height : actionsSize.height;
      size = constraints.constrain(Size(amountSize.width + gap + actionsSize.width, height));
      final amountY = (size.height - amountSize.height) / 2;
      final actionsY = (size.height - actionsSize.height) / 2;
      if (_textDirection == TextDirection.rtl) {
        amountData.offset = Offset(size.width - amountSize.width, amountY);
        actionsData.offset = Offset(size.width - amountSize.width - gap - actionsSize.width, actionsY);
      } else {
        amountData.offset = Offset(0, amountY);
        actionsData.offset = Offset(amountSize.width + gap, actionsY);
      }
      return;
    }
    final width = amountSize.width > actionsSize.width ? amountSize.width : actionsSize.width;
    size = constraints.constrain(Size(width, amountSize.height + _runSpacing + actionsSize.height));
    if (_textDirection == TextDirection.rtl) {
      amountData.offset = Offset(size.width - amountSize.width, 0);
      actionsData.offset = Offset(size.width - actionsSize.width, amountSize.height + _runSpacing);
    } else {
      amountData.offset = Offset.zero;
      actionsData.offset = Offset(0, amountSize.height + _runSpacing);
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final amount = firstChild;
    if (amount == null) return 0;
    final amountW = amount.getMinIntrinsicWidth(height);
    final actions = childAfter(amount);
    if (actions == null) return amountW;
    final actionsW = actions.getMinIntrinsicWidth(height);
    return amountW > actionsW ? amountW : actionsW;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final amount = firstChild;
    if (amount == null) return 0;
    final amountW = amount.getMaxIntrinsicWidth(height);
    final actions = childAfter(amount);
    if (actions == null) return amountW;
    return amountW + _preferredSpacing + actions.getMaxIntrinsicWidth(height);
  }

  double _intrinsicHeight(double width, {required bool max}) {
    final amount = firstChild;
    if (amount == null) return 0;
    double heightOf(RenderBox box) => max ? box.getMaxIntrinsicHeight(width) : box.getMinIntrinsicHeight(width);
    final amountH = heightOf(amount);
    final actions = childAfter(amount);
    if (actions == null) return amountH;
    final actionsH = heightOf(actions);
    final singleLine =
        _singleLineGap(
          width,
          amount.getMaxIntrinsicWidth(double.infinity),
          actions.getMaxIntrinsicWidth(double.infinity),
        ) !=
        null;
    if (singleLine) return amountH > actionsH ? amountH : actionsH;
    return amountH + _runSpacing + actionsH;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width, max: false);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width, max: true);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// Nước đã uống [totalMl] đạt từ 90% mức tham chiếu [referenceLiters] (L/ngày).
bool nearReference(double totalMl, double referenceLiters) =>
    referenceLiters > 0 && totalMl >= waterNearReferenceShare * referenceLiters * 1000;

/// Ngưỡng hiện dấu tích xanh: quy tắc của app, không phải chuẩn (chủ dự án chọn 09/12/2026).
const waterNearReferenceShare = 0.9;

class _ReferenceLine extends StatelessWidget {
  const _ReferenceLine({required this.text, required this.near});

  final String text;
  final bool near;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final color = near ? ds.positive.text : ds.textSecondary;
    final line = Text(text, style: tabularNumberStyle(Theme.of(context).textTheme.bodySmall?.copyWith(color: color)));
    if (!near) return line;
    return Semantics(
      label: AppLocalizations.of(context).todayWaterNearReferenceSemantics,
      child: Row(
        children: [
          Icon(AppIcons.checkCircleFill, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Flexible(child: line),
        ],
      ),
    );
  }
}

/// Giờ uống nước đang tới trên thẻ Nước: giờ, lượng (chữ đã định dạng), bấm "Đã uống", đang ghi.
class WaterCardDue {
  const WaterCardDue({required this.time, required this.ml, required this.onTake, this.busy = false});

  final String time;
  final String ml;
  final VoidCallback onTake;
  final bool busy;
}
