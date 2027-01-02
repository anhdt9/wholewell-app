/// Bảng "Cỡ chữ" (đặc tả co-chu-rieng): một thanh trượt, mỗi nấc là một mức của thanh cỡ chữ trong Cài đặt của máy. Đang
/// kéo thì chữ mẫu đổi theo; thả tay thì cả app đổi cỡ và nhớ luôn.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/app_text_scale.dart';
import '../view_models/me_view_model.dart';

/// Hệ số cỡ chữ app đang dùng: mức đã chọn, chưa chọn thì cỡ chữ của máy.
double currentTextScale(BuildContext context, MeViewModel vm) {
  // Dựng lại khi cỡ chữ của máy đổi.
  MediaQuery.textScalerOf(context);
  return vm.textScale ?? View.of(context).platformDispatcher.textScaleFactor;
}

Future<void> showTextSizeSheet(BuildContext context, MeViewModel viewModel) {
  // Chữ của bảng giữ cỡ lúc mở: cả app đổi cỡ khi thả tay mà thanh trượt vẫn đứng yên dưới ngón tay.
  final scaler = MediaQuery.textScalerOf(context);
  return showDsBottomSheet<void>(
    context: context,
    header: (ctx) => AppTextScale(scaler: scaler, child: SheetTitle(AppLocalizations.of(ctx).textSizeTitle)),
    builder: (_) => AppTextScale(scaler: scaler, child: _TextSizeForm(viewModel)),
  );
}

class _TextSizeForm extends StatefulWidget {
  const _TextSizeForm(this.vm);

  final MeViewModel vm;

  @override
  State<_TextSizeForm> createState() => _TextSizeFormState();
}

class _TextSizeFormState extends State<_TextSizeForm> {
  /// Nấc đang kéo hay vừa chọn; null: theo mức app đang dùng.
  int? _index;

  Future<void> _apply(int index) async {
    final vm = widget.vm;
    await vm.setTextScale.execute(vm.textScales.levels[index].scale);
    if (!mounted || !vm.setTextScale.error) return;
    vm.setTextScale.clearResult();
    setState(() => _index = null);
    await showSaveFailedDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final levels = widget.vm.textScales.levels;
    final current = currentTextScale(context, widget.vm);
    final index = _index ?? widget.vm.textScales.nearestIndex(current);
    // Chưa kéo thì ghi đúng mức đang dùng, kể cả khi máy này không có nấc đó.
    final level = _index == null ? widget.vm.textScales.at(current) : levels[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          // Chừa sẵn chỗ cho mức lớn nhất; chữ mẫu nằm giữa.
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              ExcludeSemantics(child: Visibility.maintain(visible: false, child: _Sample(AppTextScaler(levels.last)))),
              _Sample(AppTextScaler(level)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ExcludeSemantics(
          child: Text(
            l10n.textSizePercent(level.percent),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        StepSlider(
          count: levels.length,
          index: index,
          onChanged: (i) => setState(() => _index = i),
          onChangeEnd: (i) => unawaited(_apply(i)),
          smallLabel: l10n.textSizeLetter,
          semanticsLabel: l10n.textSizeTitle,
          semanticsValue: (i) => l10n.textSizePercentSpoken(i == index ? level.percent : levels[i].percent),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(l10n.textSizeNote, style: context.secondaryText),
      ],
    );
  }
}

/// Vài dòng chữ như ở Hôm nay, theo [scaler].
class _Sample extends StatelessWidget {
  const _Sample(this.scaler);

  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppTextScale(
      scaler: scaler,
      child: Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ResponsiveStatRow(
              leading: Text(l10n.textSizeSampleName, style: ListRow.titleStyle(context)),
              trailing: Text(l10n.textSizeSampleAmount, style: Theme.of(context).textTheme.titleSmall),
            ),
            Text(l10n.textSizeSampleNote, style: context.secondaryText),
          ],
        ),
      ),
    );
  }
}
