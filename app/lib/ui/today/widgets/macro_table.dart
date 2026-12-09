/// Bảng đạm, béo, bột đường (và dòng chất xơ) trong thẻ Năng lượng.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';

class FiberLine {
  const FiberLine({required this.grams, required this.target, required this.onTap});

  final double grams;
  final double target;
  final VoidCallback onTap;

  bool get met => grams >= target;
}

class MacroTable extends StatelessWidget {
  final List<MacroShare> shares;
  final (Color, BarPattern) Function(String macro) swatch;

  /// Dòng chất xơ ở cuối (cùng cột tên, lượng, mức, trạng thái); null thì không có.
  final FiberLine? fiber;

  /// Hàng tiêu đề cột "Khuyến nghị"; tắt khi bảng thu gọn chỉ còn dòng chất xơ (đặc tả today-compact, phần 3).
  final bool showHeader;
  const MacroTable({super.key, required this.shares, required this.swatch, this.fiber, this.showHeader = true});

  /// Cỡ ô màu ([ShareSwatch]); ô rỗng của dòng chất xơ cùng cỡ để bốn tên thẳng lề (chủ dự án chọn 07/12/2026).
  static const _swatchSize = 12.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;

    String semantics(MacroShare s) => l10n.todayMacroSemantics(
      l10n.macroName(s.macro),
      l10n.todayPercent(s.percentEnergy!.round()),
      s.amdr.min.round(),
      s.amdr.max.round(),
      _statusText(l10n, s.status!),
    );
    Widget nameCell(MacroShare s) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ShareSwatch(color: swatch(s.macro).$1, pattern: swatch(s.macro).$2),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: Text(l10n.macroName(s.macro), style: t.bodyMedium)),
      ],
    );
    Widget pctCell(MacroShare s) => Text(
      l10n.todayPercent(s.percentEnergy!.round()),
      textAlign: TextAlign.right,
      style: tabularNumberStyle(t.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
    );
    final grey = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final ww = context.wwColors;
    final fiber = this.fiber;
    final fiberStatus = fiber == null ? '' : (fiber.met ? l10n.todayFiberMet : l10n.todayMacroBelow);
    String fiberSemantics(FiberLine f) => l10n.todayFiberSemantics(
      fmt(f.grams.roundToDouble()),
      fmt(f.target),
      f.met ? l10n.todayFiberMet : l10n.todayMacroBelow,
    );
    // Ô rỗng viền mảnh cùng cỡ ô màu (chủ dự án chọn 07/12/2026): đồng bộ với ba dòng trên mà vẫn cho thấy chất xơ không
    // nằm trong thanh "Năng lượng đến từ". Không ngắt giữa hai chữ: cột tên không co hẹp hơn "Chất xơ".
    // Chữ lớn: tên co lại được (xuống dòng) để không tràn ở 360 dp; bảng chữ thường giữ một dòng.
    Widget fiberName({bool shrink = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Container(
            key: const ValueKey('fiber-swatch'),
            width: _swatchSize,
            height: _swatchSize,
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border.all(color: cs.outline, width: 0.5),
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (shrink)
          Flexible(child: Text(l10n.todayFiberName, style: t.bodyMedium))
        else
          IntrinsicWidth(child: Text(l10n.todayFiberName, style: t.bodyMedium)),
      ],
    );
    Widget fiberValue(FiberLine f) => Text(
      // Gam nguyên (vd. "3 g", không "2,54 g"): số lẻ làm cột lượng rộng ra, chữ trạng thái xuống dòng ở 360 dp.
      l10n.todayFiberGrams(fmt(f.grams.roundToDouble())),
      textAlign: TextAlign.right,
      style: tabularNumberStyle(t.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
    );
    Widget fiberStatusLabel(FiberLine f) => _StatusLabel(
      icon: f.met ? Symbols.check_circle : Symbols.arrow_downward,
      color: f.met ? ww.inRange : ww.warning,
      text: fiberStatus,
      emphasize: !f.met,
    );

    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in shares)
            Semantics(
              label: semantics(s),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: nameCell(s)),
                          const SizedBox(width: AppSpacing.sm),
                          pctCell(s),
                        ],
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${l10n.todayMacroRangeLong(s.amdr.min.round(), s.amdr.max.round())} · ', style: grey),
                          _MacroStatus(status: s.status!),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (fiber != null)
            InkWell(
              onTap: fiber.onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                child: Semantics(
                  label: fiberSemantics(fiber),
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: fiberName(shrink: true)),
                              const SizedBox(width: AppSpacing.sm),
                              fiberValue(fiber),
                            ],
                          ),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('${l10n.todayFiberTargetLong(fmt(fiber.target))} · ', style: grey),
                              fiberStatusLabel(fiber),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // Khoảng cách cột 12 dp (cột lượng 4 dp): đủ chỗ cho tên "Chất xơ" mà mỗi dòng vẫn một hàng ở 360 dp.
    const gap = EdgeInsets.only(left: AppSpacing.md);
    const rowPad = EdgeInsets.symmetric(vertical: AppSpacing.xs);
    const pctPad = EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.xs, 0, AppSpacing.xs);
    // Trình đọc màn hình đọc mỗi dòng đạm, béo, carb một câu (nhãn của cả bảng); dòng chất xơ là nút riêng mở Chi tiết
    // chất. Chạm dòng chất xơ ở ô nào cũng được (`TableRowInkWell`), gợn phủ cả dòng.
    Widget quiet(Widget child) => ExcludeSemantics(child: child);
    Widget fiberCell(FiberLine f, Widget child) => quiet(TableRowInkWell(onTap: f.onTap, child: child));
    final table = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        // Thừa chỗ: cột tên giãn. Thiếu chỗ: cột khoảng co trước (tiêu đề cột xuống dòng, ở 360 dp là đủ),
        // sau đó cột trạng thái xuống dòng giữa các từ. Tên không bao giờ hẹp hơn chữ.
        0: IntrinsicColumnWidth(flex: 1),
        1: IntrinsicColumnWidth(),
        2: IntrinsicColumnWidth(flex: 0.001),
        3: IntrinsicColumnWidth(),
      },
      children: [
        if (showHeader)
          TableRow(
            children: [
              const SizedBox.shrink(),
              const SizedBox.shrink(),
              quiet(
                Padding(
                  padding: gap,
                  child: Text(l10n.todayMacroRangeHeader, style: grey),
                ),
              ),
              const SizedBox.shrink(),
            ],
          ),
        for (final s in shares)
          TableRow(
            children: [
              quiet(Padding(padding: rowPad, child: nameCell(s))),
              quiet(Padding(padding: pctPad, child: pctCell(s))),
              quiet(
                Padding(
                  padding: gap,
                  // Khoảng "45–65%" không bị ngắt ở gạch ngang khi cột co.
                  child: IntrinsicWidth(
                    child: Text(
                      l10n.todayMacroRangeShort(s.amdr.min.round(), s.amdr.max.round()),
                      style: tabularNumberStyle(grey),
                    ),
                  ),
                ),
              ),
              quiet(
                Padding(
                  padding: gap,
                  child: _MacroStatus(status: s.status!),
                ),
              ),
            ],
          ),
        if (fiber != null)
          TableRow(
            children: [
              TableRowInkWell(
                onTap: fiber.onTap,
                child: Semantics(
                  label: fiberSemantics(fiber),
                  child: ExcludeSemantics(
                    // Dòng cao đủ 48 dp để chạm.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                      child: Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, child: fiberName()),
                    ),
                  ),
                ),
              ),
              fiberCell(fiber, Padding(padding: pctPad, child: fiberValue(fiber))),
              fiberCell(
                fiber,
                Padding(
                  padding: gap,
                  child: IntrinsicWidth(
                    child: Text(l10n.todayFiberTargetShort(fmt(fiber.target)), style: tabularNumberStyle(grey)),
                  ),
                ),
              ),
              fiberCell(fiber, Padding(padding: gap, child: fiberStatusLabel(fiber))),
            ],
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (shares.isEmpty)
          table
        else
          Semantics(container: true, label: shares.map(semantics).join('\n'), child: table),
        // Chất xơ theo gam và là mức ước tính (AI), khác ba dòng trên (tỷ lệ năng lượng, khoảng khuyến nghị).
        if (fiber != null) Text(l10n.todayFiberNote, style: grey),
      ],
    );
  }
}

