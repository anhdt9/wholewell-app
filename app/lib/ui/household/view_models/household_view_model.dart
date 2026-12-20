/// ViewModel của màn Kho dùng chung (thiết kế kho-dung-chung): mỗi người nhà một tab, tab cuối "+" thêm người nhà;
/// mỗi người có một [MemberViewModel] (thẻ Thời gian biểu, lịch sử uống), tạo sẵn khi mở màn và giữ tới khi đóng, để
/// đổi tab hiện ngay, không tải lại (chủ dự án 21/12/2026: đổi tab danh sách nháy).
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/household.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import 'day_rollover.dart';
import 'member_view_model.dart';

export 'member_view_model.dart';

/// Một tab người nhà: tên và lịch có vượt giới hạn an toàn không (tab có dấu cảnh báo).
typedef MemberTab = ({HouseholdMember member, bool overLimit});

class HouseholdViewModel extends ChangeNotifier {
  /// [initialMemberId]: tab chọn sẵn khi mở (vd. chạm một người ở "Ai đang dùng" của Chi tiết sản phẩm).
  HouseholdViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
    int? initialMemberId,
  }) : _household = household,
       _supplements = supplements,
       _safety = ScheduleSafetyUseCase(pack),
       _picked = initialMemberId {
    _bindDay(dayKey(clock.now()));
    _catalog = supplements.watchCatalog(_changed);
    _rollover = DayRollover(refresh);
    // Mở màn: trừ kho các lần đã tới giờ để số trên màn đúng.
    unawaited(household.deductDue(clock.now()));
  }

  final HouseholdRepository _household;
  final SupplementRepository _supplements;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Tab đang chọn; null hay người đã bị xóa: người đầu tiên.
  int? _picked;

  /// Người nhà đã thấy; có người mới (vừa thêm từ tab "+") thì chọn tab người đó.
  Set<int>? _known;

  final Map<int, MemberViewModel> _members = {};

  /// Hôm nay (`YYYY-MM-DD`); đổi khi qua 0 giờ hay quay lại app vào ngày khác ([refresh]).
  late String today;

  late CacheHandle<HouseholdData> _data;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final DayRollover _rollover;
  bool _disposed = false;

  void _bindDay(String day) {
    today = day;
    _data = _household.watch(day, _changed);
  }

  void _changed() {
    if (_disposed) return;
    _sync();
    notifyListeners();
  }

  /// Có người mới thì chọn tab người đó; giữ [MemberViewModel] khớp tab đang chọn (đổi tab, xóa người thì bỏ cái cũ,
  /// tạo cái mới). Gọi cả khi đọc [member], vì dữ liệu đã có sẵn trong bộ nhớ đệm thì không có lần báo đổi nào.
  void _sync() {
    if (_disposed || !_data.loaded) return;
    final ids = {for (final m in _data.value.members) m.member.id};
    final known = _known;
    if (known != null) {
      final added = ids.difference(known);
      if (added.isNotEmpty) _picked = added.reduce((a, b) => a > b ? a : b);
    }
    _known = ids;
    // Người bị xóa thì bỏ phần của họ; người mới thì tạo.
    for (final id in _members.keys.toList()) {
      if (!ids.contains(id)) _members.remove(id)?.dispose();
    }
    for (final id in ids) {
      _members.putIfAbsent(
        id,
        () => MemberViewModel(
          household: _household,
          supplements: _supplements,
          pack: pack,
          memberId: id,
          deductOnOpen: false,
        ),
      );
    }
  }

  /// Qua 0 giờ, quay lại app: sang ngày mới thì nghe dữ liệu của ngày mới.
  void refresh() {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != today) {
      _data.cancel();
      _bindDay(day);
    }
    for (final m in _members.values) {
      m.refresh();
    }
    notifyListeners();
  }

  List<CacheHandle<Object?>> get _handles => [_data, _catalog];

  bool get loaded => _handles.every((h) => h.loaded);
  bool get loadFailed => !loaded && anyFirstLoadFailed(_handles);
  Future<void> retryLoad() => retryFailedLoads(_handles);

  bool get enabled => _data.value.enabled;

  List<MemberTab> get tabs {
    final now = clock.now();
    final catalog = _catalog.value;
    return [
      for (final m in _data.value.members)
        (
          member: m.member,
          overLimit: memberUlFlags(
            _safety,
            member: m.member,
            upcoming: m.upcoming,
            products: catalog.products,
            ingredients: catalog.ingredients,
            now: now,
          ).isNotEmpty,
        ),
    ];
  }

  /// Người của tab đang chọn: người vừa chọn (hay chọn sẵn khi mở), không thì người đầu tiên. null: chưa có người nhà.
  int? get selectedId {
    final members = _data.value.members;
    if (members.isEmpty) return null;
    for (final m in members) {
      if (m.member.id == _picked) return _picked;
    }
    return members.first.member.id;
  }

  /// Phần của tab đang chọn; null khi chưa có người nhà.
  MemberViewModel? get member {
    _sync();
    return _members[selectedId];
  }

  void select(int memberId) {
    if (_picked == memberId) return;
    _picked = memberId;
    notifyListeners();
  }

  bool get canAddMember => _data.value.members.length < maxHouseholdMembers;

  @override
  void dispose() {
    _disposed = true;
    _rollover.cancel();
    _data.cancel();
    _catalog.cancel();
    for (final m in _members.values) {
      m.dispose();
    }
    _members.clear();
    super.dispose();
  }
}
