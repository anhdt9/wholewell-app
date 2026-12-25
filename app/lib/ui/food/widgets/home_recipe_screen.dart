/// Màn Tạo / Sửa món nhà nấu (thiết kế home-recipes): tên, nguyên liệu và gam, số phần, xem trước một phần. Lưu xong
/// trả id món cho màn Ghi món.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../labels.dart';
import '../view_models/home_recipe_view_model.dart';
import 'home_ingredient_picker.dart';
import 'quantity_stepper.dart';
import '../../core/push_once.dart';

class HomeRecipeScreen extends StatefulWidget {
  const HomeRecipeScreen({super.key, required this.viewModel});

  final HomeRecipeViewModel viewModel;

  @override
  State<HomeRecipeScreen> createState() => _HomeRecipeScreenState();
}

class _HomeRecipeScreenState extends State<HomeRecipeScreen> {
  late final _nameCtrl = TextEditingController(text: _vm.name);
  late final _servingsCtrl = TextEditingController(text: fmt(_vm.servings));

  /// Đã bấm Lưu một lần: từ đó mới hiện lỗi tên.
  bool _tried = false;

  HomeRecipeViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _servingsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = _vm;
    if (vm.save.running) return;
    if (!vm.canSave) {
      setState(() => _tried = true);
      revealFirstError(context);
      return;
    }
    await vm.save.execute();
    if (!mounted) return;
    final result = vm.save.result;
    vm.save.clearResult();
    switch (result) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err() || null:
        AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
    }
  }

  Future<void> _addIngredient() async {
    final l10n = AppLocalizations.of(context);
    if (!_vm.canAddMore) {
      AppFeedback.showSnack(context, l10n.homeRecipeTooMany);
      return;
    }
    // Màn tìm thêm thẳng vào món (thêm nhiều nguyên liệu một lượt, đặc tả bot-thao-tac-thua, mục C).
    await context.pushScreenOnce<void>((_) => HomeIngredientPickerScreen(viewModel: _vm));
  }

  Future<void> _editGrams(int index) async {
    final row = _vm.rows[index];
    final food = row.food;
    if (food == null) return;
    final grams = await showIngredientAmountSheet(context, food: food, initialGrams: row.grams);
    if (grams != null) _vm.setGrams(index, grams);
  }

  void _stepServings(int dir) {
    _vm.stepServings(dir);
    _servingsCtrl.text = fmt(_vm.servings);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final ds = context.dsColors;
    final rows = vm.rows;
    final portion = vm.onePortion;
    final perServing = vm.gramsPerServing;

    return FormDialog(
      title: vm.isEdit ? l10n.homeRecipeEditTitle : l10n.homeRecipeCreate,
      onConfirm: () => unawaited(_save()),
      busy: vm.save.running,
      hasChanges: () => vm.hasChanges,
      body: !vm.loaded
          ? const DelayedProgress()
          : FormScrollBody(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
              children: [
                Gutter(
                  child: TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.homeRecipeName,
                      errorText: _tried && !vm.nameValid ? l10n.homeRecipeNameRequired : null,
                    ),
                    onChanged: vm.setName,
                  ),
                ),
                SectionHeader.aboveCard(l10n.homeRecipeIngredients(rows.length)),
                Gutter(
                  child: GroupCard(
                    children: [
                      for (final (i, r) in rows.indexed)
                        ListRow(
                          title: r.name,
                          subtitle: r.missing ? l10n.homeRecipeMissingItem : _unknownAmounts(l10n, r),
                          subtitleMaxLines: null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l10n.homeRecipeGrams(fmt(r.grams)), style: tabularNumberStyle(null)),
                              RowMenuButton(
                                tooltip: l10n.addFoodOptions,
                                items: [
                                  if (i > 0)
                                    RowMenuItem(
                                      icon: AppIcons.arrowUp,
                                      label: l10n.homeRecipeMoveUp,
                                      onPressed: () => vm.move(i, -1),
                                    ),
                                  if (i < rows.length - 1)
                                    RowMenuItem(
                                      icon: AppIcons.arrowDown,
                                      label: l10n.homeRecipeMoveDown,
                                      onPressed: () => vm.move(i, 1),
                                    ),
                                  RowMenuItem(
                                    icon: AppIcons.delete,
                                    label: l10n.deleteAction,
                                    onPressed: () => vm.removeAt(i),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: r.missing ? null : () => unawaited(_editGrams(i)),
                        ),
                      ListRow(
                        leading: IconBadge(AppDuotone.addCircle, tone: ds.brand),
                        title: l10n.homeRecipeAddIngredient,
                        onTap: () => unawaited(_addIngredient()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_tried && (rows.isEmpty || vm.hasMissing))
                  Gutter(
                    child: FieldErrorText(rows.isEmpty ? l10n.homeRecipeNeedIngredient : l10n.homeRecipeRemoveMissing),
                  )
                else
                  SectionNote(
                    rows.isEmpty ? l10n.homeRecipeNeedIngredient : l10n.homeRecipeTotalGrams(fmt(vm.totalGrams)),
                  ),
                if (vm.loadFailed) ...[const SizedBox(height: AppSpacing.sm), SectionNote(l10n.addFoodReadFailed)],
                SectionHeader.aboveCard(l10n.homeRecipeServings),
                QuantityStepper(
                  controller: _servingsCtrl,
                  onChanged: vm.setServingsText,
                  onStep: _stepServings,
                  error: !_tried || vm.servingsValid ? null : l10n.homeRecipeServingsInvalid,
                ),
                if (portion != null && perServing != null) ...[
                  SectionHeader.aboveCard(
                    l10n.homeRecipePreviewHeader(fmt(perServing)),
                    trailing: const EstimateChip(),
                  ),
                  Gutter(
                    child: GroupCard(
                      children: [
                        if (!vm.hideCalories)
                          _valueRow(
                            l10n.homeRecipeEnergy,
                            _value(l10n, portion, 'energyKcal', portion.kcal, l10n.homeRecipeKcal),
                          ),
                        for (final (id, grams) in [
                          ('protein', portion.protein),
                          ('fat', portion.fat),
                          ('carbohydrate', portion.carb),
                        ])
                          _valueRow(l10n.macroName(id), _value(l10n, portion, id, grams, l10n.homeRecipeGrams)),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (portion.showsPartial(hideCalories: vm.hideCalories)) ...[
                    SectionNote(l10n.homeRecipePartialNote),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  SectionNote(l10n.homeRecipeRawNote),
                ],
              ],
            ),
    );
  }

  /// Số của một phần: "129 kcal", "ít nhất 129 kcal" khi mới cộng được phần đã biết, "chưa rõ" khi không có số nào.
  static String _value(
    AppLocalizations l10n,
    FoodPortionPreview portion,
    String id,
    double? v,
    String Function(String) withUnit,
  ) {
    if (v == null) return l10n.valueUnknown;
    final text = withUnit(fmt(v));
    return portion.partial.contains(id) ? l10n.valueAtLeast(text) : text;
  }

  /// "Chưa có số năng lượng, đạm, carb" của nguyên liệu mà nguồn thiếu số; bỏ năng lượng khi đang ẩn số calo.
  String? _unknownAmounts(AppLocalizations l10n, HomeRecipeRow r) {
    final names = [
      for (final id in r.unknownAmounts)
        if (id != 'energyKcal')
          l10n.macroName(id).toLowerCase()
        else if (!_vm.hideCalories)
          l10n.homeRecipeEnergy.toLowerCase(),
    ];
    return names.isEmpty ? null : l10n.homeRecipeItemNoData(names.join(', '));
  }

  /// Tên và số trên một hàng; chữ lớn thì số xuống dưới tên ("ít nhất 129 kcal" không vừa cạnh tên).
  Widget _valueRow(String label, String value) {
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final number = Text(value, style: tabularNumberStyle(Theme.of(context).textTheme.bodyMedium));
    return ListRow(title: label, subtitleWidget: large ? number : null, trailing: large ? null : number);
  }
}
