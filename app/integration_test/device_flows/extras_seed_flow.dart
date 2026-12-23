// Bước dựng của bài "Đã uống" thêm (checklist thử nghiệm kín, mục 1; kịch bản thử trên máy, bài 1 "Thử thêm"): như
// `seed_flow.dart`, thêm sản phẩm chỉ còn hộp hết hạn với lịch muộn hơn vài phút để hai thông báo tách nhau. Chỉ chạy
// trên máy ảo, dữ liệu trống.
//
// Chạy tay, không có kịch bản gọi (từ app/):
// 1. flutter test integration_test/device_flows/extras_seed_flow.dart --flavor dev --no-uninstall -d <máy ảo>
// 2. Cài đè bản dev thật (adb install -r -t), mở app, khai chiều cao và cân nặng, đóng app; tới giờ thì bấm "Đã uống"
//    ở từng thông báo, chọn Trừ ở hộp hết hạn.
// 3. Cùng ngày: flutter test integration_test/device_flows/extras_check_flow.dart với các tham số như bước 1.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show Sex;
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';

import 'flow_common.dart';

/// Sản phẩm chỉ còn hộp hết hạn.
const expiredProduct = 'Hộp hết hạn thử trên máy';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('nhật ký có sản phẩm còn hộp và sản phẩm chỉ còn hộp hết hạn, mỗi sản phẩm một lịch', () async {
    final opener = await appOpener();
    expect(opener.files.db.existsSync(), isFalse, reason: 'chỉ chạy trên dữ liệu trống');
    final created = await opener.createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 35, sex: Sex.male, caution: false),
    );
    final repo = (created as Opened).repository;
    await repo.grantNotificationConsent(NotificationSettingsViewModel.consentVersion);
    final a = await repo.addProduct(closedAppProduct, CountUnit.tablet, 1);
    await repo.addBox(a, boxTablets);
    final slotA = minutesFromNow(flowLead);
    await repo.addSchedule(a, slotA, 1, validFrom: today());
    final b = await repo.addProduct(expiredProduct, CountUnit.tablet, 1);
    await repo.addBox(b, boxTablets, expiryMonth: '2020-01');
    final slotB = minutesFromNow(flowLead + const Duration(minutes: 4));
    await repo.addSchedule(b, slotB, 1, validFrom: today());
    await repo.close();
    report('slotA', slotA);
    report('slotB', slotB);
  });
}
