// Hôm nay không dựng từ dữ liệu rỗng khi đang tải; đổi trạng thái giao diện không tính lại báo cáo.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('L4: không nháy ngày trống khi đang tải', () {
    testWidgets('Hôm nay: chờ nhật ký tải xong mới dựng, không dựng màn từ dữ liệu rỗng trước khi có số', (
      tester,
    ) async {
      final now = clock.now();
      final today = DateTime(now.year, now.month, now.day);
      final journal = FakeJournalDayRepository()
        ..setDay(
          today,
          DayJournalData(
            foods: const [],
            doses: [
              DoseEntry(
                id: 1,
                at: now,
                day: dayKey(now),
                productId: null,
                name: 'Kẽm',
                kind: DoseKind.oneOff,
                servings: 1,
                packVersion: 'test',
                lines: const [
                  IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 15}),
                ],
                deductions: const [],
              ),
            ],
            workouts: const [],
            last7: const [],
            workouts7: const [],
          ),
        )
        ..loadingDays.add(today);
      final vm = TodayViewModel(
        viewedDay: InMemoryViewedDayRepository(initialDay: today),
        journalDay: journal,
        settings: FakeSettingsRepository(
          const SettingsData(
            profile: Profile(
              ageYears: 30,
              sex: Sex.male,
              heightCm: 170,
              weightKg: 65,
              activityLevel: ActivityLevel.active,
            ),
          ),
        ),
        schedules: FakeScheduleRepository(),
        supplements: FakeSupplementRepository(),
        doses: FakeSupplementDoseRepository(),
        backup: FakeBackupRepository(),
        notifications: FakeNotificationService(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)), settle: false);
      await tester.pump();
      expect(vm.loaded, isFalse);
      expect(find.byType(ListView), findsNothing);

      journal.finishLoading(today);
      await tester.pumpAndSettle();
      expect(vm.loaded, isTrue);
      expect(find.byType(ListView), findsOneWidget);

      // Lùi ngày, ngày mới chưa tải: giữ nội dung đang có, không dựng màn từ dữ liệu rỗng.
      final yesterday = today.subtract(const Duration(days: 1));
      journal.loadingDays.add(yesterday);
      final list = tester.widget(find.byType(ListView));
      vm.setDay(yesterday);
      await tester.pump();
      expect(identical(tester.widget(find.byType(ListView)), list), isTrue);
      journal.finishLoading(yesterday);
      await tester.pumpAndSettle();
      expect(identical(tester.widget(find.byType(ListView)), list), isFalse);
    });
  });

  testWidgets('H4: đổi trạng thái giao diện (đã xem cờ vượt) không làm Hôm nay tính lại báo cáo', (tester) async {
    final state = await _readyState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final vm = tester.widget<HomeScreen>(find.byType(HomeScreen)).todayViewModel;
    final before = vm.report;
    await state.journal.setUiState('test_key', 'x');
    await tester.pumpAndSettle();
    expect(identical(vm.report, before), isTrue);
    await state.saveProfile(
      const Profile(ageYears: 31, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
    );
    await tester.pumpAndSettle();
    expect(identical(vm.report, before), isFalse);
  });
}
