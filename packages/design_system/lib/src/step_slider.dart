import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Thanh trượt theo nấc, chữ nhỏ ở đầu và chữ lớn ở cuối như thanh cỡ chữ trong Cài đặt của máy. [onChanged] chạy ở mỗi
/// nấc khi đang kéo, [onChangeEnd] khi thả tay (trình đọc màn hình: sau mỗi lần tăng, giảm).
class StepSlider extends StatelessWidget {
  const StepSlider({
    super.key,
    required this.count,
    required this.index,
    required this.onChanged,
    this.onChangeEnd,
    required this.smallLabel,
    required this.semanticsLabel,
    required this.semanticsValue,
  }) : assert(count > 1, 'cần ít nhất hai nấc');

  final int count;
  final int index;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onChangeEnd;

  /// Chữ ở hai đầu thanh (cùng chữ, đầu nhỏ cuối lớn), không đổi theo cỡ chữ; chỉ để nhìn.
  final String smallLabel;
  final String semanticsLabel;
  final String Function(int index) semanticsValue;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final t = Theme.of(context).textTheme;
    Widget letter(TextStyle? style) => ExcludeSemantics(
      child: Text(smallLabel, style: style, textScaler: TextScaler.noScaling),
    );
    return Row(
      children: [
        letter(t.bodySmall),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Semantics(
            label: semanticsLabel,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                inactiveTrackColor: ds.track,
                // Mọi nấc thấy được trên cả hai phần của thanh.
                inactiveTickMarkColor: ds.fieldBorder,
                activeTickMarkColor: ds.card,
                tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
              ),
              child: Slider(
                value: index.toDouble(),
                max: (count - 1).toDouble(),
                divisions: count - 1,
                onChanged: (v) => onChanged(v.round()),
                onChangeEnd: onChangeEnd == null ? null : (v) => onChangeEnd!(v.round()),
                semanticFormatterCallback: (v) => semanticsValue(v.round()),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        letter(t.titleLarge),
      ],
    );
  }
}
