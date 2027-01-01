/// Màn Tổng các chất theo lịch (thiết kế tong-chat-theo-lich), dùng chung cho chủ máy và người nhà: mỗi chất một dòng
/// (tên, tổng mỗi ngày), chạm để mở giới hạn và từng sản phẩm. Chất vượt giới hạn đứng đầu nhóm "Các chất", số đỏ kèm
/// nhãn "Vượt". Chỉ liệt kê và cộng, không so mức khuyến nghị, không khuyên thêm hay bớt.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import '../core/nutrient_units.dart';
import '../core/push_once.dart';
import '../core/system_bar_padding.dart';
import '../labels.dart';
import 'common_widgets.dart';
import 'ul_flag_views.dart';
import 'view_models/schedule_totals_view_model.dart';

class ScheduleTotalsScreen extends StatefulWidget {
  const ScheduleTotalsScreen({super.key, required this.viewModel});

  final ScheduleTotalsViewModel viewModel;

  @override
  State<ScheduleTotalsScreen> createState() => _ScheduleTotalsScreenState();
}

class _ScheduleTotalsScreenState extends State<ScheduleTotalsScreen> {
  bool _closing = false;

  void _closeIfGone() {
    if (!widget.viewModel.gone || _closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.viewModel,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final vm = widget.viewModel;
      _closeIfGone();
      final member = vm.loaded ? vm.memberName : null;
      return Scaffold(
        appBar: DsAppBar(title: Text(member == null ? l10n.totalsTitle : l10n.totalsTitleOf(member))),
        body: _body(context, l10n, vm),
      );
    },
  );

  Widget _body(BuildContext context, AppLocalizations l10n, ScheduleTotalsViewModel vm) {
    if (vm.failed) {
      return ErrorState(message: l10n.totalsLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    }
    if (!vm.loaded) return const DelayedProgress();
    if (vm.gone) return const SizedBox.shrink();
    final totals = vm.totals;
    final nutrients = [...totals.over, ...totals.nutrients];
    if (totals.isEmpty) {
      return EmptyState(
        icon: AppDuotone.list,
        message: totals.hasSchedules ? l10n.totalsNoIngredients : l10n.householdNoTimes,
      );
    }
    List<Widget> section(String title, List<ScheduleTotal> list) => [
      SectionHeader.aboveCard(title),
      Gutter(
        child: GroupCard(
          dividerInset: GroupCard.textRowTextInset,
          children: [for (final t in list) _TotalRow(key: ValueKey('total-${t.key}'), total: t, vm: vm)],
        ),
      ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionNote(
            [
              l10n.totalsNote,
              if (totals.varies) l10n.totalsNoteVaries,
              if (!vm.limitsChecked) l10n.totalsNoLimits,
            ].join(' '),
          ),
          if (nutrients.isNotEmpty) ...section(l10n.totalsSection(nutrients.length), nutrients),
          if (totals.noTarget.isNotEmpty) ...section(l10n.todayNoTargetTitle(totals.noTarget.length), totals.noTarget),
        ],
      ),
    );
  }
}

/// Một chất: tên và tổng mỗi ngày; mở ra là giới hạn, từng sản phẩm, nút "Xem chi tiết" (chủ máy).
class _TotalRow extends StatelessWidget {
  const _TotalRow({super.key, required this.total, required this.vm});

  final ScheduleTotal total;
  final ScheduleTotalsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final units = NutrientUnits.of(context);
    final total = this.total;
    final nutrient = total is NutrientTotal ? total : null;
    final (name, unit) = switch (total) {
      NutrientTotal(:final nutrientId) => (
        vm.pack.nutrients[nutrientId]?.nameVi ?? nutrientId,
        units.unitOf(vm.pack, nutrientId),
      ),
      EpaDhaTotal() => (l10n.todayEpaDhaName, 'mg'),
      FreeNameTotal(:final name, :final unit) => (name, unitLabel(unit)),
    };
    // Cùng cách ghi số với các chất trong danh sách: "1.000 mg" cạnh "1400 IU" dễ đọc nhầm thành 1 mg.
    String text(double v) => nutrient == null ? fmt(v) : units.text(nutrient.nutrientId, v);
    String productValue(TotalProduct p) {
      if (p.unknown && p.perDay <= 0) return l10n.totalsUnknown;
      final value = l10n.todayUlAmount(text(p.perDay), unit);
      return p.unknown ? l10n.totalsAtLeast(value) : value;
    }

