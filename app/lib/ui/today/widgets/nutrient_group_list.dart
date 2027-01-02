/// Danh sách vi chất theo nhóm ở Hôm nay (đặc tả nutrient-groups): các nhóm hay dùng gập mở, chất của sản phẩm trong
/// kho, dòng gập "Không có mức khuyến nghị ({n})" (đặc tả nutrient-groups-from-products), rồi các chất còn lại. Không lọc
/// thì chỉ bảy nhóm mặc định hiện thẳng, mọi dòng sau gom vào dòng gập "Các chất khác ({n})". Cả danh sách nằm trong một
/// thẻ, mỗi chất hay nhóm là một khối, các khối phân cách bằng nền xen kẽ (chủ dự án yêu cầu 02/01/2027).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart' show unitLabel;
import '../view_models/today_view_model.dart';

/// Một khối của danh sách: dòng chất hay dòng nhóm và phần gập mở của nó, cùng một nền.
class _NutrientBlock extends StatelessWidget {
  const _NutrientBlock({super.key, required this.row, this.expansion});

  final Widget row;
  final Widget? expansion;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [row, ?expansion]);
}

/// Khung một dòng của danh sách: đệm ngang như mọi dòng trong thẻ, đệm dọc 8 để nền của khối ôm chữ và thanh (dòng con
/// trong nhóm: 4); mũi tên ở đuôi: › mở Chi tiết chất, lên xuống khi dòng gập mở được (ui-dong-bo, "Nhận ra chỗ bấm
/// được").
class _NutrientRowFrame extends StatelessWidget {
  const _NutrientRowFrame({required this.onTap, required this.child, this.inset = false, this.expanded});

  final VoidCallback onTap;
  final Widget child;
  final bool inset;

  /// null: chạm mở Chi tiết chất; true, false: dòng gập mở đang mở hay đóng.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final open = expanded == true;
    final ds = context.dsColors;
    final vertical = inset ? AppSpacing.xs : AppSpacing.sm;
    final chevron = expanded == null
        ? const Chevron()
        : Chevron.expand(expanded: open, color: open ? ds.brand.text : null);
    final ink = InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          inset ? ListSubRow.nestedIndent : GroupCard.textRowTextInset,
          vertical,
          AppSpacing.md,
          vertical,
        ),
        child: Row(
          children: [
            Expanded(child: child),
            const SizedBox(width: AppSpacing.sm),
            chevron,
          ],
        ),
      ),
    );
    return open ? Ink(color: ds.selected, child: ink) : ink;
  }
}

/// Một dòng chất: tên, lượng so mức khuyến nghị (phần đã đạt đậm), thanh hai đoạn (thực phẩm, bổ sung); vượt giới hạn thì
/// lượng đỏ và nhãn "Vượt".
class NutrientRow extends StatelessWidget {
  const NutrientRow({
    super.key,
    required this.status,
    required this.def,
    required this.overLimit,
    required this.onTap,
    this.noFoodData = false,
    this.inset = false,
    this.expanded,
    this.formLines = const [],
  });

  final NutrientStatus status;
  final NutrientDef def;
  final bool overLimit;
  final VoidCallback onTap;

  /// Thư viện món hầu như không có số liệu chất này và tổng bằng 0: "Chưa có số liệu từ món ăn", thanh trống.
  final bool noFoodData;

  /// Dòng con trong một nhóm: thụt vào một bậc, tên cỡ dòng con.
  final bool inset;

  /// Dòng gập mở được (nhóm có từ hai nguồn): `true` đang mở, `false` đang đóng. null: chạm mở Chi tiết chất.
  final bool? expanded;

  /// Dòng dạng thụt vào dưới thanh (đặc tả dang-chat-hap-thu, dang-chat-moi-nhom), cùng vùng chạm với dòng chất.
  final List<FormLine> formLines;

