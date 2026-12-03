import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Chữ của [showFullScreenDatePicker] (app truyền chuỗi của mình).
@immutable
class DatePickerStrings {
  const DatePickerStrings({
    required this.title,
    required this.confirm,
    required this.inputModeTooltip,
    required this.calendarModeTooltip,
  });

  final String title;
  final String confirm;
  final String inputModeTooltip;
  final String calendarModeTooltip;
}

/// Chọn một ngày toàn màn hình (Material 3, điện thoại): ✕, nút xác nhận, ngày đang chọn ở đầu, đổi giữa lịch và gõ
/// ngày. Trả null khi đóng.
Future<DateTime?> showFullScreenDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  required DatePickerStrings strings,
}) => showDialog<DateTime>(
  context: context,
  useSafeArea: false,
  builder: (_) => Dialog.fullscreen(
    child: _DatePickerPage(
      initialDate: DateUtils.dateOnly(initialDate),
      firstDate: DateUtils.dateOnly(firstDate),
      lastDate: DateUtils.dateOnly(lastDate),
      strings: strings,
    ),
  ),
);

class _DatePickerPage extends StatefulWidget {
  const _DatePickerPage({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.strings,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final DatePickerStrings strings;

  @override
  State<_DatePickerPage> createState() => _DatePickerPageState();
}

class _DatePickerPageState extends State<_DatePickerPage> {
  final _form = GlobalKey<FormState>();
  late DateTime _selected = widget.initialDate;
  bool _input = false;

  void _confirm() {
    if (_input) {
      final form = _form.currentState!;
      if (!form.validate()) return;
      form.save();
    }
    Navigator.of(context).pop(_selected);
  }

  /// Đổi chế độ: đang gõ thì nhận ngày hợp lệ đã gõ.
  void _toggleMode() {
    if (_input) {
      final form = _form.currentState;
      if (form != null && form.validate()) form.save();
    }
    setState(() => _input = !_input);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final s = widget.strings;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: const Icon(Symbols.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: TextButton(onPressed: _confirm, child: Text(s.confirm)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.md, AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title, style: t.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          MaterialLocalizations.of(context).formatMediumDate(_selected),
                          style: t.headlineMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: _input ? s.calendarModeTooltip : s.inputModeTooltip,
                        icon: Icon(_input ? Symbols.calendar_month : Symbols.edit),
                        onPressed: _toggleMode,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (_input)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Form(
                  key: _form,
                  child: InputDatePickerFormField(
                    initialDate: _selected,
                    firstDate: widget.firstDate,
                    lastDate: widget.lastDate,
                    autofocus: true,
                    onDateSaved: (d) => setState(() => _selected = d),
                    onDateSubmitted: (d) => setState(() => _selected = d),
                  ),
                ),
              )
            else
              CalendarDatePicker(
                initialDate: _selected,
                firstDate: widget.firstDate,
                lastDate: widget.lastDate,
                onDateChanged: (d) => setState(() => _selected = d),
              ),
          ],
        ),
      ),
    );
  }
}
