/// Tab Bổ sung: thẻ Lần uống hôm nay và kho từng sản phẩm (số còn lại, hạn dùng, lịch vượt giới hạn, lưu ý lịch, ai dùng
/// khi bật kho dùng chung); bộ lọc trên danh sách thay màn Kho (thiết kế stock-overview-expiry, đổi 20/12/2026); cuối
/// danh sách là dòng mở các sản phẩm đã lưu trữ (đặc tả archived-products).
library;

import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/usages_text.dart';
import '../../core/date_time_format.dart';
import '../../core/floating_tab_bar.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/supplements_view_model.dart';
import '../../common/forecast_text.dart';
import '../../core/push_once.dart';

class SupplementsScreen extends StatefulWidget {
  const SupplementsScreen({super.key, required this.viewModel});

  final SupplementsViewModel viewModel;

  @override
  State<SupplementsScreen> createState() => _SupplementsScreenState();
}

class _SupplementsScreenState extends State<SupplementsScreen> {
  SupplementsViewModel get _vm => widget.viewModel;

  // App trở lại sau 0 giờ thì chuyển sang hôm nay mới ngay, không chờ hẹn giờ trễ khi app ở nền.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _vm.activate();
    _lifecycle = AppLifecycleListener(onResume: () => _vm.refresh());
  }

  @override
  void didUpdateWidget(SupplementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) _vm.activate();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _addProduct() => context.pushOnce<void>(AppRoutes.addProduct);

  Future<void> _openArchived() => context.pushOnce<void>(AppRoutes.archivedProducts);

  static double _stockBarRatio(ProductSummary s) {
    if (s.validRemaining <= 0) return 0;
    // Lịch kết thúc trước khi hết hàng, hoặc đủ hơn 2 năm: thanh đầy.
    final kind = s.forecast?.kind;
    if (kind == StockForecastKind.wholeSchedule || kind == StockForecastKind.beyondHorizon) return 1;
    if (s.estimatedDaysLeft != null) {
      return (s.estimatedDaysLeft! / 30.0).clamp(0.06, 1.0);
    }
    final servings = s.validRemaining / s.product.unitsPerServing;
    return (servings / 30.0).clamp(0.06, 1.0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;

    if (vm.failed) {
      return ErrorState(message: l10n.supplementsLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    }
    if (!vm.loaded) {
      return const DelayedProgress();
    }
    final archived = vm.archivedCount;
    final members = vm.householdMembers;
    if (vm.products.isEmpty) {
      // Đã lưu trữ hết: vẫn có lối vào danh sách đã lưu trữ (thiết kế archived-products).
      final empty = archived == 0
          ? EmptyState(
              icon: AppDuotone.supplement,
              tone: context.dsColors.series2,
              message: l10n.supplementsEmpty,
              actionLabel: l10n.supplementsAddProduct,
              onAction: _addProduct,
            )
          : EmptyState(
              icon: AppDuotone.archive,
              message: l10n.supplementsAllArchived,
              actionLabel: l10n.supplementsAddProduct,
              onAction: _addProduct,
              secondaryLabel: l10n.supplementsViewArchived(archived),
              onSecondary: _openArchived,
            );
      if (members == null) return empty;
      // Kho dùng chung đang bật: giữ lối vào màn người nhà cả khi chưa có sản phẩm, vì tab Tôi chỉ đường sang đây (rà
      // soát luồng 21/12/2026, mục 4).
      return Column(
        children: [
          Gutter(top: AppSpacing.sm, child: _HouseholdCard(members)),
          Expanded(child: empty),
        ],
      );
    }

    final withNotice = vm.noticeProducts;
    final items = vm.visibleProducts;
    final filter = vm.filter;
    final usages = vm.usages;
    // Mục bằng 0 thì ẩn; chỉ còn "Tất cả" thì ẩn cả hàng.
    final filters = [
      for (final f in StockFilter.values)
        if (f == StockFilter.all || vm.filterCount(f) > 0) f,
    ];
    final rows = <(Key, Widget Function())>[
      (const ValueKey('supp-row-today-plan'), () => Gutter(child: _TodayPlanCard(vm))),
      // Kho dùng chung, chỉ khi đang bật (thiết kế kho-dung-chung). Dòng "Kho" đã bỏ: bộ lọc trên danh sách Sản phẩm thay
      // màn Kho (thiết kế stock-overview-expiry, đổi 20/12/2026).
      if (members != null)
        (const ValueKey('supp-row-household'), () => Gutter(top: AppSpacing.md, child: _HouseholdCard(members))),
      (const ValueKey('supp-row-products-header'), () => SectionHeader.aboveCard(l10n.supplementsProductsHeader)),
      if (filters.length > 1) (const ValueKey('supp-row-filters'), () => _FilterRow(vm: vm, filters: filters)),
      // Mỗi sản phẩm một thẻ, cách nhau 8: dòng sát nhau thì không thấy ranh giữa các sản phẩm (chủ dự án góp ý
      // 06/12/2026).
      for (final (i, s) in items.indexed)
        (
          ValueKey(('supp-row-product', s.product.id)),
          () => Gutter(
            top: i == 0 ? 0 : AppSpacing.sm,
            child: _ProductCard(
              summary: s,
              hasNotice: withNotice.contains(s.product.id),
              checkServing: vm.needsServingCheck(s.product.id),
              ratio: _stockBarRatio(s),
              usages: usages[s.product.id] ?? const [],
              expiryGroups: vm.expiryGroupsOf(s.product.id),
              // Lọc theo kho, hạn: việc cần làm là thêm hay bỏ hộp, mở thẳng Quản lý hộp (như màn Kho cũ).
              opensBoxes: filter == StockFilter.low || filter == StockFilter.expiring || filter == StockFilter.expired,
            ),
          ),
        ),
      if (archived > 0)
        (
          const ValueKey('supp-row-archived'),
          () => Gutter(
            top: AppSpacing.md,
            child: GroupCard(
              children: [
                ListRow(
                  leading: const IconBadge(AppDuotone.archive),
                  title: l10n.supplementsArchivedRow(archived),
                  trailing: const Chevron(),
                  onTap: _openArchived,
                ),
              ],
            ),
          ),
        ),
    ];
    final rowIndex = {for (var i = 0; i < rows.length; i++) rows[i].$1: i};

    // Không lồng Scaffold trong thân của màn chính: nút Thêm sản phẩm là [SupplementsAddProductFab] (rà soát P2-3).
    return ListView.custom(
      // Đáy chừa nút tròn và thanh tab nổi của màn chính (thanh tính trong MediaQuery, thiết kế floating-nav).
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
      childrenDelegate: SliverChildBuilderDelegate(
        (context, i) {
          final (key, build) = rows[i];
          return KeyedSubtree(key: key, child: build());
        },
        childCount: rows.length,
        findChildIndexCallback: (key) => rowIndex[key],
      ),
    );
  }
}

/// Thẻ Kho dùng chung ([members]: số người nhà), mở màn người nhà.
class _HouseholdCard extends StatelessWidget {
  const _HouseholdCard(this.members);

  final int members;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GroupCard(
      children: [
        ListRow(
          key: const ValueKey('household-row'),
          leading: const IconBadge(AppDuotone.household),
          title: l10n.householdTitle,
          subtitle: members == 0 ? l10n.householdMeEmpty : l10n.householdMeMembers(members),
          trailing: const Chevron(),
          onTap: () => context.pushOnce<void>(AppRoutes.household),
        ),
      ],
    );
  }
}

