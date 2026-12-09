/// Màn Ghi món: chọn bữa, món vừa ghi, món gần đây, món đã lưu, tìm trong thư viện (màn tìm toàn màn hình) và chuyển
/// sang Nhập theo nhãn (route `/add-food`). Ghi xong một món thì ở lại để ghi tiếp; phản hồi hiện trên màn này, món vào
/// mục "Vừa ghi" (đặc tả food-multi-log). Dòng "Ghi lại bữa …" ghi cả bữa cùng loại gần nhất trong 7 ngày trước bằng
/// một chạm (đặc tả food-repeat-meal).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart' show IntakeSource;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/swipe_to_delete.dart';
import '../../labels.dart';
import '../view_models/add_food_view_model.dart';
import '../view_models/food_portion_view_model.dart';
import 'edit_food_screen.dart';
import 'food_portion_screen.dart';
import 'label_food_screen.dart';
import '../../core/system_bar_padding.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key, required this.viewModel});

  final AddFoodViewModel viewModel;

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _search = SearchController();

  /// Danh sách chính: ghi xong từ màn khác (màn tìm, khẩu phần, nhãn) thì cuộn về đầu để thấy mục "Vừa ghi".
  final _list = ScrollController();

  /// Món gần đây đang ghi: mọi dòng tắt, dòng này có vòng xoay (rà soát 03/12, T4).
  int? _loggingRecentId;

  /// Đang ghi lại cả bữa: dòng "Ghi lại bữa …" có vòng xoay, các dòng ghi ngay khác tắt.
  bool _repeatingMeal = false;

  /// Đang ghi một món gần đây hoặc cả bữa: chạm thêm không ghi đôi.
  bool get _busy => _loggingRecentId != null || _repeatingMeal;

  AddFoodViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.archiveCustom.addListener(_onWriteResult);
  }

  @override
  void dispose() {
    _vm.archiveCustom.removeListener(_onWriteResult);
    _search.dispose();
    _list.dispose();
    super.dispose();
  }

  /// Bỏ lưu lỗi: báo như mọi lần ghi khác.
  void _onWriteResult() {
    if (!_vm.archiveCustom.error || !mounted) return;
    _vm.archiveCustom.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  /// Đóng màn tìm nếu đang mở (để thấy báo lỗi, phản hồi và mục "Vừa ghi" trên màn này). Đóng thì xóa chữ đã gõ.
  void _closeSearch() {
    if (_search.isOpen) _search.closeView(null);
  }

  void _onSearchClosed() {
    _search.clear();
    unawaited(_vm.clearSearch());
  }

  /// Ghi xong từ màn tìm, màn khẩu phần hay Nhập theo nhãn: đóng màn tìm, cuộn về đầu để thấy món trong "Vừa ghi".
  Future<void> _afterLogElsewhere(FoodLogFeedback fb) async {
    _closeSearch();
    await _vm.addLogged(fb);
    if (!mounted) return;
    if (_list.hasClients) _list.jumpTo(0);
    await _presentFeedback(fb);
  }

  /// Phản hồi của một lần ghi, trên màn này (đặc tả food-multi-log): thông báo nhỏ có Hoàn tác, hoặc bảng cảnh báo khi
  /// có chất mới vượt giới hạn. Thông báo nhỏ còn hiện sau khi rời màn, nên hoàn tác và sửa đi qua đối tượng chỉ giữ
  /// repository.
  Future<void> _presentFeedback(FoodLogFeedback fb) async {
    if (!mounted) return;
    final vm = _vm;
    final followUp = vm.followUpOf(fb);
    await presentFoodFeedback(
      context,
      feedback: fb,
      pack: vm.pack,
      onUndo: followUp?.undo,
      onEdit: followUp == null || !followUp.canEdit
          ? null
          : () async {
              final entry = await followUp.load();
              if (entry != null && mounted) await _editLogged(entry);
            },
    );
  }

  /// Sửa một món đã ghi (dòng "Vừa ghi" hoặc "Sửa" trên phản hồi); lưu xong thì phản hồi trên màn này.
  Future<void> _editLogged(FoodEntry entry) async {
    final editVm = _vm.createEditFood(entry);
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => EditFoodScreen(viewModel: editVm)));
    } finally {
      editVm.dispose();
    }
    if (fb != null && mounted) await presentFoodFeedback(context, feedback: fb, pack: _vm.pack);
  }

  /// Vuốt xóa một dòng "Vừa ghi": xóa ngay, "Đã xóa …" kèm Hoàn tác như Nhật ký ngày.
  Future<void> _deleteLogged(FoodEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    showDeleteResult(messenger, l10n, entry.name, await _vm.deleteLogged(entry.id));
  }

  /// Ghi lại cả bữa nguồn: một phản hồi cho cả bữa, các món vào "Vừa ghi" (đặc tả food-repeat-meal).
  Future<void> _tapRepeatMeal(PreviousMeal source) async {
    if (_busy) return;
    setState(() => _repeatingMeal = true);
    final failedText = AppLocalizations.of(context).saveFailedSnack;
    late final FoodLogFeedback fb;
    try {
      await _vm.logMealAgain.execute(source);
      fb = switch (_vm.logMealAgain.result) {
        Ok<FoodLogFeedback>(:final value) => value,
        _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
      };
      if (!fb.failed) unawaited(HapticFeedback.lightImpact());
      // Dòng chỉ ẩn khi mục "Vừa ghi" đã có các món, để danh sách không dịch chỗ khi các dòng bật lại.
      await _vm.addLogged(fb);
    } finally {
      if (mounted) setState(() => _repeatingMeal = false);
    }
    await _presentFeedback(fb);
  }

  Future<void> _tapRecent(FoodEntry e) async {
    if (_busy) return;
    final fromSearch = _search.isOpen;
    setState(() => _loggingRecentId = e.id);
    final failedText = AppLocalizations.of(context).saveFailedSnack;
    late final FoodLogFeedback fb;
    try {
      await _vm.logRecent.execute(e);
      fb = switch (_vm.logRecent.result) {
        Ok<FoodLogFeedback>(:final value) => value,
        _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
      };
      if (!fb.failed) unawaited(HapticFeedback.lightImpact());
      if (fromSearch) {
        _closeSearch();
      }
      // Các dòng chỉ bật lại khi mục "Vừa ghi" đã có món, để lần chạm sau không trúng dòng đang dịch chỗ.
      await _vm.addLogged(fb);
    } finally {
      if (mounted) setState(() => _loggingRecentId = null);
    }
    if (fromSearch && mounted && _list.hasClients) _list.jumpTo(0);
    await _presentFeedback(fb);
  }

  Future<void> _openLibraryDetail(FoodSummary s) async {
    final l10n = AppLocalizations.of(context);
    await _vm.libraryFood.execute(s.id);
    if (!mounted) return;
    final detail = switch (_vm.libraryFood.result) {
      Ok<FoodDetail?>(:final value) => value,
      _ => null,
    };
    if (detail == null) {
      _closeSearch();
      AppFeedback.showSnack(context, l10n.addFoodReadFailed);
      return;
    }
    await _openPortion(_vm.createLibraryPortion(detail));
  }

  Future<void> _openCustomPortion(CustomFood c) async {
    await _openPortion(_vm.createCustomPortion(c));
  }

  /// Màn Chọn khẩu phần dùng ViewModel riêng, hủy khi màn đóng. Mở trên màn tìm (nếu đang mở): quay lại thì còn kết
  /// quả, ghi xong thì đóng cả màn tìm và ở lại Ghi món.
  Future<void> _openPortion(FoodPortionViewModel portionVm) async {
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => FoodPortionScreen(viewModel: portionVm)));
    } finally {
      portionVm.dispose();
    }
    if (fb == null || !mounted) return;
    await _afterLogElsewhere(fb);
  }

  Future<void> _openLabelScreen() async {
    final q = _search.text.trim();
    final labelVm = _vm.createLabelFood(q.isEmpty ? null : q);
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => LabelFoodScreen(viewModel: labelVm)));
    } finally {
      labelVm.dispose();
    }
    if (fb == null || !mounted) return;
    await _afterLogElsewhere(fb);
  }

  Future<void> _confirmArchiveCustom(CustomFood c) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.addFoodArchiveTitle(c.name),
      confirmLabel: l10n.addFoodArchive,
    );
    if (!ok || !mounted) return;
    await _vm.archiveCustom.execute(c.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final title = vm.isToday ? l10n.addFoodTitle : l10n.addFoodTitleDay(vm.day.day, vm.day.month);
    final logged = vm.sessionLogged;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          // Mọi món đã lưu khi ghi: "Xong" chỉ là lối thoát rõ ràng, làm như nút quay lại (đặc tả food-multi-log).
          if (logged.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l10n.addFoodDone)),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gutter(
            top: AppSpacing.sm,
            child: MealChips(selected: vm.meal, settings: vm.dayTimes, alwaysInclude: vm.meal, onSelected: vm.setMeal),
          ),
          if (vm.libraryBroken) _libraryBrokenNotice(l10n),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: SearchViewBar(
              controller: _search,
              hint: l10n.addFoodSearchHint,
              clearTooltip: l10n.searchClearTooltip,
              onQueryChanged: vm.search,
              onClose: _onSearchClosed,
              results: _searchResults,
            ),
          ),
          Expanded(
            child: _LazyList(
              controller: _list,
              rows: [
                if (logged.isNotEmpty) ...[
                  () => SectionHeader(l10n.addFoodSessionHeader(logged.length)),
                  for (final f in logged) () => _buildLoggedTile(l10n, f),
                ],
                if (vm.previousMeal case final source?) () => _buildRepeatMealTile(l10n, source),
                if (vm.recentsLoaded && vm.recents.isEmpty && vm.customs.isEmpty)
                  () => Gutter(top: AppSpacing.sm, bottom: AppSpacing.sm, child: Text(l10n.addFoodEmptyHint)),
                ..._recentAndSavedRows(l10n, showMenu: true),
                () => _labelEntry(context, l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Thân màn tìm: chưa gõ thì món gần đây và món đã lưu; gõ rồi thì món đã lưu và kết quả thư viện.
  Widget _searchResults(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        final vm = _vm;
        final query = vm.query;
        return _LazyList(
          rows: [
            if (vm.showSpinner) () => const _SearchSpinner(),
            if (query.isEmpty) ..._recentAndSavedRows(l10n, showMenu: false),
            if (query.isNotEmpty) ...[
              for (final c in vm.customs) () => _buildCustomTile(l10n, c, showMenu: false),
              // Thư viện món hỏng: món tự tạo, Nhập theo nhãn vẫn dùng được; chỗ kết quả thư viện là dải báo lỗi (đặc tả
              // audit-ux-2026-12, mục D).
              if (vm.libraryBroken)
                () => _libraryBrokenNotice(l10n)
              else
                for (final s in vm.libraryHits) () => _buildSummaryTile(l10n, s),
              if (!vm.libraryBroken && vm.customs.isEmpty && vm.libraryHits.isEmpty && !vm.loading)
                () => Gutter(top: AppSpacing.lg, bottom: AppSpacing.lg, child: Text(l10n.addFoodNotFound(query))),
            ],
            () => _labelEntry(context, l10n),
          ],
        );
      },
    );
  }

  List<Widget Function()> _recentAndSavedRows(AppLocalizations l10n, {required bool showMenu}) {
    final vm = _vm;
    return [
      if (vm.recents.isNotEmpty) ...[
        () => SectionHeader(l10n.addFoodRecent),
        for (final r in vm.recents) () => _buildRecentTile(l10n, r),
      ],
      if (vm.customs.isNotEmpty) ...[
        () => SectionHeader(l10n.addFoodSavedFoods),
        for (final c in vm.customs) () => _buildCustomTile(l10n, c, showMenu: showMenu),
      ],
    ];
  }

  Widget _libraryBrokenNotice(AppLocalizations l10n) => NoticeCard(
    tone: NoticeTone.warning,
    message: l10n.addFoodLibraryBroken,
    margin: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
  );

  Widget _labelEntry(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Gutter(
          top: AppSpacing.sm,
          child: Text(
            l10n.addFoodNoMatch,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        ListTile(
          leading: const Icon(Symbols.edit),
          title: Text(l10n.addFoodByLabel),
          trailing: const Icon(Symbols.chevron_right),
          onTap: _openLabelScreen,
        ),
      ],
    );
  }

  /// Một món trong "Vừa ghi": cùng kiểu dòng "Đã ghi hôm nay"; chạm mở Sửa món, vuốt sang trái xóa ngay.
  Widget _buildLoggedTile(AppLocalizations l10n, FoodEntry f) => SwipeToDelete(
    dismissKey: ValueKey('logged-${f.id}-${_vm.failedDeletes}'),
    onDelete: () => unawaited(_deleteLogged(f)),
    child: EntryTile(
      hideCalories: _vm.hideCalories,
      leadingIcon: f.lines.any((l) => l.source == IntakeSource.fortified) ? Symbols.local_drink : Symbols.restaurant,
      title: f.name,
      subtitle: l10n.foodEntrySubtitle(f, withMeal: true),
      timeText: fmtTime24(f.at),
      kcal: f.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0)),
      isEstimate: f.foodRef?.startsWith('recipe:') ?? false,
      onTap: () => unawaited(_editLogged(f)),
    ),
  );

  Widget _buildRecentTile(AppLocalizations l10n, FoodEntry r) {
    final kcal = r.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0));
    final isRecipe = r.foodRef?.startsWith('recipe:') ?? false;
    final isCustom = r.foodRef?.startsWith('custom:') ?? r.labelBasisQty != null;
    return ListTile(
      // Chạm là ghi ngay, không mở màn nào: ⊕ đầu dòng (ui-dong-bo, "Nhận ra chỗ bấm được").
      leading: const Icon(Symbols.add_circle),
      title: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.addFoodRecentTitle(r.name, portionQtyText(fmt(r.portionQty), r.portionUnit), r.portionUnit)),
          if (isRecipe) const EstimateChip(),
          if (isCustom) EstimateChip(label: l10n.addFoodSelfEntered),
        ],
      ),
      trailing: _loggingRecentId == r.id
          ? const ButtonSpinner()
          : (kcal > 0 ? CalorieText(kcal, hide: _vm.hideCalories) : null),
      onTap: _busy ? null : () => _tapRecent(r),
    );
  }

  /// Dòng "Ghi lại bữa {bữa} hôm qua" (hoặc "{d/m}"): ⊕ vì chạm là ghi ngay cả bữa; dòng phụ là tên các món, tối đa hai
  /// dòng (thiết kế food-repeat-meal).
  Widget _buildRepeatMealTile(AppLocalizations l10n, PreviousMeal source) {
    final vm = _vm;
    final meal = l10n.mealOfEntryInSentence(vm.meal);
    final title = vm.isYesterday(source.day)
        ? l10n.addFoodRepeatYesterday(meal)
        : l10n.addFoodRepeatDay(meal, source.day.day, source.day.month);
    final names = source.foods.map((f) => f.name).join(', ');
    final kcal = source.foods.fold<double>(
      0,
      (sum, f) => f.lines.fold<double>(sum, (s, l) => s + (l.amounts['energyKcal'] ?? 0)),
    );
    final onTap = _busy ? null : () => unawaited(_tapRepeatMeal(source));
    return Semantics(
      label: l10n.addFoodRepeatSemantics(title, source.foods.length, names),
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: ListTile(
        leading: const Icon(Symbols.add_circle),
        title: Text(title),
        subtitle: Text(names, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: _repeatingMeal ? const ButtonSpinner() : (kcal > 0 ? CalorieText(kcal, hide: vm.hideCalories) : null),
        onTap: onTap,
      ),
    );
  }

  Widget _buildCustomTile(AppLocalizations l10n, CustomFood c, {required bool showMenu}) {
    return ListTile(
      title: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.addFoodCustomTitle(c.name, fmt(c.labelBasisQty), c.labelBasisUnit)),
          EstimateChip(label: l10n.addFoodSelfEntered),
        ],
      ),
      trailing: showMenu
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      leadingIcon: const Icon(Symbols.bookmark_remove),
                      onPressed: () => _confirmArchiveCustom(c),
                      child: Text(l10n.addFoodUnsave),
                    ),
                  ],
                  builder: (context, menu, _) => IconButton(
                    tooltip: l10n.addFoodOptions,
                    icon: const Icon(Symbols.more_vert),
                    onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  ),
                ),
                const Icon(Symbols.chevron_right),
              ],
            )
          : const Icon(Symbols.chevron_right),
      onTap: () => _openCustomPortion(c),
    );
  }

  Widget _buildSummaryTile(AppLocalizations l10n, FoodSummary s) {
    final label = s.defaultPortionLabel;
    final portionText = label != null && s.defaultPortionGrams != null
        ? (portionLabelHasGrams(label) ? label : l10n.addFoodPortion(label, fmt(s.defaultPortionGrams!)))
        : l10n.addFoodPer100g;
    final displayKcal = s.defaultPortionGrams != null
        ? s.energyKcalPer100g * (s.defaultPortionGrams! / 100.0)
        : s.energyKcalPer100g;

    return ListTile(
      title: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [Text(s.nameVi), if (s.isEstimate) const EstimateChip()],
      ),
      subtitle: Text(
        s.nameEn != null && s.nameEn != s.nameVi ? l10n.addFoodLibrarySubtitle(s.nameEn!, portionText) : portionText,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (displayKcal > 0 && !_vm.hideCalories) ...[
            CalorieText(displayKcal, hide: _vm.hideCalories),
            const SizedBox(width: AppSpacing.sm),
          ],
          const Icon(Symbols.chevron_right),
        ],
      ),
      onTap: () => _openLibraryDetail(s),
    );
  }
}

/// Danh sách chỉ dựng các dòng đang hiện (cộng vùng đệm cuộn); mỗi dòng là một hàm dựng.
class _LazyList extends StatelessWidget {
  const _LazyList({required this.rows, this.controller});

  final List<Widget Function()> rows;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: controller,
    padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
    itemCount: rows.length,
    itemBuilder: (context, i) => rows[i](),
  );
}

/// Đang tìm quá 200 ms: vòng quay dưới ô tìm.
class _SearchSpinner extends StatelessWidget {
  const _SearchSpinner();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: AppSpacing.md),
    child: Center(child: CircularProgressIndicator()),
  );
}
