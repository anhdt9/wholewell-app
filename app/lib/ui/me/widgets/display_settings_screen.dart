import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/me_view_model.dart';

/// Cài đặt Hiển thị (`Tôi -> Hiển thị`): công tắc Ẩn số calo và thẻ Bạn có biết, đơn vị vitamin D.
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
    widget.viewModel.setVitaminDIu.addListener(_onVitaminDResult);
  }

  void _onHideCaloriesResult() => _showErrorOnce(widget.viewModel.setHideCalories);
  void _onShowTipCardResult() => _showErrorOnce(widget.viewModel.setShowTipCard);
  void _onVitaminDResult() => _showErrorOnce(widget.viewModel.setVitaminDIu);

  /// Ghi lỗi: báo bằng snack như mọi lần ghi khác, rồi xóa kết quả để không báo lại.
  void _showErrorOnce(Command<void> command) {
    if (!command.error || !mounted) return;
    command.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  @override
  void dispose() {
    widget.viewModel.setHideCalories.removeListener(_onHideCaloriesResult);
    widget.viewModel.setShowTipCard.removeListener(_onShowTipCardResult);
    widget.viewModel.setVitaminDIu.removeListener(_onVitaminDResult);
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
            // Đơn vị hiện vitamin D (đặc tả ui-batch-3, mục C); engine vẫn tính theo mcg.
            Gutter(
              top: AppSpacing.md,
              child: Text(l10n.meVitaminDUnit, style: Theme.of(context).textTheme.bodyLarge),
            ),
            Gutter(
              top: AppSpacing.sm,
              child: SegmentedButton<bool>(
                expandedInsets: EdgeInsets.zero,
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.meVitaminDUnitUg)),
                  ButtonSegment(value: true, label: Text(l10n.meVitaminDUnitIu)),
                ],
                selected: {vm.vitaminDIu},
                onSelectionChanged: (s) => vm.setVitaminDIu.execute(s.first),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
