/// Màn Ghi món: chọn bữa, món gần đây, món đã lưu, tìm kiếm FTS5 và chuyển sang Nhập theo nhãn (route `/add-food`).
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

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key, required this.viewModel});

  final AddFoodViewModel viewModel;

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _searchCtrl = TextEditingController();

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
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Bỏ lưu lỗi: báo như mọi lần ghi khác.
  void _onWriteResult() {
    if (!_vm.archiveCustom.error || !mounted) return;
    _vm.archiveCustom.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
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
      AppFeedback.showSnack(context, l10n.addFoodReadFailed);
      return;
    }
    await _openPortion(_vm.createLibraryPortion(detail));
  }

  Future<void> _openCustomPortion(CustomFood c) async {
    await _openPortion(_vm.createCustomPortion(c));
  }

  /// Màn Chọn khẩu phần dùng ViewModel riêng, hủy khi màn đóng.
  Future<void> _openPortion(FoodPortionViewModel portionVm) async {
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => FoodPortionScreen(viewModel: portionVm)));
    } finally {
      portionVm.dispose();
    }
    if (fb != null) await _finishWithFeedback(fb);
  }

  Future<void> _openLabelScreen() async {
    final q = _searchCtrl.text.trim();
    final labelVm = _vm.createLabelFood(q.isEmpty ? null : q);
    final FoodLogFeedback? fb;
    try {
      fb = await Navigator.of(context)
          .push<FoodLogFeedback>(MaterialPageRoute(builder: (_) => LabelFoodScreen(viewModel: labelVm)));
    } finally {
      labelVm.dispose();
    }
    if (fb != null) await _finishWithFeedback(fb);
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
    final t = Theme.of(context).textTheme;
    final title = vm.isToday ? l10n.addFoodTitle : l10n.addFoodTitleDay(vm.day.day, vm.day.month);

    final query = _searchCtrl.text.trim();
    final isSearching = query.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                SegmentedButton<Meal>(
                  segments: enabledMealSegments(AppLocalizations.of(context), vm.dayTimes, alwaysInclude: vm.meal),
                  selected: {vm.meal},
                  onSelectionChanged: (s) => vm.setMeal(s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: vm.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(LucideIcons.search),
                    hintText: l10n.addFoodSearchHint,
                    suffixIcon: vm.showSpinner
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                          )
                        : (isSearching
                              ? IconButton(
                                  tooltip: l10n.addFoodClearSearch,
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    unawaited(vm.refresh(''));
                                  },
                                  icon: const Icon(LucideIcons.x),
                                )
                              : null),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            // Dựng theo dòng đang hiện: kết quả tìm tới 50 dòng, dựng hết mỗi lần kết quả về làm trễ khung hình.
            child: _LazyList(
              rows: [
                if (!isSearching) ...[
                  if (vm.recentsLoaded && vm.recents.isEmpty && vm.customs.isEmpty)
                    () =>
                        Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(l10n.addFoodEmptyHint)),
                  if (vm.recents.isNotEmpty) ...[
                    () => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l10n.addFoodRecent, style: t.titleSmall),
                    ),
                    for (final r in vm.recents) () => _buildRecentTile(l10n, r),
                  ],
                  if (vm.customs.isNotEmpty) ...[
                    () => Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(l10n.addFoodSavedFoods, style: t.titleSmall),
                    ),
                    for (final c in vm.customs) () => _buildCustomTile(l10n, c, showMenu: true),
                  ],
                ] else ...[
                  for (final c in vm.customs) () => _buildCustomTile(l10n, c, showMenu: false),
                  // Thư viện món hỏng: món gần đây, món tự tạo, Nhập theo nhãn vẫn dùng được; chỗ kết quả thư viện là
                  // dải báo lỗi (đặc tả audit-ux-2026-12, mục D).
                  if (vm.libraryBroken)
                    () => _LibraryBrokenBanner(text: l10n.addFoodLibraryBroken)
                  else
                    for (final s in vm.libraryHits) () => _buildSummaryTile(l10n, s),
                  if (!vm.libraryBroken && vm.customs.isEmpty && vm.libraryHits.isEmpty && !vm.loading)
                    () => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(l10n.addFoodNotFound(query)),
                    ),
                ],
                () => Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.addFoodNoMatch, style: t.bodySmall),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        width: double.infinity,
                        child: OutlinedButton(onPressed: _openLabelScreen, child: Text(l10n.addFoodByLabel)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentTile(AppLocalizations l10n, FoodEntry r) {
    final kcal = r.lines.fold<double>(0, (s, l) => s + (l.amounts['energyKcal'] ?? 0));
    final isRecipe = r.foodRef?.startsWith('recipe:') ?? false;
    final isCustom = r.foodRef?.startsWith('custom:') ?? r.labelBasisQty != null;
    return ListTile(
      minTileHeight: 56,
      contentPadding: EdgeInsets.zero,
      title: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.addFoodRecentTitle(r.name, portionQtyText(fmt(r.portionQty), r.portionUnit), r.portionUnit)),
          if (isRecipe) const EstimateChip(),
          if (isCustom) EstimateChip(label: l10n.addFoodSelfEntered),
        ],
      ),
      trailing: _loggingRecentId == r.id
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : (kcal > 0 ? CalorieText(kcal, hide: _vm.hideCalories, suffix: '') : null),
      onTap: _loggingRecentId != null ? null : () => _tapRecent(r),
    );
  }

  Widget _buildCustomTile(AppLocalizations l10n, CustomFood c, {required bool showMenu}) {
    return ListTile(
      minTileHeight: 56,
      contentPadding: EdgeInsets.zero,
      title: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.addFoodCustomTitle(c.name, fmt(c.labelBasisQty), c.labelBasisUnit)),
          EstimateChip(label: l10n.addFoodSelfEntered),
        ],
      ),
      trailing: showMenu
          ? IconButton(
              tooltip: l10n.addFoodOptions,
              icon: const Icon(LucideIcons.ellipsisVertical),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (ctx) => SafeArea(
                  child: ListTile(
                    leading: const Icon(LucideIcons.trash2),
                    title: Text(l10n.addFoodUnsave),
                    onTap: () {
                      Navigator.pop(ctx);
                      unawaited(_confirmArchiveCustom(c));
                    },
                  ),
                ),
              ),
            )
          : null,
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
      minTileHeight: 56,
      contentPadding: EdgeInsets.zero,
      title: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [Text(s.nameVi), if (s.isEstimate) const EstimateChip()],
      ),
      subtitle: Text(
        s.nameEn != null && s.nameEn != s.nameVi ? l10n.addFoodLibrarySubtitle(s.nameEn!, portionText) : portionText,
      ),
      trailing: displayKcal > 0 ? CalorieText(displayKcal, hide: _vm.hideCalories, suffix: '') : null,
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
    padding: const EdgeInsets.symmetric(horizontal: 16),
    itemCount: rows.length,
    itemBuilder: (context, i) => rows[i](),
  );
}

/// Dải báo thư viện món hỏng, ở chỗ kết quả thư viện khi tìm.
class _LibraryBrokenBanner extends StatelessWidget {
  const _LibraryBrokenBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ww.warningContainer,
          border: Border.all(color: ww.warningBorder),
          borderRadius: AppRadius.cardRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Icon(LucideIcons.triangleAlert, color: ww.onWarningContainer)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ww.onWarningContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
