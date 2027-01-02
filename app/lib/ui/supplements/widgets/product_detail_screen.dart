/// Màn Sản phẩm (K2): tên, kho, thành phần mỗi khẩu phần, cách dùng trên nhãn, lịch uống, quản lý; nút "Ghi lần
/// uống" ghim đáy. Cuối nhóm Quản lý luôn có "Xóa hẳn sản phẩm" (đặc tả product-delete). Sản phẩm đã lưu trữ (đặc tả
/// archived-products): nhãn "Đã lưu trữ", số lần đã uống thay nhóm Lịch, không có "Lưu trữ sản phẩm"; nút ghim đáy là
/// "Dùng lại".
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/dose_result.dart';
import '../../common/form_dialog.dart';
import '../../common/schedule_pause_sheets.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../../schedule/widgets/edit_schedule_screen.dart';
import '../view_models/product_detail_view_model.dart';
import 'confirm_ingredients_screen.dart';
import '../../common/forecast_text.dart';
import 'product_info_screen.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';

class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.viewModel});

  final ProductDetailViewModel viewModel;

  Future<void> _editInfo(BuildContext context) async {
    final vm = viewModel.createEditInfo();
    try {
      await context.pushScreenOnce<bool>((_) => ProductInfoScreen(viewModel: vm));
    } finally {
      vm.dispose();
    }
  }

  /// "Sửa thành 1": ghi số theo thư viện nhãn, thẻ nhắc đóng, báo kèm Hoàn tác. Đang lưu thì chạm thêm bỏ qua.
  Future<void> _fixServing(BuildContext context) async {
    final cmd = viewModel.fixServing;
    if (cmd.running || viewModel.keepServing.running) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await cmd.execute();
    final result = cmd.result;
    cmd.clearResult();
    if (result case Ok(value: final undo)) {
      if (!messenger.mounted) return;
      AppFeedback.show(
        messenger,
        l10n.productServingFixed,
        action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, undo)),
      );
    } else if (context.mounted) {
      unawaited(showSaveFailedDialog(context));
    }
  }

  /// "Giữ 4": không nhắc lại cho sản phẩm này.
  Future<void> _keepServing(BuildContext context) async {
    final cmd = viewModel.keepServing;
    if (cmd.running || viewModel.fixServing.running) return;
    await cmd.execute();
    final failed = !cmd.completed;
    cmd.clearResult();
    if (failed && context.mounted) unawaited(showSaveFailedDialog(context));
  }

  /// Thẻ nhắc số viên đang lưu khác nhãn (thiết kế so-vien-thuc-uong).
  Widget _servingNotice(BuildContext context, AppLocalizations l10n, ProductDetail d, ServingMismatch m) {
    final unit = l10n.countUnit(d.product.countUnit);
    final amount =
        doseResultText(l10n, NutrientUnits.of(context), viewModel.pack, d.ingredients, 1, maxNames: 1, rest: false) ??
        '';
    final (label, saved) = (fmt(m.labelUnits), fmt(m.savedUnits));
    return NoticeCard(
      key: const ValueKey('serving-mismatch'),
      tone: NoticeTone.warning,
      title: isPillUnit(d.product.countUnit) ? l10n.productServingDiffPillTitle : l10n.productServingDiffTitle(unit),
      message: m.countsLess
          ? l10n.productServingDiffLess(amount, label, saved, unit)
          : l10n.productServingDiffMore(amount, label, saved, unit),
      actions: [
        OutlinedButton(onPressed: () => _fixServing(context), child: Text(l10n.productServingFix(label))),
        OutlinedButton(onPressed: () => _keepServing(context), child: Text(l10n.productServingKeep(saved))),
      ],
    );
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
      AppFeedback.showSnack(context, l10n.productArchivedSnack);
      Navigator.of(context).pop();
    } else {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    }
  }

  /// Xóa hẳn sản phẩm (đặc tả product-delete): hỏi một lần, nói đủ những gì mất và còn lại, xóa xong đóng màn, báo bằng
  /// thông báo nhỏ.
  Future<void> _delete(BuildContext context) async {
    final cmd = viewModel.delete;
    final read = viewModel.readDeleteSummary;
    if (cmd.running || read.running) return;
    final l10n = AppLocalizations.of(context);
    final name = viewModel.detail?.product.name ?? '';
    await read.execute();
    if (!context.mounted) return;
    final result = read.result;
    read.clearResult();
    if (result is! Ok<ProductDeleteSummary>) {
      AppFeedback.showSnack(context, l10n.readFailedSnack);
      return;
    }
    final summary = result.value;
    final ok = await showConfirmDialog(
      context,
      title: l10n.productDeleteTitle,
      message: [
        l10n.productDeleteBody(name),
        if (summary.memberSchedules > 0)
          l10n.productDeleteSchedulesShared(summary.schedules)
        else if (summary.schedules > 0)
          l10n.productDeleteSchedules(summary.schedules),
        if (summary.doses > 0) l10n.productDeleteKeepsDoses(summary.doses, name),
        if (!viewModel.archived) l10n.productDeleteArchiveHint,
      ].join('\n\n'),
      confirmLabel: l10n.productDeleteAction,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await cmd.execute();
    if (!context.mounted) return;
    if (cmd.completed) {
      AppFeedback.showSnack(context, l10n.productDeleted(name));
      Navigator.of(context).pop();
    } else {
      cmd.clearResult();
      unawaited(showSaveFailedDialog(context));
    }
  }

  /// "Dùng lại": đưa về danh sách; màn đổi ngay thành chi tiết thường. Đang lưu thì chạm thêm bỏ qua.
  Future<void> _unarchive(BuildContext context) async {
    final cmd = viewModel.unarchive;
    if (cmd.running) return;
    final l10n = AppLocalizations.of(context);
    final name = viewModel.detail?.product.name ?? '';
    await cmd.execute();
    if (!context.mounted) return;
    AppFeedback.showSnack(context, cmd.completed ? l10n.productUnarchived(name) : l10n.saveFailedSnack);
    cmd.clearResult();
  }

  /// Số lần đã uống của sản phẩm đã lưu trữ, từ ngày nào đến ngày nào.
  Widget _historyRow(BuildContext context, AppLocalizations l10n, ArchivedProduct info) {
    final now = clock.now();
    final (first, last) = (info.firstDay, info.lastDay);
    return ListRow(
      leading: IconBadge(AppDuotone.checkCircle, tone: context.dsColors.series2),
      title: info.doseCount == 0 ? l10n.archivedNeverTaken : l10n.productDoseCount(info.doseCount),
      subtitle: first == null || last == null
          ? null
          : first == last
          ? l10n.productDoseOneDay(fmtDayMonth(first, now))
          : l10n.productDoseRange(fmtDayMonth(first, now), fmtDayMonth(last, now)),
    );
  }

  Future<void> _editIngredients(BuildContext context) async {
    final failed = AppLocalizations.of(context).saveFailedSnack;
    final vm = viewModel.createEditIngredients();
    try {
      await context.pushScreenOnce<void>(
        (_) => ConfirmIngredientsScreen(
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
      );
    } finally {
      vm.dispose();
    }
  }

  Future<void> _openSchedule(BuildContext context, [Schedule? existing]) async {
    final nav = Navigator.of(context);
    // Sửa lịch đã có thì không cần xác nhận Giờ trong ngày (chỉ để điền giờ mặc định của lịch mới).
    if (existing == null && !viewModel.dayTimesConfirmed) {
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
    // Dạng trên nhãn (chữ in trên nhãn) thế chỗ tên dạng của app ở đầu dòng phụ.
    if (ing.labelForm != null) {
      parts.add(ing.labelForm!);
    } else if (ing.form != NutrientForm.unknown) {
      final name = pack.compoundMeta[ing.nutrientId!]?[ing.form]?.nameVi ?? l10n.vitaminFormName(ing.form);
      // "Axit folic (dạng tổng hợp)": tên chất đã là tên dạng.
      if (name != null && ing.nutrientId != 'folicAcid') parts.add(name);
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
      if (state == ScheduleRowState.notStarted) startsFromText(l10n, s.validFrom),
      if (s.validTo != null &&
          (state == ScheduleRowState.current ||
              state == ScheduleRowState.fromTomorrow ||
              state == ScheduleRowState.notStarted))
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
        switch (state) {
          ScheduleRowState.paused => AppDuotone.paused,
          ScheduleRowState.onlyToday => AppDuotone.reminder,
          _ => AppDuotone.time,
        },
        // Lịch đang tạm dừng: ô trung tính.
        tone: paused ? null : context.dsColors.series2,
      ),
      title: title,
      subtitleWidget: notes.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final n in notes) Text(n)]),
      // Lịch đã kết thúc (chỉ còn hôm nay) không sửa được nữa.
      trailing: editable || paused ? const Chevron() : null,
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

  /// Nhóm Lịch (sản phẩm đang dùng): các lịch, lần chưa đánh dấu, đặt hay thêm lịch, tạm dừng; rồi lưu ý theo lịch.
  List<Widget> _scheduleSection(
    BuildContext context,
    AppLocalizations l10n,
    ProductDetailViewModel vm,
    List<TimetableRow> schedules,
    String unit,
    Widget chevron,
    DsTone supplement,
  ) {
    final p = vm.detail!.product;
    return [
      SectionHeader.aboveCard(l10n.productSchedules),
      Gutter(
        child: GroupCard(
          children: [
            for (final row in schedules) _scheduleTile(context, l10n, vm, row, unit),
            if (vm.unmarkedCount > 0)
              ListRow(
                leading: IconBadge(AppDuotone.unmarked, tone: supplement),
                title: l10n.unmarkedCount(vm.unmarkedCount),
                subtitle: l10n.unmarkedWindow,
                trailing: chevron,
                onTap: () => context.pushOnce<void>(AppRoutes.unmarkedDosesFor(p.id)),
              ),
            ListRow(
              leading: IconBadge(AppDuotone.add, tone: supplement),
              title: schedules.isEmpty ? l10n.productSetSchedule : l10n.productAddSchedule,
              subtitle: schedules.isEmpty ? l10n.productNoSchedule : null,
              trailing: chevron,
              onTap: () => _openSchedule(context),
            ),
            if (vm.canPause)
              ListRow(
                leading: IconBadge(AppDuotone.pause, tone: supplement),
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
    ];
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
        appBar: DsAppBar(title: Text(l10n.productDetailTitle)),
        body: vm.loadFailed || vm.missing
            ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
            : const DelayedProgress(),
      );
    }
    final p = detail.product;
    final unit = l10n.countUnit(p.countUnit);
    final noBoxes = detail.boxes.isEmpty;
    final stock = stockStatusText(l10n, summary);
    final expiry = summary.nearestExpiryMonth;
    final label = vm.label;
    final schedules = vm.schedules;
    final archived = vm.archived;
    final history = vm.archivedInfo;
    final t = Theme.of(context).textTheme;

    // Lượng của từng chất là lượng trong số đơn vị mà nhãn tính cho.
    String ingredientsTitle(int count) => l10n.productIngredientsTitle(fmt(p.unitsPerServing), unit, count);

    const chevron = Chevron();
    final supplement = context.dsColors.series2;
    // Kho sắp hết hay đã hết: ô màu chú ý.
    // Chưa thêm hộp nào thì chưa phải là hết.
    final stockTone = !noBoxes && (summary.isLowStock || summary.validRemaining <= 0)
        ? context.dsColors.warning
        : supplement;

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.productDetailTitle)),
      // Đáy chừa dải mờ 24 dp phía trên nút ghim.
      body: BottomFade(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
          children: [
            ObjectHeader(
              p.name,
              tags: [if (archived) StatusTag(l10n.productArchivedTag)],
              subtitle: l10n.productUsualUnitsLine(fmt(p.doseUnitsPrefill), unit),
            ),
            if (vm.servingMismatch case final m?)
              Gutter(top: AppSpacing.md, child: _servingNotice(context, l10n, detail, m)),
            if (!archived)
              ..._scheduleSection(context, l10n, vm, schedules, unit, chevron, supplement)
            else if (history != null)
              Gutter(
                top: AppSpacing.lg,
                child: GroupCard(children: [_historyRow(context, l10n, history)]),
              ),
            if (vm.users case final users when users.isNotEmpty) ...[
              SectionHeader.aboveCard(l10n.householdWhoUses),
              Gutter(
                child: GroupCard(
                  children: [
                    for (final u in users)
                      ListRow(
                        // Chủ máy: ô biểu tượng như dòng Hồ sơ ở tab Tôi; người nhà: màu của nhóm bổ sung.
                        leading: IconBadge(
                          AppDuotone.profile,
                          tone: u.member == null ? context.dsColors.brand : supplement,
                        ),
                        title: u.member?.name ?? l10n.householdYou,
                        trailing: Text(
                          u.weekly
                              ? l10n.householdPerWeek('', fmt(u.units), unit).trim()
                              : l10n.householdPerDay('', fmt(u.units), unit).trim(),
                        ),
                        onTap: u.member == null
                            ? null
                            : () => context.pushOnce<void>(AppRoutes.householdFor(member: u.member!.id)),
                      ),
                  ],
                ),
              ),
              SectionNote(l10n.householdWhoUsesNote),
            ],
            SectionHeader.aboveCard(l10n.supplementsStock),
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.stock, tone: stockTone),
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
                  // Lịch sử hộp, chỉ khi có hộp đã dùng hết (đặc tả stock-overview-expiry).
                  if (detail.boxes.where((b) => b.remaining <= 0).length case final n when n > 0)
                    ListRow(
                      key: const ValueKey('finished-boxes-row'),
                      leading: const IconBadge(AppDuotone.archive),
                      title: l10n.finishedBoxesRow(n),
                      trailing: chevron,
                      onTap: () => context.pushOnce<void>(AppRoutes.finishedBoxes(p.id)),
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
                    ListRow(leading: const IconBadge(AppDuotone.list), title: ingredientsTitle(0))
                  else
                    ExpandRow(
                      leading: const IconBadge(AppDuotone.list),
                      title: ingredientsTitle(detail.ingredients.length),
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
                              ListSubRow(
                                title: _ingredientName(l10n, ing, vm.pack),
                                // Có dạng trên nhãn thì dòng phụ chỉ ghi dạng.
                                subtitle: ing.labelForm,
                                value: _ingredientAmount(ing),
                              ),
                        ],
                      ],
                    ),
                  // Sản phẩm có dòng EPA hoặc DHA: một dòng phần trăm EPA + DHA trên lượng dầu, nằm ngoài danh sách thành
                  // phần đang thu gọn để thấy ngay (đặc tả omega3-purity).
                  if (vm.fishOilPurity case final purity?) _FishOilPurityRow(purity),
                  if (label != null && label.suggestedUse.isNotEmpty)
                    _LabelSection(icon: AppDuotone.document, title: l10n.productSuggestedUse, text: label.suggestedUse),
                  if (label != null && label.otherIngredients.isNotEmpty)
                    _LabelSection(
                      icon: AppDuotone.otherIngredients,
                      title: l10n.productOtherIngredients,
                      text: label.otherIngredients,
                    ),
                ],
              ),
            ),
            // Chất cũng có trong sản phẩm khác đang có lịch (đặc tả overlap-and-food-preview): chỉ liệt kê, không đánh dấu.
            if (vm.overlaps case final overlaps when overlaps.isNotEmpty) ...[
              SectionHeader.aboveCard(l10n.productOverlapTitle),
              SectionNote(l10n.productOverlapNote),
              Gutter(
                top: AppSpacing.sm,
                child: GroupCard(
                  dividerInset: GroupCard.textRowTextInset,
                  children: [for (final o in overlaps) _OverlapRow(overlap: o, pack: vm.pack)],
                ),
              ),
            ],
            SectionHeader.aboveCard(l10n.productManage),
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: const IconBadge(AppDuotone.edit),
                    title: l10n.productEditInfo,
                    trailing: chevron,
                    onTap: () => _editInfo(context),
                  ),
                  // Chuyển từ giữa màn xuống Quản lý (mục 118, phương án A); mở đúng màn sửa thành phần hiện có.
                  ListRow(
                    leading: const IconBadge(AppDuotone.edit),
                    title: l10n.productEditIngredients,
                    trailing: chevron,
                    onTap: () => _editIngredients(context),
                  ),
                  // Mở hộp thoại, không mở màn mới: không mũi tên (rà soát UX 04/12/2026, mục 28).
                  if (!archived)
                    ListRow(
                      leading: const IconBadge(AppDuotone.archive),
                      title: l10n.productArchive,
                      onTap: () => _archive(context),
                    ),
                  // Đang dùng hay đã lưu trữ đều xóa hẳn được, luôn ở cuối nhóm (đặc tả product-delete, 29/12/2026).
                  DestructiveTile(label: l10n.productDelete, onPressed: () => _delete(context)),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActions(
        children: [
          if (archived)
            // Đang lưu: nút giữ màu, chữ thành vòng quay, chạm thêm bỏ qua (không mờ đi rồi sáng lại).
            ListenableBuilder(
              listenable: vm.unarchive,
              builder: (context, _) => FilledButton(
                onPressed: () => _unarchive(context),
                child: vm.unarchive.running
                    ? ButtonSpinner(semanticsLabel: l10n.productUnarchive)
                    : Text(l10n.productUnarchive),
              ),
            )
          // Chưa có lịch: việc chính là đặt lịch, "Ghi lần uống" là nút phụ (đặc tả ux-thao-tac-2026-12-18, mục 3).
          else if (schedules.isEmpty) ...[
            FilledButton(onPressed: () => _openSchedule(context), child: Text(l10n.productSetSchedule)),
            TextButton(
              onPressed: () => context.pushOnce<void>(AppRoutes.logSupplementFor(p.id)),
              child: Text(l10n.productLogDose),
            ),
          ] else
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
    final row = ListRow(leading: const IconBadge(AppDuotone.oil), title: text, titleMaxLines: 1);
    return semantics == null ? row : Semantics(label: semantics, excludeSemantics: true, child: row);
  }
}