/// Hàng bộ lọc trên danh sách Sản phẩm (thiết kế stock-overview-expiry, đổi 20/12/2026): PillChip vuốt ngang.
class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.vm, required this.filters});

  final SupplementsViewModel vm;
  final List<StockFilter> filters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = vm.filter;
    String label(StockFilter f) => switch (f) {
      StockFilter.all => l10n.stockFilterAll,
      StockFilter.low => l10n.stockGroupLow(vm.filterCount(f)),
      StockFilter.expiring => l10n.stockGroupExpiring(vm.filterCount(f)),
      StockFilter.expired => l10n.stockGroupExpired(vm.filterCount(f)),
      StockFilter.shared => l10n.stockFilterShared(vm.filterCount(f)),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      child: Row(
        children: [
          for (final (i, f) in filters.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            PillChip(
              key: ValueKey('stock-filter-${f.name}'),
              label: label(f),
              selected: f == selected,
              onSelected: (_) => vm.setFilter(f),
            ),
          ],
        ],
      ),
    );
  }
}

/// Nút tròn "Thêm sản phẩm" của tab Bổ sung, cạnh thanh tab của màn chính (thiết kế floating-nav). Chỉ hiện khi đã có
/// sản phẩm (danh sách trống thì nút nằm trong màn trống), không hiện khi đang tải hoặc lỗi.
class SupplementsAddProductFab extends StatelessWidget {
  const SupplementsAddProductFab({super.key, required this.viewModel});