    final perDay = l10n.nutrientPerDay(text(total.amount), unit);
    final over = nutrient?.flag;
    final details = nutrient == null ? null : _limitText(l10n, units, nutrient);
    final lines = [if (total.varies) l10n.totalsMaxDay, ?details].join(' · ');
    return ExpandRow(
      title: name,
      value: !total.atLeast
          ? perDay
          : total.amount > 0
          ? l10n.totalsAtLeast(perDay)
          : l10n.totalsUnknown,
      danger: over != null,
      tag: over == null ? null : StatusTag(l10n.todayNutrientOverTag, tone: NoticeTone.error),
      children: [
        if (over != null || lines.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              GroupCard.textRowTextInset,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (over != null) UlLimitLine(flag: over, pack: vm.pack),
                if (lines.isNotEmpty) Text(lines, style: tabularNumberStyle(context.secondaryText)),
              ],
            ),
          ),
        for (final p in total.products)
          ListSubRow(
            key: ValueKey('total-${total.key}-${p.productId}'),
            title: p.name,
            subtitle: nutrient != null && nutrient.countedDiffers ? _counted(l10n, units, nutrient, p.counted) : null,
            value: productValue(p),
            indent: ListSubRow.nestedIndent,
            onTap: () => context.pushOnce<void>(AppRoutes.product(p.productId)),
          ),
        if (over != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              ListSubRow.nestedIndent,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Text(l10n.scheduleAskDoctor, style: context.secondaryText),
          ),
        if (nutrient != null && vm.memberName == null)
          RowActions(
            padding: const EdgeInsetsDirectional.fromSTEB(
              ListSubRow.nestedIndent,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            children: [
              OutlinedButton(
                onPressed: () => context.pushOnce<void>(AppRoutes.nutrient(nutrient.nutrientId)),
                child: Text(l10n.todayUlSeeDetail),
              ),
            ],
          )
        else
          const SizedBox(height: AppSpacing.xs),
      ],
    );
  }

  /// "600 µg axit folic tính vào giới hạn · Giới hạn 1000 µg/ngày"; null khi không có gì để ghi. Chất vượt có dòng
  /// giới hạn riêng ([UlLimitLine]) nên chỉ ghi phần tính vào giới hạn.
  String? _limitText(AppLocalizations l10n, NutrientUnits units, NutrientTotal t) {
    final ul = t.ul;
    if (ul == null) return null;
    final scope = ulScopeText(l10n, vm.pack.nutrients[t.limitId]!.ulScope);
    final parts = [
      if (t.countedDiffers) l10n.totalsCounted(_limitAmount(l10n, units, t, t.counted)),
      if (!t.over) l10n.todayNoTargetLimit(units.text(t.limitId, ul), units.unitOf(vm.pack, t.limitId)),
      if (!t.over && scope != null) scope,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Phần tính vào giới hạn của một sản phẩm.
  String? _counted(AppLocalizations l10n, NutrientUnits units, NutrientTotal t, double v) {
    if (t.ul == null) return null;
    final amount = _limitAmount(l10n, units, t, v);
    return t.limitId != t.nutrientId ? amount : l10n.totalsCounted(amount);
  }

  /// Lượng theo chất mang giới hạn, kèm tên chất khi khác tên dòng ("600 µg axit folic").
  String _limitAmount(AppLocalizations l10n, NutrientUnits units, NutrientTotal t, double v) {
    final unit = units.unitOf(vm.pack, t.limitId);
    return l10n.todayUlAmount(units.text(t.limitId, v), switch (t.limitId) {
      'folicAcid' when t.nutrientId != t.limitId => l10n.totalsUnitFolicAcid(unit),
      'retinol' when t.nutrientId != t.limitId => l10n.totalsUnitRetinol(unit),
      _ => unit,
    });
  }
}
