/// Tổng các chất theo lịch uống của một người nhà (đặc tả tong-chat-theo-lich): lịch của người đó, giới hạn an toàn theo
/// tuổi và giới của họ.
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/schedule_totals_use_case.dart' show ScheduleTotalsUseCase;
import '../../common/view_models/schedule_totals_view_model.dart';
import '../../core/midnight_timer.dart';

class MemberScheduleTotalsViewModel extends ScheduleTotalsViewModel {
  MemberScheduleTotalsViewModel({
    required HouseholdRepository household,
    required SupplementRepository supplements,
    required this.pack,
    required this.memberId,
  }) : _useCase = ScheduleTotalsUseCase(pack),
       _household = household,
       _today = dayKey(clock.now()) {
    _midnight = MidnightTimer(_rollDay);
    _data = household.watch(_today, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
  }

  @override
  final ReferencePack pack;
  final int memberId;
  final ScheduleTotalsUseCase _useCase;
  final HouseholdRepository _household;
  late final MidnightTimer _midnight;

  /// Hôm nay (`YYYY-MM-DD`): xét 7 ngày từ ngày này.
  String _today;

  late CacheHandle<HouseholdData> _data;
  late final CacheHandle<SupplementCatalog> _catalog;
  bool _disposed = false;

  /// Qua 0 giờ: xét 7 ngày từ ngày mới.
  void _rollDay() {
    _today = dayKey(clock.now());
    final old = _data;
    _data = _household.watch(_today, notifyListeners);
    old.cancel();
    notifyListeners();
  }

  List<CacheHandle<Object?>> get _handles => [_data, _catalog];
  @override
  bool get loaded => _handles.every((h) => h.loaded);
  @override
  bool get failed => _handles.any((h) => h.error != null);

  @override
  Future<void> retry() async {
    await retryFailedLoads(_handles);
    if (!_disposed) notifyListeners();
  }

  HouseholdMemberData? get _member => _data.value.memberData(memberId);

  @override
  String? get memberName => _member?.member.name ?? '';
  @override
  bool get limitsChecked => _member?.member.limitsChecked ?? false;
  @override
  bool get gone => loaded && _member == null;

  (HouseholdData, SupplementCatalog, String)? _memoKey;
  ScheduleTotals _memo = ScheduleTotals.empty;

  /// Tính lại khi lịch, người nhà, sản phẩm hay ngày đổi.
  @override
  ScheduleTotals get totals {
    final (data, catalog) = (_data.value, _catalog.value);
    if (_memoKey case (final h, final c, final d) when identical(h, data) && identical(c, catalog) && d == _today) {
      return _memo;
    }
    _memoKey = (data, catalog, _today);
    final m = data.memberData(memberId);
    return _memo = m == null
        ? ScheduleTotals.empty
        : _useCase(
            subject: m.member.profile?.subjectAt(clock.now()),
            schedules: m.upcoming,
            products: catalog.products,
            ingredients: catalog.ingredients,
            today: _today,
          );
  }

  @override
  void dispose() {
    _disposed = true;
    _midnight.cancel();
    _data.cancel();
    _catalog.cancel();
    super.dispose();
  }
}