  final SupplementsViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      if (viewModel.failed || !viewModel.loaded || viewModel.products.isEmpty) return const SizedBox.shrink();
      return FloatingTabAction(
        heroTag: 'add_product',
        icon: AppIcons.add,
        tooltip: AppLocalizations.of(context).supplementsAddProduct,
        onPressed: () => context.pushOnce<void>(AppRoutes.addProduct),
      );
    },
  );
}

/// Thẻ lịch uống ở đầu tab Bổ sung (06/12/2026, chủ dự án chọn kiểu một thẻ thay hai thẻ "Lần uống hôm nay" và "Thời gian
/// biểu uống"; cùng ngày đổi thứ tự: thời gian biểu đang chạy ở trên, Lần uống hôm nay ở dưới, vì lịch uống hôm nay do
/// thời gian biểu đang chạy quyết định, mỗi lúc chỉ một cái chạy): hàng trên chỉ ghi tên thời gian biểu đang chạy (hoặc
/// "Chưa có thời gian biểu nào đang chạy", không dòng phụ) và mở màn Thời gian biểu uống; hàng dưới mở Lần uống hôm nay,
/// gồm tiêu đề "Hôm nay (đã uống 1/5)", cảnh báo vượt giới hạn và hai dòng xem trước: giờ đã uống gần nhất (ô đã tích)
/// và giờ chưa uống kế tiếp (ô trống), mỗi dòng kèm tên sản phẩm, dài thì cắt "…" (chủ dự án 07/12/2026).
class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard(this.vm);

  final SupplementsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final schedules = vm.schedules;
    final overLimit = vm.overLimitNutrients;
    final planned = vm.plannedToday;
    final running = vm.runningSet;
    final preview = vm.todayPreview;
    // Hàng trên chỉ một dòng: tên thời gian biểu đang chạy, hoặc "Chưa có thời gian biểu nào đang chạy" (cả khi chưa có
    // thời gian biểu nào); không dòng phụ (chủ dự án 07/12/2026).
    final planTitle = running?.name ?? l10n.setNoneRunning;
    final tone = context.dsColors.series2;
    return GroupCard(
      children: [
        ListRow(
          leading: IconBadge(AppDuotone.timetable, tone: tone),
          title: planTitle,
          trailing: const Chevron(),
          onTap: () => context.pushOnce<void>(AppRoutes.timetable),
        ),
        ListRow(
          leading: IconBadge(AppDuotone.time, tone: tone),
          // Một dòng "Hôm nay (đã uống 1/5)", chật thì tự xuống dòng (chủ dự án 07/12/2026); chưa có số lần theo lịch
          // thì giữ tên "Lần uống hôm nay" cho dòng phụ giải thích.
          title: planned > 0 ? l10n.supplementsTodayCount(vm.takenToday, planned) : l10n.todayDosesTitle,
          subtitleMaxLines: null,
          subtitle: schedules.isNotEmpty
              ? null
              : running == null && vm.hasSets
              ? l10n.todayDosesNoRunning
              : l10n.todayDosesEmpty,
          subtitleWidget: schedules.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (overLimit.isNotEmpty) ...[
                      _OverLimitLine(l10n.supplementsOverLimitLine(overLimit.join(', '))),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    if (preview.taken case final line?) _PreviewLine(line, taken: true),
                    if (preview.next case final line?) _PreviewLine(line, taken: false, overdue: vm.nextPreviewOverdue),
                  ],
                ),
          trailing: const Chevron(),
          onTap: () => context.pushOnce<void>(AppRoutes.todayDoses),
        ),
        // Xem lại lịch uống 7 hoặc 30 ngày qua (đặc tả dose-adherence).
        if (vm.hasSets)
          ListRow(
            leading: IconBadge(AppDuotone.checkCircle, tone: tone),
            title: l10n.adherenceTitle,
            trailing: const Chevron(),
            onTap: () => context.pushOnce<void>(AppRoutes.doseAdherence),
          ),
        // Lần chưa đánh dấu trong 7 ngày trước: dòng cuối cùng thẻ (chủ dự án 21/12/2026, gộp một thẻ), nền hổ phách để
        // người dùng để ý mà vào kiểm lại (chủ dự án yêu cầu 02/01/2027).
        if (vm.unmarkedCount > 0)
          ListRow(
            key: const ValueKey('supp-unmarked-row'),
            tone: context.dsColors.warning,
            leading: IconBadge(AppDuotone.unmarked, tone: context.dsColors.warning),
            title: l10n.unmarkedCount(vm.unmarkedCount),
            subtitle: l10n.unmarkedWindow,
            trailing: const Chevron(),
            onTap: () => context.pushOnce<void>(AppRoutes.unmarkedDoses),
          ),
      ],
    );
  }
}

