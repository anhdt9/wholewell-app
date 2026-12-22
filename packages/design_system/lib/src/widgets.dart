/// Widget dùng chung không phụ thuộc trạng thái app (thiết kế dai-tu-giao-dien; trước đó ui-dong-bo).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'ds_colors.dart';
import 'icons.dart';
import 'text_size.dart';
import 'text_styles.dart';
import 'tokens.dart';

/// Mức của thẻ lưu ý và nhãn trạng thái.
enum NoticeTone {
  /// Thông tin trung tính.
  info,

  /// Cảnh báo (hổ phách).
  warning,

  /// Lỗi hoặc việc phá hủy.
  error,
}

/// Nền và chữ của [tone] trên theme hiện tại.
({Color container, Color onContainer}) noticeColors(BuildContext context, NoticeTone tone) {
  final cs = Theme.of(context).colorScheme;
  return switch (tone) {
    NoticeTone.info => (container: cs.surfaceContainerHighest, onContainer: cs.onSurfaceVariant),
    NoticeTone.warning => (
      container: context.dsColors.warning.container,
      onContainer: context.dsColors.warning.onContainer,
    ),
    NoticeTone.error => (container: cs.errorContainer, onContainer: cs.onErrorContainer),
  };
}

const double _noticeIconSize = 20;

/// Thẻ lưu ý (thiết kế dai-tu-giao-dien): bo 20, đệm 12, nền theo mức; biểu tượng mức 20 dp ở đầu, tiêu đề 15/22 đậm
/// 600 màu mức, thân 13/18 chữ chính, nút nhỏ viền theo màu mức (cao 32, cách chữ 8). Mức nguy hiểm ([NoticeTone.error])
/// có thêm viền đỏ 30%.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    this.tone = NoticeTone.info,
    this.icon,
    this.title,
    this.message,
    this.children = const [],
    this.actions = const [],
    this.onTap,
    this.margin = EdgeInsets.zero,
    this.accentColor,
    this.firstLineStyle,
    this.trailing,
  }) : assert(trailing == null || title != null, 'trailing sits on the title line');

  final NoticeTone tone;

  /// Màu biểu tượng và tiêu đề khi cần nhấn (vd. màu lỗi cho vượt giới hạn trên nền cảnh báo); mặc định theo nền.
  final Color? accentColor;

  /// Biểu tượng đầu thẻ; mặc định theo [tone].
  final DuotoneIconData? icon;
  final String? title;
  final String? message;

  /// Nội dung thêm dưới [message].
  final List<Widget> children;

  /// Nút ở cuối thẻ (xuống dòng khi không đủ chỗ): nút chữ ở thẻ thông tin, nút viền hoặc nút chữ có biểu tượng ở
  /// thẻ cảnh báo, lỗi.
  final List<Widget> actions;
  final VoidCallback? onTap;

  /// Đuôi ở hàng tiêu đề: mũi tên khi chạm cả thẻ ([onTap]) mở màn hay bảng khác. Thân thẻ vẫn rộng hết thẻ.
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  /// Kiểu chữ của dòng đầu khi không có [title] mà dòng đầu nằm trong [children] với cỡ khác `bodyMedium` (vd. tên chất
  /// cỡ `titleMedium`), để biểu tượng nằm giữa dòng đó. Mặc định: `titleSmall` khi có [title], không thì `bodyMedium`.
  final TextStyle? firstLineStyle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colors = noticeColors(context, tone);
    final fg = colors.onContainer;
    final accent = accentColor ?? fg;
    // Biểu tượng nằm giữa dòng chữ đầu, kể cả chữ lớn.
    final firstLine = firstLineStyle ?? (title != null ? t.titleSmall : t.bodyMedium);
    final lineHeight = MediaQuery.textScalerOf(context).scale(firstLine?.fontSize ?? 14) * (firstLine?.height ?? 1.43);
    final iconTop = math.max<double>(0, (lineHeight - _noticeIconSize) / 2);
    // Nút chữ (thẻ thông tin) đã có đệm trong nút nên mép dưới thu còn 4; nút viền thấy rõ mép nút nên giữ đủ 12.
    final textButtons = actions.isNotEmpty && tone == NoticeTone.info;
    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        textButtons ? AppSpacing.xs : AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: iconTop),
                child: ExcludeSemantics(
                  child: DuotoneIcon(
                    icon ??
                        switch (tone) {
                          NoticeTone.info => AppDuotone.info,
                          NoticeTone.warning => AppDuotone.warning,
                          NoticeTone.error => AppDuotone.error,
                        },
                    size: _noticeIconSize,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: DefaultTextStyle.merge(
                  style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(title!, style: t.titleSmall?.copyWith(color: accent)),
                            ),
                            if (trailing != null) ...[const SizedBox(width: AppSpacing.sm), trailing!],
                          ],
                        ),
                      if (title != null && (message != null || children.isNotEmpty))
                        const SizedBox(height: AppSpacing.xs),
                      if (message != null) Text(message!),
                      ...children,
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (textButtons)
            _actionBar()
          else if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _onToneButtons(context, fg, _actionBar(spacing: AppSpacing.sm)),
          ],
        ],
      ),
    );
    final cs = Theme.of(context).colorScheme;
    return Card.filled(
      margin: margin,
      color: colors.container,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardRadius,
        side: BorderSide(
          color: tone == NoticeTone.error ? cs.error.withValues(alpha: 0.3) : context.dsColors.borderSubtle,
        ),
      ),
      // Cả thẻ là một nút cho trình đọc màn hình, nhãn gồm chữ trong thẻ.
      child: onTap == null
          ? content
          : Semantics(
              container: true,
              button: true,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }

  // Nút xuống hàng thì cách nhau 8 dp (vùng chạm không còn đệm lên 48 dp nên nút không tự cách).
  Widget _actionBar({double spacing = 0}) => OverflowBar(
    alignment: MainAxisAlignment.end,
    overflowAlignment: OverflowBarAlignment.end,
    spacing: spacing,
    overflowSpacing: AppSpacing.sm,
    children: actions,
  );

  /// Trên nền cảnh báo, lỗi: chữ nút và viền theo chữ của nền để đạt tương phản. Việc cần bấm trên các nền này dùng
  /// nút viền cỡ nhỏ ([DsButtonStyles.small]), vì nút chữ cùng màu chữ nền trông như chữ thường.
  static Widget _onToneButtons(BuildContext context, Color fg, Widget child) => TextButtonTheme(
    data: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: fg)),
    child: OutlinedButtonTheme(
      data: OutlinedButtonThemeData(
        style: DsButtonStyles.small(context).merge(
          OutlinedButton.styleFrom(foregroundColor: fg).copyWith(
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(color: states.contains(WidgetState.disabled) ? fg.withValues(alpha: 0.12) : fg),
            ),
          ),
        ),
      ),
      child: child,
    ),
  );
}

