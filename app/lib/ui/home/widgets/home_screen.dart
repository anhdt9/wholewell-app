import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/log_sheet.dart';
import '../../design_system/tokens.dart';
import '../../diary/view_models/diary_view_model.dart';
import '../../diary/widgets/diary_recent_section.dart';
import '../../diary/widgets/diary_screen.dart';
import '../../me/view_models/me_view_model.dart';
import '../../me/widgets/me_screen.dart';
import '../../supplements/view_models/supplements_view_model.dart';
import '../../supplements/widgets/supplements_screen.dart';
import '../../today/view_models/today_view_model.dart';
import '../../today/widgets/today_alerts_sheet.dart';
import '../../today/widgets/today_screen.dart';
import '../../core/push_once.dart';
import '../../core/text_measure.dart';
import '../../../routing/app_router.dart';

/// Khung màn chính (route `/`): 4 tab, nút đổi ngày (Hôm nay, Nhật ký), nút Ghi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.meViewModel,
    required this.diaryViewModel,
    required this.supplementsViewModel,
    required this.todayViewModel,
    this.ulAlertRequests,
    this.supplementsRequests,
  });

  /// ViewModel của tab Tôi, do builder của route `/` tạo (PR 6.1).
  final MeViewModel meViewModel;

  /// ViewModel của tab Nhật ký, do builder của route `/` tạo (PR 6.4).
  final DiaryViewModel diaryViewModel;

  /// Tab Bổ sung; chỉ nghe khi tab mở.
  final SupplementsViewModel supplementsViewModel;

  /// Tab Hôm nay và nút đổi ngày (PR 6.8d).
  final TodayViewModel todayViewModel;

  /// Bắn khi cần mở bảng cảnh báo hôm nay (`AppCoordinator`, khi chạm thông báo vượt giới hạn); null khi không có.
  final Listenable? ulAlertRequests;

  /// Bắn khi cần mở tab Bổ sung (`AppCoordinator`, khi chạm thông báo "Có sản phẩm sắp hết"); null khi không có.
  final Listenable? supplementsRequests;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Nút nổi thu thành nút tròn khi cuộn xuống (đặc tả ui-dong-bo).
  final _fab = FabExtension();

  /// Thanh cuộn của từng tab: chạm lại tab đang mở thì cuộn lên đầu.
  final _scrolls = List.generate(4, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    widget.ulAlertRequests?.addListener(_onUlAlertRequest);
    widget.supplementsRequests?.addListener(_onSupplementsRequest);
  }

  void _onSupplementsRequest() {
    if (mounted) _selectTab(2);
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (!identical(old.supplementsRequests, widget.supplementsRequests)) {
      old.supplementsRequests?.removeListener(_onSupplementsRequest);
      widget.supplementsRequests?.addListener(_onSupplementsRequest);
    }
    if (!identical(old.ulAlertRequests, widget.ulAlertRequests)) {
      old.ulAlertRequests?.removeListener(_onUlAlertRequest);
      widget.ulAlertRequests?.addListener(_onUlAlertRequest);
    }
  }

  /// Đang chờ dữ liệu hôm nay để mở bảng cảnh báo.
  bool _alertsPending = false;

  /// Về tab Hôm nay, xem hôm nay, rồi mở bảng cảnh báo khi đã đọc xong.
  void _onUlAlertRequest() {
    if (!mounted) return;
    final today = widget.todayViewModel;
    _selectTab(0);
    today.resetToToday();
    if (_alertsPending) return;
    _alertsPending = true;
    today.addListener(_openPendingAlerts);
    _openPendingAlerts();
  }

  void _openPendingAlerts() {
    final today = widget.todayViewModel;
    if (!_alertsPending || !mounted || !today.alertsLoaded) return;
    _alertsPending = false;
    today.removeListener(_openPendingAlerts);
    // Có thể đang giữa một lần dựng khung hình: mở bảng sau khung hình đó.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) unawaited(showTodayAlertsSheet(context, today));
      })
      ..ensureVisualUpdate();
  }

  /// Mọi lần đổi tab đi qua đây. Sang hoặc rời Bổ sung, Tôi (2, 3) thì ngày đang xem về hôm nay, để màn mở từ hai tab
  /// này không ghi vào ngày cũ; giữa Hôm nay và Nhật ký thì giữ ngày (đặc tả tab-return-today).
  void _selectTab(int i) {
    if (i == _tab) return;
    if (i >= 2 || _tab >= 2) widget.todayViewModel.resetToToday();
    _fab.value = true;
    setState(() => _tab = i);
  }

  /// Chạm mục trên thanh điều hướng. Chạm lại tab đang mở: cuộn lên đầu; ở Hôm nay đang xem ngày khác thì về hôm nay.
  void _onDestination(int i) {
    final today = widget.todayViewModel;
    if (i == _tab) {
      if (i == 0 && !today.viewingToday) {
        unawaited(HapticFeedback.selectionClick());
        today.resetToToday();
      }
      final scroll = _scrolls[i];
      if (scroll.hasClients) {
        scroll.animateTo(0, duration: Durations.medium2, curve: Curves.easeInOutCubicEmphasized);
      }
      _fab.value = true;
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    _selectTab(i);
  }

  @override
  void dispose() {
    widget.ulAlertRequests?.removeListener(_onUlAlertRequest);
    widget.supplementsRequests?.removeListener(_onSupplementsRequest);
    widget.todayViewModel.removeListener(_openPendingAlerts);
    _fab.dispose();
    for (final c in _scrolls) {
      c.dispose();
    }
    super.dispose();
  }

  /// Tab đã mở ít nhất một lần: dựng ở lần mở đầu rồi giữ (vị trí cuộn, trạng thái) khi đổi tab; tab ẩn không vẽ, không
  /// chạy hiệu ứng (rà soát chất lượng 02/12/2026, P1-5).
  final _visited = <int>{0};

  Widget _page(int i) => switch (i) {
    0 => TodayScreen(
      viewModel: widget.todayViewModel,
      recentEntries: DiaryRecentSection(
        viewModel: widget.diaryViewModel,
        onOpenAll: () => context.pushOnce<void>(AppRoutes.diary),
      ),
    ),
    1 => DiaryScreen(viewModel: widget.diaryViewModel),
    2 => SupplementsScreen(viewModel: widget.supplementsViewModel),
    _ => MeScreen(viewModel: widget.meViewModel),
  };

  /// Chỉ thanh trên cùng và nút Ghi nghe [HomeScreen.todayViewModel]; thân các tab tự nghe ViewModel của mình.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = widget.todayViewModel;
    _visited.add(_tab);
    // Nút Quay lại ở tab khác thì về Hôm nay; ở Hôm nay thì thoát app như mặc định (đặc tả audit-ux-2026-12, mục B).
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _selectTab(0);
      },
      child: _scaffold(context, l10n, today),
    );
  }

  Widget _scaffold(BuildContext context, AppLocalizations l10n, TodayViewModel today) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _tab < 2
            ? ListenableBuilder(listenable: today, builder: (context, _) => _dateBar(context, today))
            : AppBar(key: ValueKey(_tab), title: Text(_tab == 2 ? l10n.homeTabSupplements : l10n.homeTabMe)),
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _fab.handle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < 4; i++)
              if (_visited.contains(i))
                Offstage(
                  key: ValueKey(i),
                  offstage: i != _tab,
                  child: TickerMode(
                    enabled: i == _tab,
                    child: PrimaryScrollController(controller: _scrolls[i], child: _page(i)),
                  ),
                ),
          ],
        ),
      ),
      floatingActionButton: _tab < 2
          ? ListenableBuilder(
              listenable: today,
              builder: (context, _) {
                final d = today.day;
                return ExtendedFab(
                  extension: _fab,
                  heroTag: 'log_sheet',
                  // Ngày khác hôm nay: "Sửa" với icon bút (ui-fixes-batch-2, mục 3).
                  icon: today.viewingToday ? Symbols.add : Symbols.edit,
                  label: today.viewingToday ? l10n.homeLogAction : l10n.homeEditAction,
                  onPressed: () => showLogSheet(context, day: d),
                );
              },
            )
          : _tab == 2
          ? SupplementsAddProductFab(viewModel: widget.supplementsViewModel, extension: _fab)
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _onDestination,
        destinations: [
          _destination(Symbols.today, l10n.homeTabToday),
          _destination(Symbols.restaurant, l10n.homeTabDiary),
          _destination(Symbols.pill, l10n.homeTabSupplements),
          _destination(Symbols.person, l10n.homeTabMe),
        ],
      ),
    );
  }

  /// Mục đang chọn dùng biểu tượng tô đặc.
  static NavigationDestination _destination(IconData icon, String label) =>
      NavigationDestination(icon: Icon(icon), selectedIcon: Icon(icon, fill: 1), label: label);

  /// Bề rộng mỗi bên của thanh ngày: nút › và ô ngoài cùng ở phải, chừa bằng thế ở trái để ngày nằm giữa màn.
  static const double _dateBarSide = AppSpacing.xs + 48 + 48;

  /// Hôm nay, Nhật ký: ‹ ngày › và một ô ngoài cùng (đặc tả today-alerts-bell): xem hôm nay là chuông cảnh báo (khi
  /// có), xem ngày khác là nút » về hôm nay (chủ dự án duyệt 05/12/2026). Ô luôn chừa để thanh ngày không xê dịch.
  PreferredSizeWidget _dateBar(BuildContext context, TodayViewModel today) {
    final l10n = AppLocalizations.of(context);
    final day = today.day;
    final isToday = today.viewingToday;
    final canPrev = day.isAfter(DateTime(2020, 1, 2));
    return AppBar(
      key: ValueKey(_tab),
      automaticallyImplyLeading: false,
      leadingWidth: _dateBarSide,
      leading: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: IconButton(
            tooltip: l10n.homePrevDay,
            icon: const Icon(Symbols.chevron_left),
            onPressed: canPrev ? () => today.setDay(day.subtract(const Duration(days: 1))) : null,
          ),
        ),
      ),
      centerTitle: true,
      titleSpacing: 0,
      title: _DateTitle(day: day, isToday: isToday, onTap: () => unawaited(_pickDay(context, today))),
      actions: [
        IconButton(
          tooltip: l10n.homeNextDay,
          icon: const Icon(Symbols.chevron_right),
          onPressed: isToday ? null : () => today.setDay(day.add(const Duration(days: 1))),
        ),
        // Chuông chỉ hiện khi xem hôm nay, nên hai nút dùng chung một ô.
        SizedBox.square(
          dimension: kMinInteractiveDimension,
          child: !isToday
              // Nền tonal để » không lạc xa nút › (chủ dự án chọn 05/12/2026); Center giữ nền đúng cỡ 40 dp của M3.
              ? Center(
                  child: IconButton.filledTonal(
                    tooltip: l10n.homeBackToToday,
                    icon: const Icon(Symbols.keyboard_double_arrow_right),
                    onPressed: today.resetToToday,
                  ),
                )
              : today.showAlertsBell
              ? TodayAlertsBell(viewModel: today)
              : null,
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }

  Future<void> _pickDay(BuildContext context, TodayViewModel today) async {
    final picked = await pickDate(context, initial: today.day, first: DateTime(2020), last: clock.now());
    if (picked != null) today.setDay(picked);
  }
}

