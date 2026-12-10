// Màn Nhật ký (PR 6.4): dựng với ViewModel dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/diary/view_models/diary_view_model.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';

import '../../../../testing/fakes/fake_food_repository.dart';
import '../../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';
import '../view_models/diary_view_model_test.dart' show dose, seed;

final _day = DateTime(2026, 11, 29);

void main() {
  testWidgets('nước và bổ sung của ngày; lọc Nước; xóa lỗi thì mục hiện lại và báo snack', (tester) async {
    final journal = FakeJournalDayRepository();
    seed(journal, doses: [dose(1)]);
    final vm = DiaryViewModel(
      viewedDay: InMemoryViewedDayRepository(initialDay: _day),
      journalDay: journal,
      settings: FakeSettingsRepository(),
      food: FakeFoodRepository(),
      supplements: FakeSupplementRepository(),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, Scaffold(body: DiaryScreen(viewModel: vm)), settle: false);
    await tester.pumpAndSettle();
    await expectA11yGuidelines(tester);

    expect(find.text('Chưa có món nào.'), findsOneWidget);
    expect(find.text('Kẽm 1'), findsOneWidget);
    expect(find.text('Nước  550 ml (2 lần)'), findsOneWidget);

    journal.nextDeleteError = const StorageException('lỗi');
    await tester.drag(find.text('Kẽm 1'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Chưa xóa được. Thử lại'), findsOneWidget);
    expect(find.text('Kẽm 1'), findsOneWidget, reason: 'xóa hỏng: mục hiện lại');

    await tester.drag(find.text('Kẽm 1'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm 1'), findsNothing);
    expect(find.text('Đã xóa Kẽm 1'), findsOneWidget);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(PillChip, 'Nước'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm 1'), findsNothing);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('Nước uống'), findsNothing, reason: 'theo bữa: đã có tiêu đề Nước');

    journal.setWater(_day, const []);
    await tester.pump();
    expect(find.text('Chưa ghi nước trong ngày này.'), findsOneWidget);
  });

  testWidgets('lần uống bổ sung hiện lượng theo đơn vị của sản phẩm; ghi một lần chỉ có số chất', (tester) async {
    DoseEntry entry(int id, String name, int? productId, double servings) => DoseEntry(
      id: id,
      at: _day.add(Duration(hours: 7 + id)),
      day: dayKey(_day),
      productId: productId,
      name: name,
      kind: DoseKind.extra,
      servings: servings,
      packVersion: 'test',
      lines: const [
        IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 5}),
      ],
      deductions: const [],
    );
    const product = Product(4, 'Kẽm viên', CountUnit.tablet, 2);
    final journal = FakeJournalDayRepository();
    seed(
      journal,
      doses: [entry(1, 'Kẽm viên', 4, 0.5), entry(2, 'Đã bỏ', 9, 0.5), entry(3, 'Ghi tay', null, 1)],
      waters: const [],
    );
    final vm = DiaryViewModel(
      viewedDay: InMemoryViewedDayRepository(initialDay: _day),
      journalDay: journal,
      settings: FakeSettingsRepository(),
      food: FakeFoodRepository(),
      supplements: FakeSupplementRepository((
        products: [summarizeProduct(product: product, boxes: const [], recentDoses14Days: const [], now: _day)],
        ingredients: const <int, List<ProductIngredient>>{},
      )),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, Scaffold(body: DiaryScreen(viewModel: vm)), settle: false);
    await tester.pumpAndSettle();

    expect(find.text('1 viên · 1 chất'), findsOneWidget, reason: '0,5 khẩu phần, mỗi khẩu phần 2 viên');
    expect(find.text('0,5 khẩu phần · 1 chất'), findsOneWidget, reason: 'sản phẩm không còn trong kho');
    expect(find.text('1 chất'), findsOneWidget, reason: 'ghi một lần: không có lượng');
    expect(find.textContaining('lần ·'), findsNothing);
  });

  testWidgets('cả ngày chưa ghi: một câu, không thêm nút Ghi thứ hai (rà soát UX 04/12, mục 24)', (tester) async {
    final vm = DiaryViewModel(
      viewedDay: InMemoryViewedDayRepository(initialDay: _day),
      journalDay: FakeJournalDayRepository(),
      settings: FakeSettingsRepository(),
      food: FakeFoodRepository(),
      supplements: FakeSupplementRepository(),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, Scaffold(body: DiaryScreen(viewModel: vm)), settle: false);
    await tester.pumpAndSettle();
    await expectA11yGuidelines(tester);

    expect(find.text('Chưa ghi gì trong ngày này.'), findsOneWidget);
    expect(find.text('Chưa có.'), findsNothing, reason: 'không liệt kê từng nhóm trống');
    expect(find.byType(FilledButton), findsNothing, reason: 'ghi bằng nút nổi của màn chính');
  });
}
