/// ViewModel của màn trạng thái CSDL (đang mở, chờ mở khóa máy, không mở được…), PR 6.9c.
///
/// "Thử lại" mở lại dữ liệu; "Bắt đầu lại" xóa dữ liệu cũ trên máy; khôi phục từ bản sao lưu chỉ khi có kho CSDL.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/onboarding_repository.dart';
import '../../../data/repositories/session_repository.dart';

export '../../../data/repositories/session_repository.dart' show DataStatus;

class DataStatusViewModel extends ChangeNotifier {
  DataStatusViewModel({
    required this.status,
    required OnboardingRepository onboarding,
    required BackupRepository backup,
  }) : canRestoreFromFile = backup.canRestoreFromFile {
    retry = Command0(onboarding.retryOpen);
    startOver = Command0(onboarding.withdrawConsentAndReset);
  }

  final DataStatus status;

  /// Có kho CSDL trên máy để thay bằng bản sao lưu.
  final bool canRestoreFromFile;

  /// Mở lại dữ liệu trên máy.
  late final Command0<void> retry;

  /// Xóa dữ liệu cũ trên máy (người dùng đã gõ XÓA để xác nhận).
  late final Command0<bool> startOver;

  @override
  void dispose() {
    retry.dispose();
    startOver.dispose();
    super.dispose();
  }
}
