import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'design_system/tokens.dart';
import 'privacy_policy_text.dart';
import 'core/system_bar_padding.dart';

/// Màn đọc toàn văn Chính sách quyền riêng tư trực tiếp trên máy (offline 100%, hiển thị tức thì).
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lines = kPrivacyPolicyMarkdown.split('\n');
    return Scaffold(
      // Tên đầy đủ không vừa thanh ở 360 dp; đầu thân vẫn ghi đủ.
      appBar: DsAppBar(title: Text(AppLocalizations.of(context).policyAppBarTitle)),
      body: SelectionArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(AppSpacing.lg).withSystemBottom(context),
          itemCount: lines.length,
          itemBuilder: (context, index) {
            final raw = lines[index].trimRight();
            if (raw.isEmpty) return const SizedBox(height: AppSpacing.sm);
            if (raw.startsWith('# ')) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(raw.substring(2), style: t.headlineSmall),
              );
            }
            if (raw.startsWith('## ')) {
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
                child: Text(raw.substring(3), style: t.titleMedium),
              );
            }
            final bullet = raw.startsWith('- ');
            final text = Text.rich(policyInline(bullet ? raw.substring(2) : raw), style: t.bodyLarge);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: bullet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(child: Text('•', style: t.bodyLarge)),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: text),
                      ],
                    )
                  : text,
            );
          },
        ),
      ),
    );
  }
}

/// Một dòng của bản chính sách thành các đoạn chữ: `**…**` in đậm (`emphasisStyle` của design_system), bỏ
/// dấu `` ` ``, liên kết `[chữ](địa chỉ)` thành "chữ (địa chỉ)" (địa chỉ không bấm được, chọn để chép như mọi chữ khác).
TextSpan policyInline(String line) {
  final plain = line
      .replaceAll('`', '')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)\s]+)\)'), (m) => '${m[1]} (${m[2]})');
  final parts = plain.split('**');
  final bold = emphasisStyle(null);
  return TextSpan(
    children: [
      for (var i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: i.isOdd ? bold : null),
    ],
  );
}
