import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/log_sheet.dart';
import '../../design_system/tokens.dart';
import '../../diary/view_models/diary_view_model.dart';
import '../../diary/widgets/diary_screen.dart';
import '../../me/view_models/me_view_model.dart';
import '../../me/widgets/me_screen.dart';
import '../../supplements/view_models/supplements_view_model.dart';
import '../../supplements/widgets/supplements_screen.dart';
import '../../today/view_models/today_view_model.dart';
import '../../today/widgets/today_alerts_sheet.dart';
import '../../today/widgets/today_screen.dart';
import '../../core/text_measure.dart';

/// Khung màn chính (route `/`): 4 tab, nút đổi ngày (Hôm nay, Nhật ký), nút Ghi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.meViewModel,
    required this.diaryViewModel,
    required this.supplementsViewModel,
    required this.todayViewModel,
    this.showTodayTabRequests,
  });

  /// ViewModel của tab Tôi, do builder của route `/` tạo (PR 6.1).
  final MeViewModel meViewModel;

  /// ViewModel của tab Nhật ký, do builder của route `/` tạo (PR 6.4).
  final DiaryViewModel diaryViewModel;

  /// Tab Bổ sung; chỉ nghe khi tab mở.
  final SupplementsViewModel supplementsViewModel;

  /// Tab Hôm nay và nút đổi ngày (PR 6.8d).
  final TodayViewModel todayViewModel;

  /// Bắn khi cần chuyển về tab Hôm nay (`AppCoordinator`, khi chạm thông báo vượt giới hạn); null khi không có.
  final Listenable? showTodayTabRequests;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.showTodayTabRequests?.addListener(_onShowTodayTab);
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (!identical(old.showTodayTabRequests, widget.showTodayTabRequests)) {
      old.showTodayTabRequests?.removeListener(_onShowTodayTab);
      widget.showTodayTabRequests?.addListener(_onShowTodayTab);
    }
  }

  void _onShowTodayTab() {
    if (mounted) _selectTab(0);
  }

  /// Mọi lần đổi tab đi qua đây. Từ Bổ sung hoặc Tôi (2, 3) về Hôm nay hoặc Nhật ký (0, 1) thì ngày đang xem
  /// về hôm nay; giữa Hôm nay và Nhật ký thì giữ ngày (đặc tả tab-return-today).
  void _selectTab(int i) {
    if (i == _tab) return;
    if (i < 2 && _tab >= 2) widget.todayViewModel.resetToToday();
    setState(() => _tab = i);
  }

  @override
  void dispose() {
    widget.showTodayTabRequests?.removeListener(_onShowTodayTab);
    super.dispose();
  }

  /// Tab đã mở ít nhất một lần: dựng ở lần mở đầu rồi giữ (vị trí cuộn, trạng thái) khi đổi tab; tab ẩn không vẽ, không
  /// chạy hiệu ứng (rà soát chất lượng 02/12/2026, P1-5).
  final _visited = <int>{0};

  Widget _page(int i) => switch (i) {
    0 => TodayScreen(viewModel: widget.todayViewModel),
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
        child: ListenableBuilder(
          listenable: today,
          builder: (context, _) {
            final d = today.day;
            return AppBar(
              // Hôm nay, Nhật ký: thanh chọn ngày ở giữa, chuông ở lề phải (đặc tả today-alerts-bell). Chỗ chuông luôn chừa
              // để thanh chọn ngày không xê dịch; bỏ chữ tiêu đề vì thanh chọn ngày và thanh tab dưới đã cho biết.
              centerTitle: _tab < 2,
              title: _tab < 2
                  ? _DaySwitcherPill(
                      day: d,
                      isToday: today.viewingToday,
                      onSelectDay: today.setDay,
                      onPickDate: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: d,
                          firstDate: DateTime(2020),
                          lastDate: clock.now(),
                        );
                        if (picked != null) today.setDay(picked);
                      },
                    )
                  : Text([l10n.homeTabToday, l10n.homeTabDiary, l10n.homeTabSupplements, l10n.homeTabMe][_tab]),
              actions: [
                if (_tab < 2)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: today.showAlertsBell ? TodayAlertsBell(viewModel: today) : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < 4; i++)
            if (_visited.contains(i))
              Offstage(
                key: ValueKey(i),
                offstage: i != _tab,
                child: TickerMode(enabled: i == _tab, child: _page(i)),
              ),
        ],
      ),
      floatingActionButton: _tab < 2
          ? ListenableBuilder(
              listenable: today,
              builder: (context, _) {
                final d = today.day;
                return FloatingActionButton.extended(
                  heroTag: 'log_sheet',
                  // Ngày khác hôm nay: "Sửa" với icon bút (ui-fixes-batch-2, mục 3).
                  icon: Icon(today.viewingToday ? LucideIcons.plus : LucideIcons.pencil),
                  label: Text(today.viewingToday ? l10n.homeLogAction : l10n.homeEditAction),
                  onPressed: () => showLogSheet(context, day: d, isToday: today.viewingToday),
                );
              },
            )
          : _tab == 2
          ? SupplementsAddProductFab(viewModel: widget.supplementsViewModel)
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          if (i == 0 && _tab == 0 && !today.viewingToday) {
            unawaited(HapticFeedback.selectionClick());
            today.resetToToday();
          }
          if (i != _tab) {
            unawaited(HapticFeedback.selectionClick());
            _selectTab(i);
          }
        },
        destinations: [
          NavigationDestination(icon: const Icon(LucideIcons.activity), label: l10n.homeTabToday),
          NavigationDestination(icon: const Icon(LucideIcons.utensils), label: l10n.homeTabDiary),
          NavigationDestination(icon: const Icon(LucideIcons.pill), label: l10n.homeTabSupplements),
          NavigationDestination(icon: const Icon(LucideIcons.user), label: l10n.homeTabMe),
        ],
      ),
    );
  }
}

