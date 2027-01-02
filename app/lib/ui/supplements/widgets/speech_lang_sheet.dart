/// Bảng "Cách đọc tên" (đặc tả doc-to-nhac-uong): tên ngắn và tiếng đọc tên một sản phẩm khi đọc to lời nhắc. Chạm một
/// tiếng là đọc thử tên luôn, trừ khi trình đọc màn hình đang bật (hai giọng đè nhau).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:journal_db/models.dart' show NameLanguage, Product;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/unsaved_changes.dart';
import '../view_models/speech_lang_view_model.dart';

/// Tên tiếng viết giữa câu: "tiếng Anh".
String _inSentence(AppLocalizations l10n, String code) {
  final name = l10n.speechLanguage(code);
  return '${name[0].toLowerCase()}${name.substring(1)}';
}

/// Cách đọc tên đang đặt của [product]: "Tự động", "Canxi · Tiếng Việt"…
String productSpeechLabel(AppLocalizations l10n, Product product) => [
  ?product.speechName,
  if (product.speechLang case final lang?) l10n.speechLanguage(lang.name) else l10n.speechLangAuto,
].join(' · ');

/// Mở bảng; đóng bảng là dừng đọc. Đã sửa mà chưa bấm Lưu thì hỏi "Bỏ thay đổi?".
Future<void> showSpeechLangSheet(BuildContext context, SpeechLangViewModel viewModel) {
  // Tạo một lần: bên gọi hủy ViewModel khi bảng vừa đóng, bảng đang trượt xuống không được đăng ký nghe lại.
  final changes = Listenable.merge([viewModel, viewModel.save]);
  return showDsBottomSheet<void>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    initiallyExpanded: true,
    // Vuốt cả bảng xuống đóng thẳng, không qua câu hỏi "Bỏ thay đổi?"; tay kéo của bảng vẫn đóng được.
    enableDrag: false,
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
  if (!vm.validateName()) return;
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
  if (vm.save.running || !vm.validateName()) return;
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
  late final _name = TextEditingController(text: widget.vm.product.speechName);
  final _nameFocus = FocusNode();
  bool _nameError = false;

  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_showNameError);
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(widget.vm.refresh()));
  }

  @override
  void dispose() {
    widget.vm.removeListener(_showNameError);
    _lifecycle.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  /// Ô báo lỗi có thể đang khuất (cỡ chữ lớn, đã cuộn xuống): đưa con trỏ về ô.
  void _showNameError() {
    final error = widget.vm.nameError;
    if (error && !_nameError) _nameFocus.requestFocus();
    _nameError = error;
  }

  void _clearName() {
    _name.clear();
    widget.vm.setName('');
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
    return UnsavedChangesScope(
      hasChanges: () => vm.hasChanges,
      busy: () => vm.save.running,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetMessage(vm.product.name),
          Gutter(
            top: AppSpacing.sm,
            child: TextField(
              controller: _name,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(speechNameMaxLength)],
              decoration: InputDecoration(
                labelText: l10n.speechNameLabel,
                helperText: l10n.speechNameHelper,
                helperMaxLines: 2,
                errorText: vm.nameError ? l10n.speechNameInvalid : null,
                errorMaxLines: 2,
                suffixIcon: _name.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.speechNameClear,
                        icon: const Icon(AppIcons.close),
                        onPressed: _clearName,
                      ),
              ),
              onChanged: vm.setName,
            ),
          ),
          SectionHeader(l10n.speechVoiceSection),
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
      ),
    );
  }

  /// "tiếng Việt và tiếng Anh", "tiếng Việt, tiếng Nhật và tiếng Anh".
  static String _join(AppLocalizations l10n, List<String> names) => names.length == 1
      ? names.single
      : l10n.speechLanguagesJoin(names.sublist(0, names.length - 1).join(', '), names.last);
}
