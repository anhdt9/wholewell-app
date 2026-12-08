/// Màn Nguồn số liệu, route `/me/sources`: chuẩn tham chiếu và nguồn NIH ODS cho các quy tắc lịch.
///
/// Chỉ đọc gói dữ liệu đi kèm bản cài nên không cần ViewModel.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/system_bar_padding.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key, required this.pack, this.highlightRuleId});

  final ReferencePack pack;

  /// Quy tắc được tô nổi (mở từ thẻ "Bạn có biết" trên Hôm nay).
  final String? highlightRuleId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.meSources)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm).withSystemBottom(context),
        children: [
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.sourcesPackVersion(pack.version), style: t.bodySmall),
          ),
          SectionHeader(l10n.sourcesRulesHeader),
          for (final (i, r) in pack.scheduleRules.indexed) ...[
            if (i > 0) const Divider(),
            _RuleItem(
              rule: r,
              sourceTitle: pack.sources[r.source]?.title ?? r.source,
              highlighted: r.id == highlightRuleId,
            ),
          ],
          SectionHeader(l10n.sourcesAllHeader),
          for (final s in pack.sources.values)
            ListTile(
              title: Text(s.title),
              subtitle: SelectableText(s.retrieved == null ? s.url : l10n.sourcesRetrieved(s.url, s.retrieved!)),
            ),
        ],
      ),
    );
  }
}

/// Một quy tắc lịch: câu quy tắc, nguồn và ngày tra, đường dẫn, câu trích gốc.
class _RuleItem extends StatelessWidget {
  const _RuleItem({required this.rule, required this.sourceTitle, required this.highlighted});

  final ScheduleRule rule;
  final String sourceTitle;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final color = highlighted ? cs.onSecondaryContainer : cs.onSurface;
    final small = t.bodySmall?.copyWith(color: color);
    return ColoredBox(
      color: highlighted ? cs.secondaryContainer : Colors.transparent,
      child: Gutter(
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(rule.messageVi, style: t.titleSmall?.copyWith(color: color)),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.sourcesRuleSource(sourceTitle, rule.accessedDate), style: small),
            const SizedBox(height: AppSpacing.xs),
            // Đường dẫn chỉ để đọc, chép: không dùng màu chính, kẻo tưởng bấm mở được.
            SelectableText(rule.url, style: small),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.sourcesQuote(rule.quote), style: small),
          ],
        ),
      ),
    );
  }
}
