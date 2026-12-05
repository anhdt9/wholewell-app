/// Phiên CSDL: trạng thái mở, giai đoạn vào app (refactor-plan 3.2, PR 5a-2).
///
/// Mở, tạo, khôi phục, xóa qua `JournalDbService`; giữ `DataStatus` và `SessionStage` (giống `AuthRepository` của
/// Compass). Không nghe `changes`: giai đoạn chỉ đổi qua thao tác phiên (ADR 0015). `AppBootstrap` gọi qua repository
/// này trong các bước của `SessionLifecycle`.
library;

import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show Sex;
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';

/// Màn trước khi vào app, theo kết quả mở CSDL (thiết kế tổng thể, dòng "Toàn app").
enum DataStatus {
  loading,
  welcome,
  ready,
  waitingForUnlock,
  keyStuck,
  cannotOpen,
  installBroken,
  needsUpdate,
  lowStorage,

  /// Nền tảng chưa có kho khóa (iOS, máy tính): chưa làm trong MVP.
  unsupportedPlatform,
}

/// Khung tạm chưa có màn Điều kiện, Đồng ý (việc 4): lần lưu hồ sơ đầu tiên là bước
/// đồng ý, câu thuốc, bệnh ghi "Không". **Chỉ để thử nội bộ, không phát cho người
/// thử bên ngoài.** Việc 4 phải phát hiện phiên bản này và hỏi lại cả màn Điều kiện
/// lẫn Đồng ý.
const khungTamConsentVersion = 'khung-tam-0';

/// Giai đoạn luồng vào app (khớp đặc tả & thiết kế UX việc 4).
enum SessionStage {
  /// Chưa có khóa/CSDL: Chào mừng -> Điều kiện -> Chưa dùng được -> Đồng ý.
  welcome,

  /// CSDL mở được nhưng consent là `khung-tam-0` hoặc thiếu consent hợp lệ.
  upgradeRequired,

  /// Đã có consent hợp lệ, đang dở bước 3/3 Hồ sơ cơ thể.
  onboardingBodyProfile,

  /// Hoàn tất thiết lập, vào màn chính.
  ready,
}

abstract interface class SessionRepository implements Listenable {
  DataStatus get status;
  SessionStage get stage;

  /// Mở CSDL (chạy một lần tại một thời điểm); mở được thì đọc giai đoạn rồi gọi [onReady].
  Future<void> start({required Future<void> Function() onReady});

  /// Tạo CSDL ở bước Đồng ý (chỉ khi đang ở Chào mừng). false khi đã có dữ liệu ([onAlreadyExists]) hoặc không mở được.
  Future<bool> ensureCreatedForConsent(ConsentInput input, {required Future<void> Function() onAlreadyExists});

  Future<bool> upgradeHealthConsent({required int ageYears, required Sex sex, required bool caution});

  void setStage(SessionStage next);

  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  });

  Future<RestoreOutcome> restoreFromBackup({
    required Uint8List backupBytes,
    required String secret,
    required Future<void> Function() onRestored,
  });

  Future<void> startOver({required VoidCallback onCleared});

  void dispose();
}

class JournalSessionRepository extends ChangeNotifier implements SessionRepository {
  final JournalDbService _db;
  DataStatus _status;
  SessionStage _stage;
  Future<void>? _starting;

  /// [initialStatus] mặc định: đang mở khi có kho CSDL, sẵn sàng khi dùng nhật ký có sẵn.
  JournalSessionRepository(this._db, {DataStatus? initialStatus})
    : _status = initialStatus ?? (_db.hasStorage ? DataStatus.loading : DataStatus.ready),
      _stage = (initialStatus ?? (_db.hasStorage ? DataStatus.loading : DataStatus.ready)) == DataStatus.ready
          ? SessionStage.ready
          : SessionStage.welcome;

  @override
  DataStatus get status => _status;

  @override
  SessionStage get stage => _stage;

  @override
  Future<void> start({required Future<void> Function() onReady}) =>
      _starting ??= _start(onReady).whenComplete(() => _starting = null);