/// Một dòng xem trước trên thẻ lịch uống, không bấm được (chạm rơi xuống hàng chứa nó): ô tích (đã uống) hay ô trống
/// (chưa uống), giờ và tên sản phẩm, một dòng, dài thì cắt "…". Giờ null là lịch không giờ cố định ("Trong ngày").
class _PreviewLine extends StatelessWidget {
  const _PreviewLine(this.line, {required this.taken, this.overdue = false});

  final TodayPreviewLine line;
  final bool taken;

  /// Quá giờ chưa đánh dấu: ô và chữ màu hổ phách.
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final time = line.timeOfDay == null ? l10n.timetableAnytimeCard : formatMinutesHhMm(line.timeOfDay!);
    final alert = overdue ? context.dsColors.warning.text : null;
    final text = line.names.isEmpty ? time : '$time ${line.names}';
    return Semantics(
      label: taken ? l10n.supplementsPreviewTaken(text) : l10n.supplementsPreviewNext(text),
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            taken ? AppIcons.checkbox : AppIcons.checkboxEmpty,
            size: 18,
            color: taken ? cs.primary : (alert ?? cs.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tabularNumberStyle(alert == null ? null : TextStyle(color: alert)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dòng cảnh báo lịch vượt giới hạn ở đầu hàng "Lần uống hôm nay": biểu tượng và chữ màu nguy hiểm. Chật thì xuống dòng,
/// không cắt tên chất (rà soát UX 09/12/2026, U3); biểu tượng ngang dòng đầu.
class _OverLimitLine extends StatelessWidget {
  const _OverLimitLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(color: color);
    // Biểu tượng 16 dp giữa dòng chữ đầu (cao dòng theo cỡ chữ hệ thống).
    final lineHeight = MediaQuery.textScalerOf(context).scale((style?.fontSize ?? 14) * (style?.height ?? 1.43));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: math.max(0, (lineHeight - 16) / 2)),
          child: ExcludeSemantics(child: Icon(AppIcons.warning, size: 16, color: color)),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// Thẻ một sản phẩm trong kho: tên và nhãn trạng thái cùng hàng, dòng "Còn … · đến … · HSD …", thanh kho; chạm mở Chi
/// tiết.
class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.summary,
    required this.hasNotice,
    required this.checkServing,
    required this.ratio,
    required this.usages,
    required this.expiryGroups,
    required this.opensBoxes,
  });

  final ProductSummary summary;
  final bool hasNotice;

  /// Chi tiết sản phẩm đang có thẻ nhắc số viên khác nhãn.
  final bool checkServing;
  final double ratio;

  /// Ai dùng sản phẩm dùng chung (rỗng: chỉ chủ máy, hay kho dùng chung tắt).
  final List<ProductUsage> usages;

  /// Các nhóm hộp theo hạn khi đang lọc Sắp hết hạn, Đã hết hạn (rỗng khi lọc khác).
  final List<ExpiryGroup> expiryGroups;

  /// Chạm mở Quản lý hộp thay Chi tiết sản phẩm.
  final bool opensBoxes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ww = context.wwColors;
    final s = summary;
    final p = s.product;
    final u = l10n.countUnit(p.countUnit);
    // Chưa thêm hộp nào thì chưa phải là hết: không tô màu chú ý.
    final empty = s.validRemaining <= 0 && s.boxes.isNotEmpty;
    final stock = stockStatusText(l10n, s);
    final tags = [
      if (s.isLowStock) StatusTag(l10n.stockLowPill, tone: NoticeTone.warning),
      if (s.expiredRemaining > 0) StatusTag(l10n.stockExpired(fmt(s.expiredRemaining), u), tone: NoticeTone.error),
      if (checkServing) StatusTag(l10n.productServingCheckPill, tone: NoticeTone.warning),
      if (hasNotice) StatusTag(l10n.scheduleNoticePill),
    ];

    final note = tabularNumberStyle(context.secondaryText);
    final parts = [
      // Hết kho là việc cần để ý (mua thêm), không nguy hiểm: màu chú ý.
      Text(stock, style: empty ? note.copyWith(color: ww.warning) : note),
      if (s.forecast case final forecast?) Text(forecastShort(l10n, forecast, clock.now()), style: note),
      if (s.nearestExpiryMonth case final month?) Text(l10n.boxExpiry(fmtExpiryMonth(month)), style: note),
    ];
    // Rà mật độ 09/12/2026, D7: nhãn trạng thái lên hàng tên, bên phải; HSD vào dòng chữ; bỏ hàng nhãn riêng. Các cụm
    // chữ là các widget trong Wrap: thiếu chỗ thì cả cụm xuống dòng, không ngắt giữa cụm. Dấu · dính vào cụm trước, nên
    // khi xuống dòng thì dấu nằm cuối dòng trên, không mở đầu dòng dưới.
    final expiring = s.forecast?.expiringUnits ?? 0;
    return AppCard(
      onTap: () => context.pushOnce<void>(opensBoxes ? AppRoutes.productBoxes(p.id) : AppRoutes.product(p.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DefaultTextStyle.merge(
                  style: Theme.of(context).listTileTheme.titleTextStyle,
                  child: tags.isEmpty ? Text(p.name) : _NameWithTags(name: p.name, tags: tags),
                ),
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final (i, part) in parts.indexed)
                      if (i == parts.length - 1)
                        part
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: part),
                            const SizedBox(width: AppSpacing.xs),
                            ExcludeSemantics(child: Text('·', style: note)),
                          ],
                        ),
                  ],
                ),
                // Lọc theo hạn: hộp của nhóm đó; Sắp hết hạn kèm số sẽ quá hạn trước khi dùng tới.
                for (final g in expiryGroups) ...[
                  Text(
                    l10n.stockExpiryGroupLine(g.count, fmt(g.remaining), u, fmtExpiryMonth(g.expiryMonth)),
                    style: note,
                  ),
                  if (expiring > 0 && g.expiryMonth.compareTo(monthKey(clock.now())) >= 0)
                    Text(l10n.forecastExpiring(fmt(expiring), u), style: note),
                ],
                if (usages.isNotEmpty)
                  Text(usagesText(l10n, usages, p), style: note, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpacing.sm),
                // Thanh kho chỉ để nhìn: số còn lại đã có chữ ở dòng trên. Đây là mức, không phải tiến trình đang chạy.
                ExcludeSemantics(
                  child: AnimatedNumericValues(
                    values: [ratio],
                    builder: (context, values) => LinearProgressIndicator(
                      value: values[0],
                      minHeight: _stockBarHeight,
                      trackGap: 0,
                      stopIndicatorRadius: 0,
                      color: s.isLowStock || empty ? ww.warning : ww.supplementSource,
                      borderRadius: AppRadius.pillRadius,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSize.rowGap),
          const Chevron(),
        ],
      ),
    );
  }

  /// Thanh kho cao 6 (thiết kế dai-tu-giao-dien, mục Cỡ).
  static const double _stockBarHeight = 6;
}

/// Tên sản phẩm và các nhãn trạng thái: đủ chỗ thì nhãn cùng hàng, sát lề phải; thiếu chỗ (tên dài, chữ lớn) thì nhãn
/// xuống dưới tên, để tên luôn có cả bề ngang và không bị bẻ giữa từ.
class _NameWithTags extends StatelessWidget {
  const _NameWithTags({required this.name, required this.tags});

  final String name;
  final List<Widget> tags;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        Text(name),
        Wrap(spacing: AppSpacing.xs, runSpacing: AppSpacing.xs, children: tags),
      ],
    ),
  );
}
