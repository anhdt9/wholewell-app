/// Các bước đổi phiên dữ liệu (mở, tạo, nâng cấp, khôi phục, xóa) mà repository và `AppCoordinator` cần gọi (PR 6.9b).
///
/// Mỗi bước đổi trạng thái của `SessionRepository` rồi nạp lại phần phụ thuộc (tự tăng tuổi, thư viện, nhật ký), nên
/// repository sao lưu và onboarding đi qua đây thay vì import `SessionRepository`. `AppBootstrap`
/// (`config/bootstrap.dart`) hiện thực interface này.
library;

import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show Sex;
import 'package:journal_db/journal_db.dart' show ConsentInput, RestoreOutcome;

abstract interface class SessionLifecycle {
  /// Tăng sau mỗi lần nhật ký nạp xong (mở app, đồng ý lần đầu, nâng cấp, khôi phục).
  ValueListenable<int> get journalLoads;

  /// Mở phiên: đọc khóa, mở CSDL, nạp. Gọi lại khi quay lại tiền cảnh lúc đang chờ mở khóa máy.
  Future<void> start();

  /// Tạo khóa và CSDL sau khi người dùng đồng ý; `false` khi chưa tạo được.
  Future<bool> createForConsent(ConsentInput input);

  /// Nâng cấp CSDL `khung-tam-0` với đồng ý mới; `false` khi chưa lưu được.
  Future<bool> upgradeConsent({required int ageYears, required Sex sex, required bool caution});

  /// Xong bước Hồ sơ cơ thể: phiên sang màn chính.
  Future<void> completeOnboarding();

  /// Thay CSDL bằng bản sao lưu rồi nạp lại.
  Future<RestoreOutcome> restore(Uint8List bytes, String secret);

  /// Tự tăng tuổi theo chu kỳ 12 tháng (khi đã xong onboarding).
  Future<void> checkAgeBump();

  /// Xóa toàn bộ dữ liệu trên máy: hủy nhắc giờ, đóng và xóa CSDL, về Chào mừng.
  Future<void> clear();
}
