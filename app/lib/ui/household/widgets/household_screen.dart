/// Màn Kho dùng chung (thiết kế kho-dung-chung): mỗi người nhà một tab (tên người nhà), tab cuối "+" mở Thêm người nhà.
/// Tab của một người: thẻ Thời gian biểu của người đó, lịch sử uống. Bật, tắt tính năng ở tab Tôi.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../view_models/household_view_model.dart';
import 'member_panel.dart';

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
    // Quay lại app vào ngày khác: tab đang xem sang ngày mới.
    _lifecycle = AppLifecycleListener(onResume: viewModel.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _delete(AppLocalizations l10n, MemberViewModel member, HouseholdMember m) async {
    final ok = await showConfirmDialog(
      context,
      title: l10n.householdDeleteTitle(m.name),
      message: l10n.householdDeleteBody(m.name),
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await member.delete.execute();
    if (!mounted) return;
    if (member.delete.result is! Ok) {
      await showSaveFailedDialog(context);
      return;
    }
    AppFeedback.showSnack(context, l10n.householdDeleted(m.name));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: viewModel, builder: _build);

  Widget _build(BuildContext context, Widget? _) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final member = vm.member;
    final selected = vm.loaded ? _selectedMember(vm) : null;
    final Widget body;
    if (vm.loadFailed) {
      body = ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else if (member == null) {
      body = _intro(context, l10n);
    } else {
      body = MemberPanel(
        // Mỗi người một phần riêng: đổi tab thì không giữ trạng thái của người trước.
        key: ValueKey('member-${member.memberId}'),
        viewModel: member,
        header: [if (!vm.enabled) _offNote(context, l10n), _tabs(context, l10n)],
      );
    }
    return Scaffold(
      appBar: DsAppBar(
        title: Text(l10n.householdTitle),
        actions: [
          if (member != null && selected != null)
            RowMenuButton(
              tooltip: l10n.householdMenuTooltip,
              items: [
                RowMenuItem(
                  label: l10n.householdMenuEdit,
                  onPressed: () => context.pushOnce<void>(AppRoutes.householdEdit(selected.id)),
                ),
                RowMenuItem(
                  label: l10n.householdMenuDelete,
                  destructive: true,
                  onPressed: () => unawaited(_delete(l10n, member, selected)),
                ),
              ],
            ),
        ],
      ),
      body: body,
    );
  }

  HouseholdMember? _selectedMember(HouseholdViewModel vm) {
    for (final t in vm.tabs) {
      if (t.member.id == vm.selectedId) return t.member;
    }
    return null;
  }

  Widget _offNote(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Gutter(
      bottom: AppSpacing.md,
      child: Text(
        l10n.householdOffNote,
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }

  /// Hàng tab: tên từng người nhà (lịch vượt giới hạn thì có dấu cảnh báo), tab cuối "+" mở Thêm người nhà (đủ 5
  /// người thì không có). Vuốt ngang khi không đủ chỗ.
  Widget _tabs(BuildContext context, AppLocalizations l10n) {
    final vm = viewModel;
    final warning = context.dsColors.warning.text;
    final selectedId = vm.selectedId;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          for (final (i, t) in vm.tabs.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            PillChip(
              key: ValueKey('member-tab-${t.member.id}'),
              label: t.member.name,
              semanticLabel: t.overLimit ? l10n.householdTabUlSemantic(t.member.name) : null,
              icon: t.overLimit ? Icon(AppIcons.warning, color: warning) : null,
              selected: t.member.id == selectedId,
              onSelected: (_) => vm.select(t.member.id),
            ),
          ],
          if (vm.canAddMember) ...[
            const SizedBox(width: AppSpacing.sm),
            PillChip(
              key: const ValueKey('member-tab-add'),
              label: '',
              semanticLabel: l10n.householdAddMember,
              icon: const Icon(AppIcons.add),
              selected: false,
              onSelected: (_) => context.pushOnce<void>(AppRoutes.householdAdd),
            ),
          ],
        ],
      ),
    );
  }

  /// Chưa có người nhà: giới thiệu ngắn và nút Thêm người nhà.
  Widget _intro(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
      children: [
        if (!viewModel.enabled) _offNote(context, l10n),
        Gutter(child: Text(l10n.householdIntro, style: muted)),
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
        Gutter(
          top: AppSpacing.lg,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              key: const ValueKey('household-add-first'),
              onPressed: () => context.pushOnce<void>(AppRoutes.householdAdd),
              icon: const Icon(AppIcons.add),
              label: Text(l10n.householdAddMember),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dòng đầu của một người nhà: "Mẹ · Nữ 66", hoặc chỉ tên khi chưa so giới hạn.
String memberTitle(AppLocalizations l10n, HouseholdMember m) {
  final p = m.profile;
  if (p == null) return m.name;
  final age = p.ageAt(clock.now());
  return p.sex == Sex.female ? l10n.householdMemberFemale(m.name, age) : l10n.householdMemberMale(m.name, age);
}
