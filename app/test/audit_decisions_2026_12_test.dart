// Nhắc sao lưu, xóa có Hoàn tác, giờ mặc định theo bữa (docs/specs/audit-decisions-2026-12.md: T1, T2, T6).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/backup_status.dart';
import 'package:wholewell/domain/meal_times.dart';
import 'package:wholewell/ui/common/common_widgets.dart' show NoticeCard;
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

String _ms(DateTime t) => '${t.toUtc().millisecondsSinceEpoch}';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('T6. Giờ mặc định theo bữa', () {
    const times = DayTimesSettings(breakfast: 7 * 60, lunch: 12 * 60, dinner: 19 * 60);
    final today = DateTime(2026, 12, 3);
    DateTime at(int h, int m) => DateTime(2026, 12, 3, h, m);

    test('bữa chính đã qua hơn 90 phút thì lấy giờ bữa; trong khoảng hay chưa tới thì giờ hiện tại', () {
      expect(defaultAtFor(today, Meal.lunch, now: at(15, 0), settings: times), at(12, 0));
      expect(defaultAtFor(today, Meal.lunch, now: at(12, 30), settings: times), at(12, 30));
      expect(
        defaultAtFor(today, Meal.lunch, now: at(13, 30), settings: times),
        at(13, 30),
        reason: 'đúng 90 phút',
      );
      expect(
        defaultAtFor(today, Meal.dinner, now: at(15, 0), settings: times),
        at(15, 0),
        reason: 'bữa chưa tới',
      );
      expect(defaultAtFor(today, Meal.breakfast, now: at(10, 0), settings: times), at(7, 0));
    });

    test('bữa phụ giữ giờ hiện tại; ngày cũ giữ như cũ', () {
      expect(defaultAtFor(today, Meal.snack, now: at(15, 0), settings: times), at(15, 0));
      final yesterday = DateTime(2026, 12, 2);
      expect(defaultAtFor(yesterday, Meal.lunch, now: at(15, 0), settings: times), DateTime(2026, 12, 2, 12));
      expect(defaultAtFor(yesterday, Meal.snack, now: at(15, 0), settings: times), DateTime(2026, 12, 2, 15));
    });
  });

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
      expect(tester.getSize(find.widgetWithText(TextButton, 'Để sau')).height, greaterThanOrEqualTo(48));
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

  group('T2. Xóa có Hoàn tác', () {
    Future<AppBootstrap> diaryState(WidgetTester tester) async {
      final state = await _readyState(pack);
      addTearDown(state.dispose);
      await state.addItem(const IntakeItem(label: 'Phở bò', source: IntakeSource.food, nutrients: {'energyKcal': 450}));
      await state.addWater(clock.now(), 250);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await openDiaryDay(tester);
      await tester.pumpAndSettle();
      return state;
    }

    testWidgets('vuốt món ở Nhật ký: xóa ngay, không hỏi; Hoàn tác trả lại; thông báo tự đóng sau 3 giây', (
      tester,
    ) async {
      final state = await diaryState(tester);
      await tester.drag(find.text('Phở bò'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Phở bò'), findsNothing);
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      expect(await state.todayFoods(), isEmpty, reason: 'xóa ngay trong CSDL');
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(find.text('Phở bò'), findsOneWidget);
      expect(await state.todayFoods(), hasLength(1));

      await tester.drag(find.text('Phở bò'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing, reason: 'có nút vẫn tự đóng sau 3 giây');
      expect(await state.todayFoods(), isEmpty);
      expect(find.text('Phở bò'), findsNothing);
    });

    testWidgets('nước cũng vuốt xóa được; xóa toàn bộ dữ liệu thì đóng thông báo, không còn Hoàn tác', (tester) async {
      final state = await diaryState(tester);
      await tester.drag(find.text('250 ml'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa 250 ml nước'), findsOneWidget);
      expect(await state.todayWaters(), isEmpty);

      await state.clear();
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa 250 ml nước'), findsNothing);
      expect(find.text('Hoàn tác'), findsNothing);
    });

    testWidgets('mỗi dòng có thao tác trợ năng "Xóa" thay cho vuốt', (tester) async {
      final semantics = tester.ensureSemantics();
      final state = await diaryState(tester);
      final node = tester.getSemantics(find.text('Phở bò'));
      final actions = <String>[];
      SemanticsNode? n = node;
      while (n != null && actions.isEmpty) {
        final data = n.getSemanticsData();
        for (final id in data.customSemanticsActionIds ?? const <int>[]) {
          actions.add(CustomSemanticsAction.getAction(id)!.label!);
        }
        n = n.parent;
      }
      expect(actions, contains('Xóa'));
      semantics.dispose();
      expect(await state.todayFoods(), hasLength(1));
    });

    testWidgets('Sửa món: bấm Xóa không hỏi, đóng màn, Nhật ký hiện "Đã xóa …" với Hoàn tác', (tester) async {
      final state = await diaryState(tester);
      await tester.tap(find.text('Phở bò'));
      await tester.pumpAndSettle();
      final delete = find.text('Xóa khỏi nhật ký');
      await tester.scrollUntilVisible(delete, 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(await state.todayFoods(), hasLength(1));
      expect(find.text('Phở bò'), findsOneWidget);
    });
  });
}
