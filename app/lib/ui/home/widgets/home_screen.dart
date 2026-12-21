import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/log_sheet.dart';
import '../../design_system/tokens.dart';
import '../../diary/view_models/diary_view_model.dart';
import '../../diary/widgets/diary_recent_section.dart';
import '../../me/view_models/me_view_model.dart';
import '../../me/widgets/me_screen.dart';
import '../../supplements/view_models/supplements_view_model.dart';
import '../../supplements/widgets/supplements_screen.dart';
import '../../today/view_models/today_view_model.dart';
import '../../today/widgets/today_alerts_sheet.dart';
import '../../today/widgets/today_screen.dart';
import '../../core/floating_tab_bar.dart';
import '../../core/push_once.dart';
import '../../core/text_measure.dart';
import '../../../routing/app_router.dart';

/// Khung màn chính (route `/`): 3 tab (Hôm nay, Bổ sung, Tôi; đặc tả today-diary-merge), thanh ngày và nút Ghi ở Hôm
/// nay.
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

  /// ViewModel của mục "Đã ghi hôm nay" ở Hôm nay (Nhật ký không còn là tab; Nhật ký ngày là màn con).
  final DiaryViewModel diaryViewModel;

  /// Tab Bổ sung; chỉ nghe khi tab mở.
  final SupplementsViewModel supplementsViewModel;

  /// Tab Hôm nay và nút đổi ngày (PR 6.8d).
  final TodayViewModel todayViewModel;

  /// Bắn khi cần mở bảng cảnh báo hôm nay (`AppCoordinator`, khi chạm thông báo vượt giới hạn); null khi không có.
  final Listenable? ulAlertRequests;

  /// Bắn khi cần mở tab Bổ sung (`AppCoordinator`, khi chạm thông báo kho), kèm bộ lọc chọn sẵn; null khi không có.
  final ValueListenable<SupplementsRequest>? supplementsRequests;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Thanh cuộn của từng tab: chạm lại tab đang mở thì cuộn lên đầu.
  final _scrolls = List.generate(3, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    widget.ulAlertRequests?.addListener(_onUlAlertRequest);
    widget.supplementsRequests?.addListener(_onSupplementsRequest);
    widget.todayViewModel.addListener(_onTodayMeta);
    _fabLeft = widget.todayViewModel.fabLeft;
    _viewingToday = widget.todayViewModel.viewingToday;
  }

  /// Nút tròn ở bên trái (Tôi → Hiển thị) và trạng thái đang xem hôm nay (đổi tông vầng đầu trang). Chỉ dựng lại màn
  /// khi hai giá trị này đổi, không theo mọi thay đổi của Hôm nay.
  bool _fabLeft = false;
  bool _viewingToday = true;

  void _onTodayMeta() {
    final left = widget.todayViewModel.fabLeft;
    final today = widget.todayViewModel.viewingToday;
    if ((left != _fabLeft || today != _viewingToday) && mounted) {
      setState(() {
        _fabLeft = left;
        _viewingToday = today;
      });
    }
  }

  void _onSupplementsRequest() {
    if (!mounted) return;
    if (widget.supplementsRequests?.value.filter case final f?) widget.supplementsViewModel.setFilter(f);
    _selectTab(1);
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
    if (!identical(old.todayViewModel, widget.todayViewModel)) {
      old.todayViewModel.removeListener(_onTodayMeta);
      widget.todayViewModel.addListener(_onTodayMeta);
      _fabLeft = widget.todayViewModel.fabLeft;
      _viewingToday = widget.todayViewModel.viewingToday;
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

  /// Mọi lần đổi tab đi qua đây. Mỗi lần đổi tab (cả khi quay lại Hôm nay) ngày đang xem về hôm nay: màn mở từ Bổ sung,
  /// Tôi không ghi vào ngày cũ, và qua nửa đêm khi đang ở tab khác thì quay lại Hôm nay thấy đúng ngày mới (đặc tả
  /// tab-return-today).
  void _selectTab(int i) {
    if (i == _tab) return;
    widget.todayViewModel.resetToToday();
    _navVisible.value = true;
    setState(() => _tab = i);
  }

  /// Thanh tab và nút tròn đang hiện; cuộn xuống thì ẩn, cuộn lên thì hiện (thiết kế floating-nav, đổi 12/12/2026).
  /// Dùng ValueNotifier để ẩn/hiện không dựng lại cả màn chính và danh sách đang cuộn.
  final _navVisible = ValueNotifier<bool>(true);

  void _setNavVisible(bool v) {
    if (v != _navVisible.value && mounted) _navVisible.value = v;
  }

  /// Chỉ thanh cuộn dọc chính của tab (độ sâu 0) và chỉ khi nội dung dài hơn màn; về đầu danh sách thì hiện lại.
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final m = n.metrics;
    if (m.maxScrollExtent <= m.minScrollExtent) {
      _setNavVisible(true);
    } else if (n is UserScrollNotification) {
      // Hướng đổi được báo trước khi vị trí đổi: kéo từ đầu danh sách xuống vẫn ẩn.
      if (n.direction == ScrollDirection.reverse) _setNavVisible(false);
      if (n.direction == ScrollDirection.forward) _setNavVisible(true);
    } else if (n is ScrollUpdateNotification && m.pixels <= m.minScrollExtent) {
      _setNavVisible(true);
    }
    return false;
  }

  /// Danh sách co lại vừa một màn (vd. xóa mục) thì hiện lại.
  bool _onScrollMetrics(ScrollMetricsNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.maxScrollExtent <= n.metrics.minScrollExtent) {
      _setNavVisible(true);
    }
    return false;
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
      _setNavVisible(true);
      if (scroll.hasClients) {
        scroll.animateTo(0, duration: Durations.medium2, curve: Curves.easeInOutCubicEmphasized);
      }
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
    widget.todayViewModel.removeListener(_onTodayMeta);
    _navVisible.dispose();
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
    1 => SupplementsScreen(viewModel: widget.supplementsViewModel),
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

  /// Độ đậm vầng sắc của tab Hôm nay, Bổ sung (gấp đôi mặc định).
  static const double _glowIntensity = 2;

  Color _glowColor(BuildContext context) {
    final ds = context.dsColors;
    return _tab == 1 ? ds.series2.color : (_viewingToday ? ds.brand.color : ds.sectionTitle);
  }

  double _glowOpacityFor(int tab) => tab == 1 ? 0.8 : 1;

  /// Nền thanh trên khi nội dung cuộn dưới nó: liền màu với vầng phía sau.
  Color _barTint(BuildContext context) =>
      AmbientTopGlow.topTint(context, _glowColor(context), intensity: _glowIntensity, opacity: _glowOpacityFor(_tab));

  Widget _scaffold(BuildContext context, AppLocalizations l10n, TodayViewModel today) {
    return AmbientScaffold(
      // Nội dung chạy sau thanh tab nổi; danh sách các tab chừa đáy theo MediaQuery (thiết kế floating-nav). Tab Hôm
      // nay, Bổ sung: vầng sắc phủ cả màn, đậm gấp đôi, đứng yên khi cuộn (chủ dự án 21/12/2026).
      extendBody: true,
      glowVisible: _tab < 2,
      glowColor: _glowColor(context),
      glowOpacity: _glowOpacityFor(_tab),
      glowFill: true,
      glowIntensity: _glowIntensity,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _tab == 0
            ? ListenableBuilder(listenable: today, builder: (context, _) => _dateBar(context, today))
            : DsAppBar.tab(
                key: ValueKey(_tab),
                transparentWhenAtTop: _tab == 1,
                scrolledColor: _tab == 1 ? _barTint(context) : null,
                title: Text(_tab == 1 ? l10n.homeTabSupplements : l10n.homeTabMe),
              ),
      ),
      body: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < 3; i++)
              if (_visited.contains(i))
                Offstage(
                  key: ValueKey(i),
                  offstage: i != _tab,
                  child: TickerMode(
                    enabled: i == _tab,
                    child: NotificationListener<ScrollMetricsNotification>(
                      onNotification: _onScrollMetrics,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: PrimaryScrollController(controller: _scrolls[i], child: _page(i)),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
      // Nút tròn cùng hàng với thanh, bên phải hoặc trái theo Tôi → Hiển thị; tab Tôi không có nút. TalkBack bật thì
      // không ẩn khi cuộn (thiết kế floating-nav, đổi 12/12/2026).
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _navVisible,
        child: _action(l10n, today),
        builder: (context, navVisible, action) => FloatingTabBar(
          selectedIndex: _tab,
          onSelected: _onDestination,
          actionOnStart: _fabLeft,
          visible: navVisible || MediaQuery.accessibleNavigationOf(context),
          action: action,
          items: [
            FloatingTabItem(icon: AppIcons.tabToday, selectedIcon: AppIcons.tabTodaySelected, label: l10n.homeTabToday),
            FloatingTabItem(
              icon: AppIcons.tabSupplements,
              selectedIcon: AppIcons.tabSupplementsSelected,
              label: l10n.homeTabSupplements,
            ),
            FloatingTabItem(icon: AppIcons.tabMe, selectedIcon: AppIcons.tabMeSelected, label: l10n.homeTabMe),
          ],
        ),
      ),
    );
  }

  Widget? _action(AppLocalizations l10n, TodayViewModel today) => switch (_tab) {
    0 => ListenableBuilder(
      key: const ValueKey('action-today'),
      listenable: today,
      builder: (context, _) {
        final d = today.day;
        return FloatingTabAction(
          heroTag: 'log_sheet',
          // Ngày khác hôm nay: "Ghi bù", vẫn dấu cộng vì nút thêm mục cho ngày đó (thiết kế ux-ra-soat-21-12, mục C; thay
          // "Sửa" với icon bút của ui-fixes-batch-2, mục 3).
          icon: AppIcons.add,
          tooltip: today.viewingToday ? l10n.homeLogAction : l10n.homeBackfillAction,
          onPressed: () => showLogSheet(context, day: d),
        );
      },
    ),
    1 => SupplementsAddProductFab(key: const ValueKey('action-supplements'), viewModel: widget.supplementsViewModel),
    _ => null,
  };

  /// Thanh trên của Hôm nay (rà mật độ 09/12/2026, D2, phương án A): tên ngày ở lề trái cùng kiểu tiêu đề tab Bổ sung,
  /// Tôi; cụm "‹ ngày ▾ ›" sát nhau, nằm bên phải sát ô cuối (chủ dự án 10/12/2026: để tên ngày có chỗ ở màn hẹp); ô cuối
  /// là chuông (xem hôm nay, khi có cảnh báo) hoặc » về hôm nay (xem ngày khác; đặc tả today-alerts-bell). Ô cuối luôn
  /// chừa để cụm ngày không xê dịch khi » hiện ra (chạm ‹ liền tay không trúng nút khác).
  PreferredSizeWidget _dateBar(BuildContext context, TodayViewModel today) {
    final l10n = AppLocalizations.of(context);
    final day = today.day;
    final isToday = today.viewingToday;
    final canPrev = day.isAfter(DateTime(2020, 1, 2));
    return DsAppBar.tab(
      key: ValueKey(_tab),
      transparentWhenAtTop: true,
      scrolledColor: _barTint(context),
      // Chỉ tên ngày là tiêu đề; các nút trong cụm giữa không nằm trong nút tiêu đề.
      excludeHeaderSemantics: true,
      titleSpacing: 0,
      title: CustomMultiChildLayout(
        delegate: _TodayBarLayout(),
        // Thứ tự vẽ: nút ngày dưới hai mũi tên; phần › lấn vào nút ngày thuộc ›.
        children: [
          LayoutId(id: _TodayBarSlot.title, child: _DayTitle(_dayTitle(l10n, day))),
          LayoutId(
            id: _TodayBarSlot.date,
            child: _DateButton(day: day, isToday: isToday, onTap: () => unawaited(_pickDay(context, today))),
          ),
          LayoutId(
            id: _TodayBarSlot.prev,
            child: IconButton(
              iconSize: AppSize.barIcon,
              tooltip: l10n.homePrevDay,
              icon: const Icon(AppIcons.chevronLeft),
              onPressed: canPrev
                  ? () {
                      unawaited(HapticFeedback.selectionClick());
                      today.setDay(day.subtract(const Duration(days: 1)));
                    }
                  : null,
            ),
          ),
          LayoutId(
            id: _TodayBarSlot.next,
            child: IconButton(
              iconSize: AppSize.barIcon,
              tooltip: l10n.homeNextDay,
              icon: const Icon(AppIcons.chevronRight),
              onPressed: isToday
                  ? null
                  : () {
                      unawaited(HapticFeedback.selectionClick());
                      today.setDay(day.add(const Duration(days: 1)));
                    },
            ),
          ),
          LayoutId(
            id: _TodayBarSlot.trailing,
            // Chuông chỉ hiện khi xem hôm nay, nên hai nút dùng chung một ô.
            child: SizedBox.square(
              dimension: AppSize.iconButton,
              child: !isToday
                  // Nền tonal để » không lạc xa nút › (chủ dự án chọn 05/12/2026).
                  ? IconButton.filledTonal(
                      iconSize: AppSize.barIcon,
                      tooltip: l10n.homeBackToToday,
                      icon: const Icon(AppIcons.chevronDoubleRight),
                      onPressed: () {
                        unawaited(HapticFeedback.selectionClick());
                        today.resetToToday();
                      },
                    )
                  : today.showAlertsBell
                  ? TodayAlertsBell(viewModel: today)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDay(BuildContext context, TodayViewModel today) async {
    final picked = await pickDate(context, initial: today.day, first: DateTime(2020), last: clock.now());
    if (picked != null) today.setDay(picked);
  }
}

/// Tên ngày ở đầu thanh Hôm nay: "Hôm nay", "Hôm qua", thứ trong tuần viết hoa từng chữ như lịch của máy ("Thứ Hai",
/// "Chủ Nhật"; rà mật độ 09/12/2026, D2). Ngày của năm khác thì ghi năm ("2025"): cụm giữa chỉ ghi ngày, tháng nên vừa
/// chỗ ở 360 dp.
String _dayTitle(AppLocalizations l10n, DateTime day) {
  final now = clock.now();
  final daysAgo = DateUtils.dateOnly(now).difference(DateUtils.dateOnly(day)).inDays;
  if (daysAgo == 0) return l10n.homeDayTodayShort;
  if (daysAgo == 1) return l10n.homeDayYesterdayShort;
  if (day.year != now.year) return '${day.year}';
  return l10n.weekdayName('d${day.weekday}').split(' ').map(_capitalized).join(' ');
}

String _capitalized(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

enum _TodayBarSlot { title, date, prev, next, trailing }

/// Tên ngày ở đầu thanh: chỉ hiện khi vừa trọn chỗ còn lại, không co thành "H…" hay "…" (chủ dự án chọn 10/12/2026).
/// Không vừa ở cỡ tiêu đề thì thử nhỏ một bậc (cỡ `titleMedium`, vd. màn 320 dp; chủ dự án 10/12/2026: không mất chữ
/// "Hôm nay"); vẫn không vừa (chữ lớn) thì ẩn hẳn. Nút ngày vẫn đọc đủ "Hôm nay, 10/12" cho trình đọc màn hình.
class _DayTitle extends StatelessWidget {
  const _DayTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Cùng kiểu chữ, cỡ chữ với chữ sẽ vẽ (kiểu tiêu đề và giới hạn cỡ chữ của thanh trên).
      final title = DefaultTextStyle.of(context).style;
      final smaller = Theme.of(context).textTheme.titleMedium?.copyWith(color: title.color);
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      for (final style in [title, smaller]) {
        if (measureTextWidth(text, style, scaler: scaler, direction: direction) <= constraints.maxWidth) {
          return Semantics(header: true, namesRoute: true, child: Text(text, maxLines: 1, style: style));
        }
      }
      return const SizedBox.shrink();
    },
  );
}

/// Bố cục thanh trên của Hôm nay: tên ngày cách lề trái 16; cụm "‹ ngày ▾ ›" sát ô cuối bên phải; biểu tượng ở ô cuối
/// thẳng lề 16. Tên ngày lấy hết phần còn lại bên trái; thiếu chỗ thì nhỏ một bậc rồi mới ẩn ([_DayTitle]), cụm ngày giữ
/// nguyên vì là chỗ chuyển ngày.
///
/// Các nút sát nhau theo phần nhìn thấy (chủ dự án 10/12/2026): nút biểu tượng 36 dp có vùng chạm bằng phần nhìn thấy, nên
/// đặt liền nhau là vòng tròn của ‹ chạm đầu chữ ngày, của › chạm nút ở ô cuối. Riêng › lấn [_dateOverlap] vào khoảng trống
/// bên phải ▾ của nút ngày.
class _TodayBarLayout extends MultiChildLayoutDelegate {
  static const _dateOverlap = AppSpacing.xs;

  /// Tiêu đề AppBar cho chiều cao không giới hạn; thanh lấy đúng chiều cao thanh công cụ.
  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(Size(constraints.maxWidth, kToolbarHeight));

  @override
  void performLayout(Size size) {
    const start = AppSpacing.lg;
    const end = AppSpacing.lg - AppSize.barIconInset;
    const gap = AppSpacing.xs;
    final loose = BoxConstraints.loose(size);
    final trailing = layoutChild(_TodayBarSlot.trailing, loose);
    final trailingLeft = size.width - end - trailing.width;
    final next = layoutChild(_TodayBarSlot.next, loose);
    final nextLeft = trailingLeft - next.width;
    final prev = layoutChild(_TodayBarSlot.prev, loose);
    // Nút ngày nằm giữa hai mũi tên; màn quá hẹp thì nút ngày co (chữ ngày rút gọn).
    final dateRoom = nextLeft + _dateOverlap - (start + prev.width);
    final date = layoutChild(_TodayBarSlot.date, BoxConstraints.loose(Size(math.max(0, dateRoom), size.height)));
    final dateLeft = nextLeft + _dateOverlap - date.width;
    final prevLeft = math.max(start, dateLeft - prev.width);
    final title = layoutChild(
      _TodayBarSlot.title,
      BoxConstraints.loose(Size(math.max(0, prevLeft - gap - start), size.height)),
    );
    double middle(Size child) => (size.height - child.height) / 2;
    positionChild(_TodayBarSlot.title, Offset(start, middle(title)));
    positionChild(_TodayBarSlot.prev, Offset(prevLeft, middle(prev)));
    positionChild(_TodayBarSlot.date, Offset(dateLeft, middle(date)));
    positionChild(_TodayBarSlot.next, Offset(nextLeft, middle(next)));
    positionChild(_TodayBarSlot.trailing, Offset(trailingLeft, middle(trailing)));
  }

  @override
  bool shouldRelayout(_TodayBarLayout oldDelegate) => false;
}

/// Ngày đang xem trong cụm "‹ ngày ▾ ›": "9/12" (năm khác thì năm nằm ở tiêu đề) và ▾; chạm mở chọn ngày. Hôm nay màu chữ
/// chính, ngày khác màu chữ phụ (ui-fixes-batch-1, mục 7). Trình đọc màn hình đọc đủ "Hôm nay, 9/12", "9/12/2025".
/// Sát hai nút ‹ › (chủ dự án 10/12/2026: bỏ khoảng trống thừa trong cụm): không đệm ngang, ▾ nhỏ hơn biểu tượng thường.
class _DateButton extends StatelessWidget {
  const _DateButton({required this.day, required this.isToday, required this.onTap});

  final DateTime day;
  final bool isToday;
  final VoidCallback onTap;

  /// Số ngày từ [day] tới hôm nay.
  int get _daysAgo => DateUtils.dateOnly(clock.now()).difference(DateUtils.dateOnly(day)).inDays;

  String _semantics(AppLocalizations l10n) => switch (_daysAgo) {
    0 => l10n.homeDayToday(day.day, day.month),
    1 => l10n.homeDayYesterday(day.day, day.month),
    _ => l10n.homeDayOther(day.day, day.month, '${day.year}'),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final style = tabularNumberStyle(
      Theme.of(context).textTheme.titleMedium?.copyWith(color: isToday ? cs.onSurface : cs.onSurfaceVariant),
    );
    final label = l10n.homeDayOtherShort(day.day, day.month);
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(AppSize.iconButton, AppSize.iconButton),
      ),
      // ▾: ngày trên thanh chạm được, mở chọn ngày (ui-dong-bo, "Nhận ra chỗ bấm được").
      child: Semantics(
        label: _semantics(l10n),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(AppIcons.dropDown, size: 12, color: style.color),
          ],
        ),
      ),
    );
  }
}
