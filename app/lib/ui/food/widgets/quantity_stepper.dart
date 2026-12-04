/// Chọn khẩu phần và số lượng cho màn Khẩu phần, Sửa món (đặc tả ui-dong-bo).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Nhãn khẩu phần dài hơn mức này thì chọn bằng danh sách nút tròn thay cho thẻ lọc.
const _maxChipLabel = 20;

/// Nhóm "Khẩu phần": thẻ lọc chọn một; chỉ có một lựa chọn thì không hiện.
class PortionChoices extends StatelessWidget {
  const PortionChoices({super.key, required this.options, required this.selected, required this.onSelected});

  final List<({String id, String label})> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    if (options.length <= 1) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final longLabels = options.any((o) => o.label.length > _maxChipLabel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(
          top: AppSpacing.lg,
          bottom: AppSpacing.sm,
          child: Text(l10n.portionHeader, style: Theme.of(context).textTheme.titleSmall),
        ),
        if (longLabels)
          RadioGroup<String>(
            groupValue: selected,
            onChanged: (id) {
              if (id != null) onSelected(id);
            },
            child: Column(
              children: [for (final o in options) RadioListTile<String>(value: o.id, title: Text(o.label))],
            ),
          )
        else
          Gutter(
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final o in options)
                  FilterChip(label: Text(o.label), selected: o.id == selected, onSelected: (_) => onSelected(o.id)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Ô số lượng giữa hai nút − / +.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onStep,
    this.suffix,
    this.helper,
    this.error,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// −1 hoặc 1.
  final ValueChanged<int> onStep;
  final String? suffix;
  final String? helper;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Nút canh giữa ô nhập (cao 56), không theo dòng chữ giúp bên dưới.
    Widget button(IconData icon, String tooltip, int direction) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: IconButton.filledTonal(tooltip: tooltip, icon: Icon(icon), onPressed: () => onStep(direction)),
    );
    return Gutter(
      top: AppSpacing.lg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          button(Symbols.remove, l10n.foodPortionDecrease, -1),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              style: tabularNumberStyle(Theme.of(context).textTheme.bodyLarge),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.portionQuantity,
                suffixText: suffix,
                helperText: helper,
                errorText: error,
              ),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          button(Symbols.add, l10n.foodPortionIncrease, 1),
        ],
      ),
    );
  }
}
