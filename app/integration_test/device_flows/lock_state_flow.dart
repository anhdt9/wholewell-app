// Bước kiểm của `tools/device_lock_flows.sh` (đặc tả encrypted-db, mục "Thử máy thật": khởi động lại máy, đổi mã khóa
// màn hình, xóa khóa màn hình, máy không đặt khóa màn hình). Chạy sau mỗi lần kịch bản đổi trạng thái khóa của máy ảo.
//
// In kết quả đọc khóa và mở CSDL cho kịch bản ghi lại. Mở được thì dữ liệu của `seed_flow.dart` phải còn nguyên. Không mở
// được thì phải là trạng thái có màn riêng (KeyLost → "Không mở được"), app không tự tạo khóa mới hay xóa dữ liệu.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/platform/android_db_key_store.dart';

import 'flow_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('đọc khóa, mở CSDL của app: dữ liệu còn nguyên, hoặc báo đúng trạng thái và không tạo khóa mới', () async {
    const keys = AndroidDbKeyStore();
    expect(await keys.isDeviceUnlocked(), isTrue, reason: 'kịch bản đã mở khóa máy');
    final opener = await appOpener();
    expect(opener.files.db.existsSync(), isTrue, reason: 'tệp CSDL của seed_flow còn trên máy');
    final key = await keys.readDbKey();
    report('key', key.runtimeType);
    final outcome = await opener.open();
    report('open', outcome.runtimeType);
    switch (outcome) {
      case Opened(:final repository):
        final products = {for (final p in await repository.listProducts()) p.product.name: p.product.id};
        expect(products.keys, contains(closedAppProduct));
        expect((await repository.boxesOf(products[closedAppProduct]!)).single.remaining, boxTablets);
        await repository.close();
      case CannotOpen():
        expect(key, isA<KeyLost>(), reason: '"Không mở được" chỉ khi khóa mất vĩnh viễn');
        expect(opener.files.db.existsSync(), isTrue, reason: 'không tự xóa dữ liệu');
        expect(await keys.readDbKey(), isA<KeyLost>(), reason: 'không tự tạo khóa mới');
      default:
        fail('trạng thái không mong đợi khi máy đã mở khóa: $outcome');
    }
  });
}
