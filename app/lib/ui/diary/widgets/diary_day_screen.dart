import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/log_sheet.dart';
import '../view_models/diary_view_model.dart';
import 'diary_screen.dart';

/// Nhật ký ngày: màn con mở từ "Đã ghi hôm nay" ở Hôm nay (đặc tả today-diary-merge). Thân là [DiaryScreen] (lọc, xếp
/// theo bữa hoặc giờ, vuốt xóa); thanh trên có nút quay lại, ngày (chạm chọn ngày), ‹ ›; đổi ngày ở đây thì Hôm nay cũng
/// đổi theo (ngày đang xem chung).
class DiaryDayScreen extends StatefulWidget {
  const DiaryDayScreen({super.key, required this.viewModel});

  final DiaryViewModel viewModel;

  @override
  State<DiaryDayScreen> createState() => _DiaryDayScreenState();
}

class _DiaryDayScreenState extends State<DiaryDayScreen> {
  final _fab = FabExtension();

  @override
  void dispose() {
    _fab.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final vm = widget.viewModel;
    final picked = await pickDate(context, initial: vm.day, first: DateTime(2020), last: clock.now());
    if (picked != null) vm.setDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final day = vm.day;
        final isToday = vm.viewingToday;
        final cs = Theme.of(context).colorScheme;
        // Cùng cỡ chữ với thanh ngày ở Hôm nay.
        final titleStyle = tabularNumberStyle(
          Theme.of(context).textTheme.titleMedium?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w500),
        );
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            // ‹ ngày › liền nhau như thanh ngày ở Hôm nay (chủ dự án góp ý 08/12/2026: ‹ › nằm xa ngày ở lề phải).
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.homePrevDay,
                  icon: const Icon(Symbols.chevron_left),
                  onPressed: day.isAfter(DateTime(2020, 1, 2))
                      ? () => vm.setDay(day.subtract(const Duration(days: 1)))
                      : null,
                ),
                Flexible(
                  child: TextButton(
                    onPressed: () => unawaited(_pickDay()),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm, end: AppSpacing.xs),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            l10n.diaryDayTitle(day.day, day.month),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                        Icon(Symbols.arrow_drop_down, color: titleStyle.color),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.homeNextDay,
                  icon: const Icon(Symbols.chevron_right),
                  onPressed: isToday ? null : () => vm.setDay(day.add(const Duration(days: 1))),
                ),
              ],
            ),
            actions: [
              // Xem ngày khác: » về hôm nay, như ở Hôm nay.
              if (!isToday)
                IconButton.filledTonal(
                  tooltip: l10n.homeBackToToday,
                  icon: const Icon(Symbols.keyboard_double_arrow_right),
                  onPressed: vm.resetToToday,
                ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          body: NotificationListener<ScrollNotification>(
            onNotification: _fab.handle,
            child: DiaryScreen(viewModel: vm),
          ),
          floatingActionButton: ExtendedFab(
            extension: _fab,
            heroTag: 'diary_day_log_sheet',
            // Ngày khác hôm nay: "Sửa" với icon bút, như ở Hôm nay (ui-fixes-batch-2, mục 3).
            icon: isToday ? Symbols.add : Symbols.edit,
            label: isToday ? l10n.homeLogAction : l10n.homeEditAction,
            onPressed: () => showLogSheet(context, day: day),
          ),
        );
      },
    );
  }
}