class _DaySwitcherPill extends StatelessWidget {
  final DateTime day;
  final bool isToday;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onPickDate;

  const _DaySwitcherPill({
    required this.day,
    required this.isToday,
    required this.onSelectDay,
    required this.onPickDate,
  });

  void _jumpToToday() {
    unawaited(HapticFeedback.mediumImpact());
    final now = clock.now();
    onSelectDay(DateTime(now.year, now.month, now.day));
  }

  String _pillLabel(AppLocalizations l10n) {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(day.year, day.month, day.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return l10n.homeDayToday(day.day, day.month);
    if (diff == 1) return l10n.homeDayYesterday(day.day, day.month);
    return l10n.homeDayOther(day.day, day.month, '${day.year}');
  }

  /// Nhãn ngắn khi chữ lớn không đủ chỗ cho nhãn đầy đủ: "Hôm nay", "Hôm qua", "3/12".
  String _shortPillLabel(AppLocalizations l10n) {
    final now = clock.now();
    final diff = DateTime(now.year, now.month, now.day).difference(DateTime(day.year, day.month, day.day)).inDays;
    if (diff == 0) return l10n.homeDayTodayShort;
    if (diff == 1) return l10n.homeDayYesterdayShort;
    return l10n.homeDayOtherShort(day.day, day.month);
  }

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final canPrev = day.isAfter(DateTime(2020, 1, 2));
    final l10n = AppLocalizations.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 230),
      child: Material(
        color: ww.subtleSurface,
        shape: StadiumBorder(side: BorderSide(color: ww.outlineSubtle)),
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.homePrevDay,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48), // vùng chạm 48 dp (rà soát P2-8)
              padding: EdgeInsets.zero,
              icon: Icon(
                LucideIcons.chevronLeft,
                size: 16,
                color: canPrev ? cs.onSurface : cs.onSurfaceVariant.withValues(alpha: 0.4),
              ),
              onPressed: canPrev ? () => onSelectDay(day.subtract(const Duration(days: 1))) : null,
            ),
            Flexible(
              child: InkWell(
                onTap: onPickDate,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Hôm nay: chữ đậm, màu thường; ngày khác: chữ thường, mờ (ui-fixes-batch-1, mục 7).
                      final style = tabularNumberStyle(
                        t.labelLarge?.copyWith(
                          color: isToday ? cs.onSurface : cs.onSurfaceVariant,
                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                        ),
                      );
                      final full = _pillLabel(l10n);
                      final scaler = MediaQuery.textScalerOf(context);
                      final fits =
                          scaler.scale(1) < 1.3 ||
                          measureTextWidth(full, style, scaler: scaler, direction: Directionality.of(context)) <=
                              constraints.maxWidth;
                      // Chữ lớn (từ 130%) không đủ chỗ: nhãn ngắn đọc trọn ("Hôm nay") thay cho "Hôm nay, 3…"; trình đọc màn hình
                      // vẫn đọc ngày đầy đủ (kiểm giao diện 03/12/2026).
                      return Semantics(
                        label: full,
                        excludeSemantics: true,
                        child: Text(
                          fits ? full : _shortPillLabel(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            // Nhấn giữ: về hôm nay (ui-fixes-batch-2, mục 4). Không dùng tooltip vì tooltip chiếm thao tác nhấn giữ.
            MergeSemantics(
              child: Semantics(
                label: l10n.homeNextDay,
                onLongPressHint: isToday ? null : l10n.homeNextDayLongPressHint,
                child: GestureDetector(
                  onLongPress: isToday ? null : _jumpToToday,
                  child: IconButton(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48), // vùng chạm 48 dp (rà soát P2-8)
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: isToday ? cs.onSurfaceVariant.withValues(alpha: 0.4) : cs.onSurface,
                    ),
                    onPressed: isToday ? null : () => onSelectDay(day.add(const Duration(days: 1))),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
