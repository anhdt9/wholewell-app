// Tab Bổ sung qua 0 giờ chuyển sang ngày mới.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

/// Kẽm 08:00 mỗi ngày; 08/12 đã uống, 09/12 chưa.
({SupplementsViewModel vm, FakeJournalDayRepository journal}) _supplements() {
  const schedule = Schedule(1, 4, 480, 1, '2026-11-01', null);
  final schedules = FakeScheduleRepository()
    ..setDay('2026-12-08', (
      schedules: const [schedule],
      occurrences: const [Occurrence(1, '2026-12-08', OccurrenceStatus.taken, 3)],
    ))
    ..setDay('2026-12-09', (schedules: const [schedule], occurrences: const []));
  final journal = FakeJournalDayRepository();
  final vm = SupplementsViewModel(
    supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
    schedules: schedules,
    settings: FakeSettingsRepository(SettingsData.empty),
    journalDay: journal,
    pack: testPack,
  );
  return (vm: vm, journal: journal);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 4.2: tab Bổ sung qua 0 giờ chuyển sang hôm nay mới', () {
    test('tab đang mở lúc 0 giờ: lịch, trạng thái từng lần, nhật ký đổi sang ngày mới; hẹn lại mốc kế tiếp', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime(2026, 12, 8, 23, 50)), () {
          final (:vm, :journal) = _supplements();
          var notified = 0;
          vm
            ..addListener(() => notified++)
            ..activate();
          expect((vm.takenToday, vm.plannedToday), (1, 1));
          expect(journal.watchedDays, [DateTime(2026, 12, 8)]);

          async.elapse(const Duration(minutes: 9, seconds: 59));
          expect((vm.takenToday, vm.plannedToday), (1, 1));
          expect(notified, 0);

          async.elapse(const Duration(seconds: 1));
          expect((vm.takenToday, vm.plannedToday), (0, 1));
          expect(vm.todayPreview.next?.timeOfDay, 480);
          expect(journal.watchedDays, [DateTime(2026, 12, 9)], reason: 'bỏ nghe ngày cũ, nghe ngày mới');
          expect(notified, greaterThan(0));
          expect(async.pendingTimers, hasLength(1), reason: 'hẹn mốc 0 giờ kế tiếp');

          vm.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });
    });

    testWidgets('app trở lại sau 0 giờ: thẻ lần uống hôm nay đổi ngay sang ngày mới', (tester) async {
      var now = DateTime(2026, 12, 8, 23, 50);
      await withClock(Clock(() => now), () async {
        final (:vm, journal: _) = _supplements();
        await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
        expect(find.text('Hôm nay (đã uống 1/1)'), findsOneWidget);

        now = DateTime(2026, 12, 9, 8);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text('Hôm nay (đã uống 0/1)'), findsOneWidget);
        // Hủy trong test để không còn hẹn giờ 0 giờ khi test kết thúc.
        vm.dispose();
      });
    });
  });
}
