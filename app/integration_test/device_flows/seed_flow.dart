// Bước 1 của `tools/device_flows.sh`: tạo nhật ký của app như vừa qua bước Đồng ý, bật nhắc giờ, thêm một sản phẩm có
// hộp và lịch uống vài phút nữa. App thật (bản dev) mở sau bước này sẽ đặt chuông theo lịch.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show Sex;
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';

import 'flow_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('tạo nhật ký, sản phẩm có hộp và lịch nhắc vài phút nữa', () async {
    final opener = await appOpener();
    expect(opener.files.db.existsSync(), isFalse, reason: 'chỉ chạy trên dữ liệu trống (kịch bản gỡ app trước)');
    final created = await opener.createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 35, sex: Sex.male, caution: false),
    );
    expect(created, isA<Opened>());
    final repo = (created as Opened).repository;
    await repo.grantNotificationConsent(NotificationSettingsViewModel.consentVersion);
    final pid = await repo.addProduct(closedAppProduct, CountUnit.tablet, 1);
    await repo.addBox(pid, boxTablets);
    final slot = minutesFromNow(flowLead);
    final sid = await repo.addSchedule(pid, slot, 1, validFrom: today());
    await repo.close();
    report('slot', slot);
    report('schedule', sid);
  });
}
