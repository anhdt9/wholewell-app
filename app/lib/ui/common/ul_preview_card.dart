/// Thẻ báo trước vượt giới hạn an toàn trên nút Lưu (màn ghi lần uống; màn chọn khẩu phần, đặc tả
/// overlap-and-food-preview): mỗi chất bày như mọi chỗ khác (đặc tả ul-card-unify, mục E).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import 'common_widgets.dart';
import 'ul_flag_views.dart';

/// Thẻ báo trước: "Sau lần này sẽ vượt giới hạn an toàn:", mỗi chất là tên và lượng đỏ, dưới là "Giới hạn …/ngày ·
/// vượt … (…%)" kèm phạm vi.
class UlPreviewCard extends StatelessWidget {
  const UlPreviewCard({super.key, required this.title, required this.flags, required this.pack});

  /// Tiêu đề thẻ ("Sau lần này…", "Sau món này…").
  final String title;

  final List<UlFlag> flags;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) => NoticeCard(
    tone: NoticeTone.error,
    icon: AppDuotone.warning,
    title: title,
    children: [
      for (final (i, f) in flags.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpacing.sm),
        UlFlagLines(flag: f, pack: pack),
      ],
    ],
  );
}
