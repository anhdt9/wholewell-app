/// Màn Ghi món: chọn bữa, món gần đây, món đã lưu, tìm trong thư viện (màn tìm toàn màn hình) và chuyển sang Nhập theo
/// nhãn (route `/add-food`).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/food_feedback_sheet.dart';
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

  /// Route của màn tìm, ghi lại khi dựng thân màn tìm.
  Route<Object?>? _searchRoute;

  /// Món gần đây đang ghi: mọi dòng tắt, dòng này có vòng xoay (rà soát 03/12, T4).
  int? _loggingRecentId;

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
    super.dispose();
  }

  /// Bỏ lưu lỗi: báo như mọi lần ghi khác.
  void _onWriteResult() {
    if (!_vm.archiveCustom.error || !mounted) return;
    _vm.archiveCustom.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  /// Đóng màn tìm nếu đang mở (để thấy báo lỗi trên màn này).
  void _closeSearch() {
    if (_search.isOpen) _search.closeView(null);
  }

  /// Ghi xong, sắp đóng màn Ghi món: gỡ màn tìm ngay (đóng có hoạt ảnh thì màn tìm còn dựng sau khi màn này đã hủy).
  void _dropSearch() {
    final route = _searchRoute;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
    _searchRoute = null;
  }

  void _onSearchClosed() {
    _search.clear();
    unawaited(_vm.clearSearch());
  }

  Future<void> _finishWithFeedback(FoodLogFeedback fb) async {
    if (!mounted) return;
    final vm = _vm;
    final pack = vm.pack;
    final nav = Navigator.of(context);
    nav.pop(fb);
    if (!nav.mounted) return;
    final savedId = fb.savedFoodId;
    // `nav.pop` hủy ViewModel của màn: hoàn tác và sửa đi qua đối tượng chỉ giữ repository.
    final followUp = savedId == null ? null : vm.followUpFor(savedId);
    await presentFoodFeedback(
      nav.context,
      feedback: fb,
      pack: pack,
      onUndo: followUp?.undo,
      onEdit: followUp == null
          ? null
          : () async {
              final entry = await followUp.load();
              if (entry != null && nav.mounted) {
                final editVm = followUp.createEditFood(entry);
                final FoodLogFeedback? editFb;
                try {
                  editFb = await nav.push<FoodLogFeedback>(
                    MaterialPageRoute(builder: (_) => EditFoodScreen(viewModel: editVm)),
                  );
                } finally {
                  editVm.dispose();
                }
                if (editFb != null && nav.mounted) {
                  await presentFoodFeedback(nav.context, feedback: editFb, pack: pack);
                }
              }
            },
    );
  }

  Future<void> _tapRecent(FoodEntry e) async {
    if (_loggingRecentId != null) return;
    _dropSearch();
    setState(() => _loggingRecentId = e.id);
    final failedText = AppLocalizations.of(context).saveFailedSnack;
    try {
      await _vm.logRecent.execute(e);
      final fb = switch (_vm.logRecent.result) {
        Ok<FoodLogFeedback>(:final value) => value,
        _ => FoodLogFeedback(summary: TextSummary(failedText), failed: true),
      };
      if (!fb.failed) unawaited(HapticFeedback.lightImpact());
      await _finishWithFeedback(fb);
    } finally {
      if (mounted) setState(() => _loggingRecentId = null);
    }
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
  /// quả, ghi xong thì đóng cả màn tìm.
  Future<void> _openPortion(FoodPortionViewModel portionVm) async {
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => FoodPortionScreen(viewModel: portionVm)));
    } finally {
      portionVm.dispose();
    }
    if (fb == null || !mounted) return;
    _dropSearch();
    await _finishWithFeedback(fb);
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
    _dropSearch();
    await _finishWithFeedback(fb);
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

    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
              rows: [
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
    _searchRoute = ModalRoute.of(context);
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
      onTap: _loggingRecentId != null ? null : () => _tapRecent(r),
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
    final portionText = s.defaultPortionLabel != null && s.defaultPortionGrams != null
        ? l10n.addFoodPortion(s.defaultPortionLabel!, fmt(s.defaultPortionGrams!))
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
  const _LazyList({required this.rows});

  final List<Widget Function()> rows;

  @override
  Widget build(BuildContext context) => ListView.builder(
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
