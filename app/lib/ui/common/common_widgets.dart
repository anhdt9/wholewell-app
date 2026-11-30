/// Các thành phần giao diện dùng chung theo `docs/design/mvp-overview.md`.
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';
import '../labels.dart';

export '../design_system/tokens.dart';
export 'data_viz.dart';

/// Hàng 2 đầu tự động chuyển sang xếp dọc khi cỡ chữ hệ thống >= 1.3x.
class ResponsiveStatRow extends StatelessWidget {
  final Widget leading;
  final Widget trailing;
  final double gap;

  const ResponsiveStatRow({super.key, required this.leading, required this.trailing, this.gap = AppSpacing.sm});

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    if (textScale >= 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          SizedBox(height: gap / 2),
          trailing,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: leading),
        SizedBox(width: gap),
        trailing,
      ],
    );
  }
}

/// Hiển thị thông báo SnackBar nhất quán trên toàn app.
abstract final class AppFeedback {
  static void showSnack(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: duration, content: Text(message), action: action));
  }
}

/// Hộp thoại xác nhận hành động 2 nút chuẩn (`Hủy` hoặc [cancelLabel] / [confirmLabel]).
Future<bool> showConfirmDialog(
  BuildContext context, {
  String? title,
  String? message,
  String? cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: title == null ? null : Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel ?? AppLocalizations.of(ctx).cancelAction),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Các nút chọn bữa theo cài đặt `Giờ trong ngày` (luôn giữ `Phụ` và [alwaysInclude]).
List<ButtonSegment<Meal>> enabledMealSegments(
  AppLocalizations l10n,
  DayTimesSettings settings, {
  Meal? alwaysInclude,
}) => [
  if (settings.hasBreakfast || alwaysInclude == Meal.breakfast)
    ButtonSegment(value: Meal.breakfast, label: Text(l10n.mealBreakfastShort)),
  if (settings.hasLunch || alwaysInclude == Meal.lunch)
    ButtonSegment(value: Meal.lunch, label: Text(l10n.mealLunchShort)),
  if (settings.hasDinner || alwaysInclude == Meal.dinner)
    ButtonSegment(value: Meal.dinner, label: Text(l10n.mealDinnerShort)),
  ButtonSegment(value: Meal.snack, label: Text(l10n.mealSnackShort)),
];

/// Hiển thị số kcal; biến mất hoàn toàn (không chiếm chỗ) khi bật "Ẩn số calo".
class CalorieText extends StatelessWidget {
  final double? kcal;
  final String prefix;
  final String suffix;
  final TextStyle? style;

  /// Đang bật "Ẩn số calo".
  final bool hide;

  const CalorieText(this.kcal, {super.key, required this.hide, this.prefix = '', this.suffix = ' kcal', this.style});

  @override
  Widget build(BuildContext context) {
    if (hide || kcal == null) return const SizedBox.shrink();
    return Text('$prefix${kcal!.round()}$suffix', style: tabularNumberStyle(style));
  }
}

/// Nhãn chữ "ước tính" (hoặc [label]) cho món công thức hoặc giá trị AI.
class EstimateChip extends StatelessWidget {
  final String? label;
  const EstimateChip({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: AppRadius.pillRadius),
      child: Text(
        label ?? AppLocalizations.of(context).estimateChip,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
      ),
    );
  }
}

