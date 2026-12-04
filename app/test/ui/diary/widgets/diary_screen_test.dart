// Màn Nhật ký (PR 6.4): dựng với ViewModel dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/diary/view_models/diary_view_model.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';

import '../../../../testing/fakes/fake_food_repository.dart';
import '../../../../testing/fakes/fake_journal_day_repository.dart';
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

    await tester.tap(find.widgetWithText(FilterChip, 'Nước'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm 1'), findsNothing);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('Nước uống'), findsNothing, reason: 'theo bữa: đã có tiêu đề Nước');

    journal.setWater(_day, const []);
    await tester.pump();
    expect(find.text('Chưa ghi nước trong ngày này.'), findsOneWidget);
  });

  testWidgets('cả ngày chưa ghi: một câu, không thêm nút Ghi thứ hai (rà soát UX 04/12, mục 24)', (tester) async {
    final vm = DiaryViewModel(
      viewedDay: InMemoryViewedDayRepository(initialDay: _day),
      journalDay: FakeJournalDayRepository(),
      settings: FakeSettingsRepository(),
      food: FakeFoodRepository(),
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
