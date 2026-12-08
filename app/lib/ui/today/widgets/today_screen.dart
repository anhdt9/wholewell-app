/// Tab Hôm nay: cảnh báo giới hạn an toàn, nhắc lịch, năng lượng và đa lượng, đường, nước, vi chất.
library;

import 'dart:async';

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
import '../../common/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../core/text_measure.dart';
import '../../labels.dart';
import '../../schedule/widgets/scheduled_dose_flow.dart';
import '../view_models/today_view_model.dart';
import 'nutrient_group_list.dart';
import 'tile_avatar.dart';
import 'ul_source_text.dart';
import 'water_amount_sheet.dart';
import '../../core/push_once.dart';

/// Tổng kết ngày đang xem.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.viewModel, this.recentEntries});

  final TodayViewModel viewModel;

  /// Mục "Đã ghi hôm nay" do màn chính ghép vào cuối phần nội dung (đặc tả today-diary-merge); null: không có.
  final Widget? recentEntries;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  NutrientListFilter _nutrientFilter = NutrientListFilter.all;

  /// Nhóm vi chất đang mở và phần "chất khác" đang mở: chỉ nhớ khi còn ở màn (đặc tả nutrient-groups).
  Set<String> _openGroups = const {};
  bool _othersOpen = false;

  /// Đổi bộ lọc: không lọc thì mọi nhóm đóng; lọc thì nhóm nhiều chất tự mở, chỉ hiện chất khớp.
  void _setFilter(NutrientListFilter filter) => setState(() {
    _nutrientFilter = filter;
    _openGroups = filter == NutrientListFilter.all
        ? const {}
        : {
            for (final g in _vm.nutrientGroupDefs)
              if (g.isMulti) g.id,
          };
  });

  void _toggleGroup(String id) => setState(() {
    _openGroups = _openGroups.contains(id) ? ({..._openGroups}..remove(id)) : {..._openGroups, id};
  });

  TodayViewModel get _vm => widget.viewModel;
  bool _readFailedShown = false;

  // Vừa cho phép nhắc đúng giờ trong cài đặt của máy rồi quay lại thì thẻ báo mất ngay (đặc tả exact-reminder-notice).
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_onReadState);
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_vm.refreshReminderAccess()));
    unawaited(_vm.refreshReminderAccess());
  }

  @override
  void didUpdateWidget(TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.viewModel, widget.viewModel)) return;
    oldWidget.viewModel.removeListener(_onReadState);
    widget.viewModel.addListener(_onReadState);
    unawaited(widget.viewModel.refreshReminderAccess());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _vm.removeListener(_onReadState);
    super.dispose();
  }

  /// "Để sau" ở thẻ "Nhắc giờ có thể trễ": ẩn thẻ rồi chỉ chỗ xem lại.
  Future<void> _hideLateReminderNotice() async {
    final saved = await _vm.hideLateReminderNotice();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    AppFeedback.showSnack(context, saved ? l10n.todayLateReminderHidden : l10n.saveFailedSnack);
  }

  /// Ghi nhanh [ml] nước lúc bấm (đặc tả water-quick-add); báo lượng vừa thêm và tổng của ngày, kèm Hoàn tác lần chạm
  /// này. Chạm liên tiếp thì thông báo mới thay thông báo cũ.
  Future<void> _quickAddWater(double ml) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final result = await _vm.quickAddWater(ml);
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value):
        AppFeedback.show(
          messenger,
          l10n.waterQuickAddedSnack(fmtWaterMl(value.ml), fmtWaterMl(value.dayTotalMl)),
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undoQuickWater(messenger, value))),
        );
      case Err():
        AppFeedback.show(messenger, l10n.saveFailedSnack);
    }
  }

  Future<void> _undoQuickWater(ScaffoldMessengerState messenger, WaterQuickAdd done) async {
    final l10n = AppLocalizations.of(messenger.context);
    if (await _vm.undoQuickWater(done) is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  /// ✕ của khung cảnh báo: ẩn mọi cảnh báo đang có hôm nay, báo chỗ xem lại.
  Future<void> _hideWarnings() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    await _vm.hideTodayWarnings();
    if (messenger != null) AppFeedback.show(messenger, l10n.todayAlertHidden);
  }

  /// "Khác…": nhập một lượng rồi ghi như nút nhanh.
  Future<void> _addOtherWater() async {
    final ml = await showWaterAmountSheet(context);
    if (ml != null && mounted) await _quickAddWater(ml);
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
      // Lỗi cần người dùng bấm "Thử lại": không tự đóng.
      keepOpen: true,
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

    Widget gutter(Widget child) => Gutter(bottom: AppSpacing.md, child: child);
    return ListView(
      // Danh sách vi chất trải hết bề ngang; thẻ có lề 16. Đáy chừa cho nút nổi.
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.fabClearance),
      children: [
        // Ba phần (chủ dự án chọn 08/12/2026). TOP: cảnh báo, nhắc, lần uống kế tiếp, gợi ý khi chưa ghi gì.
        // Khung "Cảnh báo hôm nay" luôn trên cùng (chủ dự án chọn 08/12/2026): mọi cảnh báo chưa đọc (mỗi chất vượt giới
        // hạn an toàn, chất vừa vượt gần nhất trước; đường bổ sung quá mức mỗi bữa). ✕ đóng cả khung, xem lại ở chuông;
        // có cảnh báo mới thì khung hiện lại với mục đó. Chỉ khi xem hôm nay (ui-fixes-batch-1, mục 7).
        if (isToday && vm.hasTodayWarnings)
          gutter(
            _WarningsBox(
              count: vm.warningUlFlags.length + (vm.sugarAlertUnseen ? 1 : 0),
              onClose: () => unawaited(_hideWarnings()),
              // Câu khuyên ghi một lần cho cả khung (rà M3 08/12/2026): có chất có phần từ bổ sung thì khuyên xem lại
              // liều, chỉ từ món ăn thì câu về món ăn.
              footer: vm.warningUlFlags.isEmpty
                  ? null
                  : vm.warningUlFlags.any((f) => !ulFromFoodOnly(vm.ulSourceSplit(f)))
                  ? l10n.todayUlFooter
                  : l10n.todayUlFoodAdvice,
              children: [
                for (final f in vm.warningUlFlags)
                  _UlBanner(
                    flag: f,
                    split: vm.ulSourceSplit(f),
                    pack: pack,
                    // Xem chi tiết: ghi đã đọc, quay lại thì mục ẩn; xem lại qua chuông (alerts-improve-1, mục D).
                    onOpenNutrient: (id) {
                      unawaited(vm.markUlSeen(id));
                      unawaited(context.pushOnce<void>(AppRoutes.nutrient(id)));
                    },
                  ),
                if (vm.sugarAlertUnseen)
                  _SugarOverCard(sugar: r.sugar, maxMeal: pack.addedSugarMaxGramsPerMeal, isToday: isToday),
              ],
            ),
          ),
        if (vm.caution) gutter(SafetyNote(message: l10n.cautionBanner)),
        if (vm.pendingDriveDelete)
          gutter(
            PendingDriveDeleteCard(
              needsReauth: vm.pendingDriveDeleteNeedsReauth,
              wrongAccount: vm.pendingDriveDeleteWrongAccount,
              onRetry: _retryPendingDelete,
              onConfirm: _confirmPendingDelete,
              onDismiss: () => vm.resolvePendingDriveDelete.execute(false),
            ),
          ),
        // "Đã hiểu" thì ẩn hẳn thẻ; xem lại qua chuông (đặc tả alerts-improve-1, mục D).
        if (activeNotices.isNotEmpty && !vm.noticesCollapsed(activeNotices))
          gutter(
            CollapsibleScheduleNote(
              items: [
                for (final g in vm.groupedScheduleNotices)
                  ScheduleNoteItem(
                    message: g.messageVi,
                    detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(g), g.timesOfDay),
                  ),
              ],
              onAcknowledge: () => vm.dismissScheduleNotices(activeNotices),
            ),
          ),
        if (bumpedAge != null)
          gutter(
            _AgeBumpedBanner(
              age: bumpedAge,
              onEdit: () async {
                final router = GoRouter.of(context);
                await vm.dismissAgeBumpedNotice();
                if (context.mounted) await router.push<void>(AppRoutes.profile);
              },
              onDismiss: vm.dismissAgeBumpedNotice,
            ),
          ),
        if (vm.showLateReminderNotice)
          gutter(
            _LateReminderCard(
              onAllow: () => unawaited(vm.openExactAlarmSettings()),
              onLater: () => unawaited(_hideLateReminderNotice()),
            ),
          ),
        // Thẻ tự thêm lề: khi ẩn (chưa tới giờ) thì không chừa chỗ.
        if (isToday && vm.todaySchedules.isNotEmpty) _NextDoseCard(viewModel: vm),
        if (isToday && !hasFood && !vm.hasWater && !vm.hasWorkouts)
          gutter(
            _EmptyTodayHintCard(
              onLogFood: () => context.pushOnce<void>(AppRoutes.addFood),
              onAddSupplement: () =>
                  context.pushOnce<void>(vm.hasProducts ? AppRoutes.logSupplement : AppRoutes.addProduct),
            ),
          ),
        // CONTENT: nước uống, vitamin và khoáng chất, năng lượng, các lần ghi mới nhất.
        gutter(
          ListenableBuilder(
            listenable: vm.waterChanges,
            builder: (context, _) => _WaterCard(
              totalMl: vm.waterTotalMl,
              hasEntries: vm.hasWater,
              // Chỉ hiện ở hôm nay (chủ dự án yêu cầu 01/12/2026).
              referenceLiters: isToday ? vm.waterReferenceLiters : null,
              isToday: isToday,
              onOpenLog: () => context.pushOnce<void>(AppRoutes.logWater),
              // Ghi nhanh chỉ cho hôm nay (đặc tả water-quick-add); ngày khác ghi qua nút Sửa như hiện nay.
              onQuickAdd: isToday ? () => unawaited(_quickAddWater(waterQuickMl)) : null,
              onOtherAmount: isToday ? () => unawaited(_addOtherWater()) : null,
            ),
          ),
        ),
        SectionHeader(l10n.todayNutrientsHeader),
        // Một hàng cuộn ngang như thẻ lọc ở Nhật ký (đặc tả diary-sort, mục C).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              for (final (filter, label) in [
                (NutrientListFilter.all, l10n.todayFilterAll),
                (NutrientListFilter.withSupplement, l10n.todayFilterWithSupplement),
                (NutrientListFilter.underTarget, cl.underTargetFilter),
                (NutrientListFilter.overLimit, l10n.todayFilterOverLimit),
              ])
                FilterChip(
                  label: Text(label),
                  selected: _nutrientFilter == filter,
                  onSelected: (_) => _setFilter(filter),
                ),
            ],
          ),
        ),
        const Gutter(top: AppSpacing.sm, bottom: AppSpacing.xs, child: _TwoSegmentLegend()),
        // Bảy nhóm hay dùng gập mở, rồi các chất còn lại (đặc tả nutrient-groups).
        Builder(
          builder: (context) {
            final groups = vm.nutrientGroupsView(_nutrientFilter);
            if (groups.isEmpty) {
              return Gutter(
                top: AppSpacing.md,
                bottom: AppSpacing.md,
                child: Text(l10n.todayFilterEmpty, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              );
            }
            return NutrientGroupList(
              view: groups,
              pack: pack,
              filter: _nutrientFilter,
              openGroups: _openGroups,
              othersOpen: _othersOpen,
              onToggleGroup: _toggleGroup,
              // Dòng gập tự giữ trạng thái khi đang hiện; chỉ nhớ để mở sẵn khi dựng lại.
              onOthersExpansionChanged: (open) => _othersOpen = open,
              onOpenNutrient: (id) => context.pushOnce<void>(AppRoutes.nutrient(id)),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        gutter(
          _EnergyAndMacroCard(
            report: r,
            labels: cl,
            hideCalories: vm.hideCalories,
            hasFood: hasFood,
            isToday: isToday,
            // Chất xơ ngay dưới carb trong thẻ (chủ dự án chọn 07/12/2026; trước đây là dòng riêng dưới vitamin và
            // khoáng chất, đặc tả fiber).
            fiber: r.nutrients.where((n) => n.nutrientId == 'fiber' && n.target != null).firstOrNull,
            onOpenFiber: () => context.pushOnce<void>(AppRoutes.nutrient('fiber')),
          ),
        ),
        // Các lần ghi mới nhất của ngày, cuối phần nội dung (đặc tả today-diary-merge); tự ẩn khi ngày chưa ghi gì.
        ?widget.recentEntries,
        // BOTTOM: "Bạn có biết", nhắc sao lưu, lưu ý cuối trang.
        if (tipRule != null)
          gutter(
            TipCard(
              text: tipRule.tipVi,
              onViewSource: () => context.pushOnce<void>(AppRoutes.sources(highlightRuleId: tipRule.id)),
              onHide: vm.hideTipForToday,
            ),
          ),
        // Nhắc sao lưu ở cuối trang, dưới các thẻ số liệu (đặc tả audit-decisions-2026-12, T1).
        if (vm.showBackupReminder)
          gutter(
            _BackupReminderCard(
              daysSince: vm.backupStatus.daysSince,
              onBackup: () => context.pushOnce<void>(AppRoutes.backup),
              onLater: () => unawaited(vm.snoozeBackupReminder()),
            ),
          ),
        Gutter(
          child: Text(l10n.todayDisclaimer, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ),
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

  // Nút và trạng thái tự đổi khi tới giờ uống, qua mốc +2 giờ, qua nửa đêm hay khi app trở lại (rà soát 03/12, L1);
  // không dựa vào việc màn được dựng lại vì lý do khác.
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
    // "Uống sớm?" (1 giờ trước giờ uống) cũng ghi ngay cho lần theo lịch (chủ dự án chọn 08/12/2026).
    final now = clock.now();
    final first = slotItems.first;
    final phase = classifyNextDosePhase(schedule: first, scheduleDay: todayStr, now: now);
    final allowed =
        phase == ScheduleWindowPhase.inWindow ||
        (phase == ScheduleWindowPhase.early && offersTakeEarly(schedule: first, scheduleDay: todayStr, now: now));
    if (dayKey(now) != todayStr || !allowed) {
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

  /// ✕ trên thẻ khi chưa tới giờ: ẩn thẻ của lần này tới giờ uống, kèm "Hoàn tác".
  Future<void> _hide(String day, int timeOfDay) async {
    final vm = widget.viewModel;
    // Giữ sẵn: thẻ ẩn ngay khi ghi xong nên `context` của thẻ không còn dùng được.
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final saved = await vm.hideUpcomingDose(day, timeOfDay);
    AppFeedback.show(
      messenger,
      saved ? l10n.todayDoseHidden(formatMinutesHhMm(timeOfDay)) : l10n.saveFailedSnack,
      action: saved
          ? SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(vm.undoHideUpcomingDose()))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final now = clock.now();
    _armTick([for (final s in vm.pendingSchedules) s.timeOfDay], now);
    final todayStr = dayKey(vm.day);
    final pending = vm.pendingSchedules;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;

    void openAll() => unawaited(context.pushOnce<void>(AppRoutes.todayDoses));

    // Hàng đầu như thẻ Nước uống: biểu tượng tròn 40 dp, hai dòng chữ; chạm mở Lần uống hôm nay (đặc tả
    // next-dose-card). Đuôi dòng là mũi tên ›, hoặc nút [action] khi lần uống ngoài khung giờ; chưa tới giờ thì có nút
    // ✕ [close] thay mũi tên.
    Widget header({
      required IconData icon,
      required Color iconColor,
      required Widget title,
      required Widget body,
      Widget? action,
      Widget? close,
      Color? textColor,
    }) => ListTile(
      // Viền nút cách mép thẻ 16 như nút "Đã uống" bên dưới; biểu tượng ✕ (nằm trong vùng chạm 48) cũng cách 16.
      contentPadding: close != null
          ? const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.xs)
          : action == null
          ? null
          : const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: TileAvatar(icon: icon, color: iconColor),
      title: title,
      subtitle: body,
      trailing: close == null
          ? action ?? const Icon(Symbols.chevron_right)
          : action == null
          ? close
          : Row(mainAxisSize: MainAxisSize.min, children: [action, close]),
      textColor: textColor,
      iconColor: textColor,
      onTap: openAll,
    );

    if (pending.isEmpty && vm.pendingAnytime.isNotEmpty) {
      // Chỉ còn lịch không giờ chưa uống: thẻ riêng, chạm mở Lần uống hôm nay, không có nút "Uống sớm?".
      return _spaced(
        Card.filled(
          margin: EdgeInsets.zero,
          color: cs.secondaryContainer,
          clipBehavior: Clip.antiAlias,
          child: header(
            icon: Symbols.pill,
            iconColor: cs.primary,
            title: Text(l10n.todayAnytimeTitle),
            body: Text(l10n.todayAnytimeBody(vm.pendingAnytime.length)),
            textColor: cs.onSecondaryContainer,
          ),
        ),
      );
    }

    if (pending.isEmpty) {
      return _spaced(
        Card.outlined(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: header(
            icon: Symbols.check_circle,
            iconColor: ww.inRange,
            title: Text(l10n.todayDosesDoneTitle),
            body: Text(l10n.todayDosesDoneBody, maxLines: 2, overflow: TextOverflow.ellipsis),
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
    final phase = classifyNextDosePhase(schedule: first, scheduleDay: todayStr, now: now);
    // Chưa tới giờ thì thẻ chỉ là gợi ý, chỉ hiện từ 1 giờ trước giờ uống, lúc mời "Uống sớm?" (chủ dự án yêu cầu
    // 07/12/2026); ẩn được bằng ✕ hoặc tắt ở Tôi → Hiển thị. Bộ hẹn giờ (`_armTick`) dựng lại thẻ đúng các mốc đó.
    final upcoming = phase == ScheduleWindowPhase.early;
    if (upcoming &&
        (!offersTakeEarly(schedule: first, scheduleDay: todayStr, now: now) ||
            vm.hidesUpcomingDose(todayStr, firstTime))) {
      return const SizedBox.shrink();
    }
    final names = [for (final s in slotItems) vm.productOf(s.productId)?.name ?? l10n.todayProductFallback(s.productId)]
        .join(', ');

    final time = formatMinutesHhMm(firstTime);
    final title = l10n.todayNextDoseAt(time);
    final inWindow = phase == ScheduleWindowPhase.inWindow;
    // Ngoài khung: quá giờ là "Đánh dấu"; trước giờ uống (thẻ chỉ hiện trong 1 giờ trước) là "Uống sớm?".
    final outsideLabel = upcoming ? l10n.todayTakeEarly : l10n.todayMark;
    // Nút viền: nút chữ trên thẻ tô trông như chữ thường (ui-dong-bo, "Nhận ra chỗ bấm được"). "Uống sớm?" ghi ngay lần
    // theo lịch; "Đánh dấu" (quá giờ) mở Lần uống hôm nay để chọn giờ đã uống.
    Widget outsideButton(String label) => OutlinedButton(
      // Lề trong 12 cố định để ở 360 dp giờ uống còn nằm một dòng cạnh nút.
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSecondaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      ),
      onPressed: upcoming ? (_busy ? null : () => _markSlotTaken(slotItems, todayStr)) : openAll,
      child: Text(label),
    );
    final close = upcoming
        ? IconButton(
            tooltip: l10n.todayHideDoseTooltip,
            icon: const Icon(Symbols.close),
            color: cs.onSecondaryContainer,
            onPressed: () => unawaited(_hide(todayStr, firstTime)),
          )
        : null;
    Widget nextDose({Widget? action}) => header(
      icon: Symbols.pill,
      iconColor: cs.primary,
      // Cả hàng đọc một câu: giờ, tên sản phẩm, chạm thì mở đâu. Nút ở đuôi đọc riêng.
      title: Text(title, style: tabularNumberStyle(null), semanticsLabel: l10n.todayNextDoseSemantics(time, names)),
      body: ExcludeSemantics(child: Text(names, maxLines: 2, overflow: TextOverflow.ellipsis)),
      action: action,
      close: close,
      textColor: cs.onSecondaryContainer,
    );

    // Thẻ cần thao tác: nền secondaryContainer. Trong khung giờ có nút chính bên dưới; ngoài khung chỉ một dòng danh
    // sách, nút viền ở đuôi. Chữ không đủ chỗ cạnh nút (chữ lớn, màn hẹp, tên dài) thì nút xuống dưới, viền thẳng lề
    // chữ (ui-dong-bo, Hôm nay).
    return _spaced(
      Card.filled(
        margin: EdgeInsets.zero,
        color: cs.secondaryContainer,
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) {
            if (!inWindow) {
              if (_fitsBeside(
                context,
                box.maxWidth,
                title: title,
                names: names,
                action: outsideLabel,
                closable: upcoming,
              )) {
                return nextDose(action: outsideButton(outsideLabel));
              }
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                nextDose(),
                if (inWindow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.md),
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _markSlotTaken(slotItems, todayStr),
                      icon: const Icon(Symbols.done_all),
                      label: Text(slotItems.length > 1 ? l10n.todayTakeAll(slotItems.length) : l10n.todayTakeOne),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: tileAvatarTextInset,
                      end: AppSpacing.lg,
                      bottom: AppSpacing.sm,
                    ),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: outsideButton(outsideLabel)),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Widget _spaced(Widget card) => Gutter(bottom: AppSpacing.md, child: card);

  /// Cạnh nút [action] (và nút ✕ khi [closable]) trong thẻ rộng [width], giờ uống còn nằm một dòng và tên sản phẩm
  /// không quá hai dòng.
  static bool _fitsBeside(
    BuildContext context,
    double width, {
    required String title,
    required String names,
    required String action,
    required bool closable,
  }) {
    final t = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final actionWidth = measureTextWidth(action, t.labelLarge, scaler: scaler, direction: direction);
    // Trừ lề trái và biểu tượng, khoảng cách 16 của `ListTile`, nút viền (lề trong 12 mỗi bên), rồi lề phải 16 hoặc
    // nút ✕ 48 với lề phải 4.
    final end = closable ? kMinInteractiveDimension + AppSpacing.xs : AppSpacing.lg;
    final room = width - tileAvatarTextInset - AppSpacing.lg - end - actionWidth - 2 * AppSpacing.md;
    return measureTextWidth(title, tabularNumberStyle(t.bodyLarge), scaler: scaler, direction: direction) <= room &&
        measureTextLines(names, t.bodyMedium, maxWidth: room, scaler: scaler, direction: direction) <= 2;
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
    return NoticeCard(
      message: l10n.todayAgeBumped(age),
      actions: [
        TextButton(onPressed: onEdit, child: Text(l10n.todayAgeBumpedEdit)),
        IconButton(tooltip: l10n.todayAgeBumpedClose, icon: const Icon(Symbols.close), onPressed: onDismiss),
      ],
    );
  }
}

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
    this.onQuickAdd,
    this.onOtherAmount,
  });

  /// "+50 ml" và "Khác…" (chỉ hôm nay); null thì không có hàng nút.
  final VoidCallback? onQuickAdd;
  final VoidCallback? onOtherAmount;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // Chữ lớn thì hai nút xuống hàng riêng, không ép tên và lượng.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;

    // Gọn (chủ dự án 07/12/2026: thẻ chiếm quá nhiều chỗ của tab): tên, lượng đã uống và hai nút ghi nhanh cùng một
    // hàng; dòng tham chiếu nhỏ bên dưới, thẳng lề chữ "Nước uống" (đặc tả water-reference). Hàng chính cao ít nhất
    // bằng nút (48 dp) cả khi không có nút, nên biểu tượng ở cùng chỗ khi đổi ngày.
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Tên nhỏ, lượng nổi hơn: vừa cả máy hẹp 360 dp cạnh hai nút.
        Text(
          l10n.todayWaterTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        AnimatedSwitcher(
          duration: Durations.short4,
          layoutBuilder: (current, previous) =>
              Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
          child: Text(
            hasEntries ? l10n.todayWaterTotal(fmtWaterMl(totalMl)) : l10n.todayWaterNone,
            key: ValueKey('${hasEntries}_${totalMl.round()}'),
            maxLines: large ? null : 1,
            overflow: large ? null : TextOverflow.ellipsis,
            style: tabularNumberStyle(t.bodyLarge?.copyWith(color: hasEntries ? cs.onSurface : cs.onSurfaceVariant)),
          ),
        ),
      ],
    );
    // Ghi nhanh: một chạm 50 ml (chạm nhiều lần thì cộng dồn), hoặc một lượng khác (đặc tả water-quick-add).
    final buttons = <Widget>[
      if (onQuickAdd case final quickAdd?) ...[
        // Nút gọn (lề trong 12 dp) để tên và lượng còn chỗ trên máy 360 dp; vùng chạm vẫn 48 dp.
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md)),
          onPressed: quickAdd,
          icon: const Icon(Symbols.add),
          label: Text(
            l10n.waterPresetMl(waterQuickMl.round()),
            semanticsLabel: l10n.waterQuickAddSemantics(waterQuickMl.round()),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm)),
          onPressed: onOtherAmount,
          child: Text(l10n.waterQuickOther),
        ),
      ],
    ];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xs),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            child: Row(
              children: [
                TileAvatar(icon: Symbols.water_drop, color: cs.primary),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: texts),
                if (!large)
                  for (final b in buttons) ...[const SizedBox(width: AppSpacing.xs), b],
              ],
            ),
          ),
        ),
        if (large && buttons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.sm),
            child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: buttons),
          ),
        // Chỉ tham khảo: không thanh, không phần trăm, không so với lượng đã uống.
        if (referenceLiters case final l?)
          Padding(
            padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.sm),
            child: Text(
              l10n.todayWaterReference(fmt(l)),
              style: tabularNumberStyle(t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
      ],
    );

    // Không mũi tên; hôm nay chạm thân thẻ vẫn mở Ghi nước đầy đủ. Ngày khác hôm nay: không chạm được, ghi nước qua nút
    // Sửa (ui-fixes-batch-2, mục 2).
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: isToday ? InkWell(onTap: onOpenLog, child: content) : content,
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
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.todayEmptyTitle, style: t.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.todayEmptyBody, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onLogFood,
                  icon: const Icon(Symbols.restaurant),
                  label: Text(l10n.todayEmptyLogFood),
                ),
                TextButton.icon(
                  onPressed: onAddSupplement,
                  icon: const Icon(Symbols.pill),
                  label: Text(l10n.todayEmptyAddSupplement),
                ),
              ],
            ),
          ],
        ),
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

  /// Chất xơ của ngày (null khi nhóm của hồ sơ không có mức): dòng cuối bảng đạm, béo, carb.
  final NutrientStatus? fiber;
  final VoidCallback onOpenFiber;

  const _EnergyAndMacroCard({
    required this.report,
    required this.labels,
    required this.hideCalories,
    required this.hasFood,
    required this.isToday,
    required this.fiber,
    required this.onOpenFiber,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final r = report;
    final eer = r.eerKcal;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final l10n = AppLocalizations.of(context);

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: _content(context, textScale, l10n, t, cs, r, eer),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    double textScale,
    AppLocalizations l10n,
    TextTheme t,
    ColorScheme cs,
    DailyReport r,
    int? eer,
  ) => Column(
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
              showTarget: false,
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StatLine(label: labels.calorieGoalLabel, value: eer == null ? l10n.todayNoValue : l10n.todayKcal(eer)),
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
        if (r.foodsMissingEnergy > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.todayMissingEnergy(r.foodsMissingEnergy),
            style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
        const Divider(height: AppSpacing.xl),
      ],
      Text(l10n.todayMacroHeader, style: t.titleMedium),
      const SizedBox(height: AppSpacing.md),
      if (!hasFood)
        Text(
          isToday ? l10n.todayNoFood : l10n.todayNoFoodDay,
          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        )
      // Có món chưa nhập đủ số: không đánh giá tỷ lệ, chỉ nói lý do (đặc tả audit-ux-2026-12-04, mục 3).
      else if (r.macroRatioNotComputed != null)
        Text(l10n.todayMacroNotRated(r.foodsMissingMacros), style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant))
      else
        _MacroShareSection(
          macros: r.macros,
          // Chất xơ là một phần của carb: dòng thứ tư của bảng, theo gam so với mức ước tính (chủ dự án chọn 07/12/2026).
          fiber: switch (fiber) {
            NutrientStatus(:final totalAmount, target: final t?) => _FiberLine(
              grams: totalAmount,
              target: t.value,
              onTap: onOpenFiber,
            ),
            _ => null,
          },
        ),
    ],
  );
}

