/// Tab Hôm nay: cảnh báo giới hạn an toàn, nhắc lịch, năng lượng và đa lượng, đường, nước, vi chất.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../../platform/perf_probe.dart';
import '../../../routing/app_router.dart';
import '../../backup/widgets/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../../schedule/widgets/scheduled_dose_flow.dart';
import '../view_models/today_view_model.dart';
import 'today_alerts_sheet.dart';
import 'ul_source_text.dart';
import '../../core/push_once.dart';

enum _NutrientFilter { all, withSupplement, underTarget, overLimit }

/// Tổng kết ngày đang xem.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.viewModel});

  final TodayViewModel viewModel;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  _NutrientFilter _nutrientFilter = _NutrientFilter.all;

  TodayViewModel get _vm => widget.viewModel;
  bool _readFailedShown = false;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_onReadState);
  }

  @override
  void didUpdateWidget(TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.viewModel, widget.viewModel)) return;
    oldWidget.viewModel.removeListener(_onReadState);
    widget.viewModel.addListener(_onReadState);
  }

  @override
  void dispose() {
    _vm.removeListener(_onReadState);
    super.dispose();
  }

  /// Đọc lỗi thì báo một lần (kèm "Thử lại") tới khi đọc được lại.
  void _onReadState() {
    final failed = _vm.readFailed;
    if (failed == _readFailedShown) return;
    _readFailedShown = failed;
    if (!failed || !mounted) return;
    final l10n = AppLocalizations.of(context);
    AppFeedback.showSnack(
      context,
      l10n.readFailedSnack,
      action: SnackBarAction(label: l10n.retryAction, onPressed: () => unawaited(_vm.retryRead())),
    );
  }

  Future<PendingDeleteOutcome> _retryPendingDelete() async {
    await _vm.resolvePendingDriveDelete.execute(true);
    return switch (_vm.resolvePendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  Future<PendingDeleteOutcome> _confirmPendingDelete(bool confirm) async {
    await _vm.confirmPendingDriveDelete.execute(confirm);
    return switch (_vm.confirmPendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  /// Nội dung đã dựng gần nhất: khi ngày mới chưa tải xong thì giữ nội dung này thay vì hiện ngày trống rồi nhảy số
  /// (rà soát 03/12, L4).
  Widget? _lastBody;

  Widget _build(BuildContext context) {
    if (!_vm.loaded) return _lastBody ?? const SizedBox.shrink();
    return _lastBody = _buildLoaded(context);
  }

  Widget _buildLoaded(BuildContext context) {
    final vm = _vm;
    final r = vm.report;
    if (r == null) return const SizedBox.shrink();
    // Mốc đo khởi động: khung hình đầu có số liệu thật của ngày (chỉ bản profile, chỉ một lần; rà soát P1-6, L4).
    PerfProbe.markTodayReadyAfterNextFrame();
    final l10n = AppLocalizations.of(context);
    final pack = vm.pack;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final hasFood = vm.hasIntake;
    final cl = CautionLabels(l10n, caution: vm.caution);
    final bumpedAge = vm.ageBumpedNotice;
    final isToday = vm.viewingToday;

    final combinedFlags = vm.ulFlags;
    final activeNotices = vm.scheduleNotices;
    final tipRule = vm.tipRule(hasUlWarnings: combinedFlags.isNotEmpty);

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 96),
      children: [
        // Thẻ vượt giới hạn chỉ khi xem hôm nay (ui-fixes-batch-1, mục 7).
        if (isToday && vm.latestUlFlag != null) ...[
          _UlBanner(
            flag: vm.latestUlFlag!,
            split: vm.ulSourceSplit(vm.latestUlFlag!),
            pack: pack,
            // Xem chi tiết: ghi đã đọc, quay lại thì thẻ ẩn; xem lại qua chuông (alerts-improve-1, mục D).
            onOpenNutrient: (id) {
              unawaited(vm.markUlSeen(id));
              unawaited(context.pushOnce<void>(AppRoutes.nutrient(id)));
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (vm.caution) ...[SafetyNote(message: l10n.cautionBanner), const SizedBox(height: AppSpacing.md)],
        if (vm.pendingDriveDelete) ...[
          PendingDriveDeleteCard(
            needsReauth: vm.pendingDriveDeleteNeedsReauth,
            wrongAccount: vm.pendingDriveDeleteWrongAccount,
            onRetry: _retryPendingDelete,
            onConfirm: _confirmPendingDelete,
            onDismiss: () => vm.resolvePendingDriveDelete.execute(false),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // "Đã hiểu" thì ẩn hẳn thẻ; xem lại qua chuông (đặc tả alerts-improve-1, mục D).
        if (activeNotices.isNotEmpty && !vm.noticesCollapsed(activeNotices)) ...[
          CollapsibleScheduleNote(
            items: [
              for (final g in vm.groupedScheduleNotices)
                ScheduleNoteItem(message: g.messageVi, detail: scheduleNoticeDetailText(l10n, vm, g)),
            ],
            onAcknowledge: () => vm.dismissScheduleNotices(activeNotices),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (bumpedAge != null) ...[
          _AgeBumpedBanner(
            age: bumpedAge,
            onEdit: () async {
              final router = GoRouter.of(context);
              await vm.dismissAgeBumpedNotice();
              if (context.mounted) await router.push<void>(AppRoutes.profile);
            },
            onDismiss: vm.dismissAgeBumpedNotice,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        ListenableBuilder(
          listenable: vm.waterChanges,
          builder: (context, _) => _WaterCard(
            totalMl: vm.waterTotalMl,
            hasEntries: vm.hasWater,
            // Chỉ hiện ở hôm nay (chủ dự án yêu cầu 01/12/2026).
            referenceLiters: isToday ? vm.waterReferenceLiters : null,
            isToday: isToday,
            onOpenLog: () => context.pushOnce<void>(AppRoutes.logWater),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (isToday && vm.todaySchedules.isNotEmpty) ...[
          _NextDoseCard(viewModel: vm),
          const SizedBox(height: AppSpacing.md),
        ],
        if (isToday && !hasFood && !vm.hasWater && !vm.hasWorkouts) ...[
          _EmptyTodayHintCard(
            onLogFood: () => context.pushOnce<void>(AppRoutes.addFood),
            onAddSupplement: () => context.pushOnce<void>(AppRoutes.addProduct),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _EnergyAndMacroCard(report: r, labels: cl, hideCalories: vm.hideCalories, hasFood: hasFood, isToday: isToday),
        const SizedBox(height: AppSpacing.md),
        _SugarCard(sugar: r.sugar, maxMeal: pack.addedSugarMaxGramsPerMeal, isToday: isToday),
        const SizedBox(height: AppSpacing.xl),
        Text(l10n.todayNutrientsHeader, style: t.titleMedium),
        const SizedBox(height: AppSpacing.md),
        // Một hàng cuộn ngang như chip lọc ở Nhật ký (đặc tả diary-sort, mục C).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: Text(l10n.todayFilterAll),
                selected: _nutrientFilter == _NutrientFilter.all,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _nutrientFilter = _NutrientFilter.all),
              ),
              ChoiceChip(
                label: Text(l10n.todayFilterWithSupplement),
                selected: _nutrientFilter == _NutrientFilter.withSupplement,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _nutrientFilter = _NutrientFilter.withSupplement),
              ),
              ChoiceChip(
                label: Text(cl.underTargetFilter),
                selected: _nutrientFilter == _NutrientFilter.underTarget,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _nutrientFilter = _NutrientFilter.underTarget),
              ),
              ChoiceChip(
                label: Text(l10n.todayFilterOverLimit),
                selected: _nutrientFilter == _NutrientFilter.overLimit,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _nutrientFilter = _NutrientFilter.overLimit),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const _TwoSegmentLegend(),
        const SizedBox(height: AppSpacing.sm),
        Builder(
          builder: (context) {
            final alertIds = {for (final f in combinedFlags) f.nutrientId};
            final visible = [
              for (final n in r.nutrients)
                if (pack.nutrients[n.nutrientId]!.group != 'macro' &&
                    (n.target != null || alertIds.contains(n.nutrientId)))
                  if (switch (_nutrientFilter) {
                    _NutrientFilter.all => true,
                    _NutrientFilter.withSupplement => n.supplementAmount > 0,
                    _NutrientFilter.underTarget =>
                      n.target != null && n.totalAmount < n.target!.value && !vm.showsNoFoodData(n),
                    _NutrientFilter.overLimit => alertIds.contains(n.nutrientId),
                  })
                    n,
            ];
            if (visible.isEmpty) {
              return SurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(l10n.todayFilterEmpty),
                ),
              );
            }
            return SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < visible.length; i++) ...[
                    _NutrientRow(
                      status: visible[i],
                      def: pack.nutrients[visible[i].nutrientId]!,
                      overLimit: alertIds.contains(visible[i].nutrientId),
                      noFoodData: vm.showsNoFoodData(visible[i]),
                      onTap: () => context.pushOnce<void>(AppRoutes.nutrient(visible[i].nutrientId)),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        // Chất xơ: thẻ riêng dưới vitamin và khoáng chất, không theo bộ lọc (đặc tả fiber).
        if (r.nutrients.where((n) => n.nutrientId == 'fiber' && n.target != null).firstOrNull case final fiber?) ...[
          const SizedBox(height: AppSpacing.lg),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: _NutrientRow(
              status: fiber,
              def: pack.nutrients['fiber']!,
              overLimit: false,
              onTap: () => context.pushOnce<void>(AppRoutes.nutrient('fiber')),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (tipRule != null) ...[
          TipCard(
            text: tipRule.tipVi,
            onViewSource: () => context.pushOnce<void>(AppRoutes.sources(highlightRuleId: tipRule.id)),
            onHide: vm.hideTipForToday,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        // Nhắc sao lưu ở cuối trang, dưới các thẻ số liệu (đặc tả audit-decisions-2026-12, T1).
        if (vm.showBackupReminder) ...[
          _BackupReminderCard(
            daysSince: vm.backupStatus.daysSince,
            onBackup: () => context.pushOnce<void>(AppRoutes.backup),
            onLater: () => unawaited(vm.snoozeBackupReminder()),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(l10n.todayDisclaimer, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
  }
}

class _NextDoseCard extends StatefulWidget {
  const _NextDoseCard({required this.viewModel});

  final TodayViewModel viewModel;

  @override
  State<_NextDoseCard> createState() => _NextDoseCardState();
}

class _NextDoseCardState extends State<_NextDoseCard> {
  bool _busy = false;

  // Nút và trạng thái tự đổi khi qua mốc ±2 giờ, qua nửa đêm hay khi app trở lại (rà soát 03/12, L1); không dựa vào
  // việc màn được dựng lại vì lý do khác.
  Timer? _tick;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _armTick(Iterable<int> times, DateTime now) {
    _tick?.cancel();
    final wait = nextSchedulePhaseChange(times, now).difference(now);
    _tick = Timer(wait.isNegative ? Duration.zero : wait, _refresh);
  }

  Future<void> _markSlotTaken(List<Schedule> slotItems, String todayStr) async {
    if (_busy) return;
    // Giờ lúc chạm, không phải lúc dựng thẻ (rà soát 03/12, L1). Đã ra khỏi khung hay qua ngày thì chỉ làm mới thẻ.
    final now = clock.now();
    if (dayKey(now) != todayStr ||
        classifySchedulePhase(schedule: slotItems.first, scheduleDay: todayStr, now: now) !=
            ScheduleWindowPhase.inWindow) {
      _refresh();
      return;
    }
    setState(() => _busy = true);
    final vm = widget.viewModel;
    try {
      // Cả khung giờ ghi trong một giao dịch, một phản hồi chung (đặc tả audit-ux-2026-12, mục A).
      await logScheduledDoses(
        context,
        actions: vm.actions,
        pack: vm.pack,
        items: [for (final s in slotItems) (schedule: s, day: todayStr, product: vm.productOf(s.productId))],
        at: now,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final now = clock.now();
    _armTick([for (final s in vm.pendingSchedules) s.timeOfDay], now);
    final todayStr = dayKey(vm.day);
    final pending = vm.pendingSchedules;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;

    void openAll() => unawaited(context.pushOnce<void>(AppRoutes.todayDoses));

    // Hàng đầu như thẻ Nước uống: icon tròn 40 dp, hai dòng chữ, mũi tên ›; chạm mở Lần uống hôm nay (đặc tả
    // next-dose-card).
    Widget header({required IconData icon, required Color iconColor, required String title, required String body}) =>
        InkWell(
          borderRadius: AppRadius.cardRadius,
          onTap: openAll,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                CircleAvatar(
                  radius: _waterIconSize / 2,
                  backgroundColor: ww.subtleSurface,
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: tabularNumberStyle(t.titleSmall)),
                      const SizedBox(height: 2),
                      Text(body, style: t.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(LucideIcons.chevronRight, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        );

    if (pending.isEmpty) {
      return SurfaceCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: AppRadius.cardRadius,
          child: header(
            icon: LucideIcons.circleCheck,
            iconColor: ww.inRange,
            title: l10n.todayDosesDoneTitle,
            body: l10n.todayDosesDoneBody,
          ),
        ),
      );
    }

    final firstTime = pending.first.timeOfDay;
    final slotItems = [
      for (final s in pending)
        if (s.timeOfDay == firstTime) s,
    ];
    final first = slotItems.first;
    final phase = classifySchedulePhase(schedule: first, scheduleDay: todayStr, now: now);
    final names = [for (final s in slotItems) vm.productOf(s.productId)?.name ?? l10n.todayProductFallback(s.productId)]
        .join(', ');

    const buttonSize = Size.fromHeight(44);
    return SurfaceCard(
      color: cs.primaryContainer.withValues(alpha: 0.32),
      borderColor: cs.primary.withValues(alpha: 0.28),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.cardRadius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: l10n.todayNextDoseSemantics(formatMinutesHhMm(firstTime), names),
              excludeSemantics: true,
              child: header(
                icon: LucideIcons.pill,
                iconColor: cs.primary,
                title: l10n.todayNextDoseAt(formatMinutesHhMm(firstTime)),
                body: names,
              ),
            ),
            // Nút thẳng lề với chữ "Lần uống", rộng tới lề phải.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg + _waterIconSize + AppSpacing.md,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: phase == ScheduleWindowPhase.inWindow
                  ? FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: buttonSize),
                      onPressed: _busy ? null : () => _markSlotTaken(slotItems, todayStr),
                      icon: const Icon(LucideIcons.checkCheck, size: 18),
                      label: Text(slotItems.length > 1 ? l10n.todayTakeAll(slotItems.length) : l10n.todayTakeOne),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: buttonSize),
                      onPressed: openAll,
                      child: Text(phase == ScheduleWindowPhase.early ? l10n.todayTakeEarly : l10n.todayMark),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgeBumpedBanner extends StatelessWidget {
  final int age;
  final VoidCallback onEdit;
  final VoidCallback onDismiss;
  const _AgeBumpedBanner({required this.age, required this.onEdit, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(l10n.todayAgeBumped(age)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(onPressed: onEdit, child: Text(l10n.todayAgeBumpedEdit)),
              IconButton(
                tooltip: l10n.todayAgeBumpedClose,
                icon: const Icon(LucideIcons.x, size: 18),
                onPressed: onDismiss,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const double _waterIconSize = 40;

class _WaterCard extends StatelessWidget {
  final double totalMl;
  final bool hasEntries;
  final bool isToday;
  final VoidCallback onOpenLog;

  /// Mức tham chiếu tổng nước (L/ngày); null thì không hiện dòng tham chiếu.
  final double? referenceLiters;

  const _WaterCard({
    required this.totalMl,
    required this.hasEntries,
    required this.isToday,
    required this.onOpenLog,
    this.referenceLiters,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final l10n = AppLocalizations.of(context);

    final info = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: _waterIconSize / 2,
          backgroundColor: ww.subtleSurface,
          child: Icon(LucideIcons.droplet, size: 20, color: cs.primary),
        ),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.todayWaterTitle, style: t.titleSmall),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  hasEntries
                      ? l10n.todayWaterTotal(fmtWaterMl(totalMl))
                      : (isToday ? l10n.todayWaterNone : l10n.todayWaterNoneDay),
                  key: ValueKey('${hasEntries}_${totalMl.round()}'),
                  style: tabularNumberStyle(
                    t.bodyMedium?.copyWith(color: hasEntries ? cs.onSurface : cs.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    // Hàng chính (icon, tên, lượng, mũi tên) giống hệt nhau dù có dòng tham chiếu hay không; dòng tham chiếu là phần
    // chân, thẳng lề với chữ "Nước uống", nên thẻ luôn cân (đặc tả water-reference).
    Widget body({required bool chevron}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: info),
            if (chevron) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(LucideIcons.chevronRight, color: cs.onSurfaceVariant),
            ],
          ],
        ),
        // Chỉ tham khảo: không thanh, không phần trăm, không so với lượng đã uống.
        if (referenceLiters case final l?)
          Padding(
            padding: const EdgeInsets.only(left: _waterIconSize + AppSpacing.md, top: AppSpacing.sm),
            child: Text(
              l10n.todayWaterReference(fmt(l)),
              style: tabularNumberStyle(t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
      ],
    );

    // Ngày khác hôm nay: không mũi tên, không chạm được; ghi nước qua nút Sửa (ui-fixes-batch-2, mục 2).
    if (!isToday) {
      return SurfaceCard(padding: const EdgeInsets.all(AppSpacing.lg), child: body(chevron: false));
    }
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.cardRadius,
        child: InkWell(
          onTap: onOpenLog,
          child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: body(chevron: true)),
        ),
      ),
    );
  }
}

class _EmptyTodayHintCard extends StatelessWidget {
  final VoidCallback onLogFood;
  final VoidCallback onAddSupplement;
  const _EmptyTodayHintCard({required this.onLogFood, required this.onAddSupplement});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.todayEmptyTitle, style: t.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.todayEmptyBody, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.tonalIcon(
                onPressed: onLogFood,
                icon: Icon(LucideIcons.utensils, size: 18, color: cs.onSecondaryContainer),
                label: Text(l10n.todayEmptyLogFood),
              ),
              OutlinedButton.icon(
                onPressed: onAddSupplement,
                icon: Icon(LucideIcons.pill, size: 18, color: cs.primary),
                label: Text(l10n.todayEmptyAddSupplement),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EnergyAndMacroCard extends StatelessWidget {
  final DailyReport report;
  final CautionLabels labels;
  final bool hideCalories;
  final bool hasFood;
  final bool isToday;

  const _EnergyAndMacroCard({
    required this.report,
    required this.labels,
    required this.hideCalories,
    required this.hasFood,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final r = report;
    final eer = r.eerKcal;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final l10n = AppLocalizations.of(context);

    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hideCalories) ...[
            Text(l10n.todayEnergyHeader, style: t.titleMedium),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final stackGauge = textScale >= 1.3 || constraints.maxWidth < 320;
                final gauge = EnergyArcGauge(
                  consumedKcal: r.energyInKcal,
                  targetKcal: (eer ?? 0).toDouble(),
                  size: 128,
                  hideCaloriesOverride: false,
                );
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatLine(
                      label: labels.calorieGoalLabel,
                      value: eer == null ? l10n.todayNoValue : l10n.todayKcal(eer),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _StatLine(label: l10n.todayWorkoutBurn, value: l10n.todayKcal(r.energyOutWorkoutKcal.round())),
                    if (eer != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(labels.calorieGoalExplainer, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                    if (r.eerNotComputed != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        l10n.notComputedReason(r.eerNotComputed!, caution: labels.caution),
                        style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ],
                );

                if (stackGauge) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: gauge),
                      const SizedBox(height: AppSpacing.md),
                      details,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    gauge,
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: details),
                  ],
                );
              },
            ),
            const Divider(height: AppSpacing.xl),
          ],
          Text(l10n.todayMacroHeader, style: t.titleMedium),
          const SizedBox(height: AppSpacing.md),
          if (!hasFood)
            Text(
              isToday ? l10n.todayNoFood : l10n.todayNoFoodDay,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            )
          else
            _MacroShareSection(macros: r.macros),
        ],
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  final String label;
  final String value;
  const _StatLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(value, key: ValueKey(value), style: tabularNumberStyle(t.titleMedium)),
        ),
      ],
    );
  }
}

/// Thanh chồng "Năng lượng đến từ" và mỗi nhóm một dòng so với khoảng (đặc tả today-warnings-and-energy, mục 4).
class _MacroShareSection extends StatelessWidget {
  final List<MacroShare> macros;
  const _MacroShareSection({required this.macros});

  static const _order = ['protein', 'fat', 'carbohydrate'];

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final sorted = [
      for (final id in _order) ...macros.where((m) => m.macro == id),
      ...macros.where((m) => !_order.contains(m.macro)),
    ];
    (Color, BarPattern) style(String macro) => switch (macro) {
      'protein' => (ww.macroProtein, BarPattern.solid),
      'fat' => (ww.macroFat, BarPattern.stripes),
      'carbohydrate' => (ww.macroCarb, BarPattern.dots),
      _ => (cs.primary, BarPattern.solid),
    };
    int pctOf(String id) => macros.where((m) => m.macro == id).firstOrNull?.percentEnergy.round() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MacroShareBar(
          segments: [
            for (final m in sorted)
              ShareSegment(fraction: m.percentEnergy / 100, color: style(m.macro).$1, pattern: style(m.macro).$2),
          ],
          semanticsLabel: l10n.todayMacroBarSemantics(pctOf('protein'), pctOf('fat'), pctOf('carbohydrate')),
        ),
        const SizedBox(height: AppSpacing.md),
        _MacroTable(shares: sorted, swatch: style),
      ],
    );
  }
}

/// Đạm, béo, carb: mỗi nhóm một dòng, chia cột ô màu và tên · phần trăm · khoảng khuyến nghị · trạng thái;
/// chữ lớn (> 130%) thì mỗi nhóm hai dòng (ui-fixes-batch-2, mục 5).
class _MacroTable extends StatelessWidget {
  final List<MacroShare> shares;
  final (Color, BarPattern) Function(String macro) swatch;
  const _MacroTable({required this.shares, required this.swatch});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;

    String semantics(MacroShare s) => l10n.todayMacroSemantics(
      l10n.macroName(s.macro),
      l10n.todayPercent(s.percentEnergy.round()),
      s.amdr.min.round(),
      s.amdr.max.round(),
      _statusText(l10n, s.status),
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
      l10n.todayPercent(s.percentEnergy.round()),
      textAlign: TextAlign.right,
      style: tabularNumberStyle(t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
    );
    final grey = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);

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
                          _MacroStatus(status: s.status),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }

    const gap = EdgeInsets.only(left: AppSpacing.lg);
    const rowPad = EdgeInsets.symmetric(vertical: AppSpacing.xs);
    return Semantics(
      container: true,
      label: shares.map(semantics).join('\n'),
      child: ExcludeSemantics(
        child: Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(),
            1: IntrinsicColumnWidth(),
            2: IntrinsicColumnWidth(),
            3: IntrinsicColumnWidth(),
          },
          children: [
            TableRow(
              children: [
                const SizedBox.shrink(),
                const SizedBox.shrink(),
                Padding(
                  padding: gap,
                  child: Text(l10n.todayMacroRangeHeader, style: grey),
                ),
                const SizedBox.shrink(),
              ],
            ),
            for (final s in shares)
              TableRow(
                children: [
                  Padding(padding: rowPad, child: nameCell(s)),
                  Padding(padding: rowPad, child: pctCell(s)),
                  Padding(
                    padding: gap,
                    child: Text(
                      l10n.todayMacroRangeShort(s.amdr.min.round(), s.amdr.max.round()),
                      style: tabularNumberStyle(grey),
                    ),
                  ),
                  Padding(
                    padding: gap,
                    child: _MacroStatus(status: s.status),
                  ),
                ],
              ),
          ],
        ),
      ),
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
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final ww = context.wwColors;
    final (icon, color) = switch (status) {
      RangeStatus.within => (LucideIcons.circleCheck, ww.inRange),
      RangeStatus.above => (LucideIcons.arrowUp, ww.warningBorder),
      RangeStatus.below => (LucideIcons.arrowDown, ww.warningBorder),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        // Màn hẹp (360 dp): chữ xuống dòng thay vì tràn.
        Flexible(
          child: Text(
            _statusText(AppLocalizations.of(context), status),
            style: t.bodySmall?.copyWith(color: status == RangeStatus.within ? cs.onSurfaceVariant : cs.onSurface),
          ),
        ),
      ],
    );
  }
}

const double _warnIconSize = 16;

/// Khoảng đệm trên để icon cỡ [iconSize] nằm giữa dòng đầu của chữ kiểu [style].
double _firstLineIconInset(BuildContext context, TextStyle? style, double iconSize) {
  final fontSize = style?.fontSize ?? 14;
  final lineHeight = MediaQuery.textScalerOf(context).scale(fontSize) * (style?.height ?? 1.2);
  return math.max(0, (lineHeight - iconSize) / 2);
}

class _SugarCard extends StatelessWidget {
  final SugarCheck sugar;
  final double maxMeal;
  final bool isToday;
  const _SugarCard({required this.sugar, required this.maxMeal, required this.isToday});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final hasOverMeal = sugar.mealsOverLimit.isNotEmpty;
    final l10n = AppLocalizations.of(context);

    return SurfaceCard(
      color: hasOverMeal ? ww.warningContainer : null,
      borderColor: hasOverMeal ? ww.warningBorder : null,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResponsiveStatRow(
            leading: Text(
              l10n.todaySugarHeader,
              style: t.titleSmall?.copyWith(color: hasOverMeal ? ww.onWarningContainer : cs.onSurface),
            ),
            trailing: Text(
              isToday ? l10n.todaySugarTotal(fmt(sugar.addedSugarG)) : l10n.todaySugarTotalDay(fmt(sugar.addedSugarG)),
              style: tabularNumberStyle(
                t.titleSmall?.copyWith(color: hasOverMeal ? ww.onWarningContainer : cs.onSurface),
              ),
            ),
          ),
          if (hasOverMeal) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon căn giữa dòng chữ đầu: đệm trên = (chiều cao dòng − cỡ icon) / 2, tính cả cỡ chữ người dùng chọn.
                Padding(
                  padding: EdgeInsets.only(top: _firstLineIconInset(context, t.bodySmall, _warnIconSize)),
                  child: Icon(LucideIcons.triangleAlert, size: _warnIconSize, color: ww.onWarningContainer),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.todaySugarMealsOver(
                      fmt(maxMeal),
                      [
                        for (final a in sugar.mealsOverLimit)
                          l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams)),
                      ].join(', '),
                    ),
                    style: tabularNumberStyle(t.bodySmall?.copyWith(color: ww.onWarningContainer)),
                  ),
                ),
              ],
            ),
          ],
          if (sugar.unknownSugarFoods.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.todaySugarUnknown(sugar.unknownSugarFoods.length),
              style: t.bodySmall?.copyWith(color: hasOverMeal ? ww.onWarningContainer : cs.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

class _TwoSegmentLegend extends StatelessWidget {
  const _TwoSegmentLegend();

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: ww.foodSource, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(l10n.todayLegendFood, style: t.bodySmall),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: ww.supplementSource, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(l10n.todayLegendSupplement, style: t.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _NutrientRow extends StatelessWidget {
  final NutrientStatus status;
  final NutrientDef def;
  final bool overLimit;
  final VoidCallback onTap;

  /// Thư viện món hầu như không có số liệu chất này và tổng bằng 0: "Chưa có số liệu từ món ăn", thanh trống.
  final bool noFoodData;

  const _NutrientRow({
    required this.status,
    required this.def,
    required this.overLimit,
    required this.onTap,
    this.noFoodData = false,
  });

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

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ResponsiveStatRow(
              leading: Text(name, style: t.bodyMedium),
              trailing: Text(
                valueText,
                style: tabularNumberStyle(
                  t.bodySmall?.copyWith(
                    color: overLimit ? ww.danger : cs.onSurfaceVariant,
                    fontWeight: overLimit ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TwoSegmentProgressBar(
              foodAmount: foodAndFort,
              supplementAmount: status.supplementAmount,
              targetAmount: target?.value ?? (status.ul ?? status.totalAmount),
              overLimit: overLimit,
              semanticsLabel: l10n.todayNutrientSemantics(name, valueText),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ vượt giới hạn an toàn: một chất, chất vừa vượt gần nhất; màu đỏ (đặc tả ui-fixes-batch-1, mục 6).
class _UlBanner extends StatelessWidget {
  final UlFlag flag;
  final UlSourceSplit? split;
  final ReferencePack pack;
  final ValueChanged<String> onOpenNutrient;
  const _UlBanner({required this.flag, required this.split, required this.pack, required this.onOpenNutrient});

  static String _scope(AppLocalizations l10n, UlScope s) => switch (s) {
    UlScope.total => l10n.todayUlScopeTotal,
    UlScope.supplement => l10n.todayUlScopeSupplement,
    UlScope.synthetic => l10n.todayUlScopeSynthetic,
  };

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    // Chữ đỏ trên nền hổ phách: đạt 4,5:1 cả giao diện tối (kiểm giao diện 03/12/2026).
    final red = ww.dangerOnWarning;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final f = flag;
    final def = pack.nutrients[f.nutrientId]!;
    final nu = NutrientUnits.of(context);
    final unit = nu.unit(def);
    String n(double v) => nu.text(def.id, v);
    final grey = cs.onSurfaceVariant;
    final scope = _scope(l10n, f.scope);
    final source = ulSourceLine(l10n, split, unit, format: n);
    // ui-fixes-batch-1, mục 6: nền và viền hổ phách như thiết kế đầu (chủ dự án yêu cầu 01/12/2026), không vạch đỏ;
    // đỏ chỉ ở tiêu đề, lượng, cụm vượt.
    return SurfaceCard(
      padding: EdgeInsets.zero,
      color: ww.warningContainer,
      borderColor: ww.warningBorder,
      // Một cột nội dung: không cần cắt góc, IntrinsicHeight hay Row (phần vạch bên đã bỏ; rà soát P2-3).
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.triangleAlert, size: 18, color: red),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.nutrientUlExceeded,
                    style: t.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: red),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(def.nameVi, style: t.titleMedium)),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  l10n.todayUlAmount(n(f.amount), unit),
                  style: tabularNumberStyle(t.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: red)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.todayUlLimitPart(n(f.ul), unit),
                    style: TextStyle(color: grey),
                  ),
                  TextSpan(
                    text: l10n.todayUlExcessPart(n(f.excess), unit, f.percentOver.round()),
                    style: TextStyle(color: red, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              style: tabularNumberStyle(t.bodyMedium),
            ),
            if (f.scope != UlScope.total) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                scope.isEmpty ? scope : scope[0].toUpperCase() + scope.substring(1),
                style: t.bodySmall?.copyWith(color: grey),
              ),
            ],
            // Nguồn của lượng vượt; câu khuyên theo nguồn (đặc tả alerts-improve-1, mục A).
            if (source != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(source, style: tabularNumberStyle(t.bodySmall?.copyWith(color: grey))),
            ],
            Divider(height: AppSpacing.xl, color: ww.warningBorder),
            Text(
              ulFromFoodOnly(split) ? l10n.todayUlFoodAdvice : l10n.todayUlFooter,
              style: t.bodySmall?.copyWith(color: grey),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                // Không lề phải, mũi tên cỡ 24: mép phải thẳng hàng với mũi tên của các thẻ khác.
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                ),
                onPressed: () => onOpenNutrient(f.nutrientId),
                iconAlignment: IconAlignment.end,
                icon: const Icon(LucideIcons.chevronRight),
                label: Text(l10n.todayUlSeeDetail),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ nhắc sao lưu: chưa sao lưu hoặc lâu chưa sao lưu; "Để sau" ẩn 14 ngày.
class _BackupReminderCard extends StatelessWidget {
  const _BackupReminderCard({required this.daysSince, required this.onBackup, required this.onLater});

  final int? daysSince;
  final VoidCallback onBackup;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final days = daysSince;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: _waterIconSize / 2,
                  backgroundColor: ww.subtleSurface,
                  child: Icon(LucideIcons.cloudUpload, size: 20, color: cs.primary),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      days == null ? l10n.backupRemindNeverTitle : l10n.backupRemindDaysTitle(days),
                      style: t.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(l10n.backupRemindBody, style: t.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onLater,
                child: Text(l10n.backupRemindLater),
              ),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onBackup,
                child: Text(l10n.backupRemindAction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
