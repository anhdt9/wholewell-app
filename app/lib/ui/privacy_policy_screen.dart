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
            final clean = raw.replaceAll('**', '').replaceAll('`', '');
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(clean, style: t.bodyLarge),
            );
          },
        ),
      ),
    );
  }
}
