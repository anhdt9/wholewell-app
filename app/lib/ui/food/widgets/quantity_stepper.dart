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
    // Nhãn dài: danh sách nút radio trong thẻ; ngắn: hàng thẻ lọc trên lề 16.
    if (longLabels) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader.aboveCard(l10n.portionHeader),
          Gutter(
            child: RadioGroup<String>(
              groupValue: selected,
              onChanged: (id) {
                if (id != null) onSelected(id);
              },
              child: GroupCard(
                children: [for (final o in options) RadioRow<String>(value: o.id, title: o.label)],
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.portionHeader),
        Gutter(
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final o in options)
                PillChip(label: o.label, selected: o.id == selected, onSelected: (_) => onSelected(o.id)),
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
    final ds = context.dsColors;
    // Nút 36 canh giữa ô nhập cao 44, không theo dòng chữ giúp bên dưới; nền rãnh.
    Widget button(IconData icon, String tooltip, int direction) => Padding(
      padding: const EdgeInsets.only(top: (AppSize.field - AppSize.iconButton) / 2),
      child: IconButton(
        style: IconButton.styleFrom(backgroundColor: ds.track, foregroundColor: ds.textPrimary),
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: () => onStep(direction),
      ),
    );
    return Gutter(
      top: AppSpacing.lg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          button(AppIcons.minus, l10n.foodPortionDecrease, -1),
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
          button(AppIcons.add, l10n.foodPortionIncrease, 1),
        ],
      ),
    );
  }
}
