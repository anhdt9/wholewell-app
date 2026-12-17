/// Ghi nước mới hoặc sửa/xóa một lần uống nước đã ghi: hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3).
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/water_log_view_model.dart';

class WaterLogScreen extends StatelessWidget {
  const WaterLogScreen({super.key, required this.viewModel});

  final WaterLogViewModel viewModel;

  @override
  Widget build(BuildContext context) => _WaterForm(viewModel: viewModel);
}

/// Ô nhập: lượng điền sẵn 50 ml (hoặc lượng của lần đang sửa), giờ theo ngày đang xem.
class _WaterForm extends StatefulWidget {
  const _WaterForm({required this.viewModel});

  final WaterLogViewModel viewModel;

  @override
  State<_WaterForm> createState() => _WaterFormState();
}

class _WaterFormState extends State<_WaterForm> {
  final _customCtl = TextEditingController();
  double? _presetMl;
  late DateTime _at;
  String? _errorText;

  /// Giá trị lúc mở, để biết người dùng đã sửa chưa (hỏi "Bỏ thay đổi?").
  late final (double?, String, DateTime) _initial;

  WaterLogViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  (double?, String, DateTime) get _current => (_presetMl, _customCtl.text, _at);

  @override
  void initState() {
    super.initState();
    final initialMl = _vm.initialMl;
    _at = _vm.initialAt;
    final preset = WaterLogViewModel.presets.where((p) => (p - initialMl).abs() < 0.01).firstOrNull;
    if (preset != null) {
      _presetMl = preset;
    } else {
      _customCtl.text = _plainNumber(initialMl);
    }
    _initial = _current;
  }

  @override
  void dispose() {
    _customCtl.dispose();
    super.dispose();
  }

  static String _plainNumber(double v) =>
      (v - v.roundToDouble()).abs() < 0.05 ? '${v.round()}' : v.toString().replaceAll('.', ',');

  double? _parsedMl() {
    if (_presetMl != null) return _presetMl;
    return parseNumberInput(_customCtl.text);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    // Chọn lại đúng giờ cũ: giữ nguyên cả giây, không coi là đã sửa.
    if (picked != null && mounted && (picked.hour != _at.hour || picked.minute != _at.minute)) {
      setState(() => _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    if (_vm.save.running || _vm.delete.running) return;
    final ml = _parsedMl();
    if (!WaterLogViewModel.validMl(ml)) {
      setState(() => _errorText = AppLocalizations.of(context).waterInvalid);
      revealFirstError(context);
      return;
    }
    // Lỗi giờ đã hiện dưới ô Giờ: không lưu.
    setState(() => _errorText = null);
    if (_vm.timeNotYet(_at)) {
      revealFirstError(context);
      return;
    }
    await _vm.save.execute((ml: ml!, at: _at));
    if (!mounted) return;
    switch (_vm.save.result) {
      case Ok(value: final int id):
        showUndoWaterSnack(context, ml: ml, onUndo: _vm.undoFor(id));
        Navigator.of(context).pop();
      case Ok():
        Navigator.of(context).pop();
      case Err():
        _vm.save.clearResult();
        await showSaveFailedDialog(context);
      case null:
    }
  }

  /// Xóa ngay, không hỏi; xóa được thì đóng màn, màn trước hiện "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _delete() async {
    final e = _vm.editing;
    if (e == null || _vm.save.running || _vm.delete.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _vm.delete.execute();
    final result = _vm.delete.result;
    if (result == null) return;
    if (result is Ok && mounted) Navigator.of(context).pop();
    showDeleteResult(messenger, l10n, l10n.deletedWaterName(fmtWaterMl(e.ml)), result);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm.save, _vm.delete]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return FormDialog(
      title: _vm.isEditing ? l10n.waterEditTitle : l10n.waterLogTitle,
      onConfirm: _save,
      busy: _vm.save.running || _vm.delete.running,
      hasChanges: () => _current != _initial,
      body: FormScrollBody(
        padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xl),
        children: [
          if (!_vm.isEditing && !_vm.viewingToday) LoggingDayNote(_vm.viewedDay),
          SectionHeader(
            l10n.waterQuickPick,
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
          ),
          Gutter(
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                // Bốn mức chỉ ghi số (đơn vị ở tiêu đề nhóm) để vừa một hàng cả trên máy hẹp 320 dp (chủ dự án yêu cầu
                // 05/12/2026); trình đọc màn hình vẫn đọc "50 ml".
                for (final preset in WaterLogViewModel.presets)
                  PillChip(
                    label: '${preset.round()}',
                    semanticLabel: l10n.waterPresetMl(preset.round()),
                    selected: _presetMl == preset,
                    onSelected: (_) => setState(() {
                      _presetMl = preset;
                      _customCtl.clear();
                      _errorText = null;
                    }),
                  ),
              ],
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: TextField(
              controller: _customCtl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.waterOtherAmount, suffixText: 'ml', errorText: _errorText),
              onChanged: (v) => setState(() {
                if (v.trim().isNotEmpty) _presetMl = null;
                _errorText = null;
              }),
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: GroupCard(
              children: [
                ValueTile(
                  icon: AppDuotone.time,
                  tone: context.dsColors.series4,
                  label: l10n.waterTime,
                  value: fmtTime24(_at),
                  onTap: _pickTime,
                  errorText: _vm.timeNotYet(_at) ? l10n.entryTimeNotYet : null,
                ),
              ],
            ),
          ),
          if (_vm.isEditing) DestructiveCard(label: l10n.removeFromDiary, onPressed: _delete),
        ],
      ),
    );
  }
}