  @override
  Widget build(BuildContext context) {
    final target = status.target;
    final pct = status.percentOfTarget ?? 0;
    // Đơn vị hiển thị (vitamin D mcg hoặc IU; đặc tả ui-batch-3, mục C).
    final nu = NutrientUnits.of(context);
    final u = nu.unit(def);
    final l10n = AppLocalizations.of(context);
    final name = target?.isEstimate == true ? l10n.todayNutrientEstimate(def.nameVi) : def.nameVi;
    final amount = noFoodData ? '' : nu.text(def.id, status.totalAmount);
    final valueText = noFoodData
        ? l10n.todayNutrientNoFoodData
        : target != null
        ? l10n.todayNutrientValueTarget(amount, nu.text(def.id, target.value), u, pct.round())
        : l10n.todayNutrientValue(amount, u);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final open = expanded;
    final isOpen = open == true;
    final subColor = isOpen && dark ? ds.textPrimary : ds.textSecondary;
    // Một nhãn trợ năng cho cả dòng (như dòng nhóm): trước đây chữ trên dòng và nhãn của thanh tiến độ cùng được đọc,
    // nên tên và số đọc hai lần (thử trên S24 11/12/2026).
    final spokenValue = overLimit ? '$valueText, ${l10n.todayNutrientOverTag}' : valueText;
    final rowLabel = open == null
        ? l10n.todayNutrientSemantics(name, spokenValue)
        : l10n.todayGroupSemantics(name, spokenValue, open ? l10n.todayGroupOpen : l10n.todayGroupClosed);
    final semanticsLabel = formLines.isEmpty
        ? rowLabel
        : '$rowLabel. ${l10n.todayFormLinesSemantics(_FormLines.spoken(l10n, nu, def, formLines))}';

    return _NutrientRowFrame(
      onTap: onTap,
      inset: inset,
      expanded: open,
      child: Semantics(
        label: semanticsLabel,
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ResponsiveStatRow(
              leading: Wrap(
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    name,
                    style: (inset ? ListSubRow.titleStyle(context) : ListRow.titleStyle(context)).copyWith(
                      color: isOpen ? ds.brand.text : null,
                    ),
                  ),
                  if (overLimit) StatusTag(l10n.todayNutrientOverTag, tone: NoticeTone.error),
                ],
              ),
              trailing: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: amount,
                      style: (inset ? t.labelMedium : t.titleSmall)?.copyWith(
                        color: overLimit ? ds.danger.text : ds.textPrimary,
                      ),
                    ),
                    // Chuỗi bắt đầu bằng lượng đã đạt; phần sau (mức, đơn vị, phần trăm) là chữ phụ.
                    TextSpan(text: valueText.substring(amount.length)),
                  ],
                ),
                style: tabularNumberStyle(t.bodyMedium?.copyWith(color: subColor)),
              ),
            ),
            TwoSegmentProgressBar(
              foodAmount: status.foodAmount + status.fortifiedAmount,
              supplementAmount: status.supplementAmount,
              targetAmount: target?.value ?? (status.ul ?? status.totalAmount),
              overLimit: overLimit,
              outlined: true,
            ),
            if (formLines.isNotEmpty) _FormLines(def: def, lines: formLines),
          ],
        ),
      ),
    );
  }
}

/// Các nhóm của [view] rồi các chất còn lại. Trạng thái mở của nhóm và phần chất còn lại do màn giữ (chỉ nhớ khi còn
/// ở màn); khi lọc, các chất còn lại khớp lọc hiện luôn, không có dòng gập.
class NutrientGroupList extends StatelessWidget {
  const NutrientGroupList({
    super.key,
    required this.view,
    required this.pack,
    required this.filter,
    required this.openGroups,
    required this.othersOpen,
    required this.onToggleGroup,
    required this.onOthersExpansionChanged,
    required this.onOpenNutrient,
  });

  final NutrientGroupsView view;
  final ReferencePack pack;
  final NutrientListFilter filter;
  final Set<String> openGroups;

  /// Dòng "Các chất khác" đang mở (mở sẵn khi dựng lại, vd. sau khi đổi lọc rồi về Tất cả).
  final bool othersOpen;
  final ValueChanged<String> onToggleGroup;
  final ValueChanged<bool> onOthersExpansionChanged;
  final ValueChanged<String> onOpenNutrient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget row(NutrientEntry e, {bool inset = false, List<FormLine> formLines = const []}) => NutrientRow(
      status: e.status,
      def: pack.nutrients[e.nutrientId]!,
      overLimit: e.overLimit,
      noFoodData: e.noFoodData,
      inset: inset,
      formLines: formLines,
      onTap: () => onOpenNutrient(e.nutrientId),
    );

