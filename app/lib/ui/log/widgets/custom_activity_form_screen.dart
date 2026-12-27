/// Thêm hoặc sửa một hoạt động tự thêm (đặc tả và thiết kế custom-activity): tên, mức gắng sức, calo của 1 giờ (không
/// bắt buộc), tập tăng cơ (kèm "Có cả vận động liên tục", đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8); khi sửa có
/// "Xóa hoạt động". Mở từ màn Thêm buổi tập, đóng lại trả mã hoạt động đã lưu.
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/form_dialog.dart';
import '../../core/listenable_memo.dart';
import '../../labels.dart';
import '../view_models/workout_log_view_model.dart';

class CustomActivityFormScreen extends StatefulWidget {
  const CustomActivityFormScreen({super.key, required this.viewModel, this.editing, this.initialName = ''});

  final WorkoutLogViewModel viewModel;

  /// Hoạt động đang sửa; null khi thêm mới.
  final CustomActivity? editing;

  /// Tên điền sẵn khi thêm (chữ đang gõ ở màn tìm).
  final String initialName;

  @override
  State<CustomActivityFormScreen> createState() => _CustomActivityFormScreenState();
}

class _CustomActivityFormScreenState extends State<CustomActivityFormScreen> {
  WorkoutLogViewModel get _vm => widget.viewModel;
  CustomActivity? get _editing => widget.editing;

  late final _name = TextEditingController(text: _editing?.name ?? widget.initialName);
  late final _kcal = TextEditingController(text: _editing?.kcalPerHour == null ? '' : fmt(_editing!.kcalPerHour!));
  late WorkoutIntensity _intensity = _editing?.intensity ?? WorkoutIntensity.moderate;
  late bool _strength = _editing?.muscleStrengthening ?? false;

  /// Có cả vận động liên tục: chỉ hỏi khi [_strength]. Bật "Tập tăng cơ" lần đầu thì mặc định tắt; hoạt động đã có tập
  /// tăng cơ thì theo cách đã lưu.
  late bool _aerobic = _strength && (_editing?.aerobic ?? false);

  /// Phút không tính vào phút vận động: dòng phụ của Vừa, Mạnh nói theo.
  bool get _strengthOnly => _strength && !_aerobic;

  /// Lỗi chỉ hiện sau khi bấm Lưu; sửa ô thì hết.
  String? _nameError;
  bool _kcalError = false;

  late final (String, String, WorkoutIntensity, bool, bool) _initial;
  (String, String, WorkoutIntensity, bool, bool) get _current =>
      (_name.text, _kcal.text, _intensity, _strength, !_strengthOnly);

  final _changes = ListenableMemo();

