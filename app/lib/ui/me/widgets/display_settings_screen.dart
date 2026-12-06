import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/app_theme_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/me_view_model.dart';

/// Cài đặt Hiển thị (`Tôi -> Hiển thị`): công tắc Ẩn số calo, đơn vị vitamin D, các thẻ gợi ý ở màn Hôm nay.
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
    widget.viewModel.setShowUpcomingDose.addListener(_onUpcomingDoseResult);
    widget.viewModel.setVitaminDIu.addListener(_onVitaminDResult);
    widget.viewModel.setThemeMode.addListener(_onThemeModeResult);
  }

  void _onHideCaloriesResult() => _showErrorOnce(widget.viewModel.setHideCalories);
  void _onShowTipCardResult() => _showErrorOnce(widget.viewModel.setShowTipCard);
  void _onUpcomingDoseResult() => _showErrorOnce(widget.viewModel.setShowUpcomingDose);
  void _onVitaminDResult() => _showErrorOnce(widget.viewModel.setVitaminDIu);
  void _onThemeModeResult() => _showErrorOnce(widget.viewModel.setThemeMode);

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
    widget.viewModel.setShowUpcomingDose.removeListener(_onUpcomingDoseResult);
    widget.viewModel.setVitaminDIu.removeListener(_onVitaminDResult);
    widget.viewModel.setThemeMode.removeListener(_onThemeModeResult);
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
            // Giao diện: theo máy (mặc định), sáng hoặc tối (chủ dự án yêu cầu 06/12/2026).
            SectionHeader(l10n.displayThemeHeader),
            RadioGroup<AppThemeMode>(
              groupValue: vm.themeMode,
              onChanged: (v) {
                if (v != null) unawaited(vm.setThemeMode.execute(v));
              },
              child: Column(
                children: [
                  RadioListTile<AppThemeMode>(
                    value: AppThemeMode.system,
                    title: Text(l10n.displayThemeSystem),
                    subtitle: Text(l10n.displayThemeSystemHint),
                  ),
                  RadioListTile<AppThemeMode>(value: AppThemeMode.light, title: Text(l10n.displayThemeLight)),
                  RadioListTile<AppThemeMode>(value: AppThemeMode.dark, title: Text(l10n.displayThemeDark)),
                ],
              ),
            ),
            SectionHeader(l10n.displayDataHeader),
            SwitchListTile(
              title: Text(l10n.displayHideCalories),
              subtitle: Text(l10n.displayHideCaloriesHint),
              value: vm.hideCalories,
              onChanged: vm.setHideCalories.execute,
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
            // Thẻ gợi ý tắt được; cảnh báo vượt giới hạn và dòng thận trọng thì không (đặc tả next-dose-card).
            SectionHeader(l10n.displayTodayCardsHeader),
            SwitchListTile(
              title: Text(l10n.displayShowTipCard),
              subtitle: Text(l10n.displayShowTipCardHint),
              value: vm.showTipCard,
              onChanged: vm.setShowTipCard.execute,
            ),
            SwitchListTile(
              title: Text(l10n.displayShowUpcomingDose),
              subtitle: Text(l10n.displayShowUpcomingDoseHint),
              value: vm.showUpcomingDose,
              onChanged: vm.setShowUpcomingDose.execute,
            ),
          ],
        ),
      ),
    );
  }
}
