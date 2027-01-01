/// Một chất vượt giới hạn an toàn, bày một cách ở mọi chỗ (đặc tả ul-card-unify, mục 1): tên và lượng đỏ; "Giới hạn …
/// /ngày · vượt … (…%)" với phần vượt đỏ; các dòng thêm tùy chỗ. Hai kiểu: [UlFlagRow] trong khung tóm tắt
/// ([WarningsBox]: Hôm nay, Lần uống hôm nay), [UlFlagCard] mỗi chất một thẻ (bảng chuông, bảng cảnh báo lịch, bảng
/// sau khi ghi) và [UlFlagLines] trong một thẻ chung (xem trước khi ghi món, lần uống).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import 'common_widgets.dart';
import 'warnings_box.dart';

/// Câu phạm vi khi giới hạn chỉ tính một phần lượng nạp; null khi tính mọi nguồn.
String? ulScopeText(AppLocalizations l10n, UlScope s) => switch (s) {
  UlScope.total => null,
  UlScope.supplement => l10n.todayUlScopeSupplement,
  UlScope.synthetic => l10n.todayUlScopeSynthetic,
};

/// Số liệu đã định dạng của một chất, dùng chung cho hai kiểu.
class _UlText {
  _UlText(BuildContext context, this.flag, ReferencePack pack)
    : l10n = AppLocalizations.of(context),
      name = pack.nutrients[flag.nutrientId]?.nameVi ?? flag.nutrientId,
      _units = NutrientUnits.of(context),
      _unit = NutrientUnits.of(context).unitOf(pack, flag.nutrientId);

  final AppLocalizations l10n;
  final UlFlag flag;
  final String name;
  final NutrientUnits _units;
  final String _unit;

  String _n(double v) => _units.text(flag.nutrientId, v);
  int get pct => flag.percentOver.round();
  String get amount => l10n.todayUlAmount(_n(flag.amount), _unit);
  String get limitPart => l10n.ulLimitPart(_n(flag.ul), _unit);
  String get excessPart => l10n.ulExcessPart(_n(flag.excess), _unit, pct);
  String? get scope => ulScopeText(l10n, flag.scope);

  /// Nhãn trợ năng: tên, lượng, giới hạn, mức vượt, phạm vi.
  String get semantics => [
    l10n.ulRowSemantics(
      name,
      amount,
      l10n.todayUlAmount(_n(flag.ul), _unit),
      l10n.todayUlAmount(_n(flag.excess), _unit),
      pct,
    ),
    ?scope,
  ].join(', ');

  /// Dòng giới hạn: phần vượt đỏ; [appendScope] nối câu phạm vi vào cuối (khung tóm tắt).
  Widget limitLine(BuildContext context, {required bool appendScope}) {
    final t = Theme.of(context).textTheme;
    final red = context.dsColors.danger.text;
    final s = scope;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: limitPart),
          TextSpan(
            text: excessPart,
            style: t.labelMedium?.copyWith(color: red),
          ),
          if (appendScope && s != null) TextSpan(text: l10n.todayUlScopeAppend(s)),
        ],
      ),
      style: tabularNumberStyle(t.bodyMedium),
    );
  }
}

/// Dòng giới hạn của một chất vượt ("Giới hạn …/ngày · vượt … (…%) · phạm vi"), trong phần mở ra của chất ở màn Tổng
/// các chất theo lịch.
class UlLimitLine extends StatelessWidget {
  const UlLimitLine({super.key, required this.flag, required this.pack});

  final UlFlag flag;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) => _UlText(context, flag, pack).limitLine(context, appendScope: true);
}

/// Một chất trong khung tóm tắt: cả mục là một nút ([onTap]), nhãn trợ năng đọc đủ số và [tapHint].
class UlFlagRow extends StatelessWidget {
  const UlFlagRow({super.key, required this.flag, required this.pack, required this.onTap, required this.tapHint});

  final UlFlag flag;
  final ReferencePack pack;
  final VoidCallback onTap;

  /// Việc chạm làm, cuối nhãn trợ năng ("Xem chi tiết", "Xem cảnh báo lịch").
  final String tapHint;

  @override
  Widget build(BuildContext context) {
    final u = _UlText(context, flag, pack);
    // Mỗi mục một nút riêng (container): không gộp vào nhãn của cả khung.
    return Semantics(
      container: true,
      button: true,
      label: '${u.semantics}. $tapHint',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: WarningLines(
          title: u.name,
          amount: u.amount,
          amountColor: context.dsColors.danger.text,
          chevron: true,
          details: [u.limitLine(context, appendScope: true)],
        ),
      ),
    );
  }
}

/// Một chất một thẻ lưu ý tông nguy hiểm: tiêu đề là tên, lượng đỏ ở đuôi (kèm › khi có [onTap]); dưới là [before]
/// (vd. "Vào: thứ…"), dòng giới hạn, dòng phạm vi, rồi [after] (nguồn, câu về món ăn, hỏi bác sĩ…).
class UlFlagCard extends StatelessWidget {
  const UlFlagCard({
    super.key,
    required this.flag,
    required this.pack,
    this.onTap,
    this.before = const [],
    this.after = const [],
  });

  final UlFlag flag;
  final ReferencePack pack;
  final VoidCallback? onTap;
  final List<Widget> before;
  final List<Widget> after;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final u = _UlText(context, flag, pack);
    final scope = u.scope;
    return NoticeCard(
      tone: NoticeTone.error,
      icon: AppDuotone.warning,
      title: u.name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(u.amount, style: tabularNumberStyle(t.titleSmall?.copyWith(color: context.dsColors.danger.text))),
          if (onTap != null) ...[const SizedBox(width: AppSpacing.xs), const Chevron()],
        ],
      ),
      onTap: onTap,
      children: [
        ...before,
        u.limitLine(context, appendScope: false),
        if (scope != null && scope.isNotEmpty)
          Text(scope[0].toUpperCase() + scope.substring(1), style: tabularNumberStyle(t.bodySmall)),
        ...after,
      ],
    );
  }
}

/// Một chất trong thẻ xem trước chung (không chạm): tên và lượng đỏ, dưới là dòng giới hạn kèm phạm vi.
class UlFlagLines extends StatelessWidget {
  const UlFlagLines({super.key, required this.flag, required this.pack});

  final UlFlag flag;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final u = _UlText(context, flag, pack);
    return Semantics(
      container: true,
      label: u.semantics,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResponsiveStatRow(
            leading: Text(u.name, style: ListRow.titleStyle(context)),
            trailing: Text(
              u.amount,
              style: tabularNumberStyle(t.titleSmall?.copyWith(color: context.dsColors.danger.text)),
            ),
          ),
          u.limitLine(context, appendScope: true),
        ],
      ),
    );
  }
}
