/// Bảng cảnh báo lịch vượt giới hạn an toàn (K4): trước khi lưu lịch, trước khi cho uống lại, và khi mở thẻ cảnh báo ở
/// Thời gian biểu.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import 'common_widgets.dart';

/// Mở bảng; trả true khi người dùng chọn [confirmLabel] (vd. "Vẫn lưu"), nút chính [backLabel] trả false. Không có
/// [confirmLabel] thì bảng chỉ để xem, một nút "Đóng".
Future<bool> showUlWarningSheet(
  BuildContext context, {
  required List<UlFlag> flags,
  required ReferencePack pack,
  required bool caution,
  String? backLabel,
  String? confirmLabel,
}) async {
  final ok = await showDsBottomSheet<bool>(
    context: context,
    header: (ctx) => Gutter(
      bottom: AppSpacing.md,
      child: Text(AppLocalizations.of(ctx).scheduleUlTitle, style: Theme.of(ctx).textTheme.titleLarge),
    ),
    builder: (ctx) => _UlWarningList(flags: flags, pack: pack, caution: caution),
    actions: (ctx) {
      final l10n = AppLocalizations.of(ctx);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: Text(backLabel ?? l10n.closeAction)),
          if (confirmLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
            ),
          ],
        ],
      );
    },
  );
  return ok == true;
}

/// Thẻ cảnh báo từng chất vượt giới hạn theo lịch; chế độ thận trọng thì thêm dòng nhắc chung ở đầu.
class _UlWarningList extends StatelessWidget {
  const _UlWarningList({required this.flags, required this.pack, required this.caution});

  final List<UlFlag> flags;
  final ReferencePack pack;
  final bool caution;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = context.wwColors.onWarningContainer;
    final units = NutrientUnits.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (caution) ...[SafetyNote(message: l10n.cautionBanner), const SizedBox(height: AppSpacing.md)],
        for (final (i, f) in flags.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          NoticeCard(
            tone: NoticeTone.warning,
            accentColor: cs.error,
            title: l10n.scheduleUlAmount(
              pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
              units.text(f.nutrientId, f.amount),
              units.unitOf(pack, f.nutrientId),
            ),
            children: [
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.scheduleUlLimit(
                  units.text(f.nutrientId, f.ul),
                  units.text(f.nutrientId, f.excess),
                  f.percentOver.round(),
                ),
                style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
              ),
              if (f.scope == UlScope.total) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.scheduleUlFoodNote, style: t.bodySmall?.copyWith(color: fg)),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.scheduleAskDoctor, style: t.bodySmall?.copyWith(color: fg)),
            ],
          ),
        ],
      ],
    );
  }
}