    // Không lọc: chỉ bảy nhóm mặc định hiện thẳng; chất của kho, "Không có mức khuyến nghị" và chất còn lại gom vào
    // "Các chất khác" cho màn đỡ dài (chủ dự án yêu cầu 11/12/2026). Đang lọc thì hiện thẳng mọi dòng khớp.
    final fold = filter == NutrientListFilter.all;
    final pinned = <Widget>[];
    final rest = <Widget>[];
    var restCount = 0;
    for (final g in view.groups) {
      final isPinned = !fold || _pinnedGroupIds.contains(g.def.id);
      final rows = isPinned ? pinned : rest;
      if (!isPinned) restCount++;
      switch (g) {
        case SingleNutrientGroupView(:final entry, :final formLines):
          final id = entry.nutrientId;
          final def = pack.nutrients[id]!;
          final open = g.expandable && openGroups.contains(g.def.id);
          rows.add(
            _NutrientBlock(
              key: ValueKey('block-${g.def.id}'),
              row: NutrientRow(
                status: entry.status,
                def: def,
                overLimit: entry.overLimit,
                noFoodData: entry.noFoodData,
                expanded: g.expandable ? open : null,
                formLines: formLines,
                onTap: g.expandable ? () => onToggleGroup(g.def.id) : () => onOpenNutrient(id),
              ),
              expansion: !g.expandable
                  ? null
                  : AnimatedExpand(
                      key: ValueKey('expand-${g.def.id}'),
                      expanded: open,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final s in g.sources) _SourceRow(source: s, def: def),
                          _ViewDetailRow(onTap: () => onOpenNutrient(id)),
                        ],
                      ),
                    ),
            ),
          );
        case MultiNutrientGroupView(:final shown, :final epaDhaMg, :final formLines):
          final open = openGroups.contains(g.def.id);
          rows.add(
            _NutrientBlock(
              key: ValueKey('block-${g.def.id}'),
              row: _MultiGroupRow(group: g, open: open, onTap: () => onToggleGroup(g.def.id)),
              expansion: AnimatedExpand(
                key: ValueKey('expand-${g.def.id}'),
                expanded: open,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final m in shown) row(m, inset: true, formLines: formLines[m.nutrientId] ?? const []),
                    if (epaDhaMg != null)
                      // Chỉ lượng, không thanh, không cờ (chuẩn Mỹ chưa có mức tham chiếu).
                      ListSubRow(
                        indent: ListSubRow.nestedIndent,
                        title: l10n.todayEpaDhaName,
                        subtitle: l10n.todayEpaDhaValue(fmtGrouped(epaDhaMg)),
                      ),
                  ],
                ),
              ),
            ),
          );
      }
    }

    final rows = fold ? rest : pinned;
    final noTarget = view.noTarget;
    if (noTarget.isNotEmpty) {
      restCount += noTarget.length;
      final open = openGroups.contains(noTargetGroupId);
      final items = [for (final l in noTarget) _NoTargetItem.of(context, l, pack)];
      rows.add(
        _NutrientBlock(
          key: const ValueKey('block-$noTargetGroupId'),
          row: _NoTargetGroupRow(
            items: items,
            overLimit: view.noTargetOverLimit,
            open: open,
            onTap: () => onToggleGroup(noTargetGroupId),
          ),
          expansion: AnimatedExpand(
            key: const ValueKey('expand-$noTargetGroupId'),
            expanded: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final i in items) _NoTargetRow(item: i)],
            ),
          ),
        ),
      );
    }

    restCount += view.others.length;
    rows.addAll([
      for (final e in view.others)
        _NutrientBlock(
          key: ValueKey('block-${e.nutrientId}'),
          row: row(e, formLines: view.otherFormLines[e.nutrientId] ?? const []),
        ),
    ]);
    if (rest.isNotEmpty) {
      // Gập, mở như "Thành phần mỗi khẩu phần" ở Chi tiết sản phẩm: chạm cả dòng (chủ dự án yêu cầu 07/12/2026).
      pinned.add(
        ExpandRow(
          title: l10n.todayOthersTitle(restCount),
          initiallyExpanded: othersOpen,
          onExpansionChanged: onOthersExpansionChanged,
          children: [StripedRows(children: rest)],
        ),
      );
    }
    return Gutter(
      child: GroupCard(children: [StripedRows(children: pinned)]),
    );
  }
}

/// Nhóm hiện thẳng khi không lọc: bảy nhóm mặc định.
final _pinnedGroupIds = {for (final g in defaultNutrientGroups) g.id};

/// Dòng của nhóm nhiều chất: tên nhóm, tóm tắt "Đủ a/n · Thiếu b · Vượt c" (kèm EPA + DHA với Omega-3), dải ô theo
/// từng chất, mũi tên mở, đóng.
class _MultiGroupRow extends StatelessWidget {
  const _MultiGroupRow({required this.group, required this.open, required this.onTap});

