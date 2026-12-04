import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Ô chọn trong danh sách thả của Material 3 (DropdownMenu): chỉ chọn, không gõ; rộng bằng chỗ chứa; giá trị dài hay
/// chữ lớn thì xuống dòng; lỗi và lời dẫn dưới ô.
class DsDropdown<T> extends StatefulWidget {
  const DsDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.entries,
    required this.onSelected,
    this.errorText,
    this.helperText,
    this.enabled = true,
  });

  final String label;

  /// Mục đang chọn; null khi chưa chọn.
  final T? value;
  final List<({T value, String label})> entries;
  final ValueChanged<T> onSelected;
  final String? errorText;
  final String? helperText;
  final bool enabled;

  @override
  State<DsDropdown<T>> createState() => _DsDropdownState<T>();
}

class _DsDropdownState<T> extends State<DsDropdown<T>> {
  late final _text = TextEditingController(text: _selectedLabel);

  String get _selectedLabel {
    for (final e in widget.entries) {
      if (e.value == widget.value) return e.label;
    }
    return '';
  }

  /// Danh sách mục hay mục đang chọn đổi từ bên ngoài: chữ trong ô theo đúng mục đang chọn.
  @override
  void didUpdateWidget(DsDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final label = _selectedLabel;
    if (_text.text != label) _text.text = label;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DropdownMenu<T>(
    controller: _text,
    initialSelection: widget.value,
    enabled: widget.enabled,
    label: Text(widget.label),
    errorText: widget.errorText,
    helperText: widget.helperText,
    selectOnly: true,
    maxLines: null,
    expandedInsets: EdgeInsets.zero,
    trailingIcon: const Icon(Symbols.arrow_drop_down),
    selectedTrailingIcon: const Icon(Symbols.arrow_drop_up),
    dropdownMenuEntries: [for (final e in widget.entries) DropdownMenuEntry<T>(value: e.value, label: e.label)],
    onSelected: (v) {
      if (v != null) widget.onSelected(v);
    },
  );
}