/// Nhãn trạng thái nhỏ (vd. "ước tính", "Sắp hết", hạn dùng): luôn có chữ.
class StatusTag extends StatelessWidget {
  const StatusTag(this.label, {super.key, this.tone = NoticeTone.info});

  final String label;
  final NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = noticeColors(context, tone);
    // Cao 20 dp: chữ 11/14 và đệm dọc 3.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
      decoration: BoxDecoration(color: colors.container, borderRadius: AppRadius.pillRadius),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onContainer)),
    );
  }
}

/// Tiêu đề nhóm trong danh sách: `labelMedium` (13, đậm 600) màu tiêu đề nhóm (thiết kế dai-tu-giao-dien). Đậm hơn
/// dòng phụ cùng cỡ và khác màu chữ phụ, để nhìn ra là tiêu đề. Không bấm được và không có biểu tượng, khác nút chữ.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.trailing,
    this.expanded,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
  });

  /// Tiêu đề nằm trên thẻ nhóm, thẻ nội dung: lùi 12 vào trong (thẳng ô biểu tượng, chữ trong thẻ). [top]: 16 giữa hai
  /// nhóm; tiêu đề đầu trang cách thanh trên 8.
  ///
  /// [expanded] khác null: tiêu đề gập mở được nhóm bên dưới ([onTap]), đuôi là mũi tên lên xuống thẳng cột mũi tên của
  /// các dòng trong thẻ.
  factory SectionHeader.aboveCard(
    String title, {
    Key? key,
    Widget? trailing,
    bool? expanded,
    VoidCallback? onTap,
    double top = AppSpacing.lg,
  }) => SectionHeader(
    title,
    key: key,
    trailing: trailing,
    expanded: expanded,
    onTap: onTap,
    padding: EdgeInsetsDirectional.fromSTEB(
      AppSpacing.lg + AppSpacing.md,
      top,
      expanded == null ? AppSpacing.lg : AppSpacing.lg + AppSpacing.md,
      AppSpacing.sm,
    ),
  );

  final String title;
  final Widget? trailing;

  /// Nhóm bên dưới đang mở hay gập; null: không gập được.
  final bool? expanded;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final text = Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: context.dsColors.sectionTitle),
      ),
    );
    final expanded = this.expanded;
    final tail = expanded == null ? trailing : Chevron.expand(expanded: expanded);
    final row = Padding(
      padding: padding,
      child: tail == null
          ? Align(alignment: AlignmentDirectional.centerStart, child: text)
          : Row(
              children: [
                Expanded(child: text),
                tail,
              ],
            ),
    );
    if (expanded == null) return row;
    return Semantics(
      expanded: expanded,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// Câu chữ phụ 13/18 của một nhóm, thẳng chữ tiêu đề nhóm: thay thẻ khi nhóm chưa có gì (không dựng thẻ trống), hoặc lời
/// nhắc chung dưới các thẻ.
class SectionNote extends StatelessWidget {
  const SectionNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg + AppSpacing.md, end: AppSpacing.lg),
    child: Text(message, style: context.secondaryText),
  );
}

