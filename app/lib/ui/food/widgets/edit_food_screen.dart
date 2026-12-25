/// Màn Sửa món đã ghi (khẩu phần, bữa, ngày, giờ, xóa): hộp thoại toàn màn hình (đặc tả ui-dong-bo, K3).
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/edit_food_view_model.dart';
import 'quantity_stepper.dart';
import '../../../domain/home_recipe_food.dart' show isEstimateFoodRef;

class EditFoodScreen extends StatefulWidget {
  const EditFoodScreen({super.key, required this.viewModel});

  final EditFoodViewModel viewModel;

  @override
  State<EditFoodScreen> createState() => _EditFoodScreenState();
}

class _EditFoodScreenState extends State<EditFoodScreen> {
  late final TextEditingController _qtyCtrl = TextEditingController(text: fmt(_vm.qty));
  int _qtyRevision = 0;

  /// Đã bấm Lưu khi số lượng chưa hợp lệ: hiện lỗi dưới ô.
  bool _showQtyError = false;

  EditFoodViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: màn mở bằng `Navigator.push`, bên gọi hủy ViewModel khi màn bắt đầu đóng; màn còn dựng lại trong
  /// lúc đóng thì vẫn dùng bản gộp cũ, không đăng ký lại người nghe vào ViewModel đã hủy.
  final _changes = ListenableMemo();

  @override
  void initState() {
    super.initState();
    _qtyRevision = _vm.qtyRevision;
    _vm.addListener(_syncQtyText);
  }

  void _syncQtyText() {
    if (_vm.qtyRevision == _qtyRevision) return;
    _qtyRevision = _vm.qtyRevision;
    _qtyCtrl.text = fmt(_vm.qty);
  }

  @override
  void dispose() {
    _vm.removeListener(_syncQtyText);
    _qtyCtrl.dispose();
    super.dispose();
  }

  bool _hasChanges() {
    final e = _vm.entry;
    return _vm.qty != e.portionQty || _vm.unitLabel != e.portionUnit || _vm.meal != e.meal || _vm.at != e.at;
  }

  Future<void> _pickDate() async {
    final now = clock.now();
    final at = _vm.at;
    final picked = await pickDate(context, initial: at.isAfter(now) ? now : at, first: DateTime(2020), last: now);
    if (picked != null && mounted) {
      _vm.setAt(DateTime(picked.year, picked.month, picked.day, at.hour, at.minute));
    }
  }

  Future<void> _pickTime() async {
    final at = _vm.at;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
    );
    // Chọn lại đúng giờ cũ: giữ nguyên cả giây, không coi là đã sửa.
    if (picked != null && mounted && (picked.hour != at.hour || picked.minute != at.minute)) {
      _vm.setAt(DateTime(at.year, at.month, at.day, picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    if (_vm.save.running || _vm.delete.running) return;
    if (_vm.qty <= 0) {
      setState(() => _showQtyError = true);
      revealFirstError(context);
      return;
    }
    // Lỗi giờ đã hiện dưới ô Giờ: không lưu.
    if (_vm.timeNotYet) {
      setState(() {});
      revealFirstError(context);
      return;
    }
    await _vm.save.execute();
    if (!mounted) return;
    final fb = switch (_vm.save.result) {
      Ok<FoodLogFeedback>(:final value) => value,
      _ => null,
    };
    if (fb == null || fb.failed) {
      await showFoodSaveFailed(context, fb);
      return;
    }
    Navigator.of(context).pop(fb);
  }

  /// Xóa ngay, không hỏi; xóa được thì đóng màn, màn trước hiện "Đã xóa …" kèm Hoàn tác (đặc tả ui-dong-bo).
  Future<void> _delete() async {
    if (_vm.delete.running || _vm.save.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _vm.entry.name;
    await _vm.delete.execute();
    final result = _vm.delete.result;
    if (result == null) return;
    if (result is Ok && mounted) Navigator.of(context).pop();
    showDeleteResult(messenger, l10n, name, result);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save, _vm.delete]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final detail = vm.libraryDetail;
    final entry = vm.entry;
    final isGram = vm.unitLabel.toLowerCase() == 'gram';

    return FormDialog(
      title: l10n.editFoodTitle,
      onConfirm: _save,
      // Đang xóa cũng là đang xử lý: ✕ tắt, không đóng màn giữa chừng (rà soát 09/12/2026, mục 9.1).
      busy: vm.save.running || vm.delete.running,
      hasChanges: _hasChanges,
      body: FormScrollBody(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
        children: [
          ObjectHeader(
            entry.name,
            tags: [if (detail?.isEstimate ?? isEstimateFoodRef(entry.foodRef)) const EstimateChip()],
          ),
          if (detail != null)
            PortionChoices(
              options: [
                for (final p in detail.portions) (id: p.labelVi, label: p.labelVi),
                (id: EditFoodViewModel.gramLabel, label: l10n.portionGram),
              ],
              selected: isGram ? EditFoodViewModel.gramLabel : vm.unitLabel,
              onSelected: (id) => vm.selectUnit(id, gram: id == EditFoodViewModel.gramLabel),
            ),
          QuantityStepper(
            controller: _qtyCtrl,
            onChanged: vm.setQtyText,
            onStep: vm.step,
            suffix: vm.unitLabel,
            error: _showQtyError && vm.qty <= 0 ? l10n.labelInvalidPos : null,
          ),
          if (!vm.hideCalories)
            Gutter(
              top: AppSpacing.sm,
              child: switch (vm.currentKcal) {
                null => Text(l10n.previewEnergyUnknown, style: t.titleMedium),
                (:final kcal, :final partial) => CalorieText(
                  kcal,
                  hide: vm.hideCalories,
                  prefix: partial ? l10n.kcalAtLeastPrefix : l10n.kcalApproxPrefix,
                  suffix: l10n.kcalSuffix,
                  style: t.titleMedium,
                ),
              },
            ),
          if (vm.missingFromLibrary)
            Gutter(
              top: AppSpacing.md,
              child: SafetyNote(message: l10n.editMissingFromLibrary),
            ),
          SectionHeader(l10n.editMeal),
          Gutter(
            child: MealChips(selected: vm.meal, settings: vm.dayTimes, alwaysInclude: vm.meal, onSelected: vm.setMeal),
          ),
          Gutter(
            top: AppSpacing.lg,
            child: GroupCard(
              children: [
                ValueTile(
                  icon: AppDuotone.calendar,
                  label: l10n.editDate,
                  value: fmtShortDay(l10n, vm.at),
                  onTap: _pickDate,
                ),
                ValueTile(
                  icon: AppDuotone.time,
                  label: l10n.editTime,
                  value: fmtTime24(vm.at),
                  onTap: _pickTime,
                  errorText: vm.timeNotYet ? l10n.entryTimeNotYet : null,
                ),
              ],
            ),
          ),
          DestructiveCard(label: l10n.editDeleteFromDiary, onPressed: _delete),
        ],
      ),
    );
  }
}
