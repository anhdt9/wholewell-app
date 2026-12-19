// Lưu lại món đã bỏ lưu (Hoàn tác; docs/specs/bot-thao-tac-thua.md, mục D): món về đúng chỗ cũ, ngày tạo và ngày sửa
// giữ nguyên, có sự kiện thay đổi; chạy trên CSDL mã hóa thật và CSDL trong bộ nhớ.
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart' show IntakeSource;
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _now = testNow();

Future<void> _eachRepo(Future<void> Function(JournalRepository repo, String name) body) async {
  final memory = memoryJournalRepository();
  await withClock(Clock.fixed(_now), () => body(memory, 'bộ nhớ'));
  final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
  await withClock(Clock.fixed(_now), () => body(drift, 'CSDL'));
  await drift.close();
}

CustomFoodInput _custom(String name) => CustomFoodInput(
  name: name,
  portionUnit: 'g',
  labelBasisQty: 100,
  labelBasisUnit: 'g',
  lines: const [CustomFoodLine(nutrientId: 'iron', labelAmount: 1, labelUnit: 'mg', source: IntakeSource.food)],
);

HomeRecipeInput _home(String name) => HomeRecipeInput(
  name: name,
  servings: 2,
  items: const [HomeRecipeItem(foodRef: 'usda:1', nameSnapshot: 'Cà chua', grams: 100)],
);

void main() {
  test('lưu lại món tự tạo: về đúng chỗ cũ, ngày tạo giữ nguyên', () async {
    await _eachRepo((repo, name) async {
      final a = await repo.saveCustomFood(_custom('Bánh A'));
      final b = await repo.saveCustomFood(_custom('Bánh B'));
      final c = await repo.saveCustomFood(_custom('Bánh C'));
      final before = await repo.searchCustomFoods('');
      expect(before.map((x) => x.id), [c, b, a], reason: name);

      await repo.archiveCustomFood(b);
      expect((await repo.searchCustomFoods('')).map((x) => x.id), [c, a], reason: name);

      final changes = <JournalChange>[];
      final sub = repo.changes.listen(changes.add);
      await repo.unarchiveCustomFood(b);
      await pumpEventQueue();
      await sub.cancel();

      final after = await repo.searchCustomFoods('');
      expect(after.map((x) => x.id), [c, b, a], reason: name);
      expect(after[1].createdAt, before[1].createdAt, reason: name);
      expect(after[1].archived, isFalse, reason: name);
      expect(changes.expand((e) => e.tables), contains(JournalTables.customFoods), reason: name);
      expect((await repo.searchCustomFoods('banh b')).map((x) => x.id), [b], reason: name);
    });
  });

  test('lưu lại món nhà nấu: về đúng chỗ cũ, ngày sửa giữ nguyên', () async {
    await _eachRepo((repo, name) async {
      final a = await repo.saveHomeRecipe(_home('Canh A'));
      final b = await repo.saveHomeRecipe(_home('Canh B'));
      final c = await repo.saveHomeRecipe(_home('Canh C'));
      final before = await repo.homeRecipes();
      expect(before.map((x) => x.id), [c, b, a], reason: name);

      await repo.archiveHomeRecipe(b);
      expect((await repo.homeRecipes()).map((x) => x.id), [c, a], reason: name);

      final changes = <JournalChange>[];
      final sub = repo.changes.listen(changes.add);
      await repo.unarchiveHomeRecipe(b);
      await pumpEventQueue();
      await sub.cancel();

      final after = await repo.homeRecipes();
      expect(after.map((x) => x.id), [c, b, a], reason: name);
      expect(after[1].updatedAt, before[1].updatedAt, reason: name);
      expect(after[1].archived, isFalse, reason: name);
      expect(changes.expand((e) => e.tables), contains(JournalTables.homeRecipes), reason: name);
    });
  });

  test('lưu lại món không có: không lỗi, không tạo món', () async {
    await _eachRepo((repo, name) async {
      await repo.unarchiveCustomFood(999);
      await repo.unarchiveHomeRecipe(999);
      expect(await repo.searchCustomFoods(''), isEmpty, reason: name);
      expect(await repo.homeRecipes(), isEmpty, reason: name);
    });
  });
}