  final MultiNutrientGroupView group;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subColor = open && dark ? ds.textPrimary : ds.textSecondary;
    final g = group;
    final summary = g.nothingYet && !g.overLimit
        ? l10n.todayGroupNothingYet
        : [
            if (g.total > 0) l10n.todayGroupAdequate(g.adequate, g.total),
            if (g.under > 0) l10n.todayGroupUnder(g.under),
            if (g.over > 0) l10n.todayGroupOver(g.over),
            if (g.epaDhaMg case final mg? when mg > 0) l10n.todayGroupEpaDha(fmtGrouped(mg)),
          ].join(' · ');
    return _NutrientRowFrame(
      onTap: onTap,
      expanded: open,
      child: Semantics(
        label: l10n.todayGroupSemantics(g.def.titleVi, summary, open ? l10n.todayGroupOpen : l10n.todayGroupClosed),
        excludeSemantics: true,
        // Tóm tắt dưới tên nhóm (không chung hàng): tóm tắt dài (Omega-3 kèm EPA + DHA) xuống dòng được, không tràn.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(g.def.titleVi, style: ListRow.titleStyle(context).copyWith(color: open ? ds.brand.text : null)),
            Text(
              summary,
              style: tabularNumberStyle(
                g.overLimit ? t.labelMedium?.copyWith(color: ds.danger.text) : t.bodyMedium?.copyWith(color: subColor),
              ),
            ),
            if (g.total > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: _StatusStrip(members: g.members),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dải ô, mỗi chất một ô theo thứ tự của nhóm: đủ (xanh), vượt (đỏ), còn lại ô rỗng có viền. Ô rỗng không dùng màu rãnh
/// vì chìm trên nền dòng đang mở (chủ dự án báo 02/01/2027).
class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.members});

  final List<NutrientEntry> members;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return Row(
      spacing: AppSpacing.xs,
      children: [
        for (final m in members)
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: m.overLimit
                    ? ds.danger.color
                    : m.adequate
                    ? ds.positive.color
                    : ds.card,
                border: m.overLimit || m.adequate ? null : Border.all(color: ds.trackOutline),
                borderRadius: AppRadius.pillRadius,
              ),
            ),
          ),
      ],
    );
  }
}

/// Dòng dạng dưới dòng chất (đặc tả dang-chat-hap-thu): thụt so với tên chất, chữ phụ, tên được làm nổi bật qua
/// [FormNameText], lượng ở cuối (từ 130% chữ thì xuống dòng dưới tên). Tối đa [maxShown] dòng, còn lại "+n dạng khác";
/// không chạm riêng (thuộc vùng chạm của dòng chất).
class _FormLines extends StatelessWidget {
  const _FormLines({required this.def, required this.lines});

  final NutrientDef def;
  final List<FormLine> lines;

  static const maxShown = 3;

  static List<FormNameSpan> _spans(FormLine l) => [
    for (final n in l.names) FormNameSpan(n.text, highlight: n.highlighted),
  ];

  /// Chữ trợ năng của các dòng dạng: tên, "dạng hoạt động" hay "dạng được làm nổi bật", lượng; nối bằng dấu chấm phẩy.
  static String spoken(AppLocalizations l10n, NutrientUnits nu, NutrientDef def, List<FormLine> lines) => [
    for (final l in lines.take(maxShown))
      [
        for (final n in l.names)
          n.active
              ? '${n.text}, ${l10n.formActive}'
              : n.highlighted
              ? '${n.text}, ${l10n.formHighlighted}'
              : n.text,
        '${nu.text(def.id, l.amount)} ${nu.unit(def)}',
      ].join(', '),
    if (lines.length > maxShown) l10n.todayFormMore(lines.length - maxShown),
  ].join('; ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nu = NutrientUnits.of(context);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final style = tabularNumberStyle(context.secondaryText);
    final indent = large ? AppSpacing.sm : AppSpacing.lg;
    Widget line(Widget child) => Padding(
      padding: EdgeInsetsDirectional.only(start: indent, top: AppSpacing.xs),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in lines.take(maxShown))
          line(
            large
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FormNameText(names: _spans(l), style: style),
                      Text('${nu.text(def.id, l.amount)} ${nu.unit(def)}', style: style),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: FormNameText(names: _spans(l), style: style),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text('${nu.text(def.id, l.amount)} ${nu.unit(def)}', style: style),
                    ],
                  ),
          ),
        if (lines.length > maxShown) line(Text(l10n.todayFormMore(lines.length - maxShown), style: style)),
      ],
    );
  }
}

/// Một nguồn của nhóm một chất: "Từ thực phẩm" hoặc tên sản phẩm, dạng ở dòng phụ, lượng bên phải.
class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source, required this.def});

  final NutrientSource source;
  final NutrientDef def;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nu = NutrientUnits.of(context);
    final (title, detail) = switch (source) {
      FoodNutrientSource() => (l10n.todayGroupFromFood, null),
      SupplementNutrientSource(:final name, :final formNames, :final formUncertain) => (
        name ?? l10n.nutrientDoseDefaultName,
        formNames.isNotEmpty ? formNames.join(', ') : (formUncertain ? l10n.todayGroupFormUnknown : null),
      ),
    };
    return ListSubRow(
      indent: ListSubRow.nestedIndent,
      title: title,
      subtitle: detail,
      value: l10n.todayNutrientValue(nu.text(def.id, source.amount), nu.unit(def)),
    );
  }
}

