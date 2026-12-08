/// Phần "Vitamin và khoáng chất" của Hôm nay: bộ lọc, chú thích, các nhóm gập mở (đặc tả nutrient-groups).
///
/// Giữ bộ lọc và nhóm đang mở trong trạng thái riêng: đổi bộ lọc, mở nhóm chỉ dựng lại phần này, không dựng lại cả
/// màn. Danh sách chỉ dựng lại khi kết quả nhóm của ViewModel đổi (báo cáo, bộ lọc, danh mục) hay nhóm mở đổi (đặc tả
/// today-screen-refactor).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/push_once.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'nutrient_group_list.dart';
import 'two_segment_legend.dart';

class TodayNutrientSection extends StatefulWidget {
  const TodayNutrientSection({super.key, required this.viewModel});

  final TodayViewModel viewModel;

  @override
  State<TodayNutrientSection> createState() => _TodayNutrientSectionState();
}

class _TodayNutrientSectionState extends State<TodayNutrientSection> with AutomaticKeepAliveClientMixin {
  NutrientListFilter _filter = NutrientListFilter.all;

  /// Nhóm vi chất đang mở và phần "chất khác" đang mở: chỉ nhớ khi còn ở màn (đặc tả nutrient-groups).
  Set<String> _openGroups = const {};
  bool _othersOpen = false;

  /// Danh sách đã dựng lần trước và đầu vào của nó: đầu vào không đổi thì trả đúng widget cũ để Flutter bỏ qua cả cây.
  Object? _listKey;
  Widget? _list;

  // Cuộn xa rồi quay lại vẫn giữ bộ lọc và nhóm đang mở như khi còn là trạng thái của cả màn.
  @override
  bool get wantKeepAlive => true;

  TodayViewModel get _vm => widget.viewModel;

  /// Đổi bộ lọc: không lọc thì mọi nhóm đóng; lọc thì nhóm nhiều chất tự mở, chỉ hiện chất khớp.
  void _setFilter(NutrientListFilter filter) => setState(() {
    _filter = filter;
    _openGroups = filter == NutrientListFilter.all
        ? const {}
        : {
            for (final g in _vm.nutrientGroupDefs)
              if (g.isMulti) g.id,
          };
  });

  void _toggleGroup(String id) => setState(() {
    _openGroups = _openGroups.contains(id) ? ({..._openGroups}..remove(id)) : {..._openGroups, id};
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final vm = _vm;
    final l10n = AppLocalizations.of(context);
    final cl = CautionLabels(l10n, caution: vm.caution);
    final groups = vm.nutrientGroupsView(_filter);
    final key = (groups, _filter, _openGroups, vm.pack, l10n);
    if (key != _listKey || _list == null) {
      _listKey = key;
      _list = _buildList(context, l10n, groups);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.todayNutrientsHeader),
        // Một hàng cuộn ngang như thẻ lọc ở Nhật ký (đặc tả diary-sort, mục C).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              for (final (filter, label) in [
                (NutrientListFilter.all, l10n.todayFilterAll),
                (NutrientListFilter.withSupplement, l10n.todayFilterWithSupplement),
                (NutrientListFilter.underTarget, cl.underTargetFilter),
                (NutrientListFilter.overLimit, l10n.todayFilterOverLimit),
              ])
                FilterChip(label: Text(label), selected: _filter == filter, onSelected: (_) => _setFilter(filter)),
            ],
          ),
        ),
        const Gutter(top: AppSpacing.sm, bottom: AppSpacing.xs, child: TwoSegmentLegend()),
        // Bảy nhóm hay dùng gập mở, rồi các chất còn lại (đặc tả nutrient-groups).
        _list!,
      ],
    );
  }

  Widget _buildList(BuildContext context, AppLocalizations l10n, NutrientGroupsView groups) {
    if (groups.isEmpty) return _FilterEmpty(l10n.todayFilterEmpty);
    return NutrientGroupList(
      view: groups,
      pack: _vm.pack,
      filter: _filter,
      openGroups: _openGroups,
      othersOpen: _othersOpen,
      onToggleGroup: _toggleGroup,
      // Dòng gập tự giữ trạng thái khi đang hiện; chỉ nhớ để mở sẵn khi dựng lại.
      onOthersExpansionChanged: (open) => _othersOpen = open,
      onOpenNutrient: (id) => context.pushOnce<void>(AppRoutes.nutrient(id)),
    );
  }
}

/// Bộ lọc không còn chất nào. Màu chữ đọc trong `build` của chính nó: danh sách được giữ lại khi đầu vào không đổi, nên
/// đổi Sáng/Tối thì chữ vẫn theo màu mới (rà soát Flutter best practices 08/12/2026, mục 4.1).
class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Gutter(
      top: AppSpacing.md,
      bottom: AppSpacing.md,
      child: Text(message, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}
