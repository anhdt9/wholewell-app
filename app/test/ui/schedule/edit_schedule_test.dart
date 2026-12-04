// Đặt lịch uống (PR 6.6a): EditScheduleViewModel và màn, dùng bản giả repository. Bảng cảnh báo vượt giới hạn với
// dữ liệu thật nằm ở test/schedule_reminders_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 29, 10);
final _today = dayKey(_now);

const _product = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

({EditScheduleViewModel vm, FakeScheduleRepository schedules}) _make({
  Schedule? existing,
  SettingsData settings = SettingsData.empty,
  List<Schedule> today = const [],
}) {
  final schedules = FakeScheduleRepository()..setDay(_today, (schedules: today, occurrences: const []));
  final vm = EditScheduleViewModel(
    schedules: schedules,
    supplements: FakeSupplementRepository(),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    product: _product,
    existing: existing,
  );
  addTearDown(vm.dispose);
  return (vm: vm, schedules: schedules);
}

void main() {
  test('giờ mặc định là bữa chính đầu tiên đang bật; lịch đang sửa giữ giờ cũ', () {
    withClock(Clock.fixed(_now), () {
      expect(_make().vm.timeOfDay, const DayTimesSettings().breakfast);
      const noBreakfast = SettingsData(dayTimes: DayTimesSettings(hasBreakfast: false));
      expect(_make(settings: noBreakfast).vm.timeOfDay, const DayTimesSettings().lunch);
      const none = SettingsData(dayTimes: DayTimesSettings(hasBreakfast: false, hasLunch: false, hasDinner: false));
      expect(_make(settings: none).vm.timeOfDay, 10 * 60);
      const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
      expect(_make(existing: ex).vm.timeOfDay, 21 * 60);
    });
  });

  test('giờ mặc định bỏ qua bữa đã có lịch của sản phẩm; bữa nào cũng có thì bữa đầu (rà soát UX 04/12, mục 26)', () {
    withClock(Clock.fixed(_now), () {
      const meals = DayTimesSettings();
      Schedule at(int id, int productId, int minutes) => Schedule(id, productId, minutes, 1, '2026-11-01', null);

      expect(_make(today: [at(1, 4, meals.breakfast)]).vm.timeOfDay, meals.lunch);
      expect(_make(today: [at(1, 5, meals.breakfast)]).vm.timeOfDay, meals.breakfast, reason: 'sản phẩm khác');
      expect(
        _make(today: [at(1, 4, meals.breakfast), at(2, 4, meals.lunch), at(3, 4, meals.dinner)]).vm.timeOfDay,
        meals.breakfast,
      );

      // Lịch xuất hiện sau khi mở màn (vd. vừa lưu) không đổi giờ đang đề xuất.
      final opened = _make();
      opened.schedules.setDay(_today, (schedules: [at(1, 4, meals.breakfast)], occurrences: const []));
      expect(opened.vm.timeOfDay, meals.breakfast);
    });
  });

  test('lưu lịch mới từ hôm nay; sửa lịch cũ; kết thúc lịch; lỗi ghi trả lỗi', () async {
    await withClock(Clock.fixed(_now), () async {
      final added = _make();
      added.vm.setTimeOfDay(8 * 60);
      await added.vm.save.execute(1.5);
      expect(added.schedules.calls, ['add:4:480:1.5:$_today']);

      const ex = Schedule(9, 4, 21 * 60, 2, '2026-11-01', null);
      final edited = _make(existing: ex);
      expect(edited.vm.preview(1).where((s) => s.id == 9).single.timeOfDay, 21 * 60);
      await edited.vm.save.execute(1);
      await edited.vm.end.execute();
      expect(edited.schedules.calls, ['update:9:1260:1.0:$_today', 'end:9:$_today']);

      edited.schedules.nextWriteError = const StorageException('đầy');
      await edited.vm.save.execute(1);
      expect(edited.vm.save.error, isTrue);
    });
  });

  testWidgets('màn: khẩu phần ≤ 0 báo lỗi dưới ô; lưu lỗi mở hộp thoại và ở lại', (tester) async {
    final (:vm, :schedules) = _make();
    await pumpScreen(tester, EditScheduleScreen(viewModel: vm));
    expect(find.text('Đặt lịch'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Số khẩu phần phải lớn hơn 0.'), findsOneWidget);

    schedules.nextWriteError = const StorageException('lỗi');
    await tester.enterText(find.byType(TextField), '1');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt lịch'), findsOneWidget);
  });
}