/// "Xem chi tiết" ở cuối nhóm một chất đang mở: dòng nhóm dành cho mở, đóng nên Chi tiết chất mở từ đây.
class _ViewDetailRow extends StatelessWidget {
  const _ViewDetailRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RowActions(
    padding: const EdgeInsetsDirectional.fromSTEB(ListSubRow.nestedIndent, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
    children: [OutlinedButton(onPressed: onTap, child: Text(AppLocalizations.of(context).todayUlSeeDetail))],
  );
}

/// Chữ của một dòng trong "Không có mức khuyến nghị": tên, lượng, giới hạn (bo, niken, vanadi), vượt giới hạn.
class _NoTargetItem {
  const _NoTargetItem({required this.name, required this.value, this.limit, this.overLimit = false});

  factory _NoTargetItem.of(BuildContext context, NoTargetLine line, ReferencePack pack) {
    final l10n = AppLocalizations.of(context);
    switch (line) {
      case FreeNameLine(:final name, :final amount, :final unit):
        return _NoTargetItem(name: name, value: l10n.todayNutrientValue(fmtGrouped(amount), unitLabel(unit)));
      case LimitOnlyLine(:final entry):
        final def = pack.nutrients[entry.nutrientId]!;
        final nu = NutrientUnits.of(context);
        final unit = nu.unit(def);
        final ul = entry.status.ul;
        return _NoTargetItem(
          name: def.nameVi,
          value: l10n.todayNutrientValue(nu.text(def.id, entry.status.totalAmount), unit),
          limit: ul == null ? null : l10n.todayNoTargetLimit(nu.text(def.id, ul), unit),
          overLimit: entry.overLimit,
        );
    }
  }

  final String name;
  final String value;
  final String? limit;
  final bool overLimit;
}

/// Dòng gập "Không có mức khuyến nghị ({n})": tên và lượng từng chất ở dòng phụ (tối đa hai dòng chữ), nhãn "Vượt" khi
/// có chất vượt giới hạn; không thanh, không phần trăm (chuẩn Mỹ không có mức khuyến nghị cho các chất này).
class _NoTargetGroupRow extends StatelessWidget {
  const _NoTargetGroupRow({required this.items, required this.overLimit, required this.open, required this.onTap});

  final List<_NoTargetItem> items;
  final bool overLimit;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subColor = open && dark ? ds.textPrimary : ds.textSecondary;
    final title = l10n.todayNoTargetTitle(items.length);
    final summary = [for (final i in items) l10n.todayNoTargetItem(i.name, i.value)].join(' · ');
    return _NutrientRowFrame(
      onTap: onTap,
      expanded: open,
      child: Semantics(
        label: l10n.todayGroupSemantics(
          overLimit ? '$title, ${l10n.todayNutrientOverTag}' : title,
          summary,
          open ? l10n.todayGroupOpen : l10n.todayGroupClosed,
        ),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: ListRow.titleStyle(context).copyWith(color: open ? ds.brand.text : null)),
                if (overLimit) StatusTag(l10n.todayNutrientOverTag, tone: NoticeTone.error),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tabularNumberStyle(t.bodyMedium?.copyWith(color: subColor)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Một chất khi mở "Không có mức khuyến nghị": tên, giới hạn ở dòng phụ, lượng bên phải (đỏ kèm nhãn "Vượt" khi vượt
/// giới hạn). Bố cục như [ListSubRow]; chạm không mở gì.
class _NoTargetRow extends StatelessWidget {
  const _NoTargetRow({required this.item});

  final _NoTargetItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ds = context.dsColors;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final strong = tabularNumberStyle(ListSubRow.titleStyle(context));
    final value = Text(item.value, style: item.overLimit ? strong.copyWith(color: ds.danger.text) : strong);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        ListSubRow.nestedIndent,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(item.name, style: strong),
                    if (item.overLimit) StatusTag(l10n.todayNutrientOverTag, tone: NoticeTone.error),
                  ],
                ),
                if (item.limit case final limit?) Text(limit, style: tabularNumberStyle(context.secondaryText)),
                if (large) value,
              ],
            ),
          ),
          if (!large) ...[const SizedBox(width: AppSpacing.sm), value],
        ],
      ),
    );
  }
}
