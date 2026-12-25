/// Màn Ghi món: chọn bữa, món vừa ghi, món gần đây, món đã lưu, tìm trong thư viện ngay trên màn (gõ chữ thì kết quả
/// thay danh sách, đặc tả bot-thao-tac-thua) và chuyển sang Nhập theo nhãn (route `/add-food`). Ghi xong một món thì ở lại để ghi tiếp; phản hồi hiện trên màn này, món vào
/// mục "Vừa ghi" (đặc tả food-multi-log). Dòng "Ghi lại bữa …" ghi cả bữa cùng loại gần nhất trong 7 ngày trước bằng
/// một chạm (đặc tả food-repeat-meal).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart' show IntakeSource;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/home_recipe_food.dart' show isEstimateFoodRef;
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../common/food_feedback_sheet.dart';
import '../../common/swipe_to_delete.dart';
import '../../labels.dart';
import '../view_models/add_food_view_model.dart';
import '../view_models/food_portion_view_model.dart';
import '../view_models/home_recipe_view_model.dart' show HomeRecipeViewModel;
import 'edit_food_screen.dart';
import 'food_portion_screen.dart';
import 'home_recipe_screen.dart';
import 'label_food_screen.dart';
import '../../core/system_bar_padding.dart';
import '../../core/push_once.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key, required this.viewModel});

  final AddFoodViewModel viewModel;

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  /// Chữ trong ô tìm tại chỗ; có chữ (bỏ khoảng trắng hai đầu) thì danh sách thay bằng kết quả.
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// Danh sách chính: ghi xong từ màn khác (khẩu phần, nhãn) thì cuộn về đầu để thấy mục "Vừa ghi". Không giữ vị trí
  /// cuộn khi danh sách dựng lại sau lúc tìm: xóa chữ thì về đầu.
  final _list = ScrollController(keepScrollOffset: false);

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
    _vm.archiveHome.addListener(_onWriteResult);
  }

  @override
  void dispose() {
    _vm.archiveCustom.removeListener(_onWriteResult);
    _vm.archiveHome.removeListener(_onWriteResult);
    _search.dispose();
    _searchFocus.dispose();
    _list.dispose();
    super.dispose();
  }

  /// Bỏ lưu lỗi: báo như mọi lần ghi khác.
  void _onWriteResult() {
    if (!(_vm.archiveCustom.error || _vm.archiveHome.error) || !mounted) return;
    _vm.archiveCustom.clearResult();
    _vm.archiveHome.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  /// Xóa chữ trong ô tìm, đóng bàn phím, danh sách trở lại (ghi xong từ kết quả, quay lại khi ô có chữ).
  void _clearSearch() {
    _searchFocus.unfocus();
    if (_search.text.isEmpty) return;
    _search.clear();
    unawaited(_vm.clearSearch());
  }

  /// Nói tên món (đặc tả voice-input): xin quyền micro, mở bảng "Đang nghe" tới khi có chữ; chữ điền vào ô tìm và tìm
  /// ngay trên màn, không bật bàn phím.
  Future<void> _listenVoice() async {
    final vm = _vm;
    if (vm.listening) return;
    final l10n = AppLocalizations.of(context);
    if (!await vm.ensureVoicePermission()) {
      // Kèm nút mở cài đặt ở mọi lần từ chối: Android không cho biết chắc đã chọn "Không hỏi lại" (đặc tả
      // ui-fixes-batch-3, mục B).
      if (mounted) {
        AppFeedback.showSnack(
          context,
          l10n.voicePermissionDenied,
          action: SnackBarAction(label: l10n.openSettingsAction, onPressed: () => unawaited(vm.openVoiceSettings())),
        );
      }
      return;
    }
    if (!mounted) return;
    final result = vm.listenVoice();
    var sheetOpen = true;
    unawaited(
      showDsBottomSheet<void>(
        context: context,
        header: (ctx) => SheetTitle(AppLocalizations.of(ctx).voiceListeningTitle),
        builder: (ctx) => _VoiceListeningBody(viewModel: vm),
        actions: (ctx) => SheetActions(
          primary: FilledButton(onPressed: vm.stopVoice, child: Text(AppLocalizations.of(ctx).voiceDone)),
          secondary: TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx).cancelAction),
          ),
        ),
      ).then((_) {
        sheetOpen = false;
        vm.cancelVoice();
      }),
    );
    final r = await result;
    if (!mounted) return;
    if (sheetOpen) Navigator.of(context).pop();
    switch (r.outcome) {
      case VoiceOutcome.text:
        _search.value = TextEditingValue(
          text: r.text,
          selection: TextSelection.collapsed(offset: r.text.length),
        );
        vm.search(r.text);
      case VoiceOutcome.noMatch:
        AppFeedback.showSnack(context, l10n.voiceNoMatch);
      case VoiceOutcome.failed:
        AppFeedback.showSnack(context, l10n.voiceFailed);
      case VoiceOutcome.cancelled:
        break;
    }
  }

  /// Ghi xong từ màn khẩu phần hay Nhập theo nhãn: xóa chữ tìm, cuộn về đầu để thấy món trong "Vừa ghi".
  Future<void> _afterLogElsewhere(FoodLogFeedback fb) async {
    _clearSearch();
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
      fb = await context.pushScreenOnce<FoodLogFeedback>((_) => EditFoodScreen(viewModel: editVm));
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
      // Các dòng chỉ bật lại khi mục "Vừa ghi" đã có món, để lần chạm sau không trúng dòng đang dịch chỗ.
      await _vm.addLogged(fb);
    } finally {
      if (mounted) setState(() => _loggingRecentId = null);
    }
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
      AppFeedback.showSnack(context, l10n.addFoodReadFailed);
      return;
    }
    // Món Việt mẫu: màn khẩu phần có dòng chép công thức sang Món nhà nấu (đặc tả home-recipe-from-template).
    var customize = false;
    await _openPortion(
      _vm.createLibraryPortion(detail),
      onCustomizeRecipe: detail.id.startsWith('recipe:') ? () => customize = true : null,
    );
    if (customize && mounted) await _createHomeFromTemplate(detail);
  }

  /// Chép món mẫu [template] sang Tạo món nhà nấu: tên "{tên} nhà mình", nguyên liệu và gam như món mẫu, chia 1 phần
  /// (cả 34 món mẫu có tổng gam bằng khẩu phần mặc định). Đọc lỗi thì báo, không mở màn.
  Future<void> _createHomeFromTemplate(FoodDetail template) async {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    if (vm.templateItems.running) return;
    await vm.templateItems.execute(template.id);
    if (!mounted) return;
    final result = vm.templateItems.result;
    vm.templateItems.clearResult();
    final items = switch (result) {
      Ok(:final value) when value.isNotEmpty => value,
      _ => null,
    };
    if (items == null) {
      AppFeedback.showSnack(context, l10n.addFoodReadFailed);
      return;
    }
    await _createHome(
      prefilled: vm.createHomeRecipeFrom(
        name: l10n.homeRecipeFromTemplateName(template.nameVi),
        servings: 1,
        items: items,
      ),
    );
  }

  /// Nhân bản món nhà nấu [h]: Tạo món nhà nấu điền sẵn "{tên} (bản sao)", cùng nguyên liệu, gam, số phần.
  Future<void> _duplicateHome(HomeRecipe h) => _createHome(
    prefilled: _vm.createHomeRecipeFrom(
      name: AppLocalizations.of(context).homeRecipeDuplicateName(h.name),
      servings: h.servings,
      items: h.items,
    ),
  );

  Future<void> _openCustomPortion(CustomFood c) async {
    await _openPortion(_vm.createCustomPortion(c));
  }

  /// Màn Chọn khẩu phần dùng ViewModel riêng, hủy khi màn đóng. Quay lại thì còn chữ và kết quả; ghi xong thì xóa chữ
  /// và ở lại Ghi món.
  Future<void> _openPortion(FoodPortionViewModel portionVm, {VoidCallback? onCustomizeRecipe}) async {
    final FoodLogFeedback? fb;
    try {
      fb = await context.pushScreenOnce<FoodLogFeedback>(
        (_) => FoodPortionScreen(viewModel: portionVm, onCustomizeRecipe: onCustomizeRecipe),
      );
    } finally {
      portionVm.dispose();
    }
    if (fb == null || !mounted) return;
    // Đổi bữa ở màn khẩu phần: chip bữa ở đây theo bữa vừa ghi.
    if (portionVm.meal != _vm.meal) _vm.setMeal(portionVm.meal);
    await _afterLogElsewhere(fb);
  }

  Future<void> _openLabelScreen() async {
    final q = _search.text.trim();
    final labelVm = _vm.createLabelFood(q.isEmpty ? null : q);
    final FoodLogFeedback? fb;
    try {
      fb = await context.pushScreenOnce<FoodLogFeedback>((_) => LabelFoodScreen(viewModel: labelVm));
    } finally {
      labelVm.dispose();
    }
    if (fb == null || !mounted) return;
    await _afterLogElsewhere(fb);
  }

  /// Ghi món nhà nấu: đọc nguyên liệu trong thư viện rồi mở màn khẩu phần (phần · g). Có nguyên liệu không còn trong
  /// thư viện thì báo và mời sửa món, không ghi.
  Future<void> _openHome(HomeRecipe h) async {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    if (vm.homeFood.running) return;
    await vm.homeFood.execute(h);
    if (!mounted) return;
    final result = vm.homeFood.result;
    vm.homeFood.clearResult();
    final loaded = switch (result) {
      Ok(:final value) => value,
      _ => null,
    };
    final food = loaded?.food;
    if (loaded == null || (food == null && loaded.missing.isEmpty)) {
      AppFeedback.showSnack(context, l10n.addFoodReadFailed);
      return;
    }
    if (food == null) {
      final edit = await showConfirmDialog(
        context,
        title: h.name,
        message: l10n.homeRecipeMissing(loaded.missing.join(', ')),
        confirmLabel: l10n.homeRecipeEditAction,
      );
      if (edit && mounted) await _editHome(h);
      return;
    }
    await _openPortion(vm.createLibraryPortion(food));
  }

  /// Tạo món nhà nấu ([prefilled] điền sẵn khi chép món mẫu, nhân bản); lưu xong thì mở luôn màn ghi món vừa tạo (thiết kế
  /// home-recipes).
  Future<void> _createHome({HomeRecipeViewModel? prefilled}) async {
    final editor = prefilled ?? _vm.createHomeRecipe();
    final int? id;
    try {
      id = await context.pushScreenOnce<int>((_) => HomeRecipeScreen(viewModel: editor));
    } finally {
      editor.dispose();
    }
    if (id == null || !mounted) return;
    final created = await _vm.reloadHome(id);
    if (created != null && mounted) await _openHome(created);
  }

  Future<void> _editHome(HomeRecipe h) async {
    final editor = _vm.editHomeRecipe(h);
    final int? id;
    try {
      id = await context.pushScreenOnce<int>((_) => HomeRecipeScreen(viewModel: editor));
    } finally {
      editor.dispose();
    }
    if (id != null && mounted) await _vm.refresh(_vm.query);
  }

  /// Bỏ lưu ngay, không hỏi; "Đã bỏ lưu …" kèm Hoàn tác (đặc tả bot-thao-tac-thua, mục D). Lỗi thì [_onWriteResult]
  /// báo.
  Future<void> _archive(String name, Command1<void, int> command, int id, Future<Result<void>> Function() undo) async {
    if (command.running) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    await command.execute(id);
    if (command.result is! Ok) return;
    command.clearResult();
    if (!messenger.mounted) return;
    AppFeedback.show(
      messenger,
      l10n.addFoodUnsavedSnack(name),
      action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, undo)),
    );
  }

  void _archiveHome(HomeRecipe h) => unawaited(_archive(h.name, _vm.archiveHome, h.id, _vm.undoArchiveHome(h.id)));

  void _archiveCustom(CustomFood c) =>
      unawaited(_archive(c.name, _vm.archiveCustom, c.id, _vm.undoArchiveCustom(c.id)));

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    final scaffold = Scaffold(
      appBar: PreferredSize(
        preferredSize: const DsAppBar().preferredSize,
        child: _VmSlice<(bool, DateTime, bool)>(
          listenable: vm,
          select: () => (vm.isToday, vm.day, vm.sessionLogged.isNotEmpty),
          builder: (context, s) {
            final l10n = AppLocalizations.of(context);
            final title = s.$1 ? l10n.addFoodTitle : l10n.addFoodTitleDay(s.$2.day, s.$2.month);
            return DsAppBar(
              title: Text(title),
              actionsPadding: FullScreenDialogScaffold.textActionPadding,
              actions: [
                // Mọi món đã lưu khi ghi: "Xong" là lối thoát rõ ràng, rời màn cả khi ô tìm còn chữ (đặc tả
                // food-multi-log).
                if (s.$3) TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.addFoodDone)),
              ],
            );
          },
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _VmSlice<(Meal, DayTimesSettings)>(
            listenable: vm,
            select: () => (vm.meal, vm.dayTimes),
            builder: (context, s) => Gutter(
              top: AppSpacing.sm,
              child: MealChips(selected: s.$1, settings: s.$2, alwaysInclude: s.$1, onSelected: vm.setMeal),
            ),
          ),
          _VmSlice<(bool, bool)>(
            listenable: vm,
            select: () => (vm.libraryBroken, vm.query.isEmpty),
            builder: (context, s) =>
                s.$1 && s.$2 ? _libraryBrokenNotice(AppLocalizations.of(context)) : const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: _VmSlice<(bool, bool)>(
              listenable: vm,
              select: () => (vm.voiceAvailable, vm.listening),
              builder: (context, s) {
                final l10n = AppLocalizations.of(context);
                return InlineSearchField(
                  controller: _search,
                  focusNode: _searchFocus,
                  hint: l10n.addFoodSearchHint,
                  clearTooltip: l10n.searchClearTooltip,
                  onChanged: vm.search,
                  trailing: s.$1
                      ? IconButton(
                          tooltip: l10n.voiceSearchTooltip,
                          onPressed: s.$2 ? null : () => unawaited(_listenVoice()),
                          icon: const Icon(AppIcons.microphone),
                        )
                      : null,
                );
              },
            ),
          ),
          Expanded(
            child: _VmSlice<bool>(
              listenable: vm,
              select: () => vm.query.isEmpty,
              builder: (context, empty) => empty ? _mainList() : _searchResults(context),
            ),
          ),
        ],
      ),
    );
    return _BackClearsSearch(controller: _search, onClear: _clearSearch, child: scaffold);
  }

  /// Ô tìm trống: "Vừa ghi", "Ghi lại bữa …", hai lối tạo món, "Gần đây", "Món bạn đã lưu".
  Widget _mainList() {
    final vm = _vm;
    return _VmSlice<_MainListSlice>(
      listenable: vm,
      invalidateOnParentBuild: true,
      select: () => (
        logged: vm.sessionLogged,
        prevMeal: vm.previousMeal,
        meal: vm.meal,
        recentsLoaded: vm.recentsLoaded,
        recents: vm.recents,
        customs: vm.customs,
        homes: vm.homes,
        searchFailed: vm.searchFailed && !vm.loading,
        hideCalories: vm.hideCalories,
        failedDeletes: vm.failedDeletes,
      ),
      builder: (context, s) {
        final l10n = AppLocalizations.of(context);
        return _LazyList(
          key: const ValueKey('add-food-main-list'),
          controller: _list,
          rows: [
            if (s.logged.isNotEmpty) ...[
              () => SectionHeader.aboveCard(l10n.addFoodSessionHeader(s.logged.length)),
              ..._card([for (final f in s.logged) () => _buildLoggedTile(l10n, f)]),
            ],
            if (s.prevMeal case final source?) ...[
              () => const SizedBox(height: AppSpacing.md),
              ..._card([() => _buildRepeatMealTile(l10n, source)]),
            ],
            if (s.recentsLoaded && s.recents.isEmpty && s.customs.isEmpty && s.homes.isEmpty)
              () => Gutter(top: AppSpacing.sm, child: Text(l10n.addFoodEmptyHint)),
            () => const SizedBox(height: AppSpacing.md),
            ..._card([() => _homeCreateEntry(l10n), () => _labelEntry(l10n)]),
            ..._recentAndSavedRows(l10n),
            if (s.searchFailed) () => _searchFailedNotice(l10n, ''),
          ],
        );
      },
    );
  }

  /// Ô tìm có chữ: nhóm Món nhà nấu, món đã lưu, kết quả thư viện, dòng không thấy, dải lỗi, rồi hai lối tạo món.
  Widget _searchResults(BuildContext context) {
    final vm = _vm;
    return _VmSlice<_SearchSlice>(
      listenable: vm,
      select: () => (
        query: vm.query,
        showSpinner: vm.showSpinner,
        homes: vm.homes,
        customs: vm.customs,
        libraryHits: vm.libraryHits,
        libraryBroken: vm.libraryBroken,
        searchFailed: vm.searchFailed,
        loading: vm.loading,
        hideCalories: vm.hideCalories,
      ),
      builder: (context, s) {
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final tagColors = noticeColors(context, NoticeTone.info);
        final hitStyles = (
          estimateLabel: l10n.estimateChip,
          stackTag: MediaQuery.textScalerOf(context).scale(1) >= 1.3,
          titleStyle: tabularNumberStyle(ListRow.titleStyle(context)),
          subtitleStyle: tabularNumberStyle(theme.listTileTheme.subtitleTextStyle),
          trailingStyle: tabularNumberStyle(theme.textTheme.bodyMedium),
          tagStyle: theme.textTheme.labelSmall?.copyWith(color: tagColors.onContainer),
          tagBgColor: tagColors.container,
        );
        final query = s.query;
        final keyed = <(Key, Widget Function())>[
          if (s.showSpinner) (const ValueKey('search-spinner'), () => const _SearchSpinner()),
          // Món nhà nấu khớp: nhóm riêng đứng đầu (thiết kế home-recipes).
          if (s.homes.isNotEmpty) ...[
            (const ValueKey('search-home-header'), () => SectionHeader(l10n.homeRecipeGroup)),
            for (final h in s.homes) (ValueKey(('home', h.id)), () => _buildHomeTile(l10n, h, showMenu: true)),
            if (s.customs.isNotEmpty || s.libraryHits.isNotEmpty)
              (const ValueKey('search-lib-header'), () => SectionHeader(l10n.homeRecipeLibraryGroup)),
          ],
          for (final c in s.customs) (ValueKey(('custom', c.id)), () => _buildCustomTile(l10n, c, showMenu: true)),
          // Thư viện món hỏng: món tự tạo, Nhập theo nhãn vẫn dùng được; chỗ kết quả thư viện là dải báo lỗi (đặc tả
          // audit-ux-2026-12, mục D).
          if (s.libraryBroken)
            (const ValueKey('search-lib-broken'), () => _libraryBrokenNotice(l10n))
          else
            for (final hit in s.libraryHits) (ValueKey(('lib', hit.id)), () => _buildSummaryTile(l10n, hit, hitStyles)),
          if (!s.searchFailed &&
              !s.libraryBroken &&
              s.homes.isEmpty &&
              s.customs.isEmpty &&
              s.libraryHits.isEmpty &&
              !s.loading)
            (
              const ValueKey('search-not-found'),
              () => Gutter(top: AppSpacing.lg, bottom: AppSpacing.lg, child: Text(l10n.addFoodNotFound(query))),
            ),
          if (s.searchFailed && !s.loading) (const ValueKey('search-failed'), () => _searchFailedNotice(l10n, query)),
          (const ValueKey('search-create-home'), () => _homeCreateEntry(l10n)),
          (const ValueKey('search-label-entry'), () => _labelEntry(l10n)),
        ];
        final keyIndex = {for (var i = 0; i < keyed.length; i++) keyed[i].$1: i};
        return ListView.custom(
          key: const ValueKey('add-food-search-results'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          scrollCacheExtent: const ScrollCacheExtent.pixels(100),
          padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
          childrenDelegate: SliverChildBuilderDelegate(
            (context, i) {
              final (key, build) = keyed[i];
              return KeyedSubtree(key: key, child: build());
            },
            childCount: keyed.length,
            findChildIndexCallback: (key) => keyIndex[key],
          ),
        );
      },
    );
  }

  /// Các dòng của một thẻ nhóm trong danh sách dựng dần.
  static List<Widget Function()> _card(List<Widget Function()> rows) => [
    for (final (i, row) in rows.indexed) () => GroupCardSlice(first: i == 0, last: i == rows.length - 1, child: row()),
  ];

  /// "Gần đây" và "Món bạn đã lưu": mỗi nhóm một thẻ, món đã lưu có nút ba chấm.
  List<Widget Function()> _recentAndSavedRows(AppLocalizations l10n) {
    final vm = _vm;
    List<Widget Function()> group(String title, List<Widget Function()> rows) => [
      if (rows.isNotEmpty) ...[() => SectionHeader.aboveCard(title), ..._card(rows)],
    ];
    return [
      ...group(l10n.addFoodRecent, [for (final r in vm.recents) () => _buildRecentTile(l10n, r)]),
      // Món nhà nấu đứng trước món tự nhập trong "Món bạn đã lưu" (thiết kế home-recipes).
      ...group(l10n.addFoodSavedFoods, [
        for (final h in vm.homes) () => _buildHomeTile(l10n, h, showMenu: true),
        for (final c in vm.customs) () => _buildCustomTile(l10n, c, showMenu: true),
      ]),
    ];
  }

  Widget _libraryBrokenNotice(AppLocalizations l10n) => NoticeCard(
    tone: NoticeTone.warning,
    message: l10n.addFoodLibraryBroken,
    margin: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
  );

  /// Một nguồn đọc lỗi: dải báo kèm "Thử lại" tìm lại đúng câu [query] (rà soát code và luồng 18/12/2026, mục 10).
  Widget _searchFailedNotice(AppLocalizations l10n, String query) => NoticeCard(
    tone: NoticeTone.warning,
    message: l10n.addFoodSearchFailed,
    margin: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
    actions: [TextButton(onPressed: () => unawaited(_vm.refresh(query)), child: Text(l10n.retryAction))],
  );

  Widget _homeCreateEntry(AppLocalizations l10n) => ListRow(
    leading: IconBadge(AppDuotone.homeRecipe, tone: context.dsColors.brand),
    title: l10n.homeRecipeCreate,
    trailing: const Chevron(),
    onTap: () => unawaited(_createHome()),
  );

  /// Món nhà nấu: "{tên}", "{n} phần" và nhãn ước tính; ở màn chính có ⋮ (Sửa món · Nhân bản · Bỏ lưu món này).
  Widget _buildHomeTile(AppLocalizations l10n, HomeRecipe h, {required bool showMenu}) => ListRow(
    leading: IconBadge(AppDuotone.homeRecipe, tone: context.dsColors.brand),
    title: h.name,
    subtitle: l10n.homeRecipeRowSubtitle(fmt(h.servings)),
    tags: const [EstimateChip()],
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMenu)
          RowMenuButton(
            tooltip: l10n.addFoodOptions,
            items: [
              RowMenuItem(
                icon: AppIcons.edit,
                label: l10n.homeRecipeEditAction,
                onPressed: () => unawaited(_editHome(h)),
              ),
              RowMenuItem(
                icon: AppIcons.copy,
                label: l10n.homeRecipeDuplicate,
                onPressed: () => unawaited(_duplicateHome(h)),
              ),
              RowMenuItem(icon: AppIcons.unsave, label: l10n.addFoodUnsave, onPressed: () => _archiveHome(h)),
            ],
          ),
        const Chevron(),
      ],
    ),
    onTap: () => unawaited(_openHome(h)),
  );

  Widget _labelEntry(AppLocalizations l10n) => ListRow(
    leading: IconBadge(AppDuotone.edit, tone: context.dsColors.brand),
    title: l10n.addFoodByLabel,
    subtitle: l10n.addFoodNoMatch,
    trailing: const Chevron(),
    onTap: _openLabelScreen,
  );

  /// Một món trong "Vừa ghi": cùng kiểu dòng "Đã ghi hôm nay"; chạm mở Sửa món, vuốt sang trái xóa ngay.
  Widget _buildLoggedTile(AppLocalizations l10n, FoodEntry f) => SwipeToDelete(
    dismissKey: ValueKey('logged-${f.id}-${_vm.failedDeletes}'),
    onDelete: () => unawaited(_deleteLogged(f)),
    child: EntryTile(
      hideCalories: _vm.hideCalories,
      leadingIcon: f.lines.any((l) => l.source == IntakeSource.fortified) ? AppDuotone.fortifiedFood : AppDuotone.food,
      tone: context.dsColors.brand,
      title: f.name,
      subtitle: l10n.foodEntrySubtitle(f, withMeal: true),
      timeText: fmtTime24(f.at),
      kcal: f.energyKcal,
      kcalAtLeast: !f.energyKnown,
      isEstimate: isEstimateFoodRef(f.foodRef),
      onTap: () => unawaited(_editLogged(f)),
    ),
  );

  Widget _buildRecentTile(AppLocalizations l10n, FoodEntry r) {
    final calories = _calories(r.energyKcal ?? 0, atLeast: !r.energyKnown);
    final isRecipe = isEstimateFoodRef(r.foodRef);
    final isCustom = r.foodRef?.startsWith('custom:') ?? r.labelBasisQty != null;
    return ListRow(
      // Chạm là ghi ngay, không mở màn nào: ⊕ đầu dòng, không mũi tên (ui-dong-bo, "Nhận ra chỗ bấm được").
      leading: _logNowBadge(context),
      title: l10n.addFoodRecentTitle(r.name, portionLabel(fmt(r.portionQty), r.portionUnit)),
      tags: [
        if (isRecipe) const EstimateChip(),
        if (isCustom) EstimateChip(label: l10n.addFoodSelfEntered),
      ],
      subtitleWidget: _largeText ? calories : null,
      trailing: _loggingRecentId == r.id ? const ButtonSpinner() : (_largeText ? null : calories),
      enabled: !_busy || _loggingRecentId == r.id,
      onTap: _busy ? null : () => _tapRecent(r),
    );
  }

  static Widget _logNowBadge(BuildContext context) => IconBadge(AppDuotone.addCircle, tone: context.dsColors.brand);

  /// Chữ lớn: calo xuống dưới tên món, như dòng "Đã ghi hôm nay".
  bool get _largeText => MediaQuery.textScalerOf(context).scale(1) >= 1.3;

  /// Calo của dòng ghi lại; null khi 0, chưa có số hoặc đang ẩn số calo.
  Widget? _calories(double kcal, {required bool atLeast}) =>
      kcal > 0 && !_vm.hideCalories ? CalorieText(kcal, hide: false, atLeast: atLeast, trailing: !_largeText) : null;

  /// Dòng "Ghi lại {n} món bữa {bữa} hôm qua" (hoặc "{d/m}"; số món trong tiêu đề vì dòng phụ dài bị cắt, thiết kế
  /// ux-ra-soat-21-12): ⊕ vì chạm là ghi ngay cả bữa; dòng phụ là tên các món, tối đa hai
  /// dòng (thiết kế food-repeat-meal).
  Widget _buildRepeatMealTile(AppLocalizations l10n, PreviousMeal source) {
    final vm = _vm;
    final meal = l10n.mealOfEntryInSentence(vm.meal);
    final title = vm.isYesterday(source.day)
        ? l10n.addFoodRepeatYesterday(source.foods.length, meal)
        : l10n.addFoodRepeatDay(source.foods.length, meal, source.day.day, source.day.month);
    final names = source.foods.map((f) => f.name).join(', ');
    final calories = _calories(
      source.foods.fold(0, (sum, f) => sum + (f.energyKcal ?? 0)),
      atLeast: source.foods.any((f) => !f.energyKnown),
    );
    final onTap = _busy ? null : () => unawaited(_tapRepeatMeal(source));
    return Semantics(
      label: l10n.addFoodRepeatSemantics(title, names),
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: ListRow(
        leading: _logNowBadge(context),
        title: title,
        subtitle: names,
        subtitleWidget: _largeText && calories != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(names, maxLines: 2, overflow: TextOverflow.ellipsis),
                  calories,
                ],
              )
            : null,
        trailing: _repeatingMeal ? const ButtonSpinner() : (_largeText ? null : calories),
        onTap: onTap,
      ),
    );
  }

  Widget _buildCustomTile(AppLocalizations l10n, CustomFood c, {required bool showMenu}) => ListRow(
    leading: IconBadge(AppDuotone.savedFood, tone: context.dsColors.brand),
    title: l10n.addFoodCustomTitle(c.name, fmt(c.labelBasisQty), c.labelBasisUnit),
    tags: [EstimateChip(label: l10n.addFoodSelfEntered)],
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMenu)
          RowMenuButton(
            tooltip: l10n.addFoodOptions,
            items: [RowMenuItem(icon: AppIcons.unsave, label: l10n.addFoodUnsave, onPressed: () => _archiveCustom(c))],
          ),
        const Chevron(),
      ],
    ),
    onTap: () => _openCustomPortion(c),
  );

  Widget _buildSummaryTile(
    AppLocalizations l10n,
    FoodSummary s,
    ({
      String estimateLabel,
      bool stackTag,
      TextStyle titleStyle,
      TextStyle subtitleStyle,
      TextStyle trailingStyle,
      TextStyle? tagStyle,
      Color tagBgColor,
    })
    styles,
  ) {
    final label = s.defaultPortionLabel;
    final grams = s.defaultPortionGrams;
    final portionText = label != null && grams != null
        ? (portionLabelHasGrams(label) ? label : l10n.addFoodPortion(label, fmt(grams)))
        : l10n.addFoodPer100g;
    final displayKcal = grams != null ? s.energyKcalPer100g * (grams / 100.0) : s.energyKcalPer100g;

    return SearchResultRow(
      title: s.nameVi,
      tagLabel: s.isEstimate ? styles.estimateLabel : null,
      stackTag: styles.stackTag,
      subtitle: s.nameEn != null && s.nameEn != s.nameVi
          ? l10n.addFoodLibrarySubtitle(s.nameEn!, portionText)
          : portionText,
      trailingText: displayKcal > 0 && !_vm.hideCalories ? '${displayKcal.round()} kcal' : null,
      titleStyle: styles.titleStyle,
      subtitleStyle: styles.subtitleStyle,
      trailingStyle: styles.trailingStyle,
      tagStyle: styles.tagStyle,
      tagBgColor: styles.tagBgColor,
      onTap: () => _openLibraryDetail(s),
    );
  }
}

