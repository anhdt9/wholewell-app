import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'rows.dart';
import 'text_size.dart';
import 'text_styles.dart';
import 'tokens.dart';

/// Dòng của thẻ nhóm có thanh trượt theo nấc cùng hàng với tên: biểu tượng, tên, thanh, giá trị sát mép phải. Chữ lớn trên
/// màn hẹp làm các nấc sát nhau quá thì thanh xuống hàng dưới, thẳng cột chữ.
///
/// [onChanged] chạy ở mỗi nấc khi đang kéo, [onChangeEnd] khi thả tay (trình đọc màn hình: sau mỗi lần tăng, giảm),
/// [onCancel] khi ngón tay đặt lên thanh nhưng hóa ra là cuộn trang.
class StepSliderRow extends StatefulWidget {
  const StepSliderRow({
    super.key,
    required this.leading,
    required this.title,
    required this.labelOf,
    required this.value,
    required this.count,
    required this.index,
    required this.onChanged,
    required this.onChangeEnd,
    required this.onCancel,
    this.sliderKey,
    required this.semanticsValue,
  }) : assert(count > 1, 'cần ít nhất hai nấc');

  final Widget leading;
  final String title;

  /// Giá trị đang dùng, ghi ở đuôi dòng.
  final String value;

  /// Giá trị của từng nấc; chỗ ở đuôi dòng chừa theo nấc dài nhất để thanh không đổi bề rộng khi đang kéo.
  final String Function(int index) labelOf;
  final int count;
  final int index;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onChangeEnd;
  final VoidCallback onCancel;

  /// Khóa của riêng thanh trượt (vd. để giữ thanh đứng yên khi trang đổi cỡ chữ).
  final GlobalKey? sliderKey;
  final String Function(int index) semanticsValue;

  @override
  State<StepSliderRow> createState() => _StepSliderRowState();
}

class _StepSliderRowState extends State<StepSliderRow> {
  /// Ngón tay còn trên màn. `Slider` báo `onChangeEnd` cả khi trang giành lấy cử chỉ để cuộn; lúc đó ngón tay chưa nhấc.
  bool _pressed = false;

  void _onEnd(double value) => _pressed ? widget.onCancel() : widget.onChangeEnd(value.round());

  /// Dùng khi bên ngoài không đưa khóa: thanh đổi hàng mà vẫn giữ trạng thái đang kéo.
  final GlobalKey _ownKey = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pad = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
      final valueStyle = tabularNumberStyle(context.secondaryText);
      var valueWidth = dsTextWidth(context, widget.value, valueStyle);
      for (var i = 0; i < widget.count; i++) {
        valueWidth = math.max(valueWidth, dsTextWidth(context, widget.labelOf(i), valueStyle));
      }
      valueWidth = valueWidth.ceilToDouble();
      const lead = AppSize.iconBadge + AppSize.rowGap;
      final title = dsTextWidth(context, widget.title, ListRow.titleStyle(context)).ceilToDouble();
      final track = box.maxWidth - 2 * pad - lead - title - valueWidth - 2 * _trackInset;
      final value = Text(widget.value, style: valueStyle, textAlign: TextAlign.end);
      // Thanh trượt đã đọc đủ tên và giá trị.
      if (track / (widget.count - 1) < _minStep) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: ListRow(leading: widget.leading, title: widget.title, trailing: value),
            ),
            Padding(
              // Nút ở nấc đầu thẳng mép cột chữ, ở nấc cuối thẳng mép phải.
              padding: EdgeInsetsDirectional.only(
                start: pad + lead - AppSize.rowGap,
                end: pad - AppSize.rowGap,
                bottom: AppSpacing.xs,
              ),
              child: _slider(context),
            ),
          ],
        );
      }
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: pad, vertical: (AppSize.iconBadge + 2 * AppSpacing.sm - _height) / 2),
        child: Row(
          children: [
            SizedBox(
              width: AppSize.iconBadge,
              child: Center(child: widget.leading),
            ),
            const SizedBox(width: AppSize.rowGap),
            ExcludeSemantics(child: Text(widget.title, style: ListRow.titleStyle(context))),
            Expanded(child: _slider(context)),
            ExcludeSemantics(
              child: SizedBox(width: valueWidth, child: value),
            ),
          ],
        ),
      );
    },
  );

  Widget _slider(BuildContext context) {
    final ds = context.dsColors;
    return Listener(
      key: widget.sliderKey ?? _ownKey,
      onPointerDown: (_) => _pressed = true,
      onPointerUp: (_) => _pressed = false,
      // `Slider` nhận sự kiện hủy sau Listener.
      onPointerCancel: (_) => scheduleMicrotask(() => _pressed = false),
      child: Semantics(
        label: widget.title,
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            inactiveTrackColor: ds.track,
            // Mọi nấc thấy được trên cả hai phần của thanh.
            inactiveTickMarkColor: ds.fieldBorder,
            activeTickMarkColor: ds.card,
            tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
            // Rãnh thụt vào bằng bán kính này, nên nút cách chữ hai bên đúng một khoảng của dòng.
            overlayShape: const RoundSliderOverlayShape(overlayRadius: _trackInset),
          ),
          child: SizedBox(
            height: _height,
            child: Slider(
              value: widget.index.toDouble(),
              max: (widget.count - 1).toDouble(),
              divisions: widget.count - 1,
              onChanged: (v) => widget.onChanged(v.round()),
              onChangeEnd: _onEnd,
              semanticFormatterCallback: (v) => widget.semanticsValue(v.round()),
            ),
          ),
        ),
      ),
    );
  }

  static const double _thumbRadius = 10;
  static const double _trackInset = AppSize.rowGap + _thumbRadius;
  static const double _height = 44;

  /// Hai nấc gần nhau hơn chừng này thì khó kéo trúng.
  static const double _minStep = 12;
}
