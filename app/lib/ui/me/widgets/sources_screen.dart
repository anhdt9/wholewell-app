/// Màn Nguồn số liệu, route `/me/sources`: chuẩn tham chiếu và nguồn NIH ODS cho các quy tắc lịch.
///
/// Chỉ đọc gói dữ liệu đi kèm bản cài nên không cần ViewModel.
library;

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/system_bar_padding.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key, required this.pack, this.highlightRuleId, this.openUrl});

  final ReferencePack pack;

  /// Mở đường dẫn bằng trình duyệt của máy; false khi không mở được. Null thì đường dẫn chỉ để chép.
  final Future<bool> Function(String url)? openUrl;

  /// Quy tắc được tô nổi (mở từ thẻ "Bạn có biết" trên Hôm nay).
  final String? highlightRuleId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.meSources)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
        children: [
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.sourcesPackVersion(pack.version), style: t.bodySmall),
          ),
          // Mỗi nhóm một thẻ nhóm, mỗi mục là dòng nhiều hàng (thiết kế dai-tu-giao-dien, Nguồn số liệu).
          SectionHeader.aboveCard(l10n.sourcesRulesHeader),
          Gutter(
            child: GroupCard(
              dividerInset: GroupCard.textRowTextInset,
              children: [
                for (final r in pack.scheduleRules)
                  _RuleItem(
                    rule: r,
                    sourceTitle: pack.sources[r.source]?.title ?? r.source,
                    highlighted: r.id == highlightRuleId,
                    openUrl: openUrl,
                  ),
              ],
            ),
          ),
          SectionHeader.aboveCard(l10n.sourcesAllHeader),
          Gutter(
            child: GroupCard(
              dividerInset: GroupCard.textRowTextInset,
              children: [
                for (final s in pack.sources.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(s.title, style: t.bodyLarge),
                        _SourceLink(url: s.url, openUrl: openUrl, style: t.bodySmall),
                        if (s.retrieved case final date?)
                          Text(
                            l10n.sourcesRetrievedDate(fmtIsoDate(date)),
                            style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Một quy tắc lịch: câu quy tắc, nguồn và ngày tra, đường dẫn, câu trích gốc.
class _RuleItem extends StatefulWidget {
  const _RuleItem({required this.rule, required this.sourceTitle, required this.highlighted, this.openUrl});

  final ScheduleRule rule;
  final String sourceTitle;
  final bool highlighted;
  final Future<bool> Function(String url)? openUrl;

  @override
  State<_RuleItem> createState() => _RuleItemState();
}

class _RuleItemState extends State<_RuleItem> {
  @override
  void initState() {
    super.initState();
    if (!widget.highlighted) return;
    // Mở từ "Bạn có biết": cuộn tới đúng quy tắc đó.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 0.1, duration: Durations.medium2);
    });
  }

  @override
  Widget build(BuildContext context) {
    final _RuleItem(:rule, :sourceTitle, :highlighted, :openUrl) = widget;
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final color = highlighted ? cs.onSecondaryContainer : cs.onSurface;
    final small = t.bodySmall?.copyWith(color: color);
    return DecoratedBox(
      decoration: BoxDecoration(color: highlighted ? cs.secondaryContainer : null),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(rule.messageVi, style: t.titleSmall?.copyWith(color: color)),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.sourcesRuleSource(sourceTitle, fmtIsoDate(rule.accessedDate)), style: small),
            const SizedBox(height: AppSpacing.xs),
            _SourceLink(url: rule.url, openUrl: openUrl, style: small),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.sourcesQuote(rule.quote), style: small),
          ],
        ),
      ),
    );
  }
}

/// Đường dẫn nguồn: chạm mở bằng trình duyệt của máy (màu chính, gạch dưới); nhấn giữ chép đường dẫn. Không mở được thì
/// báo bằng thông báo nhỏ (chủ dự án yêu cầu 09/12/2026).
class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.url, required this.openUrl, this.style});

  final String url;
  final Future<bool> Function(String url)? openUrl;
  final TextStyle? style;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).sourcesLinkFailed;
    final ok = await openUrl!(url);
    if (!ok) {
      AppFeedback.show(messenger, failed);
    }
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).sourcesLinkCopied;
    await Clipboard.setData(ClipboardData(text: url));
    AppFeedback.show(messenger, copied);
  }

  /// Đường dẫn để hiện: thêm chỗ ngắt dòng không thấy được sau / _ - . nên đường dẫn dài không bị bẻ giữa từ trong thẻ
  /// hẹp. Mở và chép vẫn dùng [url] gốc.
  static String _breakable(String url) => url.replaceAllMapped(RegExp('[/_.-]'), (m) => '${m[0]}\u200B');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (openUrl == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.minTarget),
        child: SelectableText(url, style: style),
      );
    }
    return Semantics(
      link: true,
      child: InkWell(
        onTap: () => _open(context),
        onLongPress: () => _copy(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.minTarget),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _breakable(url),
              semanticsLabel: url,
              style: style?.copyWith(
                color: cs.primary,
                decoration: TextDecoration.underline,
                decorationColor: cs.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