/// Ngày đang xem giữa thanh ngày; chạm mở chọn ngày. Hôm nay đậm, màu thường; ngày khác chữ thường, mờ
/// (ui-fixes-batch-1, mục 7).
class _DateTitle extends StatelessWidget {
  const _DateTitle({required this.day, required this.isToday, required this.onTap});

  final DateTime day;
  final bool isToday;
  final VoidCallback onTap;

  /// Số ngày từ [day] tới hôm nay.
  int get _daysAgo => DateUtils.dateOnly(clock.now()).difference(DateUtils.dateOnly(day)).inDays;

  String _label(AppLocalizations l10n) => switch (_daysAgo) {
    0 => l10n.homeDayToday(day.day, day.month),
    1 => l10n.homeDayYesterday(day.day, day.month),
    _ => l10n.homeDayOther(day.day, day.month, '${day.year}'),
  };

  /// Nhãn ngắn khi chữ lớn không đủ chỗ cho nhãn đầy đủ: "Hôm nay", "Hôm qua", "3/12".
  String _shortLabel(AppLocalizations l10n) => switch (_daysAgo) {
    0 => l10n.homeDayTodayShort,
    1 => l10n.homeDayYesterdayShort,
    _ => l10n.homeDayOtherShort(day.day, day.month),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final style = tabularNumberStyle(
      Theme.of(context).textTheme.titleMedium?.copyWith(
        color: isToday ? cs.onSurface : cs.onSurfaceVariant,
        fontWeight: isToday ? FontWeight.w500 : FontWeight.w400,
      ),
    );
    final full = _label(l10n);
    return TextButton(
      onPressed: onTap,
      // Lề ngang hẹp hơn mặc định: có ▾ mà ngày dài nhất ("Hôm qua, 24/10") vẫn đọc trọn ở màn 360 dp.
      style: TextButton.styleFrom(
        padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm, end: AppSpacing.xs),
      ),
      // ▾: ngày trên thanh chạm được, mở chọn ngày (ui-dong-bo, "Nhận ra chỗ bấm được").
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scaler = MediaQuery.textScalerOf(context);
                final fits =
                    scaler.scale(1) <= 1 ||
                    measureTextWidth(full, style, scaler: scaler, direction: Directionality.of(context)) <=
                        constraints.maxWidth;
                // Chữ lớn không đủ chỗ: nhãn ngắn đọc trọn ("Hôm nay") thay cho "Hôm nay, 3…"; trình đọc màn hình vẫn
                // đọc ngày đầy đủ (kiểm giao diện 03/12/2026).
                return Semantics(
                  label: full,
                  excludeSemantics: true,
                  child: Text(
                    fits ? full : _shortLabel(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                );
              },
            ),
          ),
          Icon(Symbols.arrow_drop_down, color: style.color),
        ],
      ),
    );
  }
}
