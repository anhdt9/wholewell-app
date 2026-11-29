/// Điều phối phiên CSDL mã hóa cho khung tạm. Từ PR 5a-2 chỉ chuyển lời gọi sang `SessionRepository` (giữ phiên) và
/// `JournalDbService` (giữ kết nối); xóa ở PR 6.9.
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../data/repositories/session_repository.dart';
import '../data/services/journal_db_service.dart';

export '../data/repositories/session_repository.dart' show DataStatus, SessionStage, khungTamConsentVersion;

class DbSessionController extends ChangeNotifier {
  DbSessionController({required this.journalDb, required this.sessionRepository}) {
    sessionRepository.addListener(notifyListeners);
  }

  final JournalDbService journalDb;
  final SessionRepository sessionRepository;

  JournalRepository? get repo => journalDb.journal;
  DataStatus get status => sessionRepository.status;
  SessionStage get stage => sessionRepository.stage;
  bool get hasOpener => journalDb.hasStorage;

  Future<void> start({required Future<void> Function() onReady}) => sessionRepository.start(onReady: onReady);

  Future<bool> ensureCreatedForConsent(ConsentInput input, {required Future<void> Function() onAlreadyExists}) =>
      sessionRepository.ensureCreatedForConsent(input, onAlreadyExists: onAlreadyExists);

  Future<bool> upgradeHealthConsent({required int ageYears, required bool caution}) =>
      sessionRepository.upgradeHealthConsent(ageYears: ageYears, caution: caution);

  void setStage(SessionStage next) => sessionRepository.setStage(next);

  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) => sessionRepository.exportBackup(
    secret: secret,
    memoryKiB: memoryKiB,
    iterations: iterations,
    parallelism: parallelism,
  );

  Future<RestoreOutcome> restoreFromBackup({
    required Uint8List backupBytes,
    required String secret,
    required Future<void> Function() onRestored,
  }) => sessionRepository.restoreFromBackup(backupBytes: backupBytes, secret: secret, onRestored: onRestored);

  Future<void> startOver({required VoidCallback onCleared}) => sessionRepository.startOver(onCleared: onCleared);

  @override
  void dispose() {
    sessionRepository.removeListener(notifyListeners);
    super.dispose();
  }
}
