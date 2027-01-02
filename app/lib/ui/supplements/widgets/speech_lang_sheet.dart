/// Bảng "Giọng đọc tên" (đặc tả doc-to-nhac-uong): chọn tiếng đọc tên một sản phẩm khi đọc to lời nhắc. Chạm một tiếng là
/// đọc thử tên luôn, trừ khi trình đọc màn hình đang bật (hai giọng đè nhau).
library;

import 'dart:async';

import 'package:journal_db/models.dart' show NameLanguage;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../view_models/speech_lang_view_model.dart';

/// Tên tiếng viết giữa câu: "tiếng Anh".
String _inSentence(AppLocalizations l10n, String code) {
  final name = l10n.speechLanguage(code);
  return '${name[0].toLowerCase()}${name.substring(1)}';
}

/// "Tự động", "Tiếng Anh"… của một sản phẩm.
String speechLangLabel(AppLocalizations l10n, NameLanguage? lang) =>
    lang == null ? l10n.speechLangAuto : l10n.speechLanguage(lang.name);

/// Mở bảng; đóng bảng là dừng đọc. Chưa bấm Lưu thì không đổi gì.
Future<void> showSpeechLangSheet(BuildContext context, SpeechLangViewModel viewModel) {
  // Tạo một lần: bên gọi hủy ViewModel khi bảng vừa đóng, bảng đang trượt xuống không được đăng ký nghe lại.
  final changes = Listenable.merge([viewModel, viewModel.save]);
  return showDsBottomSheet<void>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    initiallyExpanded: true,
    header: (ctx) => SheetTitle(AppLocalizations.of(ctx).speechLangTitle),
    builder: (ctx) => ListenableBuilder(listenable: changes, builder: (_, _) => _SpeechLangForm(viewModel)),
    actions: (ctx) => ListenableBuilder(
      listenable: changes,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx);
        final saving = viewModel.save.running;
        return ButtonPair(
          first: OutlinedButton.icon(
            onPressed: () => viewModel.speaking ? viewModel.stop() : _play(ctx, viewModel),
            icon: Icon(viewModel.speaking ? AppIcons.stop : AppIcons.play),
            label: Text(viewModel.speaking ? l10n.speechStop : l10n.speechPreview),
          ),
          second: FilledButton(
            onPressed: () => _save(ctx, viewModel),
            child: saving ? ButtonSpinner(semanticsLabel: l10n.saveAction) : Text(l10n.saveAction),
          ),
        );
      },
    ),
  );
}

Future<void> _play(BuildContext context, SpeechLangViewModel vm) async {
  final ok = await vm.playName();
  if (ok || !context.mounted) return;
  // Thông báo nhỏ nằm sau bảng: báo bằng hộp thoại.
  await showSaveFailedDialog(
    context,
    title: AppLocalizations.of(context).speechFailedTitle,
    message: AppLocalizations.of(context).speechFailedBody,
  );
}

Future<void> _save(BuildContext context, SpeechLangViewModel vm) async {
  if (vm.save.running) return;
  await vm.save.execute();
  if (!context.mounted) return;
  if (vm.save.error) {
    await showSaveFailedDialog(context);
    return;
  }
  Navigator.pop(context);
}

class _SpeechLangForm extends StatefulWidget {
  const _SpeechLangForm(this.vm);

  final SpeechLangViewModel vm;

  @override
  State<_SpeechLangForm> createState() => _SpeechLangFormState();
}

class _SpeechLangFormState extends State<_SpeechLangForm> {
  // Quay lại sau khi tải giọng trong cài đặt của máy.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(widget.vm.refresh()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _choose(NameLanguage? lang) {
    widget.vm.choose(lang);
    if (!MediaQuery.accessibleNavigationOf(context)) unawaited(_play(context, widget.vm));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.vm;
    final auto = [for (final c in vm.autoLanguages) _inSentence(l10n, c)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetMessage(vm.product.name),
        RadioGroup<NameLanguage?>(
          groupValue: vm.choice,
          onChanged: _choose,
          child: Column(
            children: [
              RadioRow<NameLanguage?>(
                value: null,
                title: l10n.speechLangAuto,
                subtitle: auto.isEmpty ? null : l10n.speechLangReading(_join(l10n, auto)),
              ),
              for (final lang in NameLanguage.values)
                RadioRow<NameLanguage?>(
                  value: lang,
                  enabled: vm.isAvailable(lang),
                  title: l10n.speechLanguage(lang.name),
                  subtitle: vm.isAvailable(lang) ? null : l10n.speechLangMissing,
                ),
            ],
          ),
        ),
        if (vm.hasMissing)
          Gutter(
            top: AppSpacing.xs,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: vm.openVoiceSettings, child: Text(l10n.speechGetVoices)),
            ),
          ),
      ],
    );
  }

  /// "tiếng Việt và tiếng Anh", "tiếng Việt, tiếng Nhật và tiếng Anh".
  static String _join(AppLocalizations l10n, List<String> names) => names.length == 1
      ? names.single
      : l10n.speechLanguagesJoin(names.sublist(0, names.length - 1).join(', '), names.last);
}
