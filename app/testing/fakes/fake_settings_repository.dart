/// Bản giả của `SettingsRepository` (refactor-plan 3.6): giữ cài đặt trong bộ nhớ, ghi lỗi theo ý test.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([SettingsData initial = SettingsData.empty]) : _data = initial;

  SettingsData _data;

  /// Lỗi trả cho lần ghi kế tiếp (null: ghi được).
  Exception? nextWriteError;

  /// Số người đang nghe.
  int get watchers => _handles.length;

  final _handles = <_FakeHandle>[];

  SettingsData get data => _data;

  /// Đổi dữ liệu như khi bảng bị ghi; báo mọi người nghe.
  set data(SettingsData v) {
    _data = v;
    for (final h in _handles.toList()) {
      h.onChange();
    }
  }

  @override
  CacheHandle<SettingsData> watch(VoidCallback onChange) {
    final h = _FakeHandle(this, onChange);
    _handles.add(h);
    return h;
  }

  @override
  Future<SettingsData> read() async => _data;

  @override
  Future<Result<void>> setHideCalories(bool hide) async => _write(() => data = _copy(hideCalories: hide));

  @override
  Future<Result<void>> setShowTipCard(bool show) async => _write(() => data = _copy(showTipCard: show));

  Result<void> _write(void Function() apply) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    apply();
    return const Result.ok(null);
  }

  SettingsData _copy({bool? hideCalories, bool? showTipCard}) => SettingsData(
    profile: _data.profile,
    hideCalories: hideCalories ?? _data.hideCalories,
    consentProfile: _data.consentProfile,
    dayTimes: showTipCard == null ? _data.dayTimes : _data.dayTimes.copyWith(showTipCard: showTipCard),
    healthConsent: _data.healthConsent,
    notificationConsent: _data.notificationConsent,
    driveConsent: _data.driveConsent,
    ageBumpedNotice: _data.ageBumpedNotice,
    uiState: _data.uiState,
  );

  @override
  Future<void> dispose() async => _handles.clear();
}

class _FakeHandle implements CacheHandle<SettingsData> {
  _FakeHandle(this._repo, this.onChange);

  final FakeSettingsRepository _repo;
  final VoidCallback onChange;

  @override
  SettingsData get value => _repo._data;

  @override
  bool get loaded => true;

  @override
  Object? get error => null;

  @override
  Future<SettingsData> refresh() async => _repo._data;

  @override
  void cancel() => _repo._handles.remove(this);
}
