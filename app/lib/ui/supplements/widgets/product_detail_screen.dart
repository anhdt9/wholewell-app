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
    if (ing.nutrientId == null) return l10n.ingredientNoReference;
    final parts = <String>[];
    if (ing.form != NutrientForm.unknown) {
      final meta = pack.compoundMeta[ing.nutrientId!]?[ing.form];
      parts.add(meta?.nameVi ?? ing.form);
    } else if (ing.isCompound) {
      parts.add(l10n.ingredientUnknownForm);
    }
    if (ing.labelAmount != null && ing.labelUnit != null) {
      parts.add(l10n.ingredientLabelAmount(fmt(ing.labelAmount!), unitLabel(ing.labelUnit!)));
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
    return ListTile(
      leading: Icon(switch (state) {
        ScheduleRowState.paused => Symbols.pause_circle,
        ScheduleRowState.onlyToday => Symbols.notifications,
        _ => Symbols.schedule,
      }),
      title: Text(title),
      subtitle: notes.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final n in notes) Text(n)]),
      // Lịch đã kết thúc (chỉ còn hôm nay) không sửa được nữa.
      trailing: editable || state == ScheduleRowState.paused ? const Icon(Symbols.chevron_right) : null,
      onTap: state == ScheduleRowState.paused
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
        body: const DelayedProgress(),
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.productDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
        children: [
          Gutter(child: Text(p.name, style: t.headlineSmall)),
          Gutter(
            top: AppSpacing.xs,
            child: Text(l10n.scheduleServingHelper(fmt(p.unitsPerServing), unit), style: muted),
          ),
          SectionHeader(l10n.productSchedules),
          for (final row in schedules) _scheduleTile(context, l10n, vm, row, unit),
          if (vm.unmarkedCount > 0)
            ListTile(
              leading: const Icon(Symbols.pending),
              title: Text(l10n.unmarkedCount(vm.unmarkedCount)),
              subtitle: Text(l10n.unmarkedWindow),
              trailing: const Icon(Symbols.chevron_right),
              onTap: () => context.pushOnce<void>(AppRoutes.unmarkedDosesFor(p.id)),
            ),
          ListTile(
            leading: const Icon(Symbols.add),
            title: Text(schedules.isEmpty ? l10n.productSetSchedule : l10n.productAddSchedule),
            subtitle: schedules.isEmpty ? Text(l10n.productNoSchedule) : null,
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => _openSchedule(context),
          ),
          if (vm.canPause)
            ListTile(
              leading: const Icon(Symbols.pause),
              title: Text(l10n.productPause),
              trailing: const Icon(Symbols.chevron_right),
              onTap: () => _openPause(context),
            ),
          for (final n in vm.notices)
            Gutter(
              top: AppSpacing.sm,
              child: ScheduleRuleNote(
                message: n.messageVi,
                detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(n), n.timesOfDay),
              ),
            ),
          SectionHeader(l10n.supplementsStock),
          ListTile(
            leading: const Icon(Symbols.package_2),
            title: Text(expiry == null ? stock : l10n.stockWithExpiry(stock, fmtExpiryMonth(expiry))),
            subtitle: Column(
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
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => context.pushOnce<void>(AppRoutes.productBoxes(p.id)),
          ),
          // Cùng kiểu hai mục nhãn bên dưới: thu gọn sẵn, chạm để mở (chủ dự án chọn 06/12/2026).
          if (detail.ingredients.isEmpty)
            ListTile(title: Text(l10n.productIngredientsTitle(0)))
          else
            ExpansionTile(
              title: Text(l10n.productIngredientsTitle(detail.ingredients.length)),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [
                for (final ing in detail.ingredients)
                  _IngredientTile(
                    name: _ingredientName(l10n, ing, vm.pack),
                    details: _ingredientSub(l10n, ing, vm.pack),
                    amount: _ingredientAmount(ing),
                  ),
              ],
            ),
          // Sản phẩm có dòng EPA hoặc DHA: phần trăm EPA + DHA trên lượng dầu, nằm ngoài danh sách thành phần đang thu gọn
          // để thấy ngay (đặc tả omega3-purity).
          if (vm.fishOilPurity case final purity?) _FishOilPurityCard(purity),
          if (label != null && label.suggestedUse.isNotEmpty)
            _LabelSection(title: l10n.productSuggestedUse, text: label.suggestedUse),
          if (label != null && label.otherIngredients.isNotEmpty)
            _LabelSection(title: l10n.productOtherIngredients, text: label.otherIngredients),
          SectionHeader(l10n.productManage),
          ListTile(
            leading: const Icon(Symbols.edit),
            title: Text(l10n.productEditInfo),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => _editInfo(context),
          ),
          // Chuyển từ giữa màn xuống Quản lý (mục 118, phương án A); mở đúng màn sửa thành phần hiện có.
          ListTile(
            leading: const Icon(Symbols.edit),
            title: Text(l10n.productEditIngredients),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => _editIngredients(context),
          ),
          // Mở hộp thoại, không mở màn mới: không mũi tên (rà soát UX 04/12/2026, mục 28).
          ListTile(
            leading: const Icon(Symbols.archive),
            title: Text(l10n.productArchive),
            onTap: () => _archive(context),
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

/// Một thành phần: tên chất, dạng và lượng ghi trên nhãn; lượng mỗi khẩu phần ở đuôi (chữ lớn thì xuống dòng dưới).
class _IngredientTile extends StatelessWidget {
  const _IngredientTile({required this.name, required this.details, required this.amount});

  final String name;
  final String details;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final amountText = Text(amount, style: tabularNumberStyle(Theme.of(context).textTheme.titleSmall));
    final below = [if (details.isNotEmpty) Text(details), if (large && amount.isNotEmpty) amountText];
    return ListTile(
      title: Text(name),
      subtitle: below.isEmpty ? null : Column(crossAxisAlignment: CrossAxisAlignment.start, children: below),
      trailing: large || amount.isEmpty ? null : amountText,
    );
  }
}

/// Thẻ EPA + DHA trên lượng dầu của sản phẩm dầu cá (đặc tả omega3-purity, chủ dự án chọn phương án A 07/12/2026):
/// chỉ phần trăm và cách tính, **không** nhãn đánh giá, không màu tốt xấu, không mốc.
class _FishOilPurityCard extends StatelessWidget {
  const _FishOilPurityCard(this.purity);

  final Omega3PurityResult purity;

  /// mg viết gọn: từ 10 mg làm tròn số nguyên, nhóm nghìn bằng dấu chấm ("1.200"); dưới 10 mg giữ phần thập phân.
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

  Future<void> _showHow(BuildContext context) => showDsBottomSheet<void>(
    context: context,
    header: (ctx) => Gutter(
      bottom: AppSpacing.sm,
      child: Text(AppLocalizations.of(ctx).omega3PurityHow, style: Theme.of(ctx).textTheme.titleLarge),
    ),
    builder: (ctx) => Text(AppLocalizations.of(ctx).omega3PurityHowBody),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final p = purity;
    final only = p.hasEpa != p.hasDha ? l10n.omega3PurityOnly(p.hasEpa ? 'EPA' : 'DHA') : null;
    return Gutter(
      top: AppSpacing.sm,
      bottom: AppSpacing.sm,
      child: Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.omega3PurityTitle, style: t.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              ...switch (p) {
                Omega3Purity(:final percent, :final epaDhaMg, :final oilMg) => [
                  Text(l10n.omega3PurityPercent(percent), style: tabularNumberStyle(t.headlineSmall)),
                  Text(l10n.omega3PurityDetail(_mg(epaDhaMg), _mg(oilMg)), style: tabularNumberStyle(muted)),
                ],
                Omega3PurityUnavailable(:final issue) => [
                  Text(
                    issue == Omega3PurityIssue.mismatch ? l10n.omega3PurityMismatch : l10n.omega3PurityNoData,
                    style: t.bodyLarge,
                  ),
                  if (issue != Omega3PurityIssue.mismatch)
                    Text(
                      issue == Omega3PurityIssue.noOil ? l10n.omega3PurityNoOil : l10n.omega3PurityUnknownUnit,
                      style: muted,
                    ),
                ],
              },
              if (only != null) Text(only, style: muted),
              TextButton.icon(
                onPressed: () => _showHow(context),
                icon: const Icon(Symbols.info),
                label: Text(l10n.omega3PurityHow),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Đoạn chữ trên nhãn (cách dùng, thành phần khác) thu gọn được.
class _LabelSection extends StatelessWidget {
  const _LabelSection({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(title),
    // Không kẻ đường trên, dưới khi mở: M3 hạn chế đường kẻ trong danh sách.
    shape: const Border(),
    collapsedShape: const Border(),
    childrenPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    expandedAlignment: Alignment.centerLeft,
    children: [Text(text)],
  );
}
