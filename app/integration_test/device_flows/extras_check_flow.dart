// Bước kiểm của bài "Đã uống" thêm, sau khi bấm "Đã uống" lúc app ở nền (sản phẩm còn hộp) và chọn trừ hộp hết hạn
// trong app (sản phẩm chỉ còn hộp hết hạn): mỗi sản phẩm một lần uống hôm nay, gắn đúng lịch, trừ một viên.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';

import 'extras_seed_flow.dart' show expiredProduct;
import 'flow_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('mỗi sản phẩm một lần uống theo lịch, trừ một viên', () async {
    final repo = await openAppJournal();
    final occurrences = await repo.occurrencesOn(today());
    final doses = await repo.dosesOn(today());
    for (final name in [closedAppProduct, expiredProduct]) {
      final product = (await repo.listProducts()).singleWhere((p) => p.product.name == name).product;
      final schedule = (await repo.schedulesFrom(today())).singleWhere((s) => s.productId == product.id);
      final taken = occurrences.where((o) => o.scheduleId == schedule.id).toList();
      expect(taken, hasLength(1), reason: '$name: lịch đã đánh dấu');
      expect(taken.single.status, OccurrenceStatus.taken, reason: name);
      final mine = doses.where((d) => d.productId == product.id).toList();
      expect(mine, hasLength(1), reason: '$name: một lần uống');
      expect(mine.single.id, taken.single.doseEntryId, reason: name);
      expect((await repo.boxesOf(product.id)).single.remaining, boxTablets - 1, reason: '$name: trừ một viên');
    }
    await repo.close();
  });
}