/// Chất xơ trong bảng đạm, béo, carb: số gam trong ngày so với mức ước tính (không có tỷ lệ năng lượng, không vào thanh
/// "Năng lượng đến từ"); chạm mở Chi tiết chất.
class _FiberLine {
  const _FiberLine({required this.grams, required this.target, required this.onTap});

  final double grams;
  final double target;
  final VoidCallback onTap;

  bool get met => grams >= target;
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
/// Chỉ dựng khi tỷ lệ được đánh giá (`DailyReport.macroRatioNotComputed` là null), nên phần trăm luôn có.
class _MacroShareSection extends StatelessWidget {
  final List<MacroShare> macros;
  final _FiberLine? fiber;
  const _MacroShareSection({required this.macros, this.fiber});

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
    int pctOf(String id) => macros.where((m) => m.macro == id).firstOrNull?.percentEnergy?.round() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MacroShareBar(
          segments: [
            for (final m in sorted)
              ShareSegment(fraction: m.percentEnergy! / 100, color: style(m.macro).$1, pattern: style(m.macro).$2),
          ],
          semanticsLabel: l10n.todayMacroBarSemantics(pctOf('protein'), pctOf('fat'), pctOf('carbohydrate')),
        ),
        const SizedBox(height: AppSpacing.md),
        _MacroTable(shares: sorted, swatch: style, fiber: fiber),
      ],
    );
  }
}

