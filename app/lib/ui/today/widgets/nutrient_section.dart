/// Phần "Vi chất" của Hôm nay: tiêu đề và nút chọn ngày đang xem hay trung bình 7 ngày, cùng hàng khi đủ chỗ (đặc tả
/// nutrients-7-day-view, thiết kế nutrient-picker-inline), bộ lọc, chú thích, các nhóm gập mở (đặc tả nutrient-groups).
///
/// Giữ chế độ, bộ lọc và nhóm đang mở trong trạng thái riêng: đổi bộ lọc, mở nhóm chỉ dựng lại phần này, không dựng lại cả
/// màn. Danh sách chỉ dựng lại khi kết quả nhóm của ViewModel đổi (báo cáo, bộ lọc, danh mục) hay nhóm mở đổi (đặc tả
/// today-screen-refactor).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/beside_or_below.dart';
import '../../core/push_once.dart';
import '../../core/text_measure.dart';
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

  /// Xem trung bình 7 ngày thay cho ngày đang xem; nhớ khi app còn mở, như bộ lọc (đổi ngày vẫn giữ).
  bool _sevenDays = false;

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
    final groups = vm.nutrientGroupsView(_filter, sevenDays: _sevenDays);
    final key = (groups, _filter, _sevenDays, _openGroups, vm.pack, l10n);
    if (key != _listKey || _list == null) {
      _listKey = key;
      _list = _buildList(context, l10n, groups);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tiêu đề và nút chọn cùng hàng khi đủ chỗ, không thì nút xuống dưới, hết bề ngang (thiết kế
        // nutrient-picker-inline). Nút không có ✓: phần đang chọn tô nền, như nút "Giao diện" ở Tôi.
        Gutter(
          top: AppSpacing.lg,
          bottom: AppSpacing.sm,
          child: BesideOrBelow(
            // Nút ngữ nghĩa riêng: cả phần là một mục danh sách, không có nút riêng thì trình đọc màn hình gộp tiêu đề với
            // chữ chú thích bên dưới ("Thực phẩm", "Bổ sung") thành một tiêu đề.
            leading: Semantics(
              container: true,
              child: SectionHeader(l10n.todayNutrientsHeader, padding: EdgeInsets.zero),
            ),
            trailing: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                // Nhãn phần thứ nhất theo ngày đang xem, như nút chọn ở Chi tiết chất.
                ButtonSegment<bool>(
                  value: false,
                  label: _DayLabel(
                    vm.viewingToday
                        ? l10n.nutrientModeToday
                        : vm.viewingYesterday
                        ? l10n.homeDayYesterdayShort
                        : l10n.homeDayOtherShort(vm.day.day, vm.day.month),
                    reserve: [l10n.nutrientModeToday, l10n.homeDayYesterdayShort],
                  ),
                ),
                ButtonSegment<bool>(value: true, label: Text(l10n.nutrientMode7Days)),
              ],
              selected: {_sevenDays},
              onSelectionChanged: (sel) => setState(() => _sevenDays = sel.first),
            ),
          ),
        ),
        if (_sevenDays) _SevenDaysInfo(viewModel: vm),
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
      onOpenNutrient: (id) => context.pushOnce<void>(AppRoutes.nutrient(id, sevenDays: _sevenDays)),
    );
  }
}

/// Nhãn phần ngày của nút chọn, rộng ít nhất bằng nhãn dài nhất trong [reserve] (đo bằng kiểu chữ của nút): đổi ngày
/// ("Hôm nay", "Hôm qua", "{d/m}") không làm nút đổi bề rộng, nên không nhảy giữa cạnh tiêu đề và dưới tiêu đề.
class _DayLabel extends StatelessWidget {
  const _DayLabel(this.label, {required this.reserve});

  final String label;
  final List<String> reserve;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final width = [
      label,
      ...reserve,
    ].map((text) => measureTextWidth(text, style, scaler: scaler, direction: direction)).reduce(math.max);
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: width.ceilToDouble()),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Dòng dưới nút chọn ở chế độ 7 ngày: số ngày có ghi và khoảng 7 ngày kết thúc ở ngày đang xem. Chưa có ngày nào có ghi
/// thì không hiện dòng (chủ dự án thấy thừa, 09/12/2026): các thanh 0% đã cho thấy điều đó.
class _SevenDaysInfo extends StatelessWidget {
  const _SevenDaysInfo({required this.viewModel});

  final TodayViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final day = viewModel.day;
    final from = DateTime(day.year, day.month, day.day - 6);
    final fromText = l10n.homeDayOtherShort(from.day, from.month);
    final toText = l10n.homeDayOtherShort(day.day, day.month);
    final count = viewModel.period?.loggedDaysCount ?? 0;
    if (count == 0) return const SizedBox.shrink();
    return Gutter(
      bottom: AppSpacing.sm,
      child: Text(
        l10n.todayNutrients7DaysInfo(count, fromText, toText),
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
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
