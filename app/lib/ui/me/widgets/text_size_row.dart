/// Dòng "Cỡ chữ" ở tab Tôi (đặc tả co-chu-rieng): thanh trượt cùng hàng với tên, mỗi nấc là một mức của thanh cỡ chữ trong Cài
/// đặt của máy. Đang kéo thì số phần trăm đổi; thả tay thì cả app đổi cỡ và nhớ luôn.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/me_view_model.dart';

class TextSizeRow extends StatefulWidget {
  const TextSizeRow({super.key, required this.viewModel, required this.sliderKey});

  final MeViewModel viewModel;
  final GlobalKey sliderKey;

  @override
  State<TextSizeRow> createState() => _TextSizeRowState();
}

class _TextSizeRowState extends State<TextSizeRow> {
  /// Nấc đang kéo hay đang ghi; null: theo mức app đang dùng.
  int? _index;

  /// Hệ số đang dùng: mức đã chọn, chưa chọn thì cỡ chữ của máy.
  double _currentScale(BuildContext context) {
    // Dựng lại khi cỡ chữ của máy đổi.
    MediaQuery.textScalerOf(context);
    return widget.viewModel.textScale ?? View.of(context).platformDispatcher.textScaleFactor;
  }

  Future<void> _apply(int index) async {
    final vm = widget.viewModel;
    await vm.setTextScale.execute(vm.textScales.levels[index].scale);
    // Ghi xong thì theo mức đã lưu, ghi lỗi thì về mức cũ; đã kéo tiếp thì giữ nấc đang kéo.
    if (mounted && _index == index) setState(() => _index = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scales = widget.viewModel.textScales;
    final current = _currentScale(context);
    final index = _index ?? scales.nearestIndex(current);
    // Chưa kéo thì ghi đúng mức đang dùng, kể cả khi máy này không có nấc đó.
    final percent = _index == null ? scales.at(current).percent : scales.levels[index].percent;
    return StepSliderRow(
      leading: IconBadge(AppDuotone.textSize, tone: context.dsColors.brand),
      title: l10n.textSizeTitle,
      value: l10n.textSizePercent(percent),
      labelOf: (i) => l10n.textSizePercent(scales.levels[i].percent),
      count: scales.levels.length,
      index: index,
      onChanged: (i) => setState(() => _index = i),
      onChangeEnd: (i) => unawaited(_apply(i)),
      onCancel: () => setState(() => _index = null),
      sliderKey: widget.sliderKey,
      semanticsValue: (i) => l10n.textSizePercentSpoken(i == index ? percent : scales.levels[i].percent),
    );
  }
}
