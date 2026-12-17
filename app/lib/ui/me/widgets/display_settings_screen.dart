import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/me_view_model.dart';
import '../../core/system_bar_padding.dart';

/// Cài đặt Hiển thị (`Tôi -> Hiển thị`): các thẻ tắt được ở màn Hôm nay và công tắc Hiện số calo, rồi đơn vị vitamin D.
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
    widget.viewModel.setShowWaterCard.addListener(_onWaterCardResult);
    widget.viewModel.setShowEnergyCard.addListener(_onEnergyCardResult);
    widget.viewModel.setShowActivityCard.addListener(_onActivityCardResult);
    widget.viewModel.setShowPlanCard.addListener(_onPlanCardResult);
    widget.viewModel.setVitaminDIu.addListener(_onVitaminDResult);
    widget.viewModel.setFabLeft.addListener(_onFabLeftResult);
  }

  void _onHideCaloriesResult() => _showErrorOnce(widget.viewModel.setHideCalories);
  void _onShowTipCardResult() => _showErrorOnce(widget.viewModel.setShowTipCard);
  void _onUpcomingDoseResult() => _showErrorOnce(widget.viewModel.setShowUpcomingDose);
  void _onWaterCardResult() => _showErrorOnce(widget.viewModel.setShowWaterCard);
  void _onEnergyCardResult() => _showErrorOnce(widget.viewModel.setShowEnergyCard);
  void _onActivityCardResult() => _showErrorOnce(widget.viewModel.setShowActivityCard);
  void _onPlanCardResult() => _showErrorOnce(widget.viewModel.setShowPlanCard);
  void _onVitaminDResult() => _showErrorOnce(widget.viewModel.setVitaminDIu);
  void _onFabLeftResult() => _showErrorOnce(widget.viewModel.setFabLeft);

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
    widget.viewModel.setShowWaterCard.removeListener(_onWaterCardResult);
    widget.viewModel.setShowEnergyCard.removeListener(_onEnergyCardResult);
    widget.viewModel.setShowActivityCard.removeListener(_onActivityCardResult);
    widget.viewModel.setShowPlanCard.removeListener(_onPlanCardResult);
    widget.viewModel.setVitaminDIu.removeListener(_onVitaminDResult);
    widget.viewModel.setFabLeft.removeListener(_onFabLeftResult);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.meDisplay)),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
          children: [
            // Thẻ ở Hôm nay theo độ quan trọng giảm dần (chủ dự án 10/12/2026, thay thứ tự trên màn của đặc tả
            // today-compact, phần 4): lịch uống bổ sung, năng lượng, nước, gợi ý. Thẻ gợi ý và thẻ Nước, Năng lượng tắt
            // được, cảnh báo vượt giới hạn và dòng thận trọng thì không (đặc tả next-dose-card). "Hiện số calo" nằm cạnh
            // "Năng lượng" (chủ dự án chọn 09/12/2026); công tắc bật là hiện, như các công tắc khác, dù áp cho mọi màn.
            SectionHeader.aboveCard(l10n.displayTodayCardsHeader, top: AppSpacing.sm),
            Gutter(
              child: GroupCard(
                dividerInset: GroupCard.textRowTextInset,
                children: [
                  SwitchRow(
                    title: l10n.displayShowUpcomingDose,
                    subtitle: l10n.displayShowUpcomingDoseHint,
                    value: vm.showUpcomingDose,
                    onChanged: vm.setShowUpcomingDose.execute,
                  ),
                  SwitchRow(
                    title: l10n.planCardTitle,
                    subtitle: l10n.displayPlanCardHint,
                    value: vm.showPlanCard,
                    onChanged: vm.setShowPlanCard.execute,
                  ),
                  SwitchRow(
                    title: l10n.displayShowEnergyCard,
                    subtitle: l10n.displayShowEnergyCardHint,
                    value: vm.showEnergyCard,
                    onChanged: vm.setShowEnergyCard.execute,
                  ),
                  SwitchRow(
                    title: l10n.displayShowCalories,
                    subtitle: l10n.displayShowCaloriesHint,
                    value: !vm.hideCalories,
                    onChanged: (show) => vm.setHideCalories.execute(!show),
                  ),
                  SwitchRow(
                    title: l10n.displayShowActivityCard,
                    subtitle: l10n.displayShowActivityCardHint,
                    value: vm.showActivityCard,
                    onChanged: vm.setShowActivityCard.execute,
                  ),
                  SwitchRow(
                    title: l10n.displayShowWaterCard,
                    subtitle: l10n.displayShowWaterCardHint,
                    value: vm.showWaterCard,
                    onChanged: vm.setShowWaterCard.execute,
                  ),
                  SwitchRow(
                    title: l10n.displayShowTipCard,
                    subtitle: l10n.displayShowTipCardHint,
                    value: vm.showTipCard,
                    onChanged: vm.setShowTipCard.execute,
                  ),
                ],
              ),
            ),
            // Đơn vị hiện vitamin D (đặc tả ui-batch-3, mục C); engine vẫn tính theo mcg.
            Gutter(
              top: AppSpacing.lg,
              child: GroupCard(
                children: [
                  PickerRow<bool>(
                    title: l10n.meVitaminDUnit,
                    segments: [
                      PillSegment(value: false, label: l10n.meVitaminDUnitUg),
                      PillSegment(value: true, label: l10n.meVitaminDUnitIu),
                    ],
                    selected: vm.vitaminDIu,
                    onChanged: vm.setVitaminDIu.execute,
                    selectedLabel: vm.vitaminDIu ? l10n.meVitaminDUnitIu : l10n.meVitaminDUnitUg,
                  ),
                ],
              ),
            ),
            // Bên đặt nút tròn ghi món, thêm sản phẩm; mặc định bên phải (chủ dự án duyệt 11/12/2026).
            Gutter(
              top: AppSpacing.lg,
              child: GroupCard(
                children: [
                  PickerRow<bool>(
                    title: l10n.displayFabSide,
                    segments: [
                      PillSegment(value: true, label: l10n.displayFabLeft),
                      PillSegment(value: false, label: l10n.displayFabRight),
                    ],
                    selected: vm.fabLeft,
                    onChanged: vm.setFabLeft.execute,
                    selectedLabel: vm.fabLeft ? l10n.displayFabLeft : l10n.displayFabRight,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
