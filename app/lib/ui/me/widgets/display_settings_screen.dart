import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../design_system/tokens.dart';
import '../view_models/me_view_model.dart';

/// Cài đặt Hiển thị (`Tôi -> Hiển thị`): công tắc Ẩn số calo và thẻ Bạn có biết.
class DisplaySettingsScreen extends StatefulWidget {
  const DisplaySettingsScreen({super.key, required this.viewModel});

  final MeViewModel viewModel;

  @override
  State<DisplaySettingsScreen> createState() => _DisplaySettingsScreenState();
}

class _DisplaySettingsScreenState extends State<DisplaySettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.activate();
    widget.viewModel.setHideCalories.addListener(_onHideCaloriesResult);
    widget.viewModel.setShowTipCard.addListener(_onShowTipCardResult);
  }

  void _onHideCaloriesResult() => _showErrorOnce(widget.viewModel.setHideCalories);
  void _onShowTipCardResult() => _showErrorOnce(widget.viewModel.setShowTipCard);

  /// Ghi lỗi: báo bằng snack như mọi lần ghi khác, rồi xóa kết quả để không báo lại.
  void _showErrorOnce(Command<void> command) {
    if (!command.error || !mounted) return;
    command.clearResult();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).saveFailedSnack)));
  }

  @override
  void dispose() {
    widget.viewModel.setHideCalories.removeListener(_onHideCaloriesResult);
    widget.viewModel.setShowTipCard.removeListener(_onShowTipCardResult);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.meDisplay)),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: [
            SwitchListTile(
              title: Text(l10n.displayHideCalories),
              subtitle: Text(l10n.displayHideCaloriesHint),
              value: vm.hideCalories,
              onChanged: vm.setHideCalories.execute,
            ),
            SwitchListTile(
              title: Text(l10n.displayShowTipCard),
              subtitle: Text(l10n.displayShowTipCardHint),
              value: vm.showTipCard,
              onChanged: vm.setShowTipCard.execute,
            ),
          ],
        ),
      ),
    );
  }
}