/// Ghi chú an toàn / dữ liệu trung tính (không phải cờ vượt giới hạn).
class SafetyNote extends StatelessWidget {
  final String message;
  const SafetyNote({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 18, color: cs.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}

/// Một mục của thẻ Lưu ý lịch: câu lưu ý và dòng phụ (vd. giờ các lịch liên quan).
class ScheduleNoteItem {
  const ScheduleNoteItem({required this.message, this.detail});

  final String message;
  final String? detail;
}

/// Lưu ý lịch trên Hôm nay: xem trước mục đầu, "Xem thêm {n} lưu ý" / "Thu gọn" khi có nhiều mục; "Đã hiểu" thu gọn
/// thành 1 dòng (tự mở lại khi lịch đổi).
class CollapsibleScheduleNote extends StatefulWidget {
  final List<ScheduleNoteItem> items;
  final bool collapsed;
  final VoidCallback onAcknowledge;

  const CollapsibleScheduleNote({super.key, required this.items, required this.collapsed, required this.onAcknowledge});

  @override
  State<CollapsibleScheduleNote> createState() => _CollapsibleScheduleNoteState();
}

class _CollapsibleScheduleNoteState extends State<CollapsibleScheduleNote> {
  bool _manualExpand = false;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final showCompact = widget.collapsed && !_manualExpand;
    final l10n = AppLocalizations.of(context);
    final items = widget.items;
    final visible = _showAll ? items : items.take(1).toList();
    final hidden = items.length - 1;

    return SurfaceCard(
      child: showCompact
          ? InkWell(
              onTap: () => setState(() {
                _manualExpand = true;
                _showAll = true;
              }),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Icon(LucideIcons.info, size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(child: Text(l10n.scheduleNoteCollapsed(items.length), style: t.bodySmall)),
                    const Icon(LucideIcons.chevronRight, size: 18),
                  ],
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.info, size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(child: Text(l10n.scheduleNoticePill, style: t.titleSmall)),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _manualExpand = false;
                          _showAll = false;
                        });
                        widget.onAcknowledge();
                      },
                      child: Text(l10n.gotItAction),
                    ),
                  ],
                ),
                for (final it in visible) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(it.message, style: t.bodySmall),
                  ),
                  if (it.detail != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        it.detail!,
                        style: tabularNumberStyle(t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ),
                    ),
                ],
                if (hidden > 0)
                  TextButton.icon(
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
                    onPressed: () => setState(() => _showAll = !_showAll),
                    icon: Icon(_showAll ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18),
                    label: Text(_showAll ? l10n.scheduleNoteShowLess : l10n.scheduleNoteShowMore(hidden)),
                  ),
              ],
            ),
    );
  }
}

/// Thẻ "Bạn có biết" đứng yên ở cuối màn Hôm nay.
class TipCard extends StatelessWidget {
  final String text;
  final VoidCallback onViewSource;
  final VoidCallback onHide;

  const TipCard({super.key, required this.text, required this.onViewSource, required this.onHide});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.tipCardTitle, style: t.titleSmall),
          const SizedBox(height: 6),
          Text(text, style: t.bodyMedium),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(onPressed: onViewSource, child: Text(l10n.tipCardViewSource)),
              TextButton(onPressed: onHide, child: Text(l10n.hideAction)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dòng mục đã ghi (chạm mở sửa, tôn trọng Ẩn số calo và cỡ chữ 200%).
class EntryTile extends StatelessWidget {
  final IconData leadingIcon;
  final String title;
  final String subtitle;
  final String timeText;
  final double? kcal;

  /// Đang bật "Ẩn số calo".
  final bool hideCalories;
  final bool isEstimate;
  final VoidCallback? onTap;

  const EntryTile({
    super.key,
    required this.leadingIcon,
    required this.title,
    required this.subtitle,
    required this.timeText,
    this.kcal,
    required this.hideCalories,
    this.isEstimate = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final hasKcal = kcal != null && kcal! > 0;
    final metaChildren = [
      Text(timeText, style: tabularNumberStyle(t.bodySmall)),
      if (hasKcal) CalorieText(kcal, hide: hideCalories, suffix: ' kcal', style: tabularNumberStyle(t.labelSmall)),
    ];

    return ListTile(
      minTileHeight: 56,
      leading: Icon(leadingIcon),
      title: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: t.bodyLarge),
          if (isEstimate) const EstimateChip(),
        ],
      ),
      subtitle: textScale >= 1.3
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subtitle, style: t.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: metaChildren,
                ),
              ],
            )
          : Text(subtitle, style: t.bodySmall),
      trailing: textScale >= 1.3
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: metaChildren,
            ),
      onTap: onTap,
    );
  }
}

/// Mở Bottom Sheet chuẩn với `SafeArea`, bo trên 24 px, drag handle và tự đệm bàn phím.
Future<T?> showAppModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTopRadius),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(top: false, child: builder(ctx)),
    ),
  );
}

