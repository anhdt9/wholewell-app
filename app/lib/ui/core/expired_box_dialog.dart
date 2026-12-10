/// Hộp thoại "chỉ còn hộp hết hạn" dùng chung cho Ghi bổ sung và lần uống theo lịch.
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';

/// Chỉ còn hộp hết hạn: trừ vào hộp hết hạn hay chỉ ghi lần uống; null khi đóng hộp thoại (không ghi).
Future<ExpiredBoxChoice?> askExpiredBox(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDsDialog<ExpiredBoxChoice>(
    context: context,
    builder: (ctx) => DsDialog(
      title: l10n.doseExpiredTitle,
      message: l10n.doseExpiredBody,
      actions: [
        DsDialogAction(l10n.doseExpiredSkip, onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip)),
        DsDialogAction(l10n.doseExpiredDeduct, onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct)),
      ],
    ),
  );
}
