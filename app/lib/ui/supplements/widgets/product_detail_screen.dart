/// Màn Sản phẩm (K2): tên, kho, thành phần mỗi khẩu phần, cách dùng trên nhãn, lịch uống, quản lý; nút "Ghi lần
/// uống" ghim đáy.
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/schedule_pause_sheets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../../schedule/widgets/edit_schedule_screen.dart';
import '../view_models/product_detail_view_model.dart';
import 'confirm_ingredients_screen.dart';
import 'forecast_text.dart';
import 'product_info_screen.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';

class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.viewModel});

  final ProductDetailViewModel viewModel;

  Future<void> _editInfo(BuildContext context) async {
    final vm = viewModel.createEditInfo();
    try {
      await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => ProductInfoScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
  }

  Future<void> _archive(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.productArchiveTitle,
      message: l10n.productArchiveBody,
      confirmLabel: l10n.productArchiveAction,
    );
    if (!ok || !context.mounted) return;
    await viewModel.archive.execute();
    if (!context.mounted) return;
    if (viewModel.archive.completed) {
      Navigator.of(context).pop();
    } else {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    }
  }

  Future<void> _editIngredients(BuildContext context) async {
    final failed = AppLocalizations.of(context).saveFailedSnack;
    final vm = viewModel.createEditIngredients();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmIngredientsScreen(
            viewModel: vm,
            onConfirmed: (ctx, drafts) async {
              await viewModel.saveIngredients.execute(drafts);
              if (!ctx.mounted) return;
              if (viewModel.saveIngredients.completed) {
                Navigator.pop(ctx);
              } else {
                AppFeedback.showSnack(ctx, failed);
              }
            },
          ),
        ),
      );
    } finally {
      vm.dispose();
    }
  }

  Future<void> _openSchedule(BuildContext context, [Schedule? existing]) async {
    final nav = Navigator.of(context);
    if (!viewModel.dayTimesConfirmed) {
      final confirmed = await context.pushOnce<bool>(AppRoutes.dayTimesConfirm);
      if (confirmed != true || !context.mounted) return;
    }
    final vm = viewModel.createEditSchedule(existing);
    try {
      await nav.push(MaterialPageRoute<void>(builder: (_) => EditScheduleScreen(viewModel: vm)));
    } finally {
      vm.dispose();
    }
  }

  /// Bảng tạm dừng (tích sẵn sản phẩm này), hoặc bảng của lịch đang tạm dừng [group].
  Future<void> _openPause(BuildContext context, [PausedGroup? group]) async {
    final pause = viewModel.createPause();
    try {
      if (group == null) {
        await showPauseSheet(context, pause, preselected: {viewModel.productId});
      } else {
        await showPausedSheet(context, pause, group);
      }
    } finally {
      pause.dispose();
    }
  }

  String _ingredientName(AppLocalizations l10n, ProductIngredient ing, ReferencePack pack) => ing.nutrientId == null
      ? (ing.freeName ?? l10n.ingredientOther)
      : l10n.ingredientNutrientName(pack, ing.nutrientId!);

  String _ingredientSub(AppLocalizations l10n, ProductIngredient ing, ReferencePack pack) {
    // Chất không có mức tham chiếu: không dòng phụ; cả nhóm có một tiêu đề chung ở cuối danh sách (chủ dự án 07/12/2026).
    if (ing.nutrientId == null) return '';
    final parts = <String>[];
    if (ing.form != NutrientForm.unknown) {
      final meta = pack.compoundMeta[ing.nutrientId!]?[ing.form];
      parts.add(meta?.nameVi ?? ing.form);
    } else if (ing.isCompound) {
      parts.add(l10n.ingredientUnknownForm);
    }
    // Số trên nhãn chỉ ghi khi khác số app dùng để so với chuẩn (đổi đơn vị, đổi dạng); trùng thì thừa và gây khó hiểu
    // (chủ dự án 07/12/2026).
    if (ing.labelAmount != null && ing.labelUnit != null) {
      final labelText = '${fmt(ing.labelAmount!)} ${unitLabel(ing.labelUnit!)}';
      if (labelText != _ingredientAmount(ing)) {
        parts.add(l10n.ingredientLabelAmount(fmt(ing.labelAmount!), unitLabel(ing.labelUnit!)));
        // Vitamin E nhãn không ghi tự nhiên hay tổng hợp: so mức khuyến nghị tính như dạng tổng hợp (thận trọng), nên
        // số khác số trên nhãn dù cùng đơn vị.
        if (ing.nutrientId == 'vitE' && ing.form == NutrientForm.unknown) parts.add(l10n.ingredientVitEUnknownForm);
      }
    }
    return parts.join(' · ');
  }

  String _ingredientAmount(ProductIngredient ing) {
    if (ing.amountPerServing != null && ing.unit != null) {
      return '${fmt(ing.amountPerServing!)} ${unitLabel(ing.unit!)}';
    }
    if (ing.labelAmount != null && ing.labelUnit != null) {
      return '${fmt(ing.labelAmount!)} ${unitLabel(ing.labelUnit!)}';
    }
    return '';
  }

  /// Một dòng lịch: kiểu lặp, lượng, giờ; ghi chú ngày kết thúc, nhắc giờ, đổi từ ngày mai, tạm dừng.
  Widget _scheduleTile(
    BuildContext context,
    AppLocalizations l10n,
    ProductDetailViewModel vm,
    TimetableRow row,
    String unit,
  ) {
    final s = row.schedule;
    final state = row.state;
    final amount = fmt(doseUnits(s.servings, vm.detail!.product.unitsPerServing));
    final time = formatMinutesHhMm(s.timeOfDay);
    final days = weekdaysSummary(l10n, s.weekdays);
    final title = state == ScheduleRowState.onlyToday
        ? l10n.productScheduleOnlyToday(amount, unit, time)
        : s.anytime
        ? l10n.productScheduleAnytimeLine(days, amount, unit)
        : s.daily
        ? l10n.productScheduleLine(amount, unit, time)
        : l10n.productScheduleKindLine(days, amount, unit, time);
    final notes = [
      if (s.validTo != null && state == ScheduleRowState.current)
        l10n.scheduleUntil(fmtDayMonth(_lastDay(s.validTo!), clock.now())),
      if (s.anytime && s.remind) l10n.timetableRemindAt(time),
      switch (state) {
        ScheduleRowState.untilToday => l10n.productScheduleUntilToday,
        ScheduleRowState.fromTomorrow => l10n.productScheduleFromTomorrow,
        ScheduleRowState.paused => pausedUntilText(l10n, s.validFrom),
        _ => null,
      },
    ].nonNulls.toList();
    final editable = canEditSchedule(row, dayKey(clock.now()));
    final paused = state == ScheduleRowState.paused;
    return ListRow(
      leading: IconBadge(
        Icon(switch (state) {
          ScheduleRowState.paused => Symbols.pause_circle,
          ScheduleRowState.onlyToday => Symbols.notifications,
          _ => Symbols.schedule,
        }),
        // Lịch đang tạm dừng: ô trung tính.
        tone: paused ? null : context.dsColors.series2,
      ),
      title: title,
      subtitleWidget: notes.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final n in notes) Text(n)]),
      // Lịch đã kết thúc (chỉ còn hôm nay) không sửa được nữa.
      trailing: editable || paused ? const Icon(Symbols.chevron_right) : null,
      onTap: paused
          ? () => _openPause(context, vm.pausedGroupOf(s.id))
          : editable
          ? () => _openSchedule(context, s)
          : null,
    );
  }

  /// Ngày cuối cùng lịch còn hiệu lực khi [validTo] là ngày đầu tiên không còn.
  static String _lastDay(String validTo) {
    final p = validTo.split('-').map(int.parse).toList();
    return dayKey(DateTime(p[0], p[1], p[2] - 1));
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: viewModel, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final detail = vm.detail;
    final summary = vm.summary;
    if (!vm.loaded || detail == null || summary == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.productDetailTitle)),
        body: vm.loadFailed
            ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
            : const DelayedProgress(),
      );
    }
    final p = detail.product;
    final unit = l10n.countUnit(p.countUnit);
    final stock = summary.validRemaining > 0 ? l10n.stockRemaining(fmt(summary.validRemaining), unit) : l10n.stockEmpty;
    final expiry = summary.nearestExpiryMonth;
    final label = vm.label;
    final schedules = vm.schedules;
    final t = Theme.of(context).textTheme;
    final muted = t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    const chevron = Icon(Symbols.chevron_right);
    final supplement = context.dsColors.series2;
    // Kho sắp hết hay đã hết: ô màu chú ý.
    final stockTone = summary.isLowStock || summary.validRemaining <= 0 ? context.dsColors.warning : supplement;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.productDetailTitle)),
      // Đáy chừa dải mờ 24 dp phía trên nút ghim.
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
        children: [
          Gutter(child: Text(p.name, style: t.titleLarge)),
          Gutter(
            top: AppSpacing.xs,
            child: Text(l10n.scheduleServingHelper(fmt(p.unitsPerServing), unit), style: muted),
          ),
          SectionHeader.aboveCard(l10n.productSchedules),
          Gutter(
            child: GroupCard(
              children: [
                for (final row in schedules) _scheduleTile(context, l10n, vm, row, unit),
                if (vm.unmarkedCount > 0)
                  ListRow(
                    leading: IconBadge(const Icon(Symbols.pending), tone: supplement),
                    title: l10n.unmarkedCount(vm.unmarkedCount),
                    subtitle: l10n.unmarkedWindow,
                    trailing: chevron,
                    onTap: () => context.pushOnce<void>(AppRoutes.unmarkedDosesFor(p.id)),
                  ),
                ListRow(
                  leading: IconBadge(const Icon(Symbols.add), tone: supplement),
                  title: schedules.isEmpty ? l10n.productSetSchedule : l10n.productAddSchedule,
                  subtitle: schedules.isEmpty ? l10n.productNoSchedule : null,
                  trailing: chevron,
                  onTap: () => _openSchedule(context),
                ),
                if (vm.canPause)
                  ListRow(
                    leading: IconBadge(const Icon(Symbols.pause), tone: supplement),
                    title: l10n.productPause,
                    trailing: chevron,
                    onTap: () => _openPause(context),
                  ),
              ],
            ),
          ),
          for (final n in vm.notices)
            Gutter(
              top: AppSpacing.md,
              child: ScheduleRuleNote(
                message: n.messageVi,
                detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(n), n.timesOfDay),
              ),
            ),
          SectionHeader.aboveCard(l10n.supplementsStock),
          Gutter(
            child: GroupCard(
              children: [
                ListRow(
                  leading: IconBadge(const Icon(Symbols.package_2), tone: stockTone),
                  title: expiry == null ? stock : l10n.stockWithExpiry(stock, fmtExpiryMonth(expiry)),
                  subtitleWidget: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Số còn đi được bao xa theo lịch (đặc tả planner, đợt 0).
                      if (summary.forecast case final forecast?)
                        for (final line in forecastLines(l10n, forecast, p.countUnit, clock.now())) Text(line),
                      summary.expiredRemaining > 0
                          ? Text(l10n.stockExpired(fmt(summary.expiredRemaining), unit))
                          : Text(l10n.stockBoxesHint(detail.boxes.length)),
                    ],
                  ),
                  trailing: chevron,
                  onTap: () => context.pushOnce<void>(AppRoutes.productBoxes(p.id)),
                ),
              ],
            ),
          ),
          // Các mục trên nhãn: thu gọn sẵn, chạm để mở (chủ dự án chọn 06/12/2026).
          Gutter(
            top: AppSpacing.lg,
            child: GroupCard(
              children: [
                if (detail.ingredients.isEmpty)
                  ListRow(leading: const IconBadge(Icon(Symbols.list_alt)), title: l10n.productIngredientsTitle(0))
                else
                  ExpandRow(
                    leading: const IconBadge(Icon(Symbols.list_alt)),
                    title: l10n.productIngredientsTitle(detail.ingredients.length),
                    children: [
                      // Chất có mức tham chiếu trước; chất không có mức tham chiếu gom xuống cuối dưới một tiêu đề, thay
                      // vì ghi "Không có mức tham chiếu" ở từng dòng (chủ dự án 07/12/2026).
                      for (final ing in detail.ingredients)
                        if (ing.nutrientId != null)
                          ListSubRow(
                            title: _ingredientName(l10n, ing, vm.pack),
                            subtitle: _ingredientSub(l10n, ing, vm.pack),
                            value: _ingredientAmount(ing),
                          ),
                      if (detail.ingredients.any((i) => i.nutrientId == null)) ...[
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: GroupCard.iconRowTextInset,
                            end: AppSpacing.md,
                            top: AppSpacing.sm,
                          ),
                          child: Text(
                            l10n.ingredientNoReference,
                            style: t.labelMedium?.copyWith(color: context.dsColors.sectionTitle),
                          ),
                        ),
                        for (final ing in detail.ingredients)
                          if (ing.nutrientId == null)
                            ListSubRow(title: _ingredientName(l10n, ing, vm.pack), value: _ingredientAmount(ing)),
                      ],
                    ],
                  ),
                // Sản phẩm có dòng EPA hoặc DHA: một dòng phần trăm EPA + DHA trên lượng dầu, nằm ngoài danh sách thành
                // phần đang thu gọn để thấy ngay (đặc tả omega3-purity).
                if (vm.fishOilPurity case final purity?) _FishOilPurityRow(purity),
                if (label != null && label.suggestedUse.isNotEmpty)
                  _LabelSection(icon: Symbols.description, title: l10n.productSuggestedUse, text: label.suggestedUse),
                if (label != null && label.otherIngredients.isNotEmpty)
                  _LabelSection(
                    icon: Symbols.category,
                    title: l10n.productOtherIngredients,
                    text: label.otherIngredients,
                  ),
              ],
            ),
          ),
          SectionHeader.aboveCard(l10n.productManage),
          Gutter(
            child: GroupCard(
              children: [
                ListRow(
                  leading: const IconBadge(Icon(Symbols.edit)),
                  title: l10n.productEditInfo,
                  trailing: chevron,
                  onTap: () => _editInfo(context),
                ),
                // Chuyển từ giữa màn xuống Quản lý (mục 118, phương án A); mở đúng màn sửa thành phần hiện có.
                ListRow(
                  leading: const IconBadge(Icon(Symbols.edit)),
                  title: l10n.productEditIngredients,
                  trailing: chevron,
                  onTap: () => _editIngredients(context),
                ),
                // Mở hộp thoại, không mở màn mới: không mũi tên (rà soát UX 04/12/2026, mục 28).
                ListRow(
                  leading: const IconBadge(Icon(Symbols.archive)),
                  title: l10n.productArchive,
                  onTap: () => _archive(context),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          FilledButton(
            onPressed: () => context.pushOnce<void>(AppRoutes.logSupplementFor(p.id)),
            child: Text(l10n.productLogDose),
          ),
        ],
      ),
    );
  }
}

