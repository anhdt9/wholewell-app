/// Thành phần giao diện dùng chung có chữ của app, dựng trên `design_system` (thiết kế dai-tu-giao-dien).
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../design_system/tokens.dart';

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

/// Thông báo có "Hoàn tác" (hay "Sửa") sau khi ghi, sau khi xóa tự đóng sau chừng này (chủ dự án chọn 04/12/2026).
const actionSnackDuration = Duration(seconds: 3);

/// Thông báo nhỏ (khung K6 của thiết kế dai-tu-giao-dien): một lần một thông báo; không nút thì tự đóng sau 4 giây. Có
/// nút thì kèm ✕ và tự đóng sau [actionSnackDuration]; ở lại tới khi bấm, đóng hoặc có thông báo khác nếu trình đọc
/// màn hình đang bật (để kịp bấm) hoặc người gọi đặt `keepOpen` (vd. "Thử lại" khi đọc lỗi).
abstract final class AppFeedback {
  static void showSnack(BuildContext context, String message, {SnackBarAction? action, bool keepOpen = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) show(messenger, message, action: action, keepOpen: keepOpen);
  }

  /// Như [showSnack] khi đã giữ sẵn [messenger] (màn đóng trước khi hiện).
  static void show(ScaffoldMessengerState messenger, String message, {SnackBarAction? action, bool keepOpen = false}) {
    // Flutter mặc định để thông báo có nút ở lại (`persist`), nên phải đặt rõ.
    final persist = action != null && (keepOpen || MediaQuery.accessibleNavigationOf(messenger.context));
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: action == null ? const Duration(seconds: 4) : actionSnackDuration,
          persist: persist,
          action: action,
          showCloseIcon: action != null,
          // Mức mặc định 0,25 đẩy "Hoàn tác" xuống hàng ở 360 dp dù câu ngắn; 0,4 giữ một hàng tới khi chữ rất lớn.
          actionOverflowThreshold: 0.4,
        ),
      );
  }
}

/// Hộp thoại xác nhận ([DsDialog]): hai nút chữ, xác nhận ở cuối; việc phá hủy dùng màu nguy hiểm.
///
/// Thân là một câu ([message]) hoặc, khi cần nhiều dòng hay ô tích, một widget ([content]); chỉ truyền một trong hai.
/// Ô tích giữ trạng thái bằng `StatefulBuilder` và bên gọi đọc giá trị sau khi hộp thoại trả `true`.
Future<bool> showConfirmDialog(
  BuildContext context, {
  String? title,
  String? message,
  Widget? content,
  String? cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDsDialog<bool>(
    context: context,
    builder: (ctx) => DsDialog(
      title: title,
      message: message,
      content: content,
      actions: [
        DsDialogAction(
          cancelLabel ?? AppLocalizations.of(ctx).cancelAction,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        DsDialogAction(confirmLabel, destructive: destructive, onPressed: () => Navigator.of(ctx).pop(true)),
      ],
    ),
  );
  return ok == true;
}

/// Chọn bữa theo cài đặt `Giờ trong ngày` (luôn giữ `Phụ` và [alwaysInclude]): thẻ lọc chọn một (C6).
class MealChips extends StatelessWidget {
  const MealChips({
    super.key,
    required this.selected,
    required this.settings,
    this.alwaysInclude,
    required this.onSelected,
    this.enabled = true,
  });

  final Meal? selected;
  final DayTimesSettings settings;
  final Meal? alwaysInclude;
  final ValueChanged<Meal> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final meals = [
      if (settings.hasBreakfast || alwaysInclude == Meal.breakfast) (Meal.breakfast, l10n.mealBreakfastShort),
      if (settings.hasLunch || alwaysInclude == Meal.lunch) (Meal.lunch, l10n.mealLunchShort),
      if (settings.hasDinner || alwaysInclude == Meal.dinner) (Meal.dinner, l10n.mealDinnerShort),
      (Meal.snack, l10n.mealSnackShort),
    ];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final (meal, label) in meals)
          PillChip(label: label, selected: meal == selected, onSelected: enabled ? (_) => onSelected(meal) : null),
      ],
    );
  }
}