  @override
  void initState() {
    super.initState();
    _initial = _current;
  }

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    super.dispose();
  }

  bool get _busy => _vm.saveActivity.running || _vm.deleteActivity.running;

  /// Calo của 1 giờ đã nhập: `(hợp lệ, số)`; trống là hợp lệ, không có số.
  (bool, double?) get _parsedKcal {
    final text = _kcal.text.trim();
    if (text.isEmpty) return (true, null);
    final v = parseNumberInput(text);
    final ok = v != null && v.isFinite && v > 0 && v <= customActivityKcalPerHourMax;
    return (ok, ok ? v : null);
  }

  Future<void> _save() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    // Đang ẩn số calo: không có ô calo, sửa thì giữ số cũ.
    final (kcalOk, kcal) = _vm.hideCalories ? (true, _editing?.kcalPerHour) : _parsedKcal;
    setState(() {
      _nameError = name.isEmpty
          ? l10n.customActivityNameRequired
          : _vm.nameTaken(name, exceptId: _editing?.id)
          ? l10n.customActivityNameTaken
          : null;
      _kcalError = !kcalOk;
    });
    if (_nameError != null || _kcalError) {
      revealFirstError(context);
      return;
    }
    final input = CustomActivityInput(
      name: name,
      kcalPerHour: kcal,
      intensity: _intensity,
      muscleStrengthening: _strength,
      aerobic: !_strengthOnly,
    );
    await _vm.saveActivity.execute((_editing?.id, input));
    if (!mounted) return;
    final result = _vm.saveActivity.result;
    _vm.saveActivity.clearResult();
    switch (result) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err():
        await showSaveFailedDialog(context);
      case null:
        break;
    }
  }

  /// Xóa ngay, không hỏi; màn Thêm buổi tập hiện "Đã xóa …" kèm Hoàn tác.
  Future<void> _delete() async {
    final c = _editing;
    if (c == null || _busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _vm.deleteActivity.execute(c.id);
    final result = _vm.deleteActivity.result;
    _vm.deleteActivity.clearResult();
    if (result == null) return;
    if (result is Ok && mounted) Navigator.of(context).pop();
    showDeleteResult(messenger, l10n, c.name, result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.saveActivity, _vm.deleteActivity]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      return FormDialog(
        title: _editing == null ? l10n.customActivityAddTitle : l10n.customActivityEditTitle,
        onConfirm: _save,
        busy: _busy,
        hasChanges: () => _current != _initial,
        body: FormScrollBody(
          children: [
            Gutter(
              child: TextField(
                controller: _name,
                maxLength: customActivityNameMax,
                textCapitalization: TextCapitalization.sentences,
                // Giới hạn 40 ký tự, không hiện bộ đếm (thiết kế không có).
                decoration: InputDecoration(labelText: l10n.customActivityName, errorText: _nameError, counterText: ''),
                onChanged: (_) => setState(() => _nameError = null),
              ),
            ),
            SectionHeader.aboveCard(l10n.customActivityIntensity),
            RadioGroup<WorkoutIntensity>(
              groupValue: _intensity,
              onChanged: (v) {
                if (v != null) setState(() => _intensity = v);
              },
              child: Gutter(
                child: GroupCard(
                  children: [
                    RadioRow(
                      value: WorkoutIntensity.light,
                      title: l10n.customActivityLight,
                      subtitle: l10n.customActivityLightHint,
                    ),
                    RadioRow(
                      value: WorkoutIntensity.moderate,
                      title: l10n.customActivityModerate,
                      subtitle: _strengthOnly ? l10n.customActivityStrengthOnlyHint : l10n.customActivityModerateHint,
                    ),
                    RadioRow(
                      value: WorkoutIntensity.vigorous,
                      title: l10n.customActivityVigorous,
                      subtitle: _strengthOnly ? l10n.customActivityStrengthOnlyHint : l10n.customActivityVigorousHint,
                    ),
                  ],
                ),
              ),
            ),
            if (!_vm.hideCalories)
              Gutter(
                top: AppSpacing.lg,
                child: TextField(
                  controller: _kcal,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: l10n.customActivityKcal,
                    suffixText: l10n.customActivityKcalSuffix,
                    helperText: l10n.customActivityKcalHelper,
                    helperMaxLines: 6,
                    errorText: _kcalError ? l10n.customActivityKcalInvalid : null,
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() => _kcalError = false),
                ),
              ),
            Gutter(
              top: AppSpacing.md,
              child: AnimatedSize(
                duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: GroupCard(
                  dividerInset: GroupCard.textRowTextInset,
                  children: [
                    SwitchRow(
                      title: l10n.customActivityStrength,
                      subtitle: l10n.customActivityStrengthHint,
                      value: _strength,
                      onChanged: (v) => setState(() => _strength = v),
                    ),
                    if (_strength)
                      SwitchRow(
                        title: l10n.customActivityAerobic,
                        subtitle: l10n.customActivityAerobicHint,
                        value: _aerobic,
                        onChanged: (v) => setState(() => _aerobic = v),
                      ),
                  ],
                ),
              ),
            ),
            if (_editing != null) DestructiveCard(label: l10n.customActivityDelete, onPressed: _delete),
          ],
        ),
      );
    },
  );
}
