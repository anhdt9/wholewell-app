/// Các thẻ nhắc ở Hôm nay: tuổi đã cập nhật, nhắc giờ có thể trễ, nhắc sao lưu.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import 'tile_avatar.dart';

class AgeBumpedBanner extends StatelessWidget {
  final int age;
  final VoidCallback onEdit;
  final VoidCallback onDismiss;
  const AgeBumpedBanner({super.key, required this.age, required this.onEdit, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NoticeCard(
      message: l10n.todayAgeBumped(age),
      actions: [
        TextButton(onPressed: onEdit, child: Text(l10n.todayAgeBumpedEdit)),
        IconButton(tooltip: l10n.todayAgeBumpedClose, icon: const Icon(Symbols.close), onPressed: onDismiss),
      ],
    );
  }
}

class LateReminderCard extends StatelessWidget {
  const LateReminderCard({super.key, required this.onAllow, required this.onLater});

  final VoidCallback onAllow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ReminderCard(
      icon: Symbols.schedule,
      title: l10n.todayLateReminderTitle,
      body: l10n.todayLateReminderBody,
      actions: [
        TextButton(onPressed: onLater, child: Text(l10n.todayLateReminderLater)),
        TextButton(onPressed: onAllow, child: Text(l10n.remindersAllowExact)),
      ],
    );
  }
}

/// Thẻ nhắc sao lưu: chưa sao lưu hoặc lâu chưa sao lưu; "Để sau" ẩn 14 ngày. Thẻ lưu ý một câu, hai nút cùng hàng,
/// không ô biểu tượng tròn (rà mật độ 09/12/2026, D5).
class BackupReminderCard extends StatelessWidget {
  const BackupReminderCard({super.key, required this.daysSince, required this.onBackup, required this.onLater});

  final int? daysSince;
  final VoidCallback onBackup;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = daysSince;
    return NoticeCard(
      icon: Symbols.cloud_upload,
      message: days == null ? l10n.backupRemindNever : l10n.backupRemindDays(days),
      actions: [
        TextButton(onPressed: onLater, child: Text(l10n.backupRemindLater)),
        TextButton(onPressed: onBackup, child: Text(l10n.backupRemindAction)),
      ],
    );
  }
}

/// Thẻ viền nhắc một việc nên làm: biểu tượng tròn, tiêu đề, nội dung, các nút chữ canh phải (không đủ chỗ trên một
/// hàng thì xếp dọc).
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.icon, required this.title, required this.body, required this.actions});

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: ExcludeSemantics(
            child: TileAvatar(icon: icon, color: Theme.of(context).colorScheme.primary),
          ),
          title: Text(title),
          subtitle: Text(body),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.xs),
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            overflowSpacing: AppSpacing.sm,
            children: actions,
          ),
        ),
      ],
    ),
  );
}
