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

  test('nhánh màn chính gồm `/`, Lần uống hôm nay (PR 5d), Chi tiết sản phẩm, Quản lý hộp, Thêm sản phẩm, Ghi bổ sung (PR 6.7)', () {
    expect(isHomeLocation(AppRoutes.home), isTrue);
    expect(isHomeLocation(AppRoutes.todayDoses), isTrue);
    expect(isHomeLocation(AppRoutes.product(4)), isTrue);
    expect(isHomeLocation(AppRoutes.productBoxes(4)), isTrue);
    expect(isHomeLocation(AppRoutes.addProduct), isTrue);
    expect(isHomeLocation(AppRoutes.archivedProducts), isTrue);
    expect(isHomeLocation(AppRoutes.logSupplement), isTrue);
    expect(isHomeLocation(AppRoutes.welcome), isFalse);
    expect(isHomeLocation(AppRoutes.status(DataStatus.loading)), isFalse);
  });

  test('route con mới của `/` tự thuộc nhánh màn chính; màn gốc khác và route con của chúng thì không', () {
    for (final p in [
      AppRoutes.diary,
      AppRoutes.stock,
      AppRoutes.activity,
      AppRoutes.waterSlot,
      AppRoutes.workoutPlanAdd,
      AppRoutes.backupCreate,
      AppRoutes.restoreFile(AppRoutes.backup),
      AppRoutes.nutrient('mg'),
      AppRoutes.profile,
      AppRoutes.privacyPolicy,
      AppRoutes.displaySettings,
      AppRoutes.timeSlotFor(timeOfDay: 480),
      '/route-moi-chua-co',
    ]) {
      expect(isHomeLocation(p), isTrue, reason: p);
    }
    for (final p in [
      AppRoutes.welcome,
      AppRoutes.restoreFile(AppRoutes.welcome),
      AppRoutes.welcomePrivacyPolicy,
      AppRoutes.upgradeConsent,
      AppRoutes.bodyProfile,
      AppRoutes.restoreDrive(AppRoutes.status(DataStatus.cannotOpen)),
    ]) {
      expect(isHomeLocation(p), isFalse, reason: p);
    }
  });

  test('đường dẫn Thêm giờ, Sửa giờ: không tham số thì không có dấu ?; mỗi ngày thì không ghi thứ', () {
    expect(AppRoutes.timeSlotFor(), AppRoutes.timeSlot);
    expect(AppRoutes.timeSlotFor(timeOfDay: 480), '${AppRoutes.timeSlot}?time=480');
    expect(
      AppRoutes.timeSlotFor(timeOfDay: 480, setId: 2, weekdays: 1 | 4),
      '${AppRoutes.timeSlot}?time=480&set=2&weekdays=5',
    );
  });
}
