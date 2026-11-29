/// Màn Nguồn số liệu, route `/me/sources`: chuẩn tham chiếu và nguồn NIH ODS cho các quy tắc lịch.
///
/// Chỉ đọc gói dữ liệu đi kèm bản cài nên không cần ViewModel.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key, required this.pack, this.highlightRuleId});

  final ReferencePack pack;

  /// Quy tắc được tô nổi (mở từ thẻ "Bạn có biết" trên Hôm nay).
  final String? highlightRuleId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.meSources)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.sourcesPackVersion(pack.version), style: t.bodySmall),
          const SizedBox(height: 16),
          Text(l10n.sourcesRulesHeader, style: t.titleMedium),
          const SizedBox(height: 8),
          for (final r in pack.scheduleRules)
            SurfaceCard(
              margin: const EdgeInsets.only(bottom: 10),
              color: r.id == highlightRuleId ? cs.secondaryContainer : cs.surfaceContainerLow,
              borderColor: r.id == highlightRuleId ? cs.primary : cs.outlineVariant,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.messageVi, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    l10n.sourcesRuleSource(pack.sources[r.source]?.title ?? r.source, r.accessedDate),
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  SelectableText(r.url, style: t.bodySmall?.copyWith(color: cs.primary)),
                  const SizedBox(height: 4),
                  Text(l10n.sourcesQuote(r.quote), style: t.bodySmall),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Text(l10n.sourcesAllHeader, style: t.titleMedium),
          const SizedBox(height: 8),
          for (final s in pack.sources.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.title),
              subtitle: SelectableText(s.retrieved == null ? s.url : l10n.sourcesRetrieved(s.url, s.retrieved!)),
            ),
        ],
      ),
    );
  }
}