/// Số nổi bật trong thẻ (thiết kế dai-tu-giao-dien): 28/34 đậm 700 chữ số đều; đơn vị 13/18 chữ phụ ngay sau số.
class BigNumber extends StatelessWidget {
  const BigNumber(this.value, {super.key, this.unit});

  final String value;
  final String? unit;

  /// Cỡ của [value] kèm [unit] trên một dòng: giữ chỗ cho số dài nhất thì phần bên cạnh không xê dịch khi số đổi.
  static Size sizeOf(BuildContext context, String value, {String? unit}) =>
      dsSpanSize(context, _span(context, value, unit));

  static TextSpan _span(BuildContext context, String value, String? unit) {
    final t = Theme.of(context).textTheme;
    return TextSpan(
      text: value,
      style: tabularNumberStyle(t.displaySmall),
      children: [if (unit != null) TextSpan(text: ' $unit', style: context.secondaryText)],
    );
  }

  @override
  Widget build(BuildContext context) => Text.rich(_span(context, value, unit));
}

/// Tên đối tượng ở đầu thân trang con, biểu mẫu (thiết kế dai-tu-giao-dien, K2, K3): 20/26 đậm 700 trên lề 16, nhãn trạng
/// thái ([tags]) ngay sau tên, dòng phụ 13/18 dưới tên. Khối sau cách 16.
class ObjectHeader extends StatelessWidget {
  const ObjectHeader(this.title, {super.key, this.tags = const [], this.subtitle});

  final String title;
  final List<Widget> tags;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Semantics(header: true, child: Text(title, style: theme.textTheme.titleLarge));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tags.isEmpty)
            name
          else
            Wrap(spacing: AppSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [name, ...tags]),
          if (subtitle case final subtitle?) Text(subtitle, style: context.secondaryText),
        ],
      ),
    );
  }
}

/// Trạng thái trống: biểu tượng, một câu, một nút.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon = AppDuotone.empty,
    this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.tonal = false,
    this.secondaryLabel,
    this.onSecondary,
    this.tone,
  });

  final DuotoneIconData icon;

  /// Màu của ô biểu tượng (trụ cột của màn); null: trung tính.
  final DsTone? tone;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Nút hành động kiểu phụ (tonal): màn đã có nút nổi làm việc chính.
  final bool tonal;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => _CenteredState(
    icon: icon,
    tone: tone,
    illustration: true,
    title: title,
    message: message,
    actions: [
      if (actionLabel != null && onAction != null)
        tonal
            ? FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!))
            : FilledButton(onPressed: onAction, child: Text(actionLabel!)),
      if (secondaryLabel != null && onSecondary != null)
        TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
    ],
  );
}

