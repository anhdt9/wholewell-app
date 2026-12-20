/// Màn Thời gian biểu người nhà (thiết kế kho-dung-chung): mỗi người nhà một khối, dùng lại các nhóm giờ của màn Thời
/// gian biểu uống.
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/timetable_groups.dart';
import '../../common/ul_warning_sheet.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../view_models/household_timetable_view_model.dart';
import 'household_screen.dart' show memberTitle;
import 'household_widgets.dart';

class HouseholdTimetableScreen extends StatefulWidget {
  const HouseholdTimetableScreen({super.key, required this.viewModel});

  final HouseholdTimetableViewModel viewModel;

  @override
  State<HouseholdTimetableScreen> createState() => _HouseholdTimetableScreenState();
}

class _HouseholdTimetableScreenState extends State<HouseholdTimetableScreen> {
  final _focusKey = GlobalKey();
  bool _scrolled = false;

  HouseholdTimetableViewModel get _vm => widget.viewModel;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Quay lại app vào ngày khác: chuyển sang ngày mới.
    _lifecycle = AppLifecycleListener(onResume: _vm.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Cuộn một lần tới khối của người nhà cần xem.
  void _scrollToFocus() {
    if (_scrolled || _vm.focusMemberId == null || !_vm.loaded) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _focusKey.currentContext;
      if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, duration: Durations.medium2);
    });
  }

  void _openSlot(HouseholdMember member, {int? timeOfDay, int weekdays = allWeekdays}) => context.pushOnce<void>(
    AppRoutes.householdSlotFor(member.id, timeOfDay: timeOfDay, weekdays: weekdays),
    extra: member,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final Widget body;
    if (vm.loadFailed) {
      body = ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else if (vm.blocks.isEmpty) {
      body = EmptyState(
        icon: AppDuotone.timetable,
        message: l10n.householdNoMembers,
        actionLabel: l10n.householdAddMember,
        onAction: () => context.pushOnce<void>(AppRoutes.householdAdd),
      );
    } else {
      _scrollToFocus();
      final blocks = vm.blocks;
      body = SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, b) in blocks.indexed) ...[
              if (i > 0) const Gutter(top: AppSpacing.lg, child: CardDivider()),
              _block(context, l10n, b),
            ],
          ],
        ),
      );
    }
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.householdTimetable)),
      body: body,
    );
  }

  Widget _block(BuildContext context, AppLocalizations l10n, MemberBlock b) {
    final vm = _vm;
    final member = b.member;
    final empty = TimetableGroups.isEmpty(b.timetable);
    return Column(
      key: member.id == vm.focusMemberId ? _focusKey : null,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(
          top: AppSpacing.sm,
          child: GroupCard(
            children: [
              ListRow(
                leading: MemberDot(color: member.color),
                title: memberTitle(l10n, member),
                subtitle: empty ? l10n.householdNoTimes : l10n.householdBlockSummary(b.hours, b.products),
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.householdMember(member.id)),
              ),
              if (b.ulFlags.isNotEmpty)
                ListRow(
                  title: l10n.householdUlLine(vm.nutrientNames(b.ulFlags)),
                  leading: const IconBadge(AppDuotone.warning),
                  trailing: const Chevron(),
                  onTap: () => showUlWarningSheet(
                    context,
                    flags: b.ulFlags,
                    pack: vm.pack,
                    caution: member.profile?.caution ?? false,
                    title: l10n.householdUlTitle(member.name),
                  ),
                ),
            ],
          ),
        ),
        TimetableGroups(
          key: ValueKey('member-${member.id}'),
          timetable: b.timetable,
          productOf: vm.productOf,
          today: vm.today,
          onOpenSlot: (time, weekdays) => _openSlot(member, timeOfDay: time, weekdays: weekdays),
        ),
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              ListRow(
                leading: IconBadge(AppDuotone.add, tone: context.dsColors.series2),
                title: l10n.householdAddTimeFor(member.name),
                trailing: const Chevron(),
                onTap: () => _openSlot(member),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