String _statusText(AppLocalizations l10n, RangeStatus status) => switch (status) {
  RangeStatus.within => l10n.todayMacroWithin,
  RangeStatus.below => l10n.todayMacroBelow,
  RangeStatus.above => l10n.todayMacroAbove,
};

/// Trạng thái so với khoảng khuyến nghị: ✓ xanh trong khoảng; ↑/↓ hổ phách ngoài khoảng (không dùng đỏ).
class _MacroStatus extends StatelessWidget {
  final RangeStatus status;
  const _MacroStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final (icon, color) = switch (status) {
      RangeStatus.within => (Symbols.check_circle, ww.inRange),
      RangeStatus.above => (Symbols.arrow_upward, ww.warning),
      RangeStatus.below => (Symbols.arrow_downward, ww.warning),
    };
    return _StatusLabel(
      icon: icon,
      color: color,
      text: _statusText(AppLocalizations.of(context), status),
      emphasize: status != RangeStatus.within,
    );
  }
}

/// Biểu tượng nhỏ và chữ trạng thái của một dòng trong bảng đạm, béo, carb; [emphasize] (ngoài khoảng) chữ đậm màu hơn.
class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.icon, required this.color, required this.text, required this.emphasize});

  final IconData icon;
  final Color color;
  final String text;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        // Màn hẹp (360 dp): chữ xuống dòng thay vì tràn.
        Flexible(
          child: Text(text, style: t.bodySmall?.copyWith(color: emphasize ? cs.onSurface : cs.onSurfaceVariant)),
        ),
      ],
    );
  }
}

/// Thẻ cảnh báo đường bổ sung (đặc tả nutrient-groups): chỉ dựng khi có bữa quá giới hạn mỗi bữa.
