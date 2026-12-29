/// Màn Xác nhận thành phần (K2): sau khi đọc nhãn, chọn từ thư viện DSLD, nhập tay, hoặc sửa thành phần sản phẩm đã
/// lưu. Sửa hay thêm dòng mở hộp thoại toàn màn hình; "Tiếp tục" ghim đáy, bật khi đã xác nhận hết.
library;

import 'dart:async';

import 'package:health_engine/health_engine.dart' show NutrientForm;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/confirm_ingredients_view_model.dart';
import 'edit_ingredient_screen.dart';
import 'label_row_image.dart';
import '../../core/unsaved_changes.dart';
import '../../core/push_once.dart';

/// [onConfirmed] nhận thành phần đã xác nhận; màn mở nó quyết định lưu hay đi tiếp.
class ConfirmIngredientsScreen extends StatefulWidget {
  const ConfirmIngredientsScreen({super.key, required this.viewModel, required this.onConfirmed});

  final ConfirmIngredientsViewModel viewModel;
  final Future<void> Function(BuildContext ctx, List<IngredientDraft> drafts) onConfirmed;

  @override
  State<ConfirmIngredientsScreen> createState() => _ConfirmIngredientsScreenState();
}

class _ConfirmIngredientsScreenState extends State<ConfirmIngredientsScreen> {
  bool _saving = false;

  /// Ảnh nhãn đã giải mã cho dải ảnh hàng; bỏ khi rời màn.
  late final LabelImageCache _images = LabelImageCache(widget.viewModel.labelImages);

  ConfirmIngredientsViewModel get _vm => widget.viewModel;

  /// Cuộn tới mục "Chưa nhận ra" từ dòng dưới bộ đếm (thiết kế ux-ra-soat-21-12, mục B).
  final _scroll = ScrollController();
  final _unrecognizedKey = GlobalKey();
  final _uncountedKey = GlobalKey();

