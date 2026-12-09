/// Danh sách vi chất theo nhóm ở Hôm nay (đặc tả nutrient-groups): các nhóm hay dùng gập mở, rồi các chất còn lại
/// trong dòng gập mở "Các chất khác ({n})".
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../view_models/today_view_model.dart';

/// Một dòng chất: tên, lượng so mức khuyến nghị, thanh hai đoạn (thực phẩm, bổ sung), lượng đỏ khi vượt giới hạn.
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

  /// Dòng con trong một nhóm: thụt vào một bậc.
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
    final valueText = noFoodData
        ? l10n.todayNutrientNoFoodData
        : target != null
        ? l10n.todayNutrientValueTarget(
            nu.text(def.id, status.totalAmount),
            nu.text(def.id, target.value),
            u,
            pct.round(),
          )
        : l10n.todayNutrientValue(nu.text(def.id, status.totalAmount), u);
    final foodAndFort = status.foodAmount + status.fortifiedAmount;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final open = expanded;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ResponsiveStatRow(
          leading: Text(name, style: t.bodyLarge),
          trailing: Text(
            valueText,
            style: tabularNumberStyle(
              t.bodyMedium?.copyWith(
                color: overLimit ? ww.scheme.error : cs.onSurfaceVariant,
                fontWeight: overLimit ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TwoSegmentProgressBar(
          foodAmount: foodAndFort,
          supplementAmount: status.supplementAmount,
          targetAmount: target?.value ?? (status.ul ?? status.totalAmount),
          overLimit: overLimit,
          semanticsLabel: open == null
              ? l10n.todayNutrientSemantics(name, valueText)
              : l10n.todayGroupSemantics(name, valueText, open ? l10n.todayGroupOpen : l10n.todayGroupClosed),
        ),
      ],
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        // Mũi tên ở đuôi: dòng mở Chi tiết chất (ui-dong-bo, "Nhận ra chỗ bấm được"); dòng gập mở dùng mũi tên lên,
        // xuống. Lề phải 16 bằng lề trái và bằng mọi `ListTile` của app (chủ dự án góp ý 06/12/2026).
        // Đệm dọc 8 (rà mật độ 09/12/2026, D4): hai dòng cách nhau 16; dòng vẫn cao hơn 48 dp.
        padding: EdgeInsetsDirectional.fromSTEB(
          inset ? AppSpacing.xxl : AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(child: content),
            const SizedBox(width: AppSpacing.sm),
            Icon(switch (open) {
              null => Symbols.chevron_right,
              true => Symbols.expand_less,
              false => Symbols.expand_more,
            }, color: cs.onSurfaceVariant),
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
    Widget row(NutrientEntry e, {bool inset = false}) => NutrientRow(
      status: e.status,
      def: pack.nutrients[e.nutrientId]!,
      overLimit: e.overLimit,
      noFoodData: e.noFoodData,
      inset: inset,
      onTap: () => onOpenNutrient(e.nutrientId),
    );

    final children = <Widget>[];
    for (final g in view.groups) {
      switch (g) {
        case SingleNutrientGroupView(:final entry):
          final id = entry.nutrientId;
          final def = pack.nutrients[id]!;
          final open = g.expandable && openGroups.contains(g.def.id);
          children.add(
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
              children.add(_SourceRow(source: s, def: def));
            }
            children.add(_ViewDetailRow(onTap: () => onOpenNutrient(id)));
          }
        case MultiNutrientGroupView(:final shown, :final epaDhaMg):
          final open = openGroups.contains(g.def.id);
          children.add(_MultiGroupRow(group: g, open: open, onTap: () => onToggleGroup(g.def.id)));
          if (open) {
            for (final m in shown) {
              children.add(row(m, inset: true));
            }
            if (epaDhaMg != null) children.add(_EpaDhaRow(mg: epaDhaMg));
          }
      }
    }

    final others = view.others;
    if (others.isNotEmpty) {
      if (filter == NutrientListFilter.all) {
        // Gập, mở như "Thành phần mỗi khẩu phần" ở Chi tiết sản phẩm: chạm cả dòng, không viền (chủ dự án yêu cầu
        // 07/12/2026).
        children.add(
          ExpansionTile(
            title: Text(l10n.todayOthersTitle(others.length)),
            initiallyExpanded: othersOpen,
            onExpansionChanged: onOthersExpansionChanged,
            shape: const Border(),
            collapsedShape: const Border(),
            children: [for (final e in others) row(e)],
          ),
        );
      } else {
        children.addAll([for (final e in others) row(e)]);
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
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
    final cs = Theme.of(context).colorScheme;
    final g = group;
    final summary = [
      if (g.total > 0) l10n.todayGroupAdequate(g.adequate, g.total),
      if (g.under > 0) l10n.todayGroupUnder(g.under),
      if (g.over > 0) l10n.todayGroupOver(g.over),
      if (g.epaDhaMg case final mg? when mg > 0) l10n.todayGroupEpaDha(fmtGrouped(mg)),
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        // Đệm dọc 8 như dòng chất (rà mật độ 09/12/2026, D4), để nhịp danh sách đều.
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: l10n.todayGroupSemantics(
                  g.def.titleVi,
                  summary,
                  open ? l10n.todayGroupOpen : l10n.todayGroupClosed,
                ),
                excludeSemantics: true,
                // Tóm tắt dưới tên nhóm (không chung hàng): tóm tắt dài (Omega-3 kèm EPA + DHA) xuống dòng được, không tràn.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.def.titleVi, style: t.bodyLarge),
                    Text(
                      summary,
                      style: tabularNumberStyle(
                        t.bodyMedium?.copyWith(
                          color: g.overLimit ? cs.error : cs.onSurfaceVariant,
                          fontWeight: g.overLimit ? FontWeight.w500 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (g.total > 0) ...[const SizedBox(height: AppSpacing.sm), _StatusStrip(members: g.members)],
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(open ? Symbols.expand_less : Symbols.expand_more, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Dải ô, mỗi chất một ô theo thứ tự của nhóm: đủ (xanh), vượt (đỏ), còn lại (nền thanh).
class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.members});

  final List<NutrientEntry> members;

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final cs = Theme.of(context).colorScheme;
    return Row(
      spacing: AppSpacing.xs,
      children: [
        for (final m in members)
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: m.overLimit
                    ? cs.error
                    : m.adequate
                    ? ww.inRange
                    : cs.surfaceContainerHighest,
                borderRadius: AppRadius.pillRadius,
                border: Border.all(color: cs.outlineVariant, width: 0.5),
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
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final nu = NutrientUnits.of(context);
    final (title, detail) = switch (source) {
      FoodNutrientSource() => (l10n.todayGroupFromFood, null),
      SupplementNutrientSource(:final name, :final formNames, :final formUncertain) => (
        name ?? l10n.nutrientDoseDefaultName,
        formNames.isNotEmpty ? formNames.join(', ') : (formUncertain ? l10n.todayGroupFormUnknown : null),
      ),
    };
    final amount = l10n.todayNutrientValue(nu.text(def.id, source.amount), nu.unit(def));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.xxl, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (detail != null)
                    Text(
                      detail,
                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(amount, style: tabularNumberStyle(t.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
          ],
        ),
      ),
    );
  }
}

/// "Xem chi tiết" ở cuối nhóm một chất đang mở: dòng nhóm dành cho mở, đóng nên Chi tiết chất mở từ đây.
class _ViewDetailRow extends StatelessWidget {
  const _ViewDetailRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: AppSpacing.xl),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Symbols.chevron_right),
        iconAlignment: IconAlignment.end,
        label: Text(AppLocalizations.of(context).todayUlSeeDetail),
      ),
    ),
  );
}

/// Dòng EPA + DHA của nhóm Omega-3: chỉ lượng, không thanh, không cờ (chuẩn Mỹ chưa có mức tham chiếu).
class _EpaDhaRow extends StatelessWidget {
  const _EpaDhaRow({required this.mg});

  final double mg;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.xxl, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.todayEpaDhaName, style: t.bodyLarge),
            Text(
              l10n.todayEpaDhaValue(fmtGrouped(mg)),
              style: tabularNumberStyle(t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ],
        ),
      ),
    );
  }
}
