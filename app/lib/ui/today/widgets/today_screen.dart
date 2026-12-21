/// Tab Hôm nay: cảnh báo giới hạn an toàn, nhắc lịch, năng lượng và đa lượng, đường, nước, vi chất.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart' show WaterRecord, WaterSlot, dayKey;
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../../platform/perf_probe.dart';
import '../../../routing/app_router.dart';
import '../../common/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'nutrient_section.dart';
import 'ul_source_text.dart';
import 'water_amount_sheet.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import 'next_dose_card.dart';
import 'workout_plan_card.dart';
import 'reminder_cards.dart';
import 'water_card.dart';
import 'activity_week_card.dart';
import 'energy_macro_card.dart';
import '../../common/ul_flag_views.dart';
import '../../common/warnings_box.dart';
import 'sugar_over_row.dart';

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

  /// "Đã uống" trên thẻ Nước (đặc tả water-schedule): ghi lượng của giờ đang tới; báo như ghi nhanh, kèm Hoàn tác.
  bool _takingWater = false;

  Future<void> _takeWaterSlot(WaterSlot slot) async {
    if (_takingWater) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final before = _vm.waterTotalMl;
    setState(() => _takingWater = true);
    final result = await _vm.takeWaterSlot(slot);
    if (mounted) setState(() => _takingWater = false);
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value?):
        AppFeedback.show(
          messenger,
          l10n.waterQuickAddedSnack(fmtWaterMl(value.ml), fmtWaterMl(before + value.ml)),
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undoWaterSlot(messenger, value))),
        );
      case Ok():
        break;
      case Err():
        AppFeedback.show(messenger, l10n.saveFailedSnack);
    }
  }

  Future<void> _undoWaterSlot(ScaffoldMessengerState messenger, WaterRecord record) async {
    final l10n = AppLocalizations.of(messenger.context);
    if (await _vm.undoWaterSlot(record) is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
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

  /// Thẻ Năng lượng đã dựng lần trước và đầu vào của nó: cài đặt, lịch, danh mục đổi mà báo cáo không tính lại thì trả
  /// đúng widget cũ, Flutter bỏ qua cả thẻ (đặc tả today-screen-refactor).
  Object? _energyKey;
  Widget? _energy;

  Widget _energyCard(
    BuildContext context,
    DailyReport r,
    CautionLabels cl, {
    required bool hasFood,
    required bool isToday,
  }) {
    final key = (
      r,
      _vm.caution,
      _vm.hideCalories,
      hasFood,
      isToday,
      _vm.macroTableExpanded,
      _vm.workoutsMissingKcal,
      _vm.hasWorkoutWithKcal,
      AppLocalizations.of(context),
    );
    if (key == _energyKey && _energy != null) return _energy!;
    _energyKey = key;
    return _energy = Gutter(
      bottom: AppSpacing.md,
      child: EnergyAndMacroCard(
        report: r,
        labels: cl,
        hideCalories: _vm.hideCalories,
        hasFood: hasFood,
        isToday: isToday,
        macroTableExpanded: _vm.macroTableExpanded,
        onToggleMacroTable: _vm.toggleMacroTable,
        workoutsMissingKcal: _vm.workoutsMissingKcal,
        hasWorkoutWithKcal: _vm.hasWorkoutWithKcal,
        // Chất xơ ngay dưới carb trong thẻ (chủ dự án chọn 07/12/2026; trước đây là dòng riêng dưới vitamin và
        // khoáng chất, đặc tả fiber).
        fiber: r.nutrients.where((n) => n.nutrientId == 'fiber' && n.target != null).firstOrNull,
        onOpenFiber: () => context.pushOnce<void>(AppRoutes.nutrient('fiber')),
      ),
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

  /// Ngày của [_lastBody] (`dayKey`).
  String? _lastBodyDay;

  Widget _build(BuildContext context) {
    final day = dayKey(_vm.day);
    final sameDay = _lastBody != null && _lastBodyDay == day;
    // Ngày mới đọc lỗi: báo lỗi kèm "Thử lại" thay vì giữ nội dung ngày cũ (rà soát luồng 21/12, mục 2).
    if (_vm.loadFailed && !sameDay) {
      final l10n = AppLocalizations.of(context);
      return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: _vm.retryRead);
    }
    final Widget body;
    if (_vm.loaded) {
      _lastBodyDay = day;
      body = _lastBody = _buildLoaded(context);
    } else {
      final last = _lastBody;
      if (last == null) return const DelayedProgress();
      body = last;
    }
    // Ngày mới đang tải: giữ nội dung cũ cho khỏi nhảy, nhưng không bấm được, vì nút của ngày cũ (ghi nhanh nước, đánh
    // dấu lần uống…) sẽ ghi nhầm ngày. Luôn bọc để đổi ngày không dựng lại cây (giữ vị trí cuộn).
    return IgnorePointer(ignoring: !sameDay && !_vm.loaded, child: body);
  }

  Widget _buildLoaded(BuildContext context) {
    final vm = _vm;
    final r = vm.report;
    if (r == null) return const SizedBox.shrink();
    // Mốc đo khởi động: khung hình đầu có số liệu thật của ngày (chỉ bản profile, chỉ một lần; rà soát P1-6, L4).
    PerfProbe.markTodayReadyAfterNextFrame();
    final l10n = AppLocalizations.of(context);
    final pack = vm.pack;
    final hasFood = vm.hasIntake;
    final cl = CautionLabels(l10n, caution: vm.caution);
    final bumpedAge = vm.ageBumpedNotice;
    final isToday = vm.viewingToday;

    final combinedFlags = vm.ulFlags;
    final activeNotices = vm.scheduleNotices;
    final tipRule = vm.tipRule(hasUlWarnings: combinedFlags.isNotEmpty);
    final planCard = isToday && vm.showPlanCard ? vm.planCard : null;

    Widget gutter(Widget child) => Gutter(bottom: AppSpacing.md, child: child);
    final rows = <(Key, Widget Function())>[
      // Ba phần (chủ dự án chọn 08/12/2026). TOP: cảnh báo, nhắc, lần uống kế tiếp. Ngày chưa ghi gì không có thẻ gợi
      // ý riêng, ghi bằng nút Ghi (chủ dự án bỏ thẻ "Chưa có mục nào hôm nay" 09/12/2026).
      // Khung "Cảnh báo hôm nay" luôn trên cùng (chủ dự án chọn 08/12/2026): mọi cảnh báo chưa đọc (mỗi chất vượt giới
      // hạn an toàn, chất vừa vượt gần nhất trước; đường bổ sung quá mức mỗi bữa). ✕ đóng cả khung, xem lại ở chuông;
      // có cảnh báo mới thì khung hiện lại với mục đó. Chỉ khi xem hôm nay (ui-fixes-batch-1, mục 7).
      if (isToday && vm.hasTodayWarnings)
        (
          const ValueKey('today-row-warnings'),
          () => gutter(
            WarningsBox(
              title: l10n.todayWarningsTitle(vm.warningUlFlags.length + (vm.sugarAlertUnseen ? 1 : 0)),
              danger: vm.warningUlFlags.isNotEmpty,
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
                  UlFlagRow(
                    key: ValueKey('ul-warning-${f.nutrientId}'),
                    flag: f,
                    pack: pack,
                    tapHint: l10n.todayUlSeeDetail,
                    // Chạm cả mục (đặc tả today-compact, phần 1): ghi đã đọc, quay lại thì mục ẩn; xem lại qua chuông
                    // (alerts-improve-1, mục D).
                    onTap: () {
                      unawaited(vm.markUlSeen(f.nutrientId));
                      unawaited(context.pushOnce<void>(AppRoutes.nutrient(f.nutrientId)));
                    },
                  ),
                if (vm.sugarAlertUnseen)
                  SugarOverRow(sugar: r.sugar, maxMeal: pack.addedSugarMaxGramsPerMeal, isToday: isToday),
              ],
            ),
          ),
        ),
      if (vm.caution) (const ValueKey('today-row-caution'), () => gutter(SafetyNote(message: l10n.cautionBanner))),
      if (vm.pendingDriveDelete)
        (
          const ValueKey('today-row-drive-delete'),
          () => gutter(
            PendingDriveDeleteCard(
              needsReauth: vm.pendingDriveDeleteNeedsReauth,
              wrongAccount: vm.pendingDriveDeleteWrongAccount,
              onRetry: _retryPendingDelete,
              onConfirm: _confirmPendingDelete,
              onDismiss: () => vm.resolvePendingDriveDelete.execute(false),
            ),
          ),
        ),
      // "Đã hiểu" thì ẩn hẳn thẻ; xem lại qua chuông (đặc tả alerts-improve-1, mục D).
      if (activeNotices.isNotEmpty && !vm.noticesCollapsed(activeNotices))
        (
          const ValueKey('today-row-schedule-notes'),
          () => gutter(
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
        ),
      if (bumpedAge != null)
        (
          const ValueKey('today-row-age-bumped'),
          () => gutter(
            AgeBumpedBanner(
              age: bumpedAge,
              onEdit: () async {
                await vm.dismissAgeBumpedNotice();
                if (context.mounted) await context.pushOnce<void>(AppRoutes.profile);
              },
              onDismiss: vm.dismissAgeBumpedNotice,
            ),
          ),
        ),
      if (vm.showLateReminderNotice)
        (
          const ValueKey('today-row-late-reminder'),
          () => gutter(
            LateReminderCard(
              onAllow: () => unawaited(vm.openExactAlarmSettings()),
              onLater: () => unawaited(_hideLateReminderNotice()),
            ),
          ),
        ),
      // Thẻ tự thêm lề: khi ẩn (chưa tới giờ) thì không chừa chỗ.
      if (isToday && vm.todaySchedules.isNotEmpty)
        (const ValueKey('today-row-next-dose'), () => NextDoseCard(viewModel: vm)),
      // Buổi tập theo lịch (thiết kế planner, đợt 4): chỉ hôm nay, còn buổi chưa đánh dấu; tắt ở Tôi → Hiển thị.
      if (planCard != null)
        (
          ValueKey(('today-row-plan', planCard.session.ref)),
          () => WorkoutPlanCard(
            key: ValueKey(planCard.session.ref),
            viewModel: vm,
            session: planCard.session,
            others: planCard.others,
          ),
        ),
      // CONTENT: nước uống, vitamin và khoáng chất, năng lượng, các lần ghi mới nhất. Thẻ Nước và thẻ Năng lượng tắt
      // được ở Tôi → Hiển thị (đặc tả today-compact, phần 4).
      if (vm.showWaterCard)
        (
          const ValueKey('today-row-water'),
          () => gutter(
            _WaterCardTicker(
              viewModel: vm,
              enabled: isToday,
              builder: (context, now) {
                // Thời gian biểu uống nước (chỉ hôm nay): đuôi "Lần tới …" hay "Đã uống …/…", giờ đang tới có "Đã uống".
                final plan = isToday ? vm.waterPlan(now) : null;
                final next = plan?.next;
                final due = plan?.due;
                return WaterCard(
                  totalMl: vm.waterTotalMl,
                  hasEntries: vm.hasWater,
                  // Chỉ hiện ở hôm nay (chủ dự án yêu cầu 01/12/2026).
                  referenceLiters: isToday ? vm.waterReferenceLiters : null,
                  isToday: isToday,
                  onOpen: () => context.pushOnce<void>(AppRoutes.waterSchedule),
                  tail: plan == null
                      ? null
                      : next != null
                      ? l10n.waterNextAt(formatMinutesHhMm(next))
                      : l10n.waterTakenCount(plan.taken, plan.total),
                  due: due == null
                      ? null
                      : WaterCardDue(
                          time: formatMinutesHhMm(due.timeOfDay),
                          ml: fmtWaterMl(due.ml),
                          onTake: () => unawaited(_takeWaterSlot(due)),
                          busy: _takingWater,
                        ),
                  // Ghi nhanh chỉ cho hôm nay (đặc tả water-quick-add); ngày khác ghi qua nút Sửa như hiện nay.
                  onQuickAdd: isToday ? () => unawaited(_quickAddWater(waterQuickMl)) : null,
                  onOtherAmount: isToday ? () => unawaited(_addOtherWater()) : null,
                );
              },
            ),
          ),
        ),
      // Vi chất: bộ lọc và nhóm mở là trạng thái riêng của phần này (đặc tả today-screen-refactor).
      // Key cố định + findChildIndexCallback: thẻ phía trên ẩn hay hiện làm đổi vị trí; giữ nguyên bộ lọc, nhóm mở.
      (
        const ValueKey('today-row-nutrients'),
        () => TodayNutrientSection(key: const ValueKey('today-nutrients'), viewModel: vm),
      ),
      (const ValueKey('today-row-energy-gap'), () => const SizedBox(height: AppSpacing.md)),
      if (vm.showEnergyCard)
        (const ValueKey('today-row-energy'), () => _energyCard(context, r, cl, hasFood: hasFood, isToday: isToday)),
      // Vận động tuần này (đặc tả activity-weekly): mặc định tắt với người đã cài; đọc lỗi thì ẩn thẻ.
      if (vm.showActivityCard && (vm.activityLoading || vm.activityWeek != null))
        (
          const ValueKey('today-row-activity'),
          () => Gutter(
            bottom: AppSpacing.md,
            child: ActivityWeekCard(
              week: vm.activityWeek,
              isThisWeek: vm.activityIsThisWeek,
              onOpen: () => context.pushOnce<void>(AppRoutes.activity),
            ),
          ),
        ),
      // Các lần ghi mới nhất của ngày, cuối phần nội dung (đặc tả today-diary-merge); tự ẩn khi ngày chưa ghi gì.
      if (widget.recentEntries case final recent?) (const ValueKey('today-row-recent'), () => recent),
      // BOTTOM: "Bạn có biết", nhắc sao lưu, lưu ý cuối trang.
      if (tipRule != null)
        (
          const ValueKey('today-row-tip'),
          () => gutter(
            TipCard(
              text: tipRule.tipVi,
              onViewSource: () => context.pushOnce<void>(AppRoutes.sources(highlightRuleId: tipRule.id)),
              onHide: vm.hideTipForToday,
            ),
          ),
        ),
      // Nhắc sao lưu ở cuối trang, dưới các thẻ số liệu (đặc tả audit-decisions-2026-12, T1).
      if (vm.showBackupReminder)
        (
          const ValueKey('today-row-backup'),
          () => gutter(
            BackupReminderCard(
              daysSince: vm.backupStatus.daysSince,
              onBackup: () => context.pushOnce<void>(AppRoutes.backup),
              onLater: () => unawaited(vm.snoozeBackupReminder()),
            ),
          ),
        ),
      // Lưu ý cuối trang hai dòng, tên nguồn đầy đủ ở màn Nguồn số liệu (rà mật độ 09/12/2026, D6).
      (
        const ValueKey('today-row-disclaimer'),
        () => _Disclaimer(
          text: l10n.todayDisclaimer,
          sourcesLabel: l10n.todayDisclaimerSources,
          onOpenSources: () => context.pushOnce<void>(AppRoutes.sources()),
        ),
      ),
    ];
    final rowIndex = {for (var i = 0; i < rows.length; i++) rows[i].$1: i};

    return ListView.custom(
      // Danh sách vi chất trải hết bề ngang; thẻ có lề 16. Đầu danh sách 8 như tab Bổ sung (rà mật độ 09/12/2026, D1).
      // Đáy chừa thanh tab nổi của màn chính (tính trong MediaQuery, thiết kế floating-nav); nút tròn cùng hàng với thanh.
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
      childrenDelegate: SliverChildBuilderDelegate(
        (context, i) {
          final (key, build) = rows[i];
          return KeyedSubtree(key: key, child: build());
        },
        childCount: rows.length,
        findChildIndexCallback: (key) => rowIndex[key],
      ),
    );
  }
}

/// Câu lưu ý cuối trang và nút "Nguồn số liệu ›" trên cùng một hàng; chữ từ 130% trở lên thì nút xuống dưới, căn phải.
/// Nút chữ thường, dấu › trong chữ như "Xem nguồn ›" của thẻ "Bạn có biết": hẹp hơn nút có biểu tượng, nên ở 360 dp câu
/// lưu ý gọn trong hai dòng.
/// Dựng lại thẻ Nước khi nước hay thời gian biểu uống nước đổi, và ở mốc đổi pha của giờ uống nước (đúng giờ, 2 giờ
/// sau, nửa đêm) khi đang xem hôm nay và thời gian biểu đang bật.
class _WaterCardTicker extends StatefulWidget {
  const _WaterCardTicker({required this.viewModel, required this.enabled, required this.builder});

  final TodayViewModel viewModel;
  final bool enabled;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<_WaterCardTicker> createState() => _WaterCardTickerState();
}

class _WaterCardTickerState extends State<_WaterCardTicker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.viewModel.waterChanges.addListener(_changed);
    _arm();
  }

  @override
  void didUpdateWidget(_WaterCardTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) {
      oldWidget.viewModel.waterChanges.removeListener(_changed);
      widget.viewModel.waterChanges.addListener(_changed);
    }
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.viewModel.waterChanges.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    _timer = null;
    final now = clock.now();
    if (!widget.enabled || widget.viewModel.waterPlan(now) == null) return;
    final wait = widget.viewModel.nextWaterPhaseChange(now).difference(now);
    _timer = Timer(wait.isNegative ? Duration.zero : wait + const Duration(milliseconds: 50), () {
      if (mounted) widget.viewModel.tickWater();
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, clock.now());
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.text, required this.sourcesLabel, required this.onOpenSources});

  final String text;
  final String sourcesLabel;
  final VoidCallback onOpenSources;

  @override
  Widget build(BuildContext context) {
    final note = Text(text, style: context.noteText);
    final button = TextButton(
      onPressed: onOpenSources,
      child: Text('$sourcesLabel ›', semanticsLabel: sourcesLabel),
    );
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return Padding(
      // Lề phải 8 như nút "Xem tất cả" của mục "Đã ghi hôm nay" ngay phía trên.
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.sm),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  child: note,
                ),
                Align(alignment: AlignmentDirectional.centerEnd, child: button),
              ],
            )
          : Row(
              children: [
                Expanded(child: note),
                button,
              ],
            ),
    );
  }
}
