/// Danh sách vi chất theo nhóm ở Hôm nay (đặc tả nutrient-groups): các nhóm hay dùng gập mở, rồi các chất còn lại
/// trong dòng gập mở "Các chất khác ({n})". Cả danh sách nằm trong một thẻ, không vạch chia: thanh của mỗi dòng đã ngăn
/// các dòng (thiết kế dai-tu-giao-dien).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../view_models/today_view_model.dart';

/// Khung một dòng của danh sách: đệm ngang như mọi dòng trong thẻ, đệm dọc 4 (thanh tự chừa thêm 3 mỗi phía cho vạch
/// mốc, nên hai dòng cách nhau khoảng 12); mũi tên ở đuôi: › mở Chi tiết chất, lên xuống khi dòng gập mở được (ui-dong-bo,
/// "Nhận ra chỗ bấm được").
class _NutrientRowFrame extends StatelessWidget {
  const _NutrientRowFrame({required this.onTap, required this.child, this.inset = false, this.expanded});

  final VoidCallback onTap;
  final Widget child;
  final bool inset;

  /// null: chạm mở Chi tiết chất; true, false: dòng gập mở đang mở hay đóng.
  final bool? expanded;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        inset ? ListSubRow.nestedIndent : GroupCard.textRowTextInset,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(child: child),
          const SizedBox(width: AppSpacing.sm),
          Icon(switch (expanded) {
            null => Symbols.chevron_right,
            true => Symbols.expand_less,
            false => Symbols.expand_more,
          }, color: context.dsColors.textSecondary),
        ],
      ),
    ),
  );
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
    final open = expanded;

    return _NutrientRowFrame(
      onTap: onTap,
      inset: inset,
      expanded: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResponsiveStatRow(
            leading: Wrap(
              spacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(name, style: inset ? ListSubRow.titleStyle(context) : ListRow.titleStyle(context)),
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
              style: tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textSecondary)),
            ),
          ),
          TwoSegmentProgressBar(
            foodAmount: status.foodAmount + status.fortifiedAmount,
            supplementAmount: status.supplementAmount,
            targetAmount: target?.value ?? (status.ul ?? status.totalAmount),
            overLimit: overLimit,
            semanticsLabel: open == null
                ? l10n.todayNutrientSemantics(name, valueText)
                : l10n.todayGroupSemantics(name, valueText, open ? l10n.todayGroupOpen : l10n.todayGroupClosed),
          ),
        ],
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
    Widget row(NutrientEntry e, {bool inset = false}) => NutrientRow(
      status: e.status,
      def: pack.nutrients[e.nutrientId]!,
      overLimit: e.overLimit,
      noFoodData: e.noFoodData,
      inset: inset,
      onTap: () => onOpenNutrient(e.nutrientId),
    );

    final rows = <Widget>[];
    for (final g in view.groups) {
      switch (g) {
        case SingleNutrientGroupView(:final entry):
          final id = entry.nutrientId;
          final def = pack.nutrients[id]!;
          final open = g.expandable && openGroups.contains(g.def.id);
          rows.add(
            NutrientRow(
              status: entry.status,
              def: def,
              overLimit: entry.overLimit,
              noFoodData: entry.noFoodData,
              expanded: g.expandable ? open : null,
              onTap: g.expandable ? () => onToggleGroup(g.def.id) : () => onOpenNutrient(id),
            ),
          );
          if (open) {
            for (final s in g.sources) {
              rows.add(_SourceRow(source: s, def: def));
            }
            rows.add(_ViewDetailRow(onTap: () => onOpenNutrient(id)));
          }
        case MultiNutrientGroupView(:final shown, :final epaDhaMg):
          final open = openGroups.contains(g.def.id);
          rows.add(_MultiGroupRow(group: g, open: open, onTap: () => onToggleGroup(g.def.id)));
          if (open) {
            for (final m in shown) {
              rows.add(row(m, inset: true));
            }
            if (epaDhaMg != null) {
              // Chỉ lượng, không thanh, không cờ (chuẩn Mỹ chưa có mức tham chiếu).
              rows.add(
                ListSubRow(
                  indent: ListSubRow.nestedIndent,
                  title: l10n.todayEpaDhaName,
                  subtitle: l10n.todayEpaDhaValue(fmtGrouped(epaDhaMg)),
                ),
              );
            }
          }
      }
    }

    final others = view.others;
    if (others.isNotEmpty) {
      if (filter == NutrientListFilter.all) {
        // Gập, mở như "Thành phần mỗi khẩu phần" ở Chi tiết sản phẩm: chạm cả dòng (chủ dự án yêu cầu 07/12/2026).
        rows.add(
          ExpandRow(
            title: l10n.todayOthersTitle(others.length),
            initiallyExpanded: othersOpen,
            onExpansionChanged: onOthersExpansionChanged,
            children: [for (final e in others) row(e)],
          ),
        );
      } else {
        rows.addAll([for (final e in others) row(e)]);
      }
    }
    return Gutter(
      child: GroupCard(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
          ),
        ],
      ),
    );
  }
}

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
    final g = group;
    final summary = [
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
            Text(g.def.titleVi, style: ListRow.titleStyle(context)),
            Text(
              summary,
              style: tabularNumberStyle(
                g.overLimit
                    ? t.labelMedium?.copyWith(color: ds.danger.text)
                    : t.bodyMedium?.copyWith(color: ds.textSecondary),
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

/// Dải ô, mỗi chất một ô theo thứ tự của nhóm: đủ (xanh), vượt (đỏ), còn lại (rãnh).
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
                    : ds.track,
                borderRadius: AppRadius.pillRadius,
              ),
            ),
          ),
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