  @override
  void dispose() {
    _images.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Danh sách dựng dần: tiêu đề mục [header] ("Chưa nhận ra", "Nhãn không ghi lượng", gần cuối) có thể chưa dựng, khi
  /// đó nhảy xuống cuối trước rồi đưa tiêu đề vào màn. Tắt hiệu ứng chuyển động trong máy thì không cuộn mượt.
  Future<void> _showSection(GlobalKey header) async {
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : Durations.medium2;
    if (header.currentContext == null && _scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
      await WidgetsBinding.instance.endOfFrame;
    }
    final target = header.currentContext;
    if (target == null || !target.mounted) return;
    await Scrollable.ensureVisible(target, alignment: 0.1, duration: duration);
  }

  /// Dải ảnh của hàng trên nhãn; null khi dòng không có vùng (thư viện nhãn, thêm tay) hay không có ảnh.
  Widget? _strip(LabelRowRegion? region, String text) =>
      region == null || _images.isEmpty ? null : LabelRowStrip(cache: _images, region: region, text: text);

  Future<void> _confirmAllAndSubmit() async {
    _vm.setAllConfirmed(true);
    if (_vm.allConfirmed && !_saving) await _submit();
  }

  Future<void> _editOrAddLine([int? index]) async {
    final initial = index == null ? EditableIngredient() : _vm.lines[index];
    final edited = await context.pushScreenOnce<EditableIngredient>(
      (_) => EditIngredientScreen(viewModel: _vm, initial: initial, isNew: index == null, labelImages: _images),
    );
    if (edited != null) _vm.saveLine(index, edited);
  }

  /// "Thêm" ở mục "Chưa nhận ra": bảng Thêm dòng điền sẵn từ hàng; xác nhận thì dòng vào danh sách, hủy thì hàng giữ.
  Future<void> _addUnrecognized(UnrecognizedRow row) async {
    final edited = await context.pushScreenOnce<EditableIngredient>(
      (_) => EditIngredientScreen(
        viewModel: _vm,
        initial: _vm.lineFromUnrecognized(row),
        isNew: true,
        labelImages: _images,
      ),
    );
    if (edited != null) _vm.addFromUnrecognized(row, edited);
  }

  /// "Thêm" ở mục "Nhãn không ghi lượng": bảng Thêm dòng đã chọn chất, lượng trống; hủy thì chất ở lại mục.
  Future<void> _addUncounted(AppLocalizations l10n, UncountedIngredient item) async {
    final printed = _printed(l10n, item);
    final edited = await context.pushScreenOnce<EditableIngredient>(
      (_) => EditIngredientScreen(
        viewModel: _vm,
        initial: _vm.lineFromUncounted(item),
        isNew: true,
        labelNote: item.unit == null ? l10n.uncountedNotePercent(printed) : l10n.uncountedNoteLessThan(printed),
      ),
    );
    if (edited != null) _vm.addFromUncounted(item, edited);
  }

  /// Chữ in trên nhãn của [item]: "Nhãn chỉ ghi 8%", "Nhãn chỉ ghi <1 g". [spoken]: "<" đọc thành "dưới".
  String _printed(AppLocalizations l10n, UncountedIngredient item, {bool spoken = false}) {
    final unit = item.unit;
    final amount = unit == null
        ? l10n.uncountedPercent(fmt(item.value))
        : l10n.uncountedAmount(fmt(item.value), unitLabel(unit.name));
    return l10n.uncountedPrinted(
      spoken && item.sign == '<' ? l10n.uncountedLessThanSpoken(amount) : '${item.sign}$amount',
    );
  }

  Future<void> _submit() async {
    if (!_vm.allConfirmed || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConfirmed(context, _vm.drafts());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesScope(
    hasChanges: () => _vm.hasUnsavedChanges,
    busy: () => _saving,
    child: ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context)),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final lines = vm.lines;
    final t = Theme.of(context).textTheme;
    final reviewCount = vm.reviewCount;
    final allConfirmed = vm.allConfirmed;
    final submitLabel = vm.editing ? l10n.saveAction : l10n.confirmContinue;

    return Scaffold(
      appBar: DsAppBar(title: Text(vm.editing ? l10n.productEditIngredients : l10n.confirmTitle)),
      body: BottomFade(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
          children: [
            Gutter(
              child: Text(
                vm.editing
                    ? l10n.confirmEditIntro
                    : vm.fromDsld
                    ? l10n.confirmDsldIntro
                    : l10n.confirmIntro,
                style: t.bodyMedium,
              ),
            ),
            if (reviewCount > 0)
              Gutter(
                top: AppSpacing.md,
                child: NoticeCard(tone: NoticeTone.warning, message: l10n.confirmReviewCount(reviewCount)),
              )
            else if (vm.fromDsld && lines.isNotEmpty && !allConfirmed && vm.quickConfirmAllowed)
              Gutter(
                top: AppSpacing.md,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    onPressed: _saving ? null : _confirmAllAndSubmit,
                    icon: const Icon(AppIcons.checkAll),
                    label: Text(l10n.confirmAll(lines.length)),
                  ),
                ),
              )
            else if (!vm.fromDsld && lines.length > 1)
              Gutter(
                top: AppSpacing.sm,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: _saving ? null : () => vm.setAllConfirmed(!allConfirmed),
                    icon: Icon(allConfirmed ? AppIcons.uncheckAll : AppIcons.checkAll),
                    label: Text(allConfirmed ? l10n.confirmDeselectAll : l10n.confirmSelectAll(lines.length)),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (lines.isEmpty)
              Gutter(
                top: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: Text(l10n.confirmNoLines, textAlign: TextAlign.center, style: context.secondaryText),
              ),
            Gutter(
              child: GroupCard(
                children: [
                  for (final (i, l) in lines.indexed) _buildLine(l10n, i, l),
                  ListRow(
                    leading: IconBadge(AppDuotone.add, tone: context.dsColors.series2),
                    title: l10n.confirmAddLine,
                    enabled: !_saving,
                    onTap: _saving ? null : _editOrAddLine,
                  ),
                ],
              ),
            ),
            // Mục "Nhãn không ghi lượng" (sản phẩm từ thư viện nhãn): chỉ báo, không chặn Lưu.
            if (vm.uncounted.isNotEmpty) ...[
              SectionHeader.aboveCard(l10n.confirmUncountedTitle(vm.uncounted.length), key: _uncountedKey),
              Gutter(
                bottom: AppSpacing.sm,
                child: Text(l10n.confirmUncountedHint, style: context.noteText),
              ),
              Gutter(child: GroupCard(children: [for (final item in vm.uncounted) _uncountedRow(l10n, item)])),
            ],
            // Mục "Chưa nhận ra": sau danh sách dòng, trước chữ đã đọc từ ảnh; không chặn Lưu.
            if (vm.unrecognized.isNotEmpty) ...[
              SectionHeader.aboveCard(l10n.confirmUnrecognizedTitle(vm.unrecognized.length), key: _unrecognizedKey),
              Gutter(
                bottom: AppSpacing.sm,
                child: Text(l10n.confirmUnrecognizedHint, style: context.noteText),
              ),
              Gutter(child: GroupCard(children: [for (final row in vm.unrecognized) _unrecognizedRow(l10n, row)])),
            ],
            if (vm.rawOcrLines.isNotEmpty)
              Gutter(
                top: AppSpacing.md,
                child: GroupCard(
                  children: [
                    ExpandRow(
                      title: l10n.confirmOcrText(vm.rawOcrLines.length),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                          child: SelectableText(vm.rawOcrLines.join('\n')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActions(
        children: [
          Text(
            l10n.confirmCount(vm.confirmedCount, lines.length),
            textAlign: TextAlign.center,
            style: tabularNumberStyle(t.bodyMedium),
          ),
          // "8/8" chỉ đếm dòng đã nhận ra: còn hàng chưa nhận ra thì nói rõ, chạm để cuộn tới (không chặn Lưu).
          if (vm.unrecognized.isNotEmpty)
            _jumpTo(
              _unrecognizedKey,
              l10n.confirmUnrecognizedLeft(vm.unrecognized.length),
              key: const ValueKey('confirm-unrecognized-jump'),
            ),
          // "Xác nhận tất cả" ở đầu màn cho đi tiếp ngay, nên phải báo ở chỗ luôn thấy.
          if (vm.uncounted.isNotEmpty)
            _jumpTo(
              _uncountedKey,
              l10n.confirmUncountedLeft(vm.uncounted.length),
              key: const ValueKey('confirm-uncounted-jump'),
            ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            onPressed: allConfirmed && !_saving ? _submit : null,
            child: BusyLabel(submitLabel, busy: _saving),
          ),
        ],
      ),
    );
  }

  /// Dòng dưới bộ đếm: chạm thì cuộn tới mục [header].
  Widget _jumpTo(GlobalKey header, String label, {required Key key}) => Center(
    child: TextButton.icon(
      key: key,
      onPressed: () => unawaited(_showSection(header)),
      icon: const Icon(AppIcons.chevronDown),
      label: Text(label, textAlign: TextAlign.center),
    ),
  );

  /// Một chất ở mục "Nhãn không ghi lượng": tên, chữ in trên nhãn, nút "Thêm".
  Widget _uncountedRow(AppLocalizations l10n, UncountedIngredient item) {
    final name = l10n.ingredientNutrientName(_vm.pack, item.nutrientId);
    return ListRow(
      title: name,
      subtitleWidget: Text(_printed(l10n, item), semanticsLabel: _printed(l10n, item, spoken: true)),
      trailing: TextButton(
        onPressed: _saving ? null : () => _addUncounted(l10n, item),
        child: Text(l10n.confirmUnrecognizedAdd, semanticsLabel: l10n.confirmUnrecognizedAddSemantics(name)),
      ),
    );
  }

  /// Một hàng ở mục "Chưa nhận ra": chữ của hàng, nút "Thêm"; dải ảnh hàng (nếu có) nằm dưới, ngoài dòng danh sách để
  /// trình đọc màn hình chạm được riêng.
  Widget _unrecognizedRow(AppLocalizations l10n, UnrecognizedRow row) {
    final listRow = ListRow(
      title: row.text,
      titleMaxLines: 3,
      trailing: TextButton(
        onPressed: _saving ? null : () => _addUnrecognized(row),
        child: Text(l10n.confirmUnrecognizedAdd, semanticsLabel: l10n.confirmUnrecognizedAddSemantics(row.text)),
      ),
    );
    final strip = _strip(_vm.regionOf(row), row.text);
    if (strip == null) return listRow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        listRow,
        Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm), child: strip),
      ],
    );
  }

  /// Một dòng thành phần: ô chọn xác nhận, chất và lượng, câu cần kiểm; nút sửa và xóa (chữ lớn thì xuống dưới).
  Widget _buildLine(AppLocalizations l10n, int index, EditableIngredient l) {
    final pack = _vm.pack;
    final def = l.nutrientId == null ? null : pack.nutrients[l.nutrientId!];
    final title = l.nutrientId != null
        ? l10n.ingredientNutrientName(pack, l.nutrientId!)
        : (l.freeName ?? l10n.ingredientNotChosen);
    final reason = _vm.reviewReason(l);
    final unit = l.labelUnit;

    var subtitle = '';
    final amount = l.labelAmount;
    if (amount != null) {
      if (unit == null) {
        subtitle = l10n.ingredientUnitUnknown(fmt(amount));
      } else {
        subtitle = '${fmt(amount)} ${unitLabel(unit.name)}';
        // Dạng trên nhãn (chữ in trên nhãn) thế chỗ tên hợp chất tiếng Việt, không ghi hai lần (thiết kế
        // label-reading-accuracy).
        // Beta-caroten ghi khối lượng: dòng "tính là" cần tên dạng để hiểu, nhãn không ghi thì dùng tên của app.
        final counted = _vm.countedVitaminA(l);
        final labelForm = l.labelForm ?? (counted == null ? null : l10n.vitaminFormName(l.form));
        if (l.isCompound && l.nutrientId != null) {
          final meta = pack.compoundMeta[l.nutrientId!]?[l.form];
          if (meta != null && def != null) {
            final ratio = pack.compounds[l.nutrientId!]?[l.form];
            final name = labelForm ?? meta.nameVi;
            subtitle = ratio != null
                ? l10n.ingredientCompoundLine(name, fmt(amount), fmt(amount * ratio), unitLabel(def.unit))
                : l10n.ingredientWithForm(name, subtitle);
          } else if (labelForm != null) {
            subtitle = l10n.ingredientCautious(l10n.ingredientAmountWithLabelForm(subtitle, labelForm));
          } else {
            subtitle = l10n.ingredientWithForm(l10n.ingredientUnknownForm, subtitle);
          }
        } else if (labelForm != null) {
          subtitle = l10n.ingredientAmountWithLabelForm(subtitle, labelForm);
          // Vitamin A, E, folate chưa rõ cách tính: tính giới hạn theo cách thận trọng nhất. Folate có lượng axit folic
          // trên nhãn thì đã rõ phần tính giới hạn.
          final cautious = switch (l.nutrientId) {
            'vitA' || 'vitE' => l.form == NutrientForm.unknown,
            'folate' => l.form == NutrientForm.unknown && _vm.folicAcidOf(l) == null,
            _ => false,
          };
          if (cautious) {
            subtitle = l10n.ingredientCautious(subtitle);
          }
        }
        final folic = _vm.folicAcidOf(l);
        if (folic != null) subtitle = l10n.ingredientFolicAcidPart(subtitle, fmt(folic));
        if (counted != null && def != null) {
          subtitle = l10n.ingredientCountedAs(subtitle, fmt(counted), unitLabel(def.unit));
        }
      }
    }

    final _LineNote? note = switch (reason) {
      IngredientReviewReason.noAmount => _LineNote(l10n.reviewNoAmount),
      IngredientReviewReason.noUnit => _LineNote(l10n.reviewNoUnit),
      IngredientReviewReason.unitIncompatible => _LineNote(
        l10n.reviewUnitIncompatible(unitLabel(unit!.name)),
        error: true,
      ),
      IngredientReviewReason.ambiguousNumber => _LineNote(l10n.reviewAmbiguousNumber),
      IngredientReviewReason.lostDecimal => _LineNote(l10n.reviewLostDecimal),
      IngredientReviewReason.rowUnclear => _LineNote(l10n.reviewRowUnclear),
      IngredientReviewReason.readByPercent => _LineNote(
        l10n.reviewReadByPercent(fmt(l.readByPercent!), fmt(amount!), unitLabel(unit!.name)),
      ),
      IngredientReviewReason.percentMismatch => _LineNote(
        l10n.reviewPercentMismatch(
          fmt(_vm.percentMismatch(l)!.percent),
          fmt(_vm.percentMismatch(l)!.implied),
          unitLabel(unit!.name),
        ),
      ),
      IngredientReviewReason.groupsDiffer => _LineNote(l10n.reviewGroupsDiffer),
      IngredientReviewReason.compoundName => _LineNote(l10n.reviewCompoundName(title.toLowerCase())),
      IngredientReviewReason.duplicateNutrient => _LineNote(l10n.reviewDuplicateNutrient),
      null => _vm.largeAmountWarning(l) ? _LineNote(l10n.largeAmountWarning) : null,
    };

    final checkbox = Checkbox(
      value: reason == null && l.confirmed,
      onChanged: reason == null && !_saving ? (v) => _vm.setConfirmed(index, v ?? false) : null,
    );
    final heading = Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).listTileTheme.titleTextStyle),
          if (subtitle.isNotEmpty) Text(subtitle, style: tabularNumberStyle(context.secondaryText)),
        ],
      ),
    );
    final actions = [
      IconButton(
        tooltip: l10n.editAction,
        icon: const Icon(AppIcons.edit),
        onPressed: _saving ? null : () => _editOrAddLine(index),
      ),
      IconButton(
        tooltip: l10n.removeLineTooltip,
        icon: const Icon(AppIcons.delete),
        onPressed: _saving ? null : () => _vm.removeLine(index),
      ),
    ];
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;

    // Cùng số đo với dòng danh sách trong thẻ: ô chọn trong cột 32, chữ cách 12; nút biểu tượng tự có đệm nên lề phải 4.
    // Câu cần kiểm trải hết bề ngang dưới dòng, thẳng đầu chữ.
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, AppSpacing.xs, AppSpacing.xs, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                // Trình đọc màn hình đọc ô chọn kèm tên chất và lượng.
                child: MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: AppSize.iconBadge,
                        child: Center(
                          child: reason == null ? checkbox : Semantics(label: l10n.reviewSemantics, child: checkbox),
                        ),
                      ),
                      const SizedBox(width: AppSize.rowGap),
                      // Chạm tên cũng tích, không phải nhắm vào ô nhỏ.
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          onTap: reason == null && !_saving ? () => _vm.setConfirmed(index, !l.confirmed) : null,
                          child: heading,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!large) ...actions,
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSize.iconBadge + AppSize.rowGap, end: AppSpacing.sm),
              child: note,
            ),
          if (_strip(l.labelRegion, l.labelRowText ?? title) case final strip?)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSize.iconBadge + AppSize.rowGap,
                end: AppSpacing.sm,
                top: AppSpacing.xs,
              ),
              child: strip,
            ),
          if (large) Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
        ],
      ),
    );
  }
}

/// Câu cần kiểm của một dòng: biểu tượng cảnh báo và chữ; đơn vị không hợp chất thì màu lỗi.
class _LineNote extends StatelessWidget {
  const _LineNote(this.message, {this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? Theme.of(context).colorScheme.error : context.wwColors.warning;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(error ? AppIcons.error : AppIcons.warning, size: 16, color: color)),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}
