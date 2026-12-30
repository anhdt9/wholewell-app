/// Màn Thời gian biểu của một người nhà (thiết kế kho-dung-chung), mở từ thẻ ở tab người đó: một thẻ gồm tóm tắt, cảnh
/// báo, các giờ liền nhau (dùng lại dòng giờ của màn Thời gian biểu uống) và nút Thêm giờ.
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
  HouseholdTimetableViewModel get _vm => widget.viewModel;

  /// Đã thấy người nhà: mất đi (vừa xóa) thì đóng màn.
  bool _seen = false;
  bool _closing = false;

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

  void _openSlot(HouseholdMember member, {int? timeOfDay, int weekdays = allWeekdays}) => context.pushOnce<void>(
    AppRoutes.householdSlotFor(member.id, timeOfDay: timeOfDay, weekdays: weekdays),
    extra: member,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final block = vm.loaded ? vm.block : null;
    _closeIfGone(block);
    final Widget body;
    if (vm.loadFailed) {
      body = ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    } else if (block == null) {
      body = const DelayedProgress();
    } else {
      body = SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
        child: _block(context, l10n, block),
      );
    }
    return Scaffold(
      appBar: DsAppBar(title: Text(block == null ? '' : l10n.householdTimetableOf(block.member.name))),
      body: body,
    );
  }

  void _closeIfGone(MemberBlock? block) {
    if (block != null) {
      _seen = true;
      return;
    }
    if (!_seen || _closing || !_vm.loaded) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  /// Thẻ của người nhà: tóm tắt (tuổi, giới; số giờ, sản phẩm), cảnh báo nếu có, các giờ liền nhau, nút Thêm giờ.
  Widget _block(BuildContext context, AppLocalizations l10n, MemberBlock b) {
    final vm = _vm;
    final member = b.member;
    final empty = TimetableGroups.isEmpty(b.timetable);
    final times = TimetableRows(
      context,
      timetable: b.timetable,
      productOf: vm.productOf,
      today: vm.today,
      onOpenSlot: (time, weekdays) => _openSlot(member, timeOfDay: time, weekdays: weekdays),
    ).flat;
    return Gutter(
      key: ValueKey('member-${member.id}'),
      child: GroupCard(
        dividerInset: GroupCard.textRowTextInset,
        children: [
          ListRow(
            leading: MemberDot(color: member.color),
            title: memberTitle(l10n, member),
            subtitle: empty ? l10n.householdNoTimes : l10n.householdBlockSummary(b.hours, b.products),
          ),
          if (b.ulFlags.isNotEmpty)
            MemberUlRow(
              text: l10n.householdUlLine(vm.nutrientNames(b.ulFlags)),
              onTap: () => showUlWarningSheet(
                context,
                flags: b.ulFlags,
                pack: vm.pack,
                caution: member.profile?.caution ?? false,
                title: l10n.householdUlTitle(member.name),
              ),
            ),
          ...times,
          ListRow(
            leading: IconBadge(AppDuotone.add, tone: context.dsColors.series2),
            title: l10n.householdAddTimeFor(member.name),
            trailing: const Chevron(),
            onTap: () => _openSlot(member),
          ),
          if (b.nutrients > 0)
            ListRow(
              leading: IconBadge(AppDuotone.list, tone: context.dsColors.series2),
              title: l10n.totalsRow(b.nutrients),
              trailing: const Chevron(),
              onTap: () => context.pushOnce<void>(AppRoutes.householdTotalsOf(member.id)),
            ),
        ],
      ),
    );
  }
}