/// Lỗi tải: một câu và nút thử lại.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actions = const [],
  });

  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Nút thêm bên dưới nút chính (vd. màn lỗi có cả khôi phục và bắt đầu lại; nút đang khóa vẫn hiện).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => _CenteredState(
    icon: AppDuotone.warning,
    tone: context.dsColors.danger,
    title: title,
    message: message,
    actions: [
      if (onAction != null) FilledButton(onPressed: onAction, child: Text(actionLabel ?? 'Thử lại')),
      ...actions,
    ],
  );
}

class _CenteredState extends StatelessWidget {
  const _CenteredState({
    required this.icon,
    required this.tone,
    this.illustration = false,
    required this.title,
    required this.message,
    required this.actions,
  });

  final DuotoneIconData icon;
  final DsTone? tone;
  final bool illustration;
  final String? title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final badge = IconBadge(icon, tone: tone, large: true);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            illustration ? _EmptyHaloIllustration(tone: tone, child: badge) : badge,
            const SizedBox(height: AppSpacing.md),
            if (title != null) ...[
              Text(title!, style: t.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              message,
              style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actions.isNotEmpty) const SizedBox(height: AppSpacing.xl),
            for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(height: AppSpacing.sm), a],
          ],
        ),
      ),
    );
  }
}

/// Cụm nền vector nhẹ quanh [IconBadge] cho [EmptyState] (thiết kế giao-dien-sinh-dong): vòng hào quang, viền mảnh
/// và vài chấm điểm nhấn theo tông trụ cột, bỏ qua với trình đọc màn hình.
class _EmptyHaloIllustration extends StatelessWidget {
  const _EmptyHaloIllustration({required this.tone, required this.child});

  final DsTone? tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final active = tone ?? context.dsColors.brand;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 112,
            height: 80,
            child: CustomPaint(
              painter: _EmptyHaloPainter(
                haloColor: active.color.withValues(alpha: isDark ? 0.12 : 0.08),
                ringColor: active.color.withValues(alpha: isDark ? 0.22 : 0.14),
                dotColor: active.color.withValues(alpha: isDark ? 0.28 : 0.20),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _EmptyHaloPainter extends CustomPainter {
  const _EmptyHaloPainter({required this.haloColor, required this.ringColor, required this.dotColor});

  final Color haloColor;
  final Color ringColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas
      ..drawCircle(center, 34, Paint()..color = haloColor)
      ..drawCircle(
        center,
        38,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..drawCircle(Offset(center.dx - 40, center.dy - 18), 3.5, Paint()..color = dotColor)
      ..drawCircle(Offset(center.dx + 40, center.dy - 20), 2.5, Paint()..color = dotColor)
      ..drawCircle(Offset(center.dx + 43, center.dy + 16), 4, Paint()..color = haloColor)
      ..drawCircle(
        Offset(center.dx - 42, center.dy + 18),
        3,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
  }

  @override
  bool shouldRepaint(covariant _EmptyHaloPainter oldDelegate) =>
      haloColor != oldDelegate.haloColor || ringColor != oldDelegate.ringColor || dotColor != oldDelegate.dotColor;
}

/// Vòng quay khi tải: chỉ hiện sau [delay], tải nhanh thì không nháy.
class DelayedProgress extends StatefulWidget {
  const DelayedProgress({super.key, this.semanticsLabel, this.delay = defaultDelay});

  static const defaultDelay = Duration(milliseconds: 200);

  final String? semanticsLabel;

  /// Chờ bao lâu mới hiện vòng quay (mặc định [defaultDelay]).
  final Duration delay;

  @override
  State<DelayedProgress> createState() => _DelayedProgressState();
}

class _DelayedProgressState extends State<DelayedProgress> {
  late final Timer _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () => setState(() => _visible = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _visible
      ? Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: CircularProgressIndicator(semanticsLabel: widget.semanticsLabel),
          ),
        )
      : const SizedBox.shrink();
}

/// Nhãn nút đang xử lý: giữ nguyên bề rộng, thay chữ bằng [ButtonSpinner].
class BusyLabel extends StatelessWidget {
  const BusyLabel(this.label, {super.key, required this.busy, this.semanticsLabel});

  final String label;
  final bool busy;

  /// Nhãn trình đọc màn hình đọc thay cho [label] (cả lúc đang quay), vd. kèm tên dòng của nút; chữ nhìn thấy giữ
  /// nguyên.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Visibility(
        visible: !busy,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Text(label, semanticsLabel: semanticsLabel),
      ),
      if (busy) ButtonSpinner(semanticsLabel: semanticsLabel ?? label),
    ],
  );
}