/// Đạm, béo, carb: mỗi nhóm một dòng, chia cột ô màu và tên · phần trăm · khoảng khuyến nghị · trạng thái;
/// chữ lớn (> 130%) thì mỗi nhóm hai dòng (ui-fixes-batch-2, mục 5).
class _MacroTable extends StatelessWidget {
  final List<MacroShare> shares;
  final (Color, BarPattern) Function(String macro) swatch;

  /// Dòng chất xơ ở cuối (cùng cột tên, lượng, mức, trạng thái); null thì không có.
  final _FiberLine? fiber;
  const _MacroTable({required this.shares, required this.swatch, this.fiber});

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
    String fiberSemantics(_FiberLine f) => l10n.todayFiberSemantics(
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
    Widget fiberValue(_FiberLine f) => Text(
      // Gam nguyên (vd. "3 g", không "2,54 g"): số lẻ làm cột lượng rộng ra, chữ trạng thái xuống dòng ở 360 dp.
      l10n.todayFiberGrams(fmt(f.grams.roundToDouble())),
      textAlign: TextAlign.right,
      style: tabularNumberStyle(t.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
    );
    Widget fiberStatusLabel(_FiberLine f) => _StatusLabel(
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
    Widget fiberCell(_FiberLine f, Widget child) => quiet(TableRowInkWell(onTap: f.onTap, child: child));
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
class _SugarOverCard extends StatelessWidget {
  const _SugarOverCard({required this.sugar, required this.maxMeal, required this.isToday});

  final SugarCheck sugar;
  final double maxMeal;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final fg = context.wwColors.onWarningContainer;
    final l10n = AppLocalizations.of(context);
    final small = t.bodySmall?.copyWith(color: fg);
    return NoticeCard(
      tone: NoticeTone.warning,
      title: l10n.todaySugarHeader,
      children: [
        Text(
          isToday ? l10n.todaySugarTotal(fmt(sugar.addedSugarG)) : l10n.todaySugarTotalDay(fmt(sugar.addedSugarG)),
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w500)),
        ),
        Text(
          l10n.todaySugarMealsOver(
            fmt(maxMeal),
            [for (final a in sugar.mealsOverLimit) l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams))]
                .join(', '),
          ),
          style: tabularNumberStyle(small),
        ),
        if (sugar.unknownSugarFoods.isNotEmpty)
          Text(l10n.todaySugarUnknown(sugar.unknownSugarFoods.length), style: small),
      ],
    );
  }
}

