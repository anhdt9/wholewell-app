/// Màn Kho dùng chung (thiết kế kho-dung-chung): bật, tắt; người nhà; lối vào Thời gian biểu người nhà; sản phẩm dùng
/// chung.
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/forecast_text.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/household_view_model.dart';
import 'household_widgets.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key, required this.viewModel});

  final HouseholdViewModel viewModel;

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  late final AppLifecycleListener _lifecycle;

  HouseholdViewModel get viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    // Quay lại app vào ngày khác: tóm tắt hôm nay theo ngày mới.
    _lifecycle = AppLifecycleListener(onResume: viewModel.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: viewModel, builder: _build);

  Widget _build(BuildContext context, Widget? _) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final Widget body;
    if (vm.loadFailed) {
      body = ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else {
      body = _list(context, l10n);
    }
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.householdTitle)),
      body: body,
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n) {
    final vm = viewModel;
    final members = vm.members;
    final enabled = vm.enabled;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final showContent = enabled || members.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
      children: [
        Gutter(
          child: GroupCard(
            children: [
              SwitchRow(
                title: l10n.householdSwitch,
                value: enabled,
                onChanged: vm.setEnabled.running ? null : vm.setEnabled.execute,
              ),
            ],
          ),
        ),
        if (!showContent) ...[
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.householdIntro, style: muted),
          ),
          for (final b in [
            l10n.householdBulletConsent,
            l10n.householdBulletDefault,
            l10n.householdBulletLimits,
            l10n.householdBulletSeparate,
          ])
            Gutter(
              top: AppSpacing.sm,
              child: Text('• $b', style: muted),
            ),
        ],
        if (!enabled && members.isNotEmpty)
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.householdOffNote, style: muted),
          ),
        if (showContent)
          Opacity(
            opacity: enabled ? 1 : 0.6,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content(context, l10n, members)),
          ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, AppLocalizations l10n, List<MemberSummary> members) {
    final vm = viewModel;
    final tone = context.dsColors.series2;
    final summary = vm.timetableSummary;
    final shared = vm.sharedProducts;
    final now = clock.now();
    return [
      SectionHeader.aboveCard(l10n.householdMembersHeader(members.length)),
      if (members.isEmpty)
        Gutter(child: Text(l10n.householdEmpty))
      else
        Gutter(
          child: GroupCard(
            children: [
              for (final m in members)
                ListRow(
                  leading: MemberDot(color: m.member.color),
                  title: memberTitle(l10n, m.member),
                  subtitleWidget: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (m.ulFlags.isNotEmpty) MemberUlLine(l10n.householdUlLine(vm.nutrientNames(m.ulFlags))),
                      if (!m.member.limitsChecked) Text(l10n.householdNoLimits),
                      Text(memberTodayText(l10n, m.today)),
                    ],
                  ),
                  trailing: const Chevron(),
                  onTap: () => context.pushOnce<void>(AppRoutes.householdMember(m.member.id)),
                ),
            ],
          ),
        ),
      Gutter(
        top: AppSpacing.md,
        child: GroupCard(
          children: [
            ListRow(
              leading: IconBadge(AppDuotone.add, tone: tone),
              title: l10n.householdAddMember,
              subtitle: vm.canAddMember ? null : l10n.householdMaxMembers,
              trailing: vm.canAddMember ? const Chevron() : null,
              onTap: vm.canAddMember ? () => context.pushOnce<void>(AppRoutes.householdAdd) : null,
            ),
            if (members.isNotEmpty)
              ListRow(
                leading: IconBadge(AppDuotone.timetable, tone: tone),
                title: l10n.householdTimetable,
                subtitle: l10n.householdTimetableSummary(summary.people, summary.hours),
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.householdTimetableFor()),
              ),
          ],
        ),
      ),
      if (shared.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.householdSharedHeader(shared.length)),
        Gutter(
          child: GroupCard(
            children: [
              for (final p in shared)
                ListRow(
                  title: p.summary.product.name,
                  subtitleWidget: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_stockText(l10n, p.summary, now)),
                      Text(usagesText(l10n, p.usages, p.summary.product), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                  trailing: const Chevron(),
                  onTap: () => context.pushOnce<void>(AppRoutes.product(p.summary.product.id)),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  static String _stockText(AppLocalizations l10n, ProductSummary s, DateTime now) {
    final amount = fmt(s.validRemaining);
    final unit = l10n.countUnit(s.product.countUnit);
    final f = s.forecast;
    return f == null
        ? l10n.householdStockOnly(amount, unit)
        : l10n.householdStock(amount, unit, forecastShort(l10n, f, now));
  }
}

/// "Mẹ 2 viên/ngày · Bạn 1 viên/ngày".
String usagesText(AppLocalizations l10n, List<ProductUsage> usages, Product product) {
  final unit = l10n.countUnit(product.countUnit);
  return [
    for (final u in usages)
      u.weekly
          ? l10n.householdPerWeek(u.name ?? l10n.householdYou, fmt(u.units), unit)
          : l10n.householdPerDay(u.name ?? l10n.householdYou, fmt(u.units), unit),
  ].join(' · ');
}

/// Dòng đầu của một người nhà: "Mẹ · Nữ 66", hoặc chỉ tên khi chưa so giới hạn.
String memberTitle(AppLocalizations l10n, HouseholdMember m) {
  final p = m.profile;
  if (p == null) return m.name;
  final age = p.ageAt(clock.now());
  return p.sex == Sex.female ? l10n.householdMemberFemale(m.name, age) : l10n.householdMemberMale(m.name, age);
}

/// "Hôm nay: 1/2 lần · kế tiếp 20:00".
String memberTodayText(AppLocalizations l10n, ({int done, int total, int? next}) t) {
  if (t.total == 0) return l10n.householdTodayNone;
  final next = t.next;
  return next == null
      ? l10n.householdTodayDone(t.done, t.total)
      : l10n.householdTodayNext(t.done, t.total, formatMinutesHhMm(next));
}
