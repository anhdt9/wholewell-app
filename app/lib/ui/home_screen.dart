import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/app_coordinator.dart';

import '../state/app_scope.dart';
import 'common/common_widgets.dart';
import 'common/log_sheet.dart';
import 'design_system/tokens.dart';
import 'diary/view_models/diary_view_model.dart';
import 'diary/widgets/diary_screen.dart';
import 'me/view_models/me_view_model.dart';
import 'me/widgets/me_screen.dart';
import 'supplements/view_models/supplements_view_model.dart';
import 'supplements/widgets/supplements_screen.dart';
import 'today_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.meViewModel,
    required this.diaryViewModel,
    required this.supplementsViewModel,
  });

  /// ViewModel của tab Tôi, do builder của route `/` tạo (PR 6.1).
  final MeViewModel meViewModel;

  /// ViewModel của tab Nhật ký, do builder của route `/` tạo (PR 6.4).
  final DiaryViewModel diaryViewModel;

  /// Tab Bổ sung; chỉ nghe khi tab mở.
  final SupplementsViewModel supplementsViewModel;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Thao tác từ thông báo do `AppCoordinator` xử lý (PR 5d); màn này chỉ chuyển về tab Hôm nay khi được yêu cầu.
  Listenable? _showTodayTab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requests = context.read<AppCoordinator?>()?.showTodayTabRequests;
    if (!identical(requests, _showTodayTab)) {
      _showTodayTab?.removeListener(_onShowTodayTab);
      _showTodayTab = requests?..addListener(_onShowTodayTab);
    }
  }

  void _onShowTodayTab() {
    if (mounted) setState(() => _tab = 0);
  }

  @override
  void dispose() {
    _showTodayTab?.removeListener(_onShowTodayTab);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final d = state.day;
    final pages = [
      const TodayScreen(),
      DiaryScreen(viewModel: widget.diaryViewModel),
      SupplementsScreen(viewModel: widget.supplementsViewModel),
      MeScreen(viewModel: widget.meViewModel),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(['Hôm nay', 'Nhật ký', 'Bổ sung', 'Tôi'][_tab]),
        actions: [
          if (_tab < 2)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: _DaySwitcherPill(
                day: d,
                isToday: state.diary.isViewingToday,
                onSelectDay: (target) => unawaited(state.setDay(target)),
                onPickDate: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: d,
                    firstDate: DateTime(2020),
                    lastDate: clock.now(),
                  );
                  if (picked != null) unawaited(state.setDay(picked));
                },
              ),
            ),
        ],
      ),
      body: pages[_tab],
      floatingActionButton: _tab < 2
          ? FloatingActionButton.extended(
              heroTag: 'log_sheet',
              icon: const Icon(LucideIcons.plus),
              label: const Text('Ghi'),
              onPressed: () => showLogSheet(context),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          if (i == 0 && _tab == 0 && !state.diary.isViewingToday) {
            unawaited(HapticFeedback.selectionClick());
            unawaited(state.resetToToday());
          }
          if (i != _tab) {
            unawaited(HapticFeedback.selectionClick());
            setState(() => _tab = i);
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(LucideIcons.activity), label: 'Hôm nay'),
          NavigationDestination(icon: Icon(LucideIcons.utensils), label: 'Nhật ký'),
          NavigationDestination(icon: Icon(LucideIcons.pill), label: 'Bổ sung'),
          NavigationDestination(icon: Icon(LucideIcons.user), label: 'Tôi'),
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

  String _pillLabel() {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(day.year, day.month, day.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Hôm nay, ${day.day}/${day.month}';
    if (diff == 1) return 'Hôm qua, ${day.day}/${day.month}';
    return '${day.day}/${day.month}/${day.year}';
  }

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final canPrev = day.isAfter(DateTime(2020, 1, 2));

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
              tooltip: 'Ngày trước',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: Text(
                    _pillLabel(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tabularNumberStyle(t.labelLarge?.copyWith(color: cs.onSurface)),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Ngày sau',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
              padding: EdgeInsets.zero,
              icon: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: isToday ? cs.onSurfaceVariant.withValues(alpha: 0.4) : cs.onSurface,
              ),
              onPressed: isToday ? null : () => onSelectDay(day.add(const Duration(days: 1))),
            ),
          ],
        ),
      ),
    );
  }
}
