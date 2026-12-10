/// Bảng cảnh báo lịch vượt giới hạn an toàn (K4): trước khi lưu lịch, trước khi cho uống lại, và khi mở thẻ cảnh báo ở
/// Thời gian biểu.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart' show allWeekdays;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import '../labels.dart';
import 'common_widgets.dart';

/// Mở bảng; trả true khi người dùng chọn [confirmLabel] (vd. "Vẫn lưu"), nút chính [backLabel] trả false. Không có
/// [confirmLabel] thì bảng chỉ để xem, một nút "Đóng".
Future<bool> showUlWarningSheet(
  BuildContext context, {
  required List<UlFlag> flags,
  required ReferencePack pack,
  required bool caution,
  Map<String, int> flagDays = const {},
  String? backLabel,
  String? confirmLabel,
}) async {
  final ok = await showDsBottomSheet<bool>(
    context: context,
    header: (ctx) => SheetTitle(AppLocalizations.of(ctx).scheduleUlTitle),
    builder: (ctx) => _UlWarningList(flags: flags, pack: pack, caution: caution, flagDays: flagDays),
    actions: (ctx) {
      final l10n = AppLocalizations.of(ctx);
      return SheetActions(
        primary: FilledButton(onPressed: () => Navigator.pop(ctx, false), child: Text(backLabel ?? l10n.closeAction)),
        secondary: confirmLabel == null
            ? null
            : TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
      );
    },
  );
  return ok == true;
}

/// Thẻ cảnh báo từng chất vượt giới hạn theo lịch; chế độ thận trọng thì thêm dòng nhắc chung ở đầu.
class _UlWarningList extends StatelessWidget {
  const _UlWarningList({required this.flags, required this.pack, required this.caution, required this.flagDays});

  final List<UlFlag> flags;
  final ReferencePack pack;
  final bool caution;

  /// Các thứ có cờ của từng chất (mặt nạ 7 bit); chất vượt cả 7 thứ hay không có mục thì không ghi "Vào".
  final Map<String, int> flagDays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final units = NutrientUnits.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (caution) ...[SafetyNote(message: l10n.cautionBanner), const SizedBox(height: AppSpacing.md)],
        for (final (i, f) in flags.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          NoticeCard(
            tone: NoticeTone.error,
            icon: AppDuotone.warning,
            title: l10n.scheduleUlAmount(
              pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
              units.text(f.nutrientId, f.amount),
              units.unitOf(pack, f.nutrientId),
            ),
            children: [
              if (flagDays[f.nutrientId] case final mask? when mask != allWeekdays) ...[
                Text(l10n.scheduleUlOnDays(weekdaysSummary(l10n, mask).toLowerCase())),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                l10n.scheduleUlLimit(
                  units.withUnit(pack, f.nutrientId, f.ul),
                  units.withUnit(pack, f.nutrientId, f.excess),
                  f.percentOver.round(),
                ),
                style: tabularNumberStyle(t.bodyMedium),
              ),
              if (f.scope == UlScope.total) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.scheduleUlFoodNote, style: t.bodySmall),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.scheduleAskDoctor, style: t.bodySmall),
            ],
          ),
        ],
      ],
    );
  }
}
