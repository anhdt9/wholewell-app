import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens.dart';

/// Một dòng trong thẻ nhóm của tab Tôi.
class MeItem {
  final IconData icon;
  final String title;
  final String? subtitle;

  /// Dòng phụ dùng màu cảnh báo (vd. lâu chưa sao lưu); chữ đã nói rõ nên màu không là tín hiệu duy nhất.
  final bool subtitleWarning;
  final VoidCallback onTap;

  const MeItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.subtitleWarning = false,
    required this.onTap,
  });
}

/// Thẻ nhóm của tab Tôi: tiêu đề và các dòng mở màn con.
class MeGroupCard extends StatelessWidget {
  final String header;
  final List<MeItem> items;
  final TextTheme textTheme;
  final ColorScheme cs;

  const MeGroupCard({super.key, required this.header, required this.items, required this.textTheme, required this.cs});

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.xs),
          child: Text(header, style: textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
        ),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) Divider(height: 1, color: ww.scheme.outlineVariant.withValues(alpha: 0.5)),
                ListTile(
                  minTileHeight: 56,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: ww.scheme.surfaceContainerHighest,
                    child: Icon(items[i].icon, size: 18, color: cs.primary),
                  ),
                  title: Text(items[i].title),
                  subtitle: items[i].subtitle == null
                      ? null
                      : Text(
                          items[i].subtitle!,
                          style: tabularNumberStyle(null)
                              .copyWith(color: items[i].subtitleWarning ? Theme.of(context).colorScheme.error : null),
                        ),
                  trailing: const Icon(Symbols.chevron_right),
                  onTap: items[i].onTap,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