/// Danh sách chỉ dựng các dòng đang hiện (cộng vùng đệm cuộn); mỗi dòng là một hàm dựng.
class _LazyList extends StatelessWidget {
  const _LazyList({super.key, required this.rows, this.controller});

  final List<Widget Function()> rows;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: controller,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
    itemCount: rows.length,
    itemBuilder: (context, i) => rows[i](),
  );
}

/// Quay lại khi ô tìm có chữ: xóa chữ, ở lại màn; ô trống thì rời màn như thường (đặc tả bot-thao-tac-thua). Chỉ dựng
/// lại khi ô chuyển giữa trống và có chữ.
class _BackClearsSearch extends StatefulWidget {
  const _BackClearsSearch({required this.controller, required this.onClear, required this.child});

  final TextEditingController controller;
  final VoidCallback onClear;
  final Widget child;

  @override
  State<_BackClearsSearch> createState() => _BackClearsSearchState();
}

class _BackClearsSearchState extends State<_BackClearsSearch> {
  late bool _hasText = widget.controller.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final next = widget.controller.text.isNotEmpty;
    if (next != _hasText) setState(() => _hasText = next);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_hasText,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) widget.onClear();
    },
    child: widget.child,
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

/// Nội dung bảng "Đang nghe": chữ tạm, hay lời mời nói khi chưa nghe ra chữ.
class _VoiceListeningBody extends StatelessWidget {
  const _VoiceListeningBody({required this.viewModel});

