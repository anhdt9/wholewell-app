/// Ghi nước mới hoặc sửa/xóa một lần uống nước đã ghi.
library;

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/water_log_view_model.dart';

class WaterLogScreen extends StatelessWidget {
  const WaterLogScreen({super.key, required this.viewModel});

  final WaterLogViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => viewModel.loaded
          ? _WaterForm(viewModel: viewModel)
          : Scaffold(
              appBar: AppBar(title: Text(viewModel.isEditing ? l10n.waterEditTitle : l10n.waterLogTitle)),
              body: const Center(child: CircularProgressIndicator()),
            ),
    );
  }
}

/// Ô nhập dựng sau khi có lượng mặc định (lần ghi gần nhất).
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

  WaterLogViewModel get _vm => widget.viewModel;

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
    final raw = _customCtl.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (picked != null && mounted) {
      setState(() => _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final ml = _parsedMl();
    if (!WaterLogViewModel.validMl(ml)) {
      setState(() => _errorText = l10n.waterInvalid);
      return;
    }
    setState(() => _errorText = null);
    await _vm.save.execute((ml: ml!, at: _at));
    if (!mounted) return;
    final result = _vm.save.result;
    switch (result) {
      case Ok(value: final int id):
        final undo = _vm.undoFor(id);
        showUndoWaterSnack(context, ml: ml, onUndo: undo);
        Navigator.of(context).pop();
      case Ok():
        Navigator.of(context).pop();
      case Err():
        _vm.save.clearResult();
        AppFeedback.showSnack(context, l10n.saveFailedSnack);
      case null:
    }
  }

  Future<void> _delete() async {
    final e = _vm.editing;
    if (e == null || _vm.save.running || _vm.delete.running) return;
    final l10n = AppLocalizations.of(context);
    final confirm = await showConfirmDialog(
      context,
      message: l10n.waterDeleteConfirm(fmtWaterMl(e.ml)),
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!confirm || !mounted) return;
    await _vm.delete.execute();
    if (!mounted) return;
    if (_vm.delete.completed) {
      Navigator.of(context).pop();
    } else {
      _vm.delete.clearResult();
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([_vm.save, _vm.delete]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final saving = _vm.save.running || _vm.delete.running;
    final day = _vm.viewedDay;

    // Nút Lưu ghim ở đáy (vùng thanh dưới của Scaffold: thông báo nhỏ hiện phía trên, không che nút), ngay trên bàn
    // phím khi bàn phím mở; thân màn cuộn (đặc tả later-batch-1, mục 1).
    return Scaffold(
      appBar: AppBar(title: Text(_vm.isEditing ? l10n.waterEditTitle : l10n.waterLogTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!_vm.isEditing && !_vm.viewingToday) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(LucideIcons.calendar, size: 18, color: cs.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.waterLoggingFor(day.day, day.month),
                      style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Text(l10n.waterQuickPick, style: t.titleSmall),
          const SizedBox(height: 8),
          // Ba ô cao bằng nhau (ô có chữ xuống dòng ở cỡ chữ lớn kéo cả hàng).
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, preset) in WaterLogViewModel.presets.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _PresetOption(
                      label: l10n.waterPresetMl(preset.round()),
                      selected: _presetMl == preset,
                      onTap: saving
                          ? null
                          : () => setState(() {
                              _presetMl = preset;
                              _customCtl.clear();
                              _errorText = null;
                            }),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Nhãn cùng kiểu với "Chọn nhanh"; trình đọc màn hình đọc nhãn qua ô nhập.
          ExcludeSemantics(child: Text(l10n.waterOtherAmount, style: t.titleSmall)),
          const SizedBox(height: 8),
          Semantics(
            label: l10n.waterOtherAmount,
            child: TextField(
              controller: _customCtl,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(suffixText: 'ml', errorText: _errorText, errorMaxLines: 3),
              onChanged: (v) {
                setState(() {
                  if (v.trim().isNotEmpty) _presetMl = null;
                  _errorText = null;
                });
              },
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            minTileHeight: 56,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: cs.outlineVariant),
            ),
            leading: const Icon(LucideIcons.clock),
            title: Text(l10n.waterTime),
            trailing: Text(fmtTime24(_at), style: t.titleMedium),
            onTap: saving ? null : _pickTime,
          ),
          if (_vm.isEditing) ...[
            const SizedBox(height: 24),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: cs.error),
              onPressed: saving ? null : _delete,
              icon: const Icon(LucideIcons.trash2),
              label: Text(l10n.removeFromDiary),
            ),
          ],
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: saving ? null : _save,
              child: saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.saveAction),
            ),
          ),
        ),
      ),
    );
  }
}

/// Một ô chọn nhanh: rộng bằng nhau trong hàng, đang chọn thì nền tô và dấu ✓ (không chỉ dựa vào màu), chữ lớn thì
/// xuống dòng thay vì bị cắt.
class _PresetOption extends StatelessWidget {
  const _PresetOption({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = selected ? cs.onSecondaryContainer : cs.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: Material(
        color: selected ? cs.secondaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: selected ? cs.secondaryContainer : cs.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    if (selected) Icon(LucideIcons.check, size: 16, color: fg),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: t.labelLarge?.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