/// Khung chuẩn các bước thiết lập (`1/3`..`3/3`, nâng cấp): nút chính luôn thấy khi bàn phím mở.
class StepScaffold extends StatelessWidget {
  final String? stepLabel;
  final String? title;
  final VoidCallback? onBack;
  final Widget body;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool busy;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const StepScaffold({
    super.key,
    this.stepLabel,
    this.title,
    this.onBack,
    required this.body,
    required this.primaryLabel,
    this.onPrimary,
    this.busy = false,
    this.secondaryLabel,
    this.onSecondary,
  });

  static ({int current, int total})? _parseStepProgress(String? label) {
    if (label == null) return null;
    final m = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(label.trim());
    if (m == null) return null;
    final cur = int.tryParse(m.group(1)!);
    final tot = int.tryParse(m.group(2)!);
    if (cur == null || tot == null || tot <= 1 || cur < 1 || cur > tot) return null;
    return (current: cur, total: tot);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final progress = _parseStepProgress(stepLabel);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: AppLocalizations.of(context).backAction,
                icon: const Icon(LucideIcons.arrowLeft),
                onPressed: busy ? null : onBack,
              ),
        title: title != null ? Text(title!) : null,
        actions: [
          if (stepLabel != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(child: Text(stepLabel!, style: tabularNumberStyle(t.titleSmall))),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (progress != null) _StepProgressBar(current: progress.current, total: progress.total),
            Expanded(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), child: body),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: busy ? null : onPrimary,
                    child: busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(primaryLabel),
                  ),
                  if (secondaryLabel != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: busy ? null : onSecondary,
                      child: Text(secondaryLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thanh tiến độ nhiều đoạn mảnh cho các bước thiết lập (`1/3`, `2/3`, `3/3`).
class _StepProgressBar extends StatelessWidget {
  final int current;
  final int total;
  const _StepProgressBar({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    return Semantics(
      label: AppLocalizations.of(context).stepProgress(current, total),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Row(
          children: [
            for (var i = 1; i <= total; i++) ...[
              if (i > 1) const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= current ? cs.primary : ww.subtleSurface,
                    borderRadius: AppRadius.pillRadius,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Hộp thoại xác nhận gõ `XÓA` khi rút đồng ý hoặc xóa toàn bộ dữ liệu trên máy.
Future<bool> showWipeConfirmDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  var typed = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final cs = Theme.of(ctx).colorScheme;
        final canConfirm = typed.trim() == l10n.wipeConfirmWord;
        return AlertDialog(
          title: Text(l10n.wipeTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.wipeBody),
              const SizedBox(height: 12),
              Text(l10n.wipeTypeToConfirm(l10n.wipeConfirmWord)),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(hintText: l10n.wipeConfirmWord),
                onChanged: (v) => setState(() => typed = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: canConfirm ? () => Navigator.of(ctx).pop(true) : null,
              child: Text(l10n.wipeConfirmAction),
            ),
          ],
        );
      },
    ),
  );
  return ok == true;
}

/// Thông báo ngắn 7 giây sau khi ghi nước, kèm nút Hoàn tác.
void showUndoWaterSnack(BuildContext context, {required double ml, required Future<void> Function() onUndo}) =>
    AppFeedback.showSnack(
      context,
      AppLocalizations.of(context).waterLoggedSnack(fmtWaterMl(ml)),
      duration: const Duration(seconds: 7),
      action: SnackBarAction(label: AppLocalizations.of(context).undoAction, onPressed: onUndo),
    );

/// Format giờ phút theo 24 giờ (`07:30`).
String fmtTime24(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Nhãn ngày ngắn gọn ("hôm nay, 23/11", "hôm qua, 22/11", "21/11").
String fmtShortDay(AppLocalizations l10n, DateTime d, {DateTime? now}) {
  final n = now ?? clock.now();
  final today = DateTime(n.year, n.month, n.day);
  final target = DateTime(d.year, d.month, d.day);
  final diff = today.difference(target).inDays;
  return switch (diff) {
    0 => l10n.shortDayToday(d.day, d.month),
    1 => l10n.shortDayYesterday(d.day, d.month),
    _ => l10n.shortDayOther(d.day, d.month),
  };
}