/// Vòng quay nhỏ trong nút (hoặc đuôi dòng) đang xử lý, cùng màu chữ nút.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key, this.semanticsLabel});

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: AppSize.buttonSpinner,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: IconTheme.of(context).color,
      semanticsLabel: semanticsLabel,
    ),
  );
}

/// Hiện hoặc gập phần [child] bằng chuyển động co giãn chiều cao (200 ms, `Curves.easeOutCubic`); giữ tức thì khi hệ
/// thống tắt hiệu ứng động (`MediaQuery.disableAnimationsOf`). Khi gập xong ([expanded] là false), [child] được gỡ khỏi
/// cây widget.
class AnimatedExpand extends StatefulWidget {
  const AnimatedExpand({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 200),
    this.curve = Curves.easeOutCubic,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final Curve curve;

  @override
  State<AnimatedExpand> createState() => _AnimatedExpandState();
}

class _AnimatedExpandState extends State<AnimatedExpand> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.expanded ? 1 : 0,
  );
  late final CurvedAnimation _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
  late bool _keepChild = widget.expanded;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      final keep = status != AnimationStatus.dismissed;
      if (keep != _keepChild && mounted) setState(() => _keepChild = keep);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((MediaQuery.maybeDisableAnimationsOf(context) ?? false) && _controller.isAnimating) {
      _controller.value = widget.expanded ? 1 : 0;
      _keepChild = widget.expanded;
    }
  }

  @override
  void didUpdateWidget(AnimatedExpand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) _controller.duration = widget.duration;
    if (widget.curve != oldWidget.curve) _curved.curve = widget.curve;
    if (widget.expanded == oldWidget.expanded) return;
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disabled) {
      _controller.value = widget.expanded ? 1 : 0;
      _keepChild = widget.expanded;
    } else if (widget.expanded) {
      _keepChild = true;
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_keepChild) return const SizedBox.shrink();
    if (_controller.isCompleted) return widget.child;
    return SizeTransition(sizeFactor: _curved, alignment: AlignmentDirectional.topStart, child: widget.child);
  }
}

/// Cụm bước ngày ‹ [label] › ở đuôi tiêu đề nhóm (`SectionHeader.trailing`), rộng vừa chữ. [label] null: chỉ hai nút
/// (ngày đã ghi ở tiêu đề). [onLabelTap]: chạm ngày (vd. mở bảng chọn ngày). [onPrevious], [onNext] null: nút tắt ở đầu,
/// cuối khoảng ngày. [compact]: nút gọn hơn để cụm có chữ không chiếm cả hàng.
class DayStepper extends StatelessWidget {
  const DayStepper({
    super.key,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.onPrevious,
    required this.onNext,
    this.label,
    this.labelKey,
    this.onLabelTap,
    this.compact = false,
  });

  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String? label;
  final Key? labelKey;
  final VoidCallback? onLabelTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final density = compact ? VisualDensity.compact : null;
    final label = this.label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: previousTooltip,
          visualDensity: density,
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: onPrevious,
        ),
        if (label != null) TextButton(key: labelKey, onPressed: onLabelTap, child: Text(label, maxLines: 1)),
        IconButton(
          tooltip: nextTooltip,
          visualDensity: density,
          icon: const Icon(AppIcons.chevronRight),
          onPressed: onNext,
        ),
      ],
    );
  }
}