/// Hiển thị số kcal; biến mất hoàn toàn (không chiếm chỗ) khi bật "Ẩn số calo".
class CalorieText extends StatelessWidget {
  final double? kcal;
  final String prefix;
  final String suffix;
  final TextStyle? style;

  /// Đang bật "Ẩn số calo".
  final bool hide;

  /// [kcal] mới chỉ là phần đã biết (có món chưa rõ hết năng lượng): ghi "ít nhất 129 kcal".
  final bool atLeast;

  /// Đứng cuối dòng: "ít nhất" nằm riêng một hàng trên số, để tên món không bị bóp trên màn hẹp.
  final bool trailing;

  const CalorieText(
    this.kcal, {
    super.key,
    required this.hide,
    this.atLeast = false,
    this.trailing = false,
    this.prefix = '',
    this.suffix = ' kcal',
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (hide || kcal == null) return const SizedBox.shrink();
    final text = '$prefix${kcal!.round()}$suffix';
    final l10n = AppLocalizations.of(context);
    return Text(
      !atLeast ? text : (trailing ? l10n.valueAtLeastStacked(text) : l10n.valueAtLeast(text)),
      textAlign: trailing ? TextAlign.end : null,
      style: tabularNumberStyle(style),
    );
  }
}

/// Nhãn "ước tính" (hoặc [label]) cho món công thức hoặc giá trị tự nhập.
class EstimateChip extends StatelessWidget {
  final String? label;
  const EstimateChip({super.key, this.label});

  @override
  Widget build(BuildContext context) => StatusTag(label ?? AppLocalizations.of(context).estimateChip);
}

/// Ghi chú an toàn, dữ liệu trung tính (không phải cờ vượt giới hạn): thẻ lưu ý mức thông tin.
class SafetyNote extends StatelessWidget {
  final String message;
  const SafetyNote({super.key, required this.message});

  @override
  Widget build(BuildContext context) => NoticeCard(message: message);
}

/// Dòng chi tiết của một lưu ý lịch đã gộp: "{sp1} + {sp2} lúc {giờ}; …" (đặc tả alerts-improve-1, mục C);
/// [parts] rỗng thì chỉ ghi các giờ [timesOfDay].
String scheduleNoticeDetailText(
  AppLocalizations l10n,
  List<({List<String?> names, int timeOfDay})> parts,
  List<int> timesOfDay,
) {
  if (parts.isEmpty) return timesOfDay.map(formatMinutesHhMm).join(' · ');
  return [
    for (final o in parts)
      l10n.scheduleNoticeOccurrence(
        [for (final n in o.names) n ?? l10n.scheduleNoticeDeletedProduct].join(' + '),
        formatMinutesHhMm(o.timeOfDay),
      ),
  ].join('; ');
}

/// Thẻ một lưu ý lịch đã gộp theo quy tắc (bảng chuông, màn Sản phẩm, Đặt lịch): câu của quy tắc và dòng sản phẩm,
/// giờ liên quan.
class ScheduleRuleNote extends StatelessWidget {
  const ScheduleRuleNote({super.key, required this.message, required this.detail});

  final String message;
  final String detail;

  @override
  Widget build(BuildContext context) => NoticeCard(
    message: message,
    children: [
      const SizedBox(height: AppSpacing.xs),
      Text(detail, style: tabularNumberStyle(Theme.of(context).textTheme.bodySmall)),
    ],
  );
}

/// Một mục của thẻ Lưu ý lịch: câu lưu ý và dòng phụ (vd. sản phẩm và giờ các lịch liên quan).
class ScheduleNoteItem {
  const ScheduleNoteItem({required this.message, this.detail});