/// Khung "Cảnh báo hôm nay": tiêu đề, số cảnh báo, ✕ đóng cả khung; bên trong là từng thẻ cảnh báo.
class _WarningsBox extends StatelessWidget {
  const _WarningsBox({required this.count, required this.onClose, required this.children, this.footer});

  final int count;
  final VoidCallback onClose;
  final List<Widget> children;

  /// Câu khuyên chung ở cuối khung; null: không có.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ww = context.wwColors;
    final fg = ww.onWarningContainer;
    // Một thẻ cảnh báo duy nhất (M3 không lồng card, rà soát 08/12/2026): các mục bên trong cùng nền nên phẳng, ngăn
    // nhau bằng đường kẻ mảnh.
    return Card.filled(
      margin: EdgeInsets.zero,
      color: ww.warningContainer,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.lg, AppSpacing.xs, AppSpacing.xs, 0),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.todayWarningsTitle(count), style: t.titleSmall?.copyWith(color: fg)),
                  ),
                ),
                IconButton(
                  tooltip: l10n.todayAlertHideTooltip,
                  icon: const Icon(Symbols.close),
                  color: fg,
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          for (final (i, c) in children.indexed) ...[
            if (i > 0)
              Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg, color: fg.withValues(alpha: 0.2)),
            c,
          ],
          if (footer case final text?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
              child: Text(text, style: t.bodySmall?.copyWith(color: fg)),
            ),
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
            const SizedBox(width: AppSpacing.sm),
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
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.todayLegendSupplement, style: t.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// Thẻ vượt giới hạn an toàn: một chất, chất vừa vượt gần nhất; thẻ cảnh báo, đỏ ở tiêu đề, lượng, cụm vượt (đặc tả
/// ui-fixes-batch-1, mục 6; ui-dong-bo).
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
    final red = ww.scheme.error;
    final fg = ww.onWarningContainer;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final f = flag;
    final def = pack.nutrients[f.nutrientId]!;
    final nu = NutrientUnits.of(context);
    final unit = nu.unit(def);
    String n(double v) => nu.text(def.id, v);
    final scope = _scope(l10n, f.scope);
    final source = ulSourceLine(l10n, split, unit, format: n);
    final note = t.bodySmall?.copyWith(color: fg);
    return NoticeCard(
      tone: NoticeTone.warning,
      accentColor: red,
      actions: [
        TextButton.icon(
          onPressed: () => onOpenNutrient(f.nutrientId),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Symbols.chevron_right),
          label: Text(l10n.todayUlSeeDetail),
        ),
      ],
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(def.nameVi, style: t.titleMedium?.copyWith(color: fg)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.todayUlAmount(n(f.amount), unit), style: tabularNumberStyle(t.titleMedium?.copyWith(color: red))),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: l10n.todayUlLimitPart(n(f.ul), unit)),
              TextSpan(
                text: l10n.todayUlExcessPart(n(f.excess), unit, f.percentOver.round()),
                style: TextStyle(color: red, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
        ),
        if (f.scope != UlScope.total) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(scope.isEmpty ? scope : scope[0].toUpperCase() + scope.substring(1), style: note),
        ],
        // Nguồn của lượng vượt; câu khuyên theo nguồn (đặc tả alerts-improve-1, mục A).
        if (source != null) ...[const SizedBox(height: AppSpacing.xs), Text(source, style: tabularNumberStyle(note))],
      ],
    );
  }
}

