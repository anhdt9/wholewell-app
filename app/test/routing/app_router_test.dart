// Router gốc theo trạng thái phiên (PR 5c).
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/repositories/session_repository.dart';
import 'package:wholewell/routing/app_router.dart';

void main() {
  test('màn gốc theo trạng thái phiên giữ đúng bảng chọn màn trước PR 5c', () {
    expect(rootLocationFor(DataStatus.welcome, SessionStage.ready), AppRoutes.welcome);
    expect(rootLocationFor(DataStatus.ready, SessionStage.welcome), AppRoutes.welcome);
    expect(rootLocationFor(DataStatus.ready, SessionStage.upgradeRequired), AppRoutes.upgradeConsent);
    expect(rootLocationFor(DataStatus.ready, SessionStage.onboardingBodyProfile), AppRoutes.bodyProfile);
    expect(rootLocationFor(DataStatus.ready, SessionStage.ready), AppRoutes.home);
    for (final s in DataStatus.values) {
      if (s == DataStatus.welcome || s == DataStatus.ready) continue;
      expect(rootLocationFor(s, SessionStage.ready), '/status/${s.name}', reason: s.name);
    }
  });

  test('nhánh màn chính gồm `/` và Lần uống hôm nay (mở từ thông báo, PR 5d)', () {
    expect(isHomeLocation(AppRoutes.home), isTrue);
    expect(isHomeLocation(AppRoutes.todayDoses), isTrue);
    expect(isHomeLocation(AppRoutes.welcome), isFalse);
    expect(isHomeLocation(AppRoutes.status(DataStatus.loading)), isFalse);
  });
}
