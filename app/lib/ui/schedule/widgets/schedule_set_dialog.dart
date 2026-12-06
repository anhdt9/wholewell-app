/// Hộp thoại đặt tên thời gian biểu: "Thời gian biểu mới" (tên, tùy chọn sao chép từ một thời gian biểu có sẵn) và "Đổi tên"
/// (đặc tả timetables). Tên kiểm bằng ViewModel: trống, quá dài, trùng báo lỗi dưới ô.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/timetable_view_model.dart';

/// Kết quả hộp thoại tạo: tên và mã thời gian biểu để chép (null: không chép).
typedef NewSetInput = ({String name, int? copyFrom});

/// Mở hộp thoại tạo; [copyFrom] chọn sẵn một thời gian biểu để chép. Trả null khi đóng không tạo.
Future<NewSetInput?> showNewSetDialog(BuildContext context, TimetableViewModel vm, {int? copyFrom}) =>
    showDialog<NewSetInput>(
      context: context,
      builder: (ctx) => _SetNameDialog(vm: vm, copyFrom: copyFrom, allowCopy: true),
    );

/// Mở hộp thoại đổi tên thời gian biểu [id]; trả tên mới hoặc null khi đóng.
Future<String?> showRenameSetDialog(BuildContext context, TimetableViewModel vm, {required int id}) async {
  final result = await showDialog<NewSetInput>(
    context: context,
    builder: (ctx) => _SetNameDialog(vm: vm, renameId: id, allowCopy: false),
  );
  return result?.name;
}

class _SetNameDialog extends StatefulWidget {
  const _SetNameDialog({required this.vm, required this.allowCopy, this.copyFrom, this.renameId});

  final TimetableViewModel vm;
  final bool allowCopy;
  final int? copyFrom;

  /// Mã thời gian biểu đang đổi tên (null khi tạo mới).
  final int? renameId;

  @override
  State<_SetNameDialog> createState() => _SetNameDialogState();
}

class _SetNameDialogState extends State<_SetNameDialog> {
  late final TextEditingController _name;
  int? _copyFrom;
  bool _showError = false;

  @override
  void initState() {
    super.initState();
    _copyFrom = widget.copyFrom;
    final id = widget.renameId;
    _name = TextEditingController(text: id == null ? '' : widget.vm.setName(id));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  SetNameProblem? get _problem => widget.vm.checkSetName(_name.text, exceptId: widget.renameId);

  String? _errorText(AppLocalizations l10n) {
    if (!_showError) return null;
    return switch (_problem) {
      SetNameProblem.empty => l10n.setNameEmpty,
      SetNameProblem.tooLong => l10n.setNameTooLong,
      SetNameProblem.taken => l10n.setNameTaken,
      null => null,
    };
  }

  void _submit() {
    if (_problem != null) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop((name: _name.text.trim(), copyFrom: _copyFrom));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final renaming = widget.renameId != null;
    final running = widget.vm.runningSet;
    return AlertDialog(
      scrollable: true,
      title: Text(renaming ? l10n.setRenameTitle : l10n.setNewTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(labelText: l10n.setNameLabel, errorText: _errorText(l10n)),
          ),
          if (widget.allowCopy && widget.vm.sections.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            DropdownMenu<int?>(
              expandedInsets: EdgeInsets.zero,
              label: Text(l10n.setCopyLabel),
              initialSelection: _copyFrom,
              onSelected: (v) => setState(() => _copyFrom = v),
              dropdownMenuEntries: [
                DropdownMenuEntry<int?>(value: null, label: l10n.setCopyNone),
                for (final s in widget.vm.sections) DropdownMenuEntry<int?>(value: s.set.id, label: s.set.name),
              ],
            ),
            if (_copyFrom != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.setCopyHint, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
          // Chỉ một thời gian biểu chạy: tạo cái mới thì cái đang chạy tắt.
          if (!renaming && running != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(l10n.setNewReplaces(running.name), style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancelAction)),
        TextButton(onPressed: _submit, child: Text(renaming ? l10n.setSave : l10n.setCreate)),
      ],
    );
  }
}
