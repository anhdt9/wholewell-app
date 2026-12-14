// Bước 3 của `tools/device_flows.sh` (đặc tả encrypted-db, tiêu chí "tiến trình app được dựng lại khi máy đang khóa"):
// chuông nhắc kêu khi máy đã khóa bằng mã PIN và app đã đóng; mở khóa máy rồi mở app thì dữ liệu còn nguyên, app không
// kẹt ở màn chờ mở khóa hay màn lỗi khóa.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wholewell/main.dart' as app;
import 'package:wholewell/platform/android_db_key_store.dart';

import 'flow_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('mở khóa máy sau chuông lúc máy khóa: CSDL mở được, dữ liệu còn nguyên', () async {
    expect(await const AndroidDbKeyStore().isDeviceUnlocked(), isTrue, reason: 'kịch bản đã mở khóa máy');
    final repo = await openAppJournal();
    final products = {for (final p in await repo.listProducts()) p.product.name: p.product.id};
    expect(products.keys, containsAll([closedAppProduct, lockedProduct]));
    final doses = await repo.dosesOn(today());
    expect(doses.map((d) => d.productId), [products[closedAppProduct]], reason: 'chỉ lần uống của bước 2');
    expect((await repo.boxesOf(products[lockedProduct]!)).single.remaining, boxTablets);
    await repo.close();
  });

  testWidgets('mở app sau khi mở khóa: không kẹt ở màn chờ mở khóa hay lỗi khóa', (tester) async {
    await app.main();
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 30),
    );
    expect(find.textContaining('Mở khóa máy'), findsNothing);
    expect(find.textContaining('Chưa đọc được khóa'), findsNothing);
    expect(find.textContaining('Không mở được'), findsNothing);
    // Hồ sơ của bước 1 mới có tuổi, giới tính (như vừa qua bước Đồng ý) nên màn đầu có thể là bước hoàn tất hồ sơ;
    // dữ liệu đã kiểm ở bài trước, bài này chỉ kiểm app mở được tới giao diện.
    expect(find.byType(app.WholeWellApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
