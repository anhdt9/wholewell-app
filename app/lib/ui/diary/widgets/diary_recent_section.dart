import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/diary_view_model.dart';
import 'diary_entry_tile.dart';

/// Số lần ghi mới nhất hiện ở Hôm nay (đặc tả today-diary-merge; 3 thay vì 6 từ đặc tả today-compact, phần 2).
const int diaryRecentLimit = 3;

/// Mục "Đã ghi hôm nay" ở cuối phần nội dung của Hôm nay: tối đa [diaryRecentLimit] lần ghi mới nhất của ngày đang xem,
/// mới nhất ở trên; chạm sửa, vuốt xóa như Nhật ký; nút cuối mở Nhật ký ngày. Ngày chưa ghi gì thì không dựng.
///
/// Màn chính ghép mục này vào Hôm nay (tính năng không import nhau). Chỉ bắt đầu nghe nhật ký khi mục được dựng (cuộn
/// tới), không thêm truy vấn lúc mở app.
class DiaryRecentSection extends StatefulWidget {
  const DiaryRecentSection({super.key, required this.viewModel, required this.onOpenAll});

  final DiaryViewModel viewModel;

  /// Mở Nhật ký ngày.
  final VoidCallback onOpenAll;

  @override
  State<DiaryRecentSection> createState() => _DiaryRecentSectionState();
}

class _DiaryRecentSectionState extends State<DiaryRecentSection> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.activate();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.viewModel, builder: _build);

  Widget _build(BuildContext context, Widget? _) {
    final vm = widget.viewModel;
    final count = vm.entryCount;
    if (!vm.loaded || count == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final day = vm.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader.aboveCard(
          vm.viewingToday ? l10n.diaryRecentToday : l10n.diaryRecentDay(day.day, day.month),
          // Thẻ phía trên (Năng lượng, danh sách vi chất) đã chừa 12.
          top: AppSpacing.lg - AppSpacing.md,
        ),
        Gutter(
          bottom: AppSpacing.md,
          child: GroupCard(
            children: [
              for (final it in vm.recent(diaryRecentLimit))
                DiaryEntryTile(key: DiaryEntryTile.keyOf(it, vm), item: it, viewModel: vm, byTime: true),
              // Dòng cuối mở Nhật ký ngày: ô trung tính, tên thẳng cột các dòng trên.
              ListRow(
                leading: const IconBadge(Icon(Symbols.list_alt)),
                title: count > diaryRecentLimit ? l10n.diaryRecentSeeAll(count) : l10n.diaryRecentOpenDay,
                trailing: const Icon(Symbols.chevron_right),
                onTap: widget.onOpenAll,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
