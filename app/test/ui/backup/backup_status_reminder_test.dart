// Trạng thái sao lưu và nhắc sao lưu.
// (Tách từ `audit_decisions_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/backup_status.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

String _ms(DateTime t) => '${t.toUtc().millisecondsSinceEpoch}';

void main() {
  group('T1. Trạng thái và nhắc sao lưu', () {
    final now = DateTime(2026, 12, 3, 9);

    test('lần gần nhất là lần mới hơn của tệp và Drive; nhắc khi chưa sao lưu hoặc quá 14 ngày và đủ 3 ngày', () {
      final drive = backupStatus(
        lastFile: now.subtract(const Duration(days: 20)),
        lastDrive: now.subtract(const Duration(days: 2)),
        journalDays: 5,
        snoozedUntil: null,
        now: now,
      );
      expect((drive.place, drive.daysSince, drive.shouldRemind), (BackupPlace.drive, 2, false));

      final old = backupStatus(
        lastFile: now.subtract(const Duration(days: 15)),
        lastDrive: null,
        journalDays: 3,
        snoozedUntil: null,
        now: now,
      );
      expect((old.place, old.daysSince, old.shouldRemind), (BackupPlace.file, 15, true));

      final never = backupStatus(lastFile: null, lastDrive: null, journalDays: 3, snoozedUntil: null, now: now);
      expect((never.lastAt, never.shouldRemind), (null, true));

      expect(
        backupStatus(lastFile: null, lastDrive: null, journalDays: 2, snoozedUntil: null, now: now).shouldRemind,
        isFalse,
        reason: 'nhật ký dưới 3 ngày',
      );
      expect(
        backupStatus(
          lastFile: null,
          lastDrive: null,
          journalDays: 3,
          snoozedUntil: now.add(const Duration(days: 1)),
          now: now,
        ).shouldRemind,
        isFalse,
        reason: 'đang Để sau',
      );
    });

    test('khóa trạng thái giao diện trong domain trùng khóa của lớp dữ liệu', () {
      final status = backupStatusFromUiState(
        {
          UiStateKeys.lastDriveBackupAt: _ms(now.subtract(const Duration(days: 1))),
          UiStateKeys.backupReminderSnoozedUntil: _ms(now.add(const Duration(days: 1))),
        },
        journalDays: 3,
        now: now,
      );
      expect(status.place, BackupPlace.drive);
      final snoozed = backupStatusFromUiState(
        {UiStateKeys.backupReminderSnoozedUntil: _ms(now.add(const Duration(days: 1)))},
        journalDays: 3,
        now: now,
      );
      expect(snoozed.shouldRemind, isFalse);
      final file = backupStatusFromUiState(
        {UiStateKeys.lastFileBackupAt: _ms(now.subtract(const Duration(days: 1)))},
        journalDays: 3,
        now: now,
      );
      expect(file.place, BackupPlace.file);
    });

    TodayViewModel todayVm(FakeSettingsRepository settings, FakeJournalDayRepository journal, DateTime day) {
      final vm = TodayViewModel(
        viewedDay: InMemoryViewedDayRepository(initialDay: day),
        journalDay: journal,
        settings: settings,
        schedules: FakeScheduleRepository(),
        supplements: FakeSupplementRepository(),
        doses: FakeSupplementDoseRepository(),
        backup: FakeBackupRepository(),
        notifications: FakeNotificationService(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      return vm;
    }

    testWidgets('Hôm nay: thẻ nhắc khi đủ 3 ngày nhật ký và chưa sao lưu; Để sau ghi ẩn 14 ngày', (tester) async {
      const reminder = 'Chưa sao lưu. Dữ liệu chỉ nằm trên máy này.';
      final settings = FakeSettingsRepository(const SettingsData(profile: _profile));
      final journal = FakeJournalDayRepository()..entryDays = 3;
      final vm = todayVm(settings, journal, clock.now());
      await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)), settle: false);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(reminder), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(reminder), findsOneWidget);
      expect(tester.getSize(find.widgetWithText(TextButton, 'Để sau')).height, greaterThanOrEqualTo(AppSize.minTarget));
      // Rà mật độ 09/12/2026, D5: thẻ lưu ý một câu, không ô biểu tượng tròn; hai nút cùng hàng.
      final card = find.ancestor(of: find.text(reminder), matching: find.byType(NoticeCard));
      expect(card, findsOneWidget);
      expect(
        tester.getCenter(find.widgetWithText(TextButton, 'Để sau')).dy,
        tester.getCenter(find.widgetWithText(TextButton, 'Sao lưu')).dy,
      );

      await tester.ensureVisible(find.text('Để sau'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(settings.writes, contains('snoozeBackup'));
      expect(find.text(reminder), findsNothing);
      final until = int.parse(settings.data.uiState[UiStateKeys.backupReminderSnoozedUntil]!);
      final days = DateTime.fromMillisecondsSinceEpoch(until).difference(clock.now()).inDays;
      expect(days, inInclusiveRange(13, 14));
    });

    testWidgets('Hôm nay: không nhắc khi nhật ký dưới 3 ngày hoặc khi xem ngày cũ', (tester) async {
      final few = todayVm(
        FakeSettingsRepository(const SettingsData(profile: _profile)),
        FakeJournalDayRepository()..entryDays = 2,
        clock.now(),
      );
      await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: few)), settle: false);
      await tester.pumpAndSettle();
      expect(few.showBackupReminder, isFalse);
      expect(find.text('Chưa sao lưu. Dữ liệu chỉ nằm trên máy này.', skipOffstage: false), findsNothing);

      final past = todayVm(
        FakeSettingsRepository(const SettingsData(profile: _profile)),
        FakeJournalDayRepository()..entryDays = 3,
        clock.now().subtract(const Duration(days: 1)),
      );
      await tester.pump();
      expect(past.showBackupReminder, isFalse);
    });

    testWidgets('tab Tôi: lần gần nhất kèm nơi lưu; người chỉ sao lưu lên Drive không thấy "Chưa sao lưu"', (
      tester,
    ) async {
      final at = DateTime(2026, 12, 1, 8, 30);
      final settings = FakeSettingsRepository(SettingsData(uiState: {UiStateKeys.lastDriveBackupAt: _ms(at)}));
      final vm = MeViewModel(
        settings: settings,
        schedules: FakeScheduleRepository(),
        notifications: FakeNotificationService(),
        journalDay: FakeJournalDayRepository()..entryDays = 3,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: vm)));
      expect(find.textContaining('· Google Drive'), findsOneWidget);
      expect(find.text('Chưa sao lưu'), findsNothing);
    });
  });
}
