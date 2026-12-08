/// Hộp thoại "chỉ còn hộp hết hạn" dùng chung cho Ghi bổ sung và lần uống theo lịch.
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Chỉ còn hộp hết hạn: trừ vào hộp hết hạn hay chỉ ghi lần uống; null khi đóng hộp thoại (không ghi).
Future<ExpiredBoxChoice?> askExpiredBox(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDialog<ExpiredBoxChoice>(
    context: context,
    builder: (ctx) => AlertDialog(
      // Cuộn khi chữ lớn (trước đây bản ở luồng lịch thiếu, rà soát 09/12/2026 mục 9.1).
      scrollable: true,
      title: Text(l10n.doseExpiredTitle),
      content: Text(l10n.doseExpiredBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.skip), child: Text(l10n.doseExpiredSkip)),
        TextButton(onPressed: () => Navigator.pop(ctx, ExpiredBoxChoice.deduct), child: Text(l10n.doseExpiredDeduct)),
      ],
    ),
  );
}
