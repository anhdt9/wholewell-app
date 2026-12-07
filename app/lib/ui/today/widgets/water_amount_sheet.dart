/// Bảng "Thêm nước" (đặc tả water-quick-add): nhập một lượng khác 50 ml để ghi ngay lúc bấm Thêm.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/today_view_model.dart' show validWaterMl;

/// Lượng gõ trong ô (chấp nhận dấu phẩy thập phân); null khi trống hoặc không phải số.
double? parseWaterMl(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  return text.isEmpty ? null : double.tryParse(text);
}

/// Mở bảng nhập lượng nước; trả lượng (ml) khi bấm Thêm, null khi đóng bảng.
Future<double?> showWaterAmountSheet(BuildContext context) => showDsBottomSheet<double>(
  context: context,
  header: (ctx) => Gutter(
    bottom: AppSpacing.sm,
    child: Text(AppLocalizations.of(ctx).waterAddSheetTitle, style: Theme.of(ctx).textTheme.titleLarge),
  ),
  builder: (_) => const _WaterAmountForm(),
);

class _WaterAmountForm extends StatefulWidget {
  const _WaterAmountForm();

  @override
  State<_WaterAmountForm> createState() => _WaterAmountFormState();
}

class _WaterAmountFormState extends State<_WaterAmountForm> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _ml => parseWaterMl(_controller.text);

  void _submit() {
    final ml = _ml;
    if (validWaterMl(ml)) Navigator.pop(context, ml);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ml = _ml;
    final valid = validWaterMl(ml);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            suffixText: 'ml',
            // Chỉ báo lỗi khi đã gõ: ô trống chỉ làm nút Thêm tắt.
            errorText: _controller.text.trim().isNotEmpty && !valid ? l10n.waterInvalid : null,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(onPressed: valid ? _submit : null, child: Text(l10n.waterAddSheetAction)),
      ],
    );
  }
}
