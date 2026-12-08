/// Tab Hôm nay: cảnh báo giới hạn an toàn, nhắc lịch, năng lượng và đa lượng, đường, nước, vi chất.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../../platform/perf_probe.dart';
import '../../../routing/app_router.dart';
import '../../common/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'nutrient_group_list.dart';
import 'ul_source_text.dart';
import 'water_amount_sheet.dart';
import '../../core/push_once.dart';
import 'next_dose_card.dart';
import 'reminder_cards.dart';
import 'water_card.dart';
import 'empty_today_hint_card.dart';
import 'energy_macro_card.dart';
import 'warnings_box.dart';
import 'two_segment_legend.dart';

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
            WarningsBox(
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
                  UlBanner(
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
                  SugarOverCard(sugar: r.sugar, maxMeal: pack.addedSugarMaxGramsPerMeal, isToday: isToday),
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
            AgeBumpedBanner(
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
            LateReminderCard(
              onAllow: () => unawaited(vm.openExactAlarmSettings()),
              onLater: () => unawaited(_hideLateReminderNotice()),
            ),
          ),
        // Thẻ tự thêm lề: khi ẩn (chưa tới giờ) thì không chừa chỗ.
        if (isToday && vm.todaySchedules.isNotEmpty) NextDoseCard(viewModel: vm),
        if (isToday && !hasFood && !vm.hasWater && !vm.hasWorkouts)
          gutter(
            EmptyTodayHintCard(
              onLogFood: () => context.pushOnce<void>(AppRoutes.addFood),
              onAddSupplement: () =>
                  context.pushOnce<void>(vm.hasProducts ? AppRoutes.logSupplement : AppRoutes.addProduct),
            ),
          ),
        // CONTENT: nước uống, vitamin và khoáng chất, năng lượng, các lần ghi mới nhất.
        gutter(
          ListenableBuilder(
            listenable: vm.waterChanges,
            builder: (context, _) => WaterCard(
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
        const Gutter(top: AppSpacing.sm, bottom: AppSpacing.xs, child: TwoSegmentLegend()),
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
          EnergyAndMacroCard(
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
            BackupReminderCard(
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