  Future<void> _start(Future<void> Function() onReady) async {
    if (_db.hasStorage) {
      _status = DataStatus.loading;
      notifyListeners();
      _apply(await _db.open());
    }
    if (_status == DataStatus.ready) {
      await _syncStageFromRepo();
      await onReady();
    } else if (_status == DataStatus.welcome) {
      _stage = SessionStage.welcome;
    }
    notifyListeners();
  }

  /// Có ghi (`saveHideCalories`, `saveOnboardingStep`), nên phát `changes` (ADR 0015, bảng "Repository đọc bảng nào").
  Future<void> _syncStageFromRepo() async {
    final r = _db.journal;
    if (r == null) return;
    final consent = await r.latestHealthConsent();
    if (consent == null || consent.contentVersion == khungTamConsentVersion) {
      _stage = SessionStage.upgradeRequired;
      return;
    }
    final step = await r.loadOnboardingStep();
    final profile = await r.loadProfile();
    final hide = await r.loadHideCalories();
    if (step == OnboardingStep.bodyProfile || profile == null) {
      _stage = SessionStage.onboardingBodyProfile;
    } else {
      if (hide == null) {
        await r.saveHideCalories(false);
      }
      if (step != OnboardingStep.done) {
        await r.saveOnboardingStep(OnboardingStep.done);
      }
      _stage = SessionStage.ready;
    }
  }

  @override
  Future<bool> ensureCreatedForConsent(ConsentInput input, {required Future<void> Function() onAlreadyExists}) async {
    if (_db.journal != null || !_db.hasStorage || _status != DataStatus.welcome) return true;
    try {
      _apply(await _db.createNew(input));
    } on DbAlreadyExistsException {
      await onAlreadyExists();
      return false;
    }
    if (_status == DataStatus.ready) {
      await _syncStageFromRepo();
    }
    notifyListeners();
    return _db.journal != null;
  }

  @override
  Future<bool> upgradeHealthConsent({required int ageYears, required Sex sex, required bool caution}) async {
    final r = _db.journal;
    if (r == null) return false;
    await r.upgradeHealthConsent(contentVersion: mvpConsentVersion, ageYears: ageYears, sex: sex, caution: caution);
    await _syncStageFromRepo();
    // Nếu người dùng khung tạm đã có đủ hồ sơ và tùy chọn calo thì cho vào thẳng app.
    if (_stage != SessionStage.ready) {
      final p = await r.loadProfile();
      final hide = await r.loadHideCalories();
      if (p != null && hide != null) {
        await r.saveOnboardingStep(OnboardingStep.done);
        _stage = SessionStage.ready;
      }
    }
    notifyListeners();
    return true;
  }

  @override
  void setStage(SessionStage next) {
    if (_stage == next) return;
    _stage = next;
    notifyListeners();
  }

  @override
  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) => _db.exportBackup(secret: secret, memoryKiB: memoryKiB, iterations: iterations, parallelism: parallelism);

  @override
  Future<RestoreOutcome> restoreFromBackup({
    required Uint8List backupBytes,
    required String secret,
    required Future<void> Function() onRestored,
  }) async {
    if (!_db.hasStorage) {
      throw StateError('Chưa có kho lưu trữ CSDL trên thiết bị.');
    }
    final outcome = await _db.restoreFromBackup(backupBytes: backupBytes, secret: secret);
    if (outcome is RestoreSucceeded) {
      _apply(outcome.openOutcome);
      if (_status == DataStatus.ready) {
        await _syncStageFromRepo();
        await onRestored();
      } else if (_status == DataStatus.welcome) {
        _stage = SessionStage.welcome;
      }
      notifyListeners();
    }
    return outcome;
  }

  @override
  Future<void> startOver({required VoidCallback onCleared}) async {
    await _db.startOver();
    onCleared();
    _status = DataStatus.welcome;
    _stage = SessionStage.welcome;
    notifyListeners();
  }

  void _apply(OpenOutcome r) {
    _status = switch (r) {
      Opened() => DataStatus.ready,
      Welcome() => DataStatus.welcome,
      WaitingForUnlock() => DataStatus.waitingForUnlock,
      KeyStuck() => DataStatus.keyStuck,
      CannotOpen() => DataStatus.cannotOpen,
      InstallBroken() => DataStatus.installBroken,
      NeedsUpdate() => DataStatus.needsUpdate,
      LowStorage() => DataStatus.lowStorage,
    };
  }
}
