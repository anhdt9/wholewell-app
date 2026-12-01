/// ViewModel của tab Tôi và màn Hiển thị (refactor-plan GĐ6, PR 6.1: mẫu ViewModel và `Command` đầu tiên).
///
/// Đọc từ cache của `SettingsRepository`. Chỉ bắt đầu nghe khi màn gọi `activate` (tab Tôi được mở), để không
/// thêm truy vấn lúc khởi động.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';

class MeViewModel extends ChangeNotifier {
  MeViewModel({required SettingsRepository settings}) : _settings = settings {
    setHideCalories = Command1<void, bool>(_settings.setHideCalories);
    setShowTipCard = Command1<void, bool>(_settings.setShowTipCard);
    setVitaminDIu = Command1<void, bool>((iu) => _settings.setVitaminDUnit(iu: iu));
  }

  final SettingsRepository _settings;
  CacheHandle<SettingsData>? _handle;

  /// Ẩn hay hiện số calo.
  late final Command1<void, bool> setHideCalories;

  /// Hiện hay ẩn thẻ "Bạn có biết".
  late final Command1<void, bool> setShowTipCard;

  /// Hiện vitamin D theo IU (true) hay mcg (false) (đặc tả ui-batch-3, mục C).
  late final Command1<void, bool> setVitaminDIu;

  /// Bắt đầu nghe cài đặt (gọi lại không sao).
  void activate() {
    _handle ??= _settings.watch(notifyListeners);
  }

  SettingsData get _data => _handle?.value ?? SettingsData.empty;

  /// null khi chưa xong Hồ sơ cơ thể.
  Profile? get profile => _data.profile;
  DayTimesSettings get dayTimes => _data.dayTimes;
  bool get notificationsEnabled => _data.notificationConsent != null;
  bool get hideCalories => _data.hideCalories ?? false;
  bool get showTipCard => _data.dayTimes.showTipCard;

  /// Mặc định IU; chỉ µg khi người dùng chọn.
  bool get vitaminDIu => _data.uiState[UiStateKeys.vitaminDUnit] != 'ug';

  /// Lần sao lưu tệp gần nhất (giờ máy); null khi chưa sao lưu.
  DateTime? get lastFileBackupAt {
    final ms = int.tryParse(_data.uiState[UiStateKeys.lastFileBackupAt] ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }

  @override
  void dispose() {
    _handle?.cancel();
    setHideCalories.dispose();
    setShowTipCard.dispose();
    setVitaminDIu.dispose();
    super.dispose();
  }
}
