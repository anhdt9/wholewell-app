import 'dart:async';
import 'dart:math' as math;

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
import '../../me/view_models/me_view_model.dart';
import '../../me/widgets/me_screen.dart';
import '../../supplements/view_models/supplements_view_model.dart';
import '../../supplements/widgets/supplements_screen.dart';
import '../../today/view_models/today_view_model.dart';
import '../../today/widgets/today_alerts_sheet.dart';
import '../../today/widgets/today_screen.dart';
import '../../core/floating_tab_bar.dart';
import '../../core/push_once.dart';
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

  /// Bắn khi cần mở tab Bổ sung (`AppCoordinator`, khi chạm thông báo "Có sản phẩm sắp hết"); null khi không có.
  final Listenable? supplementsRequests;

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
  }

  void _onSupplementsRequest() {
    if (mounted) _selectTab(1);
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

  /// Mọi lần đổi tab đi qua đây. Mỗi lần đổi tab (cả khi quay lại Hôm nay) ngày đang xem về hôm nay: màn mở từ Bổ sung,
  /// Tôi không ghi vào ngày cũ, và qua nửa đêm khi đang ở tab khác thì quay lại Hôm nay thấy đúng ngày mới (đặc tả
  /// tab-return-today).
  void _selectTab(int i) {
    if (i == _tab) return;
    widget.todayViewModel.resetToToday();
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

  Widget _scaffold(BuildContext context, AppLocalizations l10n, TodayViewModel today) {
    return Scaffold(
      // Nội dung chạy sau thanh tab nổi; danh sách các tab chừa đáy theo MediaQuery (thiết kế floating-nav).
      extendBody: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _tab == 0
            ? ListenableBuilder(listenable: today, builder: (context, _) => _dateBar(context, today))
            : AppBar(key: ValueKey(_tab), title: Text(_tab == 1 ? l10n.homeTabSupplements : l10n.homeTabMe)),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < 3; i++)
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
      // Nút tròn ở góc phải, Scaffold đặt ngay trên thanh tab; tab Tôi không có nút (thiết kế floating-nav).
      floatingActionButton: switch (_tab) {
        0 => ListenableBuilder(
          listenable: today,
          builder: (context, _) {
            final d = today.day;
            return FloatingTabAction(
              heroTag: 'log_sheet',
              // Ngày khác hôm nay: icon bút, lời nhắc "Sửa" (ui-fixes-batch-2, mục 3).
              icon: today.viewingToday ? Symbols.add : Symbols.edit,
              tooltip: today.viewingToday ? l10n.homeLogAction : l10n.homeEditAction,
              onPressed: () => showLogSheet(context, day: d),
            );
          },
        ),
        1 => SupplementsAddProductFab(viewModel: widget.supplementsViewModel),
        _ => null,
      },
      bottomNavigationBar: FloatingTabBar(
        selectedIndex: _tab,
        onSelected: _onDestination,
        items: [
          FloatingTabItem(icon: Symbols.today, label: l10n.homeTabToday),
          FloatingTabItem(icon: Symbols.pill, label: l10n.homeTabSupplements),
          FloatingTabItem(icon: Symbols.person, label: l10n.homeTabMe),
        ],
      ),
    );
  }

  /// Bề rộng mỗi bên của thanh ngày: nút › và ô ngoài cùng ở phải, chừa bằng thế ở trái để ngày nằm giữa màn.
  /// Thanh trên của Hôm nay (rà mật độ 09/12/2026, D2, phương án A): tên ngày ở lề trái cùng kiểu tiêu đề tab Bổ sung,
  /// Tôi; cụm "‹ ngày ▾ ›" giữa màn, sát nhau; ô cuối là chuông (xem hôm nay, khi có cảnh báo) hoặc » về hôm nay (xem
  /// ngày khác; đặc tả today-alerts-bell). Ô cuối luôn chừa để cụm giữa không xê dịch.
  PreferredSizeWidget _dateBar(BuildContext context, TodayViewModel today) {
    final l10n = AppLocalizations.of(context);
    final day = today.day;
    final isToday = today.viewingToday;
    final canPrev = day.isAfter(DateTime(2020, 1, 2));
    return AppBar(
      key: ValueKey(_tab),
      automaticallyImplyLeading: false,
      // Chỉ tên ngày là tiêu đề; các nút trong cụm giữa không nằm trong nút tiêu đề.
      excludeHeaderSemantics: true,
      titleSpacing: 0,
      title: CustomMultiChildLayout(
        delegate: _TodayBarLayout(),
        children: [
          LayoutId(id: _TodayBarSlot.title, child: _DayTitle(_dayTitle(l10n, day))),
          LayoutId(
            id: _TodayBarSlot.dates,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.homePrevDay,
                  icon: const Icon(Symbols.chevron_left),
                  onPressed: canPrev ? () => today.setDay(day.subtract(const Duration(days: 1))) : null,
                ),
                Flexible(
                  child: _DateButton(day: day, isToday: isToday, onTap: () => unawaited(_pickDay(context, today))),
                ),
                IconButton(
                  tooltip: l10n.homeNextDay,
                  icon: const Icon(Symbols.chevron_right),
                  onPressed: isToday ? null : () => today.setDay(day.add(const Duration(days: 1))),
                ),
              ],
            ),
          ),
          LayoutId(
            id: _TodayBarSlot.trailing,
            // Chuông chỉ hiện khi xem hôm nay, nên hai nút dùng chung một ô.
            child: SizedBox.square(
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

enum _TodayBarSlot { title, dates, trailing }

/// Tên ngày ở đầu thanh: chỉ hiện khi vừa trọn chỗ còn lại, không vừa (chữ lớn, ngày hai chữ số) thì ẩn hẳn chứ không co
/// thành "H…" hay "…" (chủ dự án chọn 10/12/2026). Nút ngày vẫn đọc đủ "Hôm nay, 10/12" cho trình đọc màn hình.
class _DayTitle extends StatelessWidget {
  const _DayTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Cùng kiểu chữ, cỡ chữ với chữ sẽ vẽ (kiểu tiêu đề và giới hạn cỡ chữ của thanh trên).
      final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = painter.width <= constraints.maxWidth;
      painter.dispose();
      if (!fits) return const SizedBox.shrink();
      return Semantics(header: true, namesRoute: true, child: Text(text, maxLines: 1));
    },
  );
}

/// Bố cục thanh trên của Hôm nay: tên ngày cách lề trái 16; cụm ngày giữa màn, dời sang phải khi tên ngày dài; ô cuối cách
/// lề phải 4. Thiếu chỗ (chữ lớn) thì tên ngày ẩn hẳn ([_DayTitle]), cụm ngày giữ nguyên vì là chỗ chuyển ngày.
class _TodayBarLayout extends MultiChildLayoutDelegate {
  /// Tiêu đề AppBar cho chiều cao không giới hạn; thanh lấy đúng chiều cao thanh công cụ.
  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(Size(constraints.maxWidth, kToolbarHeight));

  @override
  void performLayout(Size size) {
    const start = AppSpacing.lg;
    const end = AppSpacing.xs;
    const gap = AppSpacing.xs;
    final trailing = layoutChild(_TodayBarSlot.trailing, BoxConstraints.loose(size));
    final trailingLeft = size.width - end - trailing.width;
    final dates = layoutChild(
      _TodayBarSlot.dates,
      BoxConstraints.loose(Size(math.max(0, trailingLeft - start), size.height)),
    );
    final title = layoutChild(
      _TodayBarSlot.title,
      BoxConstraints.loose(Size(math.max(0, trailingLeft - dates.width - gap - start), size.height)),
    );
    final minLeft = start + title.width + gap;
    final datesLeft = ((size.width - dates.width) / 2)
        .clamp(minLeft, math.max(minLeft, trailingLeft - dates.width))
        .toDouble();
    positionChild(_TodayBarSlot.title, Offset(start, (size.height - title.height) / 2));
    positionChild(_TodayBarSlot.dates, Offset(datesLeft, (size.height - dates.height) / 2));
    positionChild(_TodayBarSlot.trailing, Offset(trailingLeft, (size.height - trailing.height) / 2));
  }

  @override
  bool shouldRelayout(_TodayBarLayout oldDelegate) => false;
}

/// Ngày đang xem giữa thanh trên: "9/12" (năm khác thì năm nằm ở tiêu đề) và ▾; chạm mở chọn ngày. Hôm nay đậm, màu
/// thường; ngày khác chữ thường, mờ (ui-fixes-batch-1, mục 7). Trình đọc màn hình đọc đủ "Hôm nay, 9/12", "9/12/2025".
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
      Theme.of(context).textTheme.titleMedium?.copyWith(
        color: isToday ? cs.onSurface : cs.onSurfaceVariant,
        fontWeight: isToday ? FontWeight.w500 : FontWeight.w400,
      ),
    );
    final label = l10n.homeDayOtherShort(day.day, day.month);
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm, end: AppSpacing.xs),
        minimumSize: const Size(kMinInteractiveDimension, kMinInteractiveDimension),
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
            Icon(Symbols.arrow_drop_down, color: style.color),
          ],
        ),
      ),
    );
  }
}