  final String message;
  final String? detail;
}

/// Lưu ý lịch trên Hôm nay: xem trước mục đầu, "Xem thêm {n} lưu ý" / "Thu gọn" khi có nhiều mục, nút "Đã hiểu".
/// Bấm "Đã hiểu" thì nơi dùng ẩn hẳn thẻ (đặc tả alerts-improve-1, mục D); xem lại qua chuông.
class CollapsibleScheduleNote extends StatefulWidget {
  final List<ScheduleNoteItem> items;
  final VoidCallback onAcknowledge;

  const CollapsibleScheduleNote({super.key, required this.items, required this.onAcknowledge});

  @override
  State<CollapsibleScheduleNote> createState() => _CollapsibleScheduleNoteState();
}

class _CollapsibleScheduleNoteState extends State<CollapsibleScheduleNote> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final items = widget.items;
    final visible = _showAll ? items : items.take(1).toList();
    final hidden = items.length - 1;
    return NoticeCard(
      title: l10n.scheduleNoticePill,
      actions: [
        if (hidden > 0)
          TextButton.icon(
            onPressed: () => setState(() => _showAll = !_showAll),
            icon: Icon(_showAll ? AppIcons.chevronUp : AppIcons.chevronDown),
            label: Text(_showAll ? l10n.scheduleNoteShowLess : l10n.scheduleNoteShowMore(hidden)),
          ),
        TextButton(onPressed: widget.onAcknowledge, child: Text(l10n.gotItAction)),
      ],
      children: [
        for (final (i, it) in visible.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Text(it.message),
          if (it.detail != null) Text(it.detail!, style: tabularNumberStyle(t.bodySmall)),
        ],
      ],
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
    final l10n = AppLocalizations.of(context);
    return NoticeCard(
      icon: AppDuotone.tip,
      title: l10n.tipCardTitle,
      message: text,
      actions: [
        TextButton(onPressed: onViewSource, child: Text(l10n.tipCardViewSource)),
        TextButton(onPressed: onHide, child: Text(l10n.hideAction)),
      ],
    );
  }
}

/// Dòng mục đã ghi (chạm mở sửa, tôn trọng Ẩn số calo và cỡ chữ 200%).
class EntryTile extends StatelessWidget {
  final DuotoneIconData leadingIcon;

  /// Màu ô biểu tượng theo trụ cột (món, bổ sung, nước, buổi tập).
  final DsTone tone;
  final String title;

  /// null: không có dòng phụ (vd. nước dưới tiêu đề "Nước").
  final String? subtitle;
  final String timeText;
  final double? kcal;

  /// [kcal] mới chỉ là phần đã biết: ghi "ít nhất".
  final bool kcalAtLeast;

  /// Đang bật "Ẩn số calo".
  final bool hideCalories;
  final bool isEstimate;
  final VoidCallback? onTap;

  const EntryTile({
    super.key,
    required this.leadingIcon,
    required this.tone,
    required this.title,
    this.subtitle,
    required this.timeText,
    this.kcal,
    this.kcalAtLeast = false,
    required this.hideCalories,
    this.isEstimate = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final hasKcal = kcal != null && kcal! > 0;
    final meta = [
      Text(timeText, style: tabularNumberStyle(null)),
      if (hasKcal) CalorieText(kcal, hide: hideCalories, atLeast: kcalAtLeast),
    ];
    final note = subtitle;
    return ListRow(
      leading: IconBadge(leadingIcon, tone: tone),
      title: title,
      tags: [if (isEstimate) const EstimateChip()],
      subtitle: large ? null : note,
      subtitleWidget: !large
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (note != null) ...[Text(note), const SizedBox(height: AppSpacing.xs)],
                Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: meta),
              ],
            ),
      trailing: large
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: meta,
            ),
      onTap: onTap,
    );
  }
}