  final AddFoodViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final partial = viewModel.voicePartial;
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            children: [
              Icon(AppIcons.microphone, color: context.dsColors.brand.color),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  partial.isEmpty ? l10n.voiceListeningHint : partial,
                  style: partial.isEmpty ? null : Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

typedef _MainListSlice = ({
  List<FoodEntry> logged,
  PreviousMeal? prevMeal,
  Meal meal,
  bool recentsLoaded,
  List<FoodEntry> recents,
  List<CustomFood> customs,
  List<HomeRecipe> homes,
  bool searchFailed,
  bool hideCalories,
  int failedDeletes,
});

typedef _SearchSlice = ({
  String query,
  bool showSpinner,
  List<HomeRecipe> homes,
  List<CustomFood> customs,
  List<FoodSummary> libraryHits,
  bool libraryBroken,
  bool searchFailed,
  bool loading,
  bool hideCalories,
});

/// Chỉ dựng lại nhánh con khi lát dữ liệu [select] đổi, hoặc khi phụ thuộc giao diện (`Theme`/`AppLocalizations`) đổi.
class _VmSlice<T> extends StatefulWidget {
  const _VmSlice({
    required this.listenable,
    required this.select,
    required this.builder,
    this.invalidateOnParentBuild = false,
  });

  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;
  final bool invalidateOnParentBuild;

  @override
  State<_VmSlice<T>> createState() => _VmSliceState<T>();
}

class _VmSliceState<T> extends State<_VmSlice<T>> {
  late T _value;
  Widget? _cached;

  @override
  void initState() {
    super.initState();
    _value = widget.select();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cached = null;
  }

  @override
  void didUpdateWidget(_VmSlice<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.listenable, widget.listenable)) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
    final next = widget.select();
    if (next != _value || widget.invalidateOnParentBuild) {
      _value = next;
      _cached = null;
    }
  }

  void _onChanged() {
    final next = widget.select();
    if (next == _value) return;
    setState(() {
      _value = next;
      _cached = null;
    });
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _cached ??= widget.builder(context, _value);
}