/// Một dòng EPA + DHA trên lượng dầu của sản phẩm dầu cá (đặc tả omega3-purity, chủ dự án chọn phương án A và gọn một
/// dòng 07/12/2026): "EPA + DHA: 58% (870/1.500 mg)", dài thì cắt "…". Không nhãn đánh giá, không màu tốt xấu, không mốc.
class _FishOilPurityRow extends StatelessWidget {
  const _FishOilPurityRow(this.purity);

  final Omega3PurityResult purity;

  /// mg viết gọn: từ 10 mg làm tròn số nguyên, nhóm nghìn bằng dấu chấm ("1.500"); dưới 10 mg giữ phần thập phân.
  static String _mg(double mg) {
    if (mg < 10) return fmt(mg);
    final s = mg.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write('.');
      out.write(s[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = purity;
    // Nhãn chỉ ghi một trong hai thì đầu dòng ghi đúng chất đó.
    final name = p.hasEpa && p.hasDha ? 'EPA + DHA' : (p.hasEpa ? 'EPA' : 'DHA');
    final (text, semantics) = switch (p) {
      Omega3Purity(:final percent, :final epaDhaMg, :final oilMg) => (
        l10n.omega3PurityLine(name, percent, _mg(epaDhaMg), _mg(oilMg)),
        l10n.omega3PurityLineSemantics(name, percent, _mg(epaDhaMg), _mg(oilMg)),
      ),
      Omega3PurityUnavailable(issue: Omega3PurityIssue.mismatch) => (l10n.omega3PurityLineMismatch(name), null),
      Omega3PurityUnavailable() => (l10n.omega3PurityLineNoData(name), null),
    };
    final row = ListRow(leading: const IconBadge(Icon(Symbols.opacity)), title: text, titleMaxLines: 1);
    return semantics == null ? row : Semantics(label: semantics, excludeSemantics: true, child: row);
  }
}

/// Đoạn chữ trên nhãn (cách dùng, thành phần khác) thu gọn được, mở ra thẳng lề tên mục.
class _LabelSection extends StatelessWidget {
  const _LabelSection({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => ExpandRow(
    leading: IconBadge(Icon(icon)),
    title: title,
    children: [Padding(padding: ExpandRow.textPadding, child: Text(text))],
  );
}