/// Dòng chọn giờ, ngày hay một giá trị, đặt trong thẻ nhóm: ô biểu tượng màu trụ cột [tone], nhãn, giá trị ở đuôi (chữ
/// lớn thì giá trị xuống dòng dưới); chạm mở bộ chọn. Đuôi là bút chì (sửa giá trị, không sang màn khác) giống màn Giờ
/// trong ngày (chủ dự án 07/12/2026).
class ValueTile extends StatelessWidget {
  const ValueTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.tone,
    this.errorText,
  });

  final DuotoneIconData icon;

  /// Màu ô biểu tượng; null: màu chính của app.
  final DsTone? tone;
  final String label;
  final String value;
  final VoidCallback? onTap;

  /// Lỗi của giá trị đang chọn, hiện dưới nhãn.
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final valueText = Text(value, style: tabularNumberStyle(theme.textTheme.bodyMedium));
    final error = errorText;
    final below = [
      if (large) valueText,
      if (error != null)
        Semantics(
          liveRegion: true,
          child: Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
        ),
    ];
    return ListRow(
      leading: IconBadge(icon, tone: tone ?? context.dsColors.brand),
      title: label,
      subtitleWidget: below.isEmpty
          ? null
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: below),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!large) valueText,
          if (onTap != null) ...[const SizedBox(width: AppSpacing.sm), const Icon(AppIcons.edit)],
        ],
      ),
      trailingOverhang: onTap == null ? 0 : AppSize.iconInset,
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}

/// [DestructiveTile] trong thẻ riêng ở cuối biểu mẫu, cách khối trên 24 (xóa khỏi nhật ký, bỏ cả giờ, xóa hộp…).
class DestructiveCard extends StatelessWidget {
  const DestructiveCard({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Gutter(
    top: AppSpacing.xl,
    child: GroupCard(
      children: [DestructiveTile(label: label, onPressed: onPressed)],
    ),
  );
}

/// Lề ngang của nội dung trong màn trải hết bề ngang (ô nhập, đoạn chữ, nhóm thẻ).
class Gutter extends StatelessWidget {
  const Gutter({super.key, this.top = 0, this.bottom = 0, required this.child});

  final double top;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.fromLTRB(AppSpacing.lg, top, AppSpacing.lg, bottom), child: child);
}

/// Câu hỏi Có/Không: câu hỏi và thanh chia hai ô (đặc tả ui-dong-bo); chưa trả lời thì không ô nào được đánh dấu.
class YesNoField extends StatelessWidget {
  const YesNoField({super.key, required this.question, required this.value, required this.onChanged});

  final String question;
  final bool? value;

  /// null khi đang khóa.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final changed = onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(question, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.sm),
        PillSegmented<bool>(
          segments: [
            PillSegment(value: true, label: l10n.yesAction),
            PillSegment(value: false, label: l10n.noAction),
          ],
          selected: value,
          onChanged: changed,
        ),
      ],
    );
  }
}

