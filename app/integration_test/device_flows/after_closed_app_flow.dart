// Bước 2 của `tools/device_flows.sh`, sau khi bấm "Đã uống" trên thông báo lúc app đã đóng (đặc tả
// notification-log-dose): lần uống đã ghi đúng lịch, hôm nay, trừ một viên. Rồi thêm lịch thứ hai vài phút nữa cho bước
// nhắc giờ khi máy đang khóa.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';

import 'flow_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('"Đã uống" khi app đã đóng: ghi lần uống theo lịch, trừ kho', () async {
    final repo = await openAppJournal();
    final products = await repo.listProducts();
    final product = products.singleWhere((p) => p.product.name == closedAppProduct).product;
    final schedule = (await repo.schedulesFrom(today())).singleWhere((s) => s.productId == product.id);

    final taken = (await repo.occurrencesOn(today())).where((o) => o.scheduleId == schedule.id).toList();
    expect(taken, hasLength(1), reason: 'lịch đã được đánh dấu hôm nay');
    expect(taken.single.status, OccurrenceStatus.taken);
    final doses = (await repo.dosesOn(today())).where((d) => d.productId == product.id).toList();
    expect(doses, hasLength(1));
    expect(doses.single.id, taken.single.doseEntryId);
    expect(clock.now().difference(doses.single.at).inMinutes, lessThan(15), reason: 'ghi theo giờ bấm');
    expect((await repo.boxesOf(product.id)).single.remaining, boxTablets - 1);

    final pid = await repo.addProduct(lockedProduct, CountUnit.tablet, 1);
    await repo.addBox(pid, boxTablets);
    final slot = minutesFromNow(flowLead);
    await repo.addSchedule(pid, slot, 1, validFrom: today());
    await repo.close();
    report('slot', slot);
  });
}