/// Đoạn chữ trên nhãn (cách dùng, thành phần khác) thu gọn được, mở ra thẳng lề tên mục.
class _LabelSection extends StatelessWidget {
  const _LabelSection({required this.icon, required this.title, required this.text});

  final DuotoneIconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => ExpandRow(
    leading: IconBadge(icon),
    title: title,
    children: [Padding(padding: ExpandRow.textPadding, child: Text(text))],
  );
}

/// Một chất của sản phẩm cũng có trong sản phẩm khác: tên chất, rồi mỗi sản phẩm khác một dòng con kèm lượng mỗi khẩu
/// phần; chạm dòng con mở sản phẩm đó.
class _OverlapRow extends StatelessWidget {
  const _OverlapRow({required this.overlap, required this.pack});

  final ProductOverlap overlap;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final units = NutrientUnits.of(context);
    final id = overlap.nutrientId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListRow(title: pack.nutrients[id]?.nameVi ?? id),
        for (final other in overlap.others)
          ListSubRow(
            key: ValueKey('overlap-$id-${other.productId}'),
            title: l10n.productOverlapOther(other.name, units.text(id, other.perServing), units.unitOf(pack, id)),
            indent: GroupCard.textRowTextInset,
            onTap: () => context.pushOnce<void>(AppRoutes.product(other.productId)),
          ),
        const SizedBox(height: AppSpacing.xs),
      ],
    );
  }
}