/// Nhắc giờ có thể trễ vì máy chưa cho đặt báo thức chính xác (đặc tả exact-reminder-notice). Không dùng màu cảnh báo
/// để không tranh chỗ với thẻ vượt giới hạn an toàn.
class _LateReminderCard extends StatelessWidget {
  const _LateReminderCard({required this.onAllow, required this.onLater});

  final VoidCallback onAllow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ReminderCard(
      icon: Symbols.schedule,
      title: l10n.todayLateReminderTitle,
      body: l10n.todayLateReminderBody,
      actions: [
        TextButton(onPressed: onLater, child: Text(l10n.todayLateReminderLater)),
        TextButton(onPressed: onAllow, child: Text(l10n.remindersAllowExact)),
      ],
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
    final days = daysSince;
    return _ReminderCard(
      icon: Symbols.cloud_upload,
      title: days == null ? l10n.backupRemindNeverTitle : l10n.backupRemindDaysTitle(days),
      body: l10n.backupRemindBody,
      actions: [
        TextButton(onPressed: onLater, child: Text(l10n.backupRemindLater)),
        TextButton(onPressed: onBackup, child: Text(l10n.backupRemindAction)),
      ],
    );
  }
}

/// Thẻ viền nhắc một việc nên làm: biểu tượng tròn, tiêu đề, nội dung, các nút chữ canh phải (không đủ chỗ trên một
/// hàng thì xếp dọc).
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.icon, required this.title, required this.body, required this.actions});

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: ExcludeSemantics(
            child: TileAvatar(icon: icon, color: Theme.of(context).colorScheme.primary),
          ),
          title: Text(title),
          subtitle: Text(body),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.xs),
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            children: actions,
          ),
        ),
      ],
    ),
  );
}