/// Dòng báo lỗi cho chỗ không phải ô nhập (nút chọn tệp, ô chọn, danh sách): biểu tượng và chữ 12/16 màu nguy hiểm, được
/// trình đọc màn hình đọc ngay khi hiện.
class FieldErrorText extends StatelessWidget {
  const FieldErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = context.dsColors.danger.text;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Biểu tượng 14 giữa dòng chữ 16.
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: AppSpacing.lg,
              child: Icon(AppIcons.error, size: 14, color: color),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

/// Biểu mẫu đang ghi vào ngày khác hôm nay: một dòng nói ngày, kèm biểu tượng lịch.
class LoggingDayNote extends StatelessWidget {
  const LoggingDayNote(this.day, {super.key});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Gutter(
      bottom: AppSpacing.md,
      child: Row(
        children: [
          Icon(AppIcons.calendar, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              AppLocalizations.of(context).loggingForDay(day.day, day.month),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dòng xóa, rút đồng ý ở cuối trang: màu lỗi, biểu tượng đầu dòng để thấy là bấm được (ui-dong-bo, "Nhận ra chỗ bấm
/// được"). Mở hộp thoại hoặc làm ngay, không mở màn mới nên không có mũi tên.
class DestructiveTile extends StatelessWidget {
  const DestructiveTile({super.key, required this.label, required this.onPressed, this.icon = AppDuotone.delete});

  final String label;
  final VoidCallback? onPressed;
  final DuotoneIconData icon;

  @override
  Widget build(BuildContext context) => ListRow(
    leading: IconBadge(icon, tone: context.dsColors.danger),
    title: label,
    destructive: true,
    enabled: onPressed != null,
    onTap: onPressed,
  );
}

/// Nút chữ đứng riêng một dòng trong màn trải hết bề ngang: biểu tượng đầu nút, thẳng lề nội dung.
class StandaloneTextButton extends StatelessWidget {
  const StandaloneTextButton({super.key, required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: TextButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label)),
    ),
  );
}

/// Dải mờ 24 dp ở đáy nội dung cuộn, ngay trên [BottomActions] (thiết kế dai-tu-giao-dien): nội dung mờ dần vào nền,
/// dòng cuối không dính sát nút. Nằm trong thân màn chứ không trong thanh nút: `Scaffold` vẽ thanh nút sau thông báo
/// nhỏ, dải mờ ở đó sẽ phủ lên mép dưới thông báo (thử trên S24 17/12/2026). [visible] false khi màn chưa có nút ghim.
class BottomFade extends StatelessWidget {
  const BottomFade({super.key, required this.child, this.visible = true});

  final Widget child;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final canvas = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (visible)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: AppSpacing.xl,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [canvas, canvas.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Nút ghim đáy màn: đặt vào `Scaffold.bottomNavigationBar` để thông báo nhỏ nổi phía trên nút; thân màn bọc
/// [BottomFade].
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Khung chuẩn các bước thiết lập (`1/3`..`3/3`, nâng cấp): nút chính ghim đáy, luôn thấy khi bàn phím mở. [body] trải
/// hết bề ngang (danh sách, ô chọn tràn lề); đoạn chữ và ô nhập tự đặt lề bằng [Gutter].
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

  /// Nút phụ là việc phá hủy (xóa dữ liệu): chữ màu lỗi.
  final bool secondaryDestructive;

  /// Đặt vầng sắc nhẹ ở vùng đỉnh màn hình (dùng ở màn Chào mừng).
  final bool ambientGlow;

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
    this.secondaryDestructive = false,
    this.ambientGlow = false,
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
    final l10n = AppLocalizations.of(context);
    final progress = _parseStepProgress(stepLabel);
    return AmbientScaffold(
      glowVisible: ambientGlow,
      appBar: DsAppBar(
        transparentWhenAtTop: ambientGlow,
        automaticallyImplyLeading: false,
        leading: onBack == null
            ? null
            : IconButton(tooltip: l10n.backAction, icon: const Icon(AppIcons.back), onPressed: busy ? null : onBack),
        title: title != null ? Text(title!) : null,
        actionsPadding: EdgeInsets.zero,
        actions: [
          if (stepLabel != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Center(child: Text(stepLabel!, style: tabularNumberStyle(Theme.of(context).textTheme.titleSmall))),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (progress != null)
              Gutter(
                child: LinearProgressIndicator(
                  value: progress.current / progress.total,
                  semanticsLabel: l10n.stepProgress(progress.current, progress.total),
                ),
              ),
            Expanded(
              child: BottomFade(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xl),
                  child: body,
                ),
              ),
            ),
            BottomActions(
              children: [
                FilledButton(
                  onPressed: busy ? null : onPrimary,
                  child: busy ? ButtonSpinner(semanticsLabel: primaryLabel) : Text(primaryLabel),
                ),
                if (secondaryLabel != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    style: secondaryDestructive ? DsButtonStyles.destructive(context) : null,
                    onPressed: busy ? null : onSecondary,
                    child: Text(secondaryLabel!),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
    _ when d.year != n.year => l10n.shortDayOtherYear(d.day, d.month, '${d.year}'),
    _ => l10n.shortDayOther(d.day, d.month),
  };
}
