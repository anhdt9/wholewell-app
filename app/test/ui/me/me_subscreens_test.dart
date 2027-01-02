// Màn con của tab Tôi (PR 6.8b): Hồ sơ, Giờ trong ngày, Nhắc giờ, Quyền riêng tư, Nguồn số liệu; ViewModel và màn
// dùng bản giả repository. Luồng thật (mở từ tab Tôi, nút Sửa trên Hôm nay) nằm ở
// test/meal_toggles_and_reminder_details_test.dart, test/eligibility_caution_water_test.dart.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/error_log_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/me/view_models/day_times_view_model.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/me/view_models/privacy_view_model.dart';
import 'package:wholewell/ui/me/view_models/profile_view_model.dart';
import 'package:wholewell/ui/me/widgets/day_times_screen.dart';
import 'package:wholewell/ui/me/widgets/notification_settings_screen.dart';
import 'package:wholewell/ui/me/widgets/privacy_screen.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_error_log_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_onboarding_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);
final _drive = HealthConsentStatus('drive-1', DateTime(2026, 11, 1));
final _notifications = HealthConsentStatus('notif-1', DateTime(2026, 11, 1));

ProfileViewModel _profileVm(
  FakeSettingsRepository settings,
  FakeOnboardingRepository onboarding, {
  FakeJournalDayRepository? journalDay,
}) {
  final vm = ProfileViewModel(
    settings: settings,
    journalDay: journalDay ?? FakeJournalDayRepository(),
    onboarding: onboarding,
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

PrivacyViewModel _privacyVm(
  FakeSettingsRepository settings,
  FakeBackupRepository backup,
  FakeOnboardingRepository o, {
  ErrorLogRepository? errorLog,
}) {
  final vm = PrivacyViewModel(
    settings: settings,
    backup: backup,
    onboarding: o,
    errorLog: errorLog ?? FakeErrorLogRepository(),
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Nút trong hộp thoại đang mở (màn phía sau có thể có nút cùng chữ).
Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(TextButton, label));

/// Rời app (sang cài đặt của máy) rồi quay lại.
Future<void> _leaveAndReturn(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

/// Mở màn Nhắc giờ kiểu xin đồng ý lần đầu, tích đồng ý rồi bấm bật; trả hàm đọc kết quả màn trả về.
Future<bool? Function()> _enableForFirstTime(WidgetTester tester, FakeNotificationService scheduler) async {
  final vm = NotificationSettingsViewModel(settings: FakeSettingsRepository(), notifications: scheduler);
  addTearDown(vm.dispose);
  bool? result;
  await pumpScreen(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => NotificationSettingsScreen(viewModel: vm, firstSetupFlow: true)),
          ),
          child: const Text('Mở'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở'));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(CheckboxRow));
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Bật nhắc giờ'));
  await tester.pumpAndSettle();
  await expectA11yGuidelines(tester);
  return () => result;
}

/// Gõ chữ xác nhận của hộp thoại xóa dữ liệu.
Future<void> _typeWipeWord(WidgetTester tester) async {
  await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'XÓA');
  await tester.pump();
}

void main() {
  test('Hồ sơ: điền sẵn từ cài đặt, kiểm tuổi theo gói dữ liệu, lưu kèm câu trả lời thận trọng', () async {
    final settings = FakeSettingsRepository(const SettingsData(profile: _profile, ageBumpedNotice: 31));
    final vm = _profileVm(settings, FakeOnboardingRepository());
    expect((vm.loaded, vm.profile, vm.caution, vm.driveEnabled), (true, _profile, false, false));
    expect(vm.suggestion, isNull, reason: 'chưa có nhật ký');

    final min = testPack.minProfileAge;
    expect(vm.ageIssue(''), ProfileAgeIssue.invalid);
    expect(vm.ageIssue('121'), ProfileAgeIssue.invalid);
    expect(vm.ageIssue('${min - 1}'), ProfileAgeIssue.tooYoung);
    expect(vm.ageIssue('$min'), isNull);

    await vm.save.execute((profile: _profile, caution: true));
    expect(vm.save.completed, isTrue);
    expect(settings.writes, ['profile:30:caution=true']);
    expect(settings.data.ageBumpedNotice, isNull);
  });

  testWidgets('màn Hồ sơ: lưu lỗi hiện hộp thoại và ở lại; Xóa toàn bộ dữ liệu khi bật Drive hỏi xóa bản trên Drive', (
    tester,
  ) async {
    final settings = FakeSettingsRepository(SettingsData(profile: _profile, driveConsent: _drive));
    final onboarding = FakeOnboardingRepository()..wipeResult = const Result.ok(false);
    await pumpScreen(tester, ProfileScreen(viewModel: _profileVm(settings, onboarding)));
    expect(find.widgetWithText(TextField, '30'), findsOneWidget);

    settings.nextWriteError = const StorageException('đầy');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Xóa toàn bộ dữ liệu'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Xóa toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa cả bản sao lưu trên Google Drive'), findsOneWidget);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Xóa toàn bộ')).onPressed, isNull);

    await tester.tap(find.text('Xóa cả bản sao lưu trên Google Drive'));
    await tester.enterText(find.byType(TextField).last, 'XÓA');
    await tester.pump();
    await tester.tap(find.text('Xóa toàn bộ'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe:drive']);
    expect(find.text('Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.'), findsOneWidget);
  });

  testWidgets('màn Hồ sơ: điền sẵn chiều cao, cân nặng giữ phần lẻ đã lưu (rà soát dinh dưỡng thể thao, mục 6)', (
    tester,
  ) async {
    final settings = FakeSettingsRepository(
      const SettingsData(
        profile: Profile(
          ageYears: 30,
          sex: Sex.male,
          heightCm: 170.5,
          weightKg: 54.6,
          activityLevel: ActivityLevel.active,
        ),
      ),
    );
    await pumpScreen(tester, ProfileScreen(viewModel: _profileVm(settings, FakeOnboardingRepository())));
    expect(find.widgetWithText(TextField, '170,5', skipOffstage: false), findsOneWidget);
    expect(find.widgetWithText(TextField, '54,6', skipOffstage: false), findsOneWidget);
  });

  testWidgets('màn Hồ sơ: khung nhắc mang thai chỉ hiện khi giới tính đang chọn là nữ', (tester) async {
    final settings = FakeSettingsRepository(const SettingsData(profile: _profile));
    await pumpScreen(tester, ProfileScreen(viewModel: _profileVm(settings, FakeOnboardingRepository())));
    final note = find.textContaining('Nếu bạn mang thai hoặc cho con bú', skipOffstage: false);
    expect(note, findsNothing, reason: 'hồ sơ nam');
    expect(find.text('Xóa toàn bộ dữ liệu', skipOffstage: false), findsOneWidget);

    await tester.ensureVisible(find.text('Nữ'));
    await tester.tap(find.text('Nữ'));
    await tester.pumpAndSettle();
    expect(note, findsOneWidget);

    await tester.tap(find.text('Nam'));
    await tester.pumpAndSettle();
    expect(note, findsNothing);
    expect(settings.writes, isEmpty, reason: 'đổi trên biểu mẫu, chưa lưu');
  });

  testWidgets('Hồ sơ, Giờ trong ngày: sửa rồi đóng thì hỏi bỏ thay đổi; lưu giờ lỗi hiện hộp thoại', (tester) async {
    final profile = FakeSettingsRepository(const SettingsData(profile: _profile));
    await pumpScreen(tester, ProfileScreen(viewModel: _profileVm(profile, FakeOnboardingRepository())));
    await tester.enterText(find.widgetWithText(TextField, '30'), '31');
    await closeDialog(tester);
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();
    expect(find.text('31'), findsOneWidget);
    expect(profile.writes, isEmpty);

    final settings = FakeSettingsRepository();
    final vm = DayTimesViewModel(settings: settings);
    addTearDown(vm.dispose);
    await pumpScreen(tester, DayTimesScreen(key: UniqueKey(), viewModel: vm));
    expect(vm.hasChanges, isFalse);
    expect(find.text('Lưu'), findsNothing, reason: 'chưa đổi gì thì không có nút (chủ dự án yêu cầu 04/12/2026)');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(vm.hasChanges, isTrue);
    await closeDialog(tester);
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();

    settings.nextWriteError = const StorageException('đầy');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    expect(settings.data.dayTimes.hasBreakfast, isTrue);
  });

  test('Giờ trong ngày: có ngay từ cache, theo cài đặt tới khi sửa, lưu thì đánh dấu đã xác nhận', () async {
    final settings = FakeSettingsRepository();
    final vm = DayTimesViewModel(settings: settings);
    addTearDown(vm.dispose);
    expect(vm.loaded, isTrue, reason: 'có ngay khung đầu, không đọc lại CSDL (chủ dự án báo mở chậm 04/12/2026)');
    settings.data = const SettingsData(dayTimes: DayTimesSettings(wake: 300));
    expect((vm.draft.wake, vm.hasChanges), (300, false));

    vm.update((s) => s.copyWith(hasBreakfast: false, hasLunch: false, hasDinner: false));
    settings.data = const SettingsData(dayTimes: DayTimesSettings(wake: 330));
    expect((vm.draft.wake, vm.hasChanges), (300, true), reason: 'đã sửa thì giữ bản nháp');
    expect(vm.allMealsOff, isTrue);
    expect(settings.writes, isEmpty, reason: 'chưa lưu');

    await vm.save.execute();
    expect(settings.writes, ['dayTimes']);
    expect((settings.data.dayTimes.dayTimesConfirmed, settings.data.dayTimes.hasLunch), (true, false));
  });

  testWidgets('Giờ trong ngày: dòng giờ có bút chì (chạm mở bộ chọn giờ), không mũi tên mở màn khác', (tester) async {
    usePhoneViewport(tester, size: const Size(400, 1200));
    final vm = DayTimesViewModel(settings: FakeSettingsRepository());
    addTearDown(vm.dispose);
    await pumpScreen(tester, DayTimesScreen(viewModel: vm));
    expect(find.byIcon(AppIcons.edit), findsNWidgets(5), reason: 'thức dậy, ba bữa, đi ngủ');
    expect(find.byIcon(AppIcons.chevronRight), findsNothing);
  });

  test('Nhắc giờ: bật xin quyền rồi lưu đồng ý; tắt hủy lịch rồi rút đồng ý; hiện tên sản phẩm', () async {
    final settings = FakeSettingsRepository();
    final scheduler = FakeNotificationService(granted: false, exactAlarmsGranted: false)
      ..syncedSlots = const [
        ScheduledReminderSlot(timeOfDayMinutes: 480, entries: [ReminderEntry(scheduleId: 1, validFrom: '2026-11-01')]),
      ];
    final vm = NotificationSettingsViewModel(settings: settings, notifications: scheduler);
    addTearDown(vm.dispose);
    await pumpEventQueue();
    expect((vm.enabled, vm.hasPermission, vm.exactAlarmsOk), (false, false, false));

    await vm.enable.execute();
    expect((vm.enable.result! as Ok<bool>).value, isFalse, reason: 'máy chưa cho quyền');
    expect(vm.enabled, isTrue, reason: 'đồng ý vẫn lưu như màn cũ');

    await vm.disable.execute();
    expect(scheduler.syncedSlots, isEmpty);
    expect(vm.enabled, isFalse);
    expect(settings.writes, ['notifications:grant:notif-4', 'notifications:withdraw']);

    await vm.openSystemSettings();
    expect(scheduler.openedSettingsCount, 1);
  });

  testWidgets('mở Nhắc giờ từ tab Tôi không tính là đã mời; lời mời sau khi đặt lịch thì tính', (tester) async {
    for (final first in [false, true]) {
      final settings = FakeSettingsRepository();
      final vm = NotificationSettingsViewModel(settings: settings, notifications: FakeNotificationService());
      addTearDown(vm.dispose);
      await pumpScreen(tester, NotificationSettingsScreen(key: ValueKey(first), viewModel: vm, firstSetupFlow: first));
      await tester.pumpAndSettle();
      expect(settings.data.inviteReminders, !first);
    }
  });

  testWidgets('màn Nhắc giờ: cấp quyền trong cài đặt máy rồi quay lại thì cảnh báo hết (rà soát UX 04/12, mục 8)', (
    tester,
  ) async {
    final scheduler = FakeNotificationService(granted: false);
    final vm = NotificationSettingsViewModel(settings: FakeSettingsRepository(), notifications: scheduler);
    addTearDown(vm.dispose);
    await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
    expect(find.text('Bật nhắc giờ'), findsOneWidget);
    expect(find.text('Chưa có quyền gửi thông báo trên máy này.'), findsNothing, reason: 'app chưa xin quyền lần nào');

    // Đồng ý rồi mà máy không cho quyền thì mới báo.
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bật nhắc giờ'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có quyền gửi thông báo trên máy này.'), findsOneWidget);
    // Trên thẻ cảnh báo là nút viền: nút chữ trông như chữ thường (ui-dong-bo, "Nhận ra chỗ bấm được").
    expect(find.widgetWithText(OutlinedButton, 'Mở cài đặt'), findsOneWidget);

    // Người dùng bật quyền trong cài đặt máy rồi quay lại app.
    scheduler.granted = true;
    await _leaveAndReturn(tester);
    expect(find.text('Chưa có quyền gửi thông báo trên máy này.'), findsNothing);
  });

  // Android 12 trở lên: chưa được đặt báo thức chính xác thì thông báo bị hoãn khi app đã đóng (chủ dự án báo
  // 04/12/2026), nên màn phải xin được quyền chứ không chỉ ghi chú.
  testWidgets('màn Nhắc giờ: máy chưa cho nhắc đúng giờ thì có nút cho phép; cấp rồi quay lại thì hết cảnh báo', (
    tester,
  ) async {
    final scheduler = FakeNotificationService(exactAlarmsGranted: false);
    final vm = NotificationSettingsViewModel(
      settings: FakeSettingsRepository(SettingsData(notificationConsent: _notifications)),
      notifications: scheduler,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
    expect(find.textContaining('chưa cho WholeWell nhắc đúng giờ'), findsOneWidget);

    // Cảnh báo màn hình khóa (hiện tên mặc định bật) đẩy nút xuống dưới: cuộn tới nút rồi chạm.
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Cho phép nhắc đúng giờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cho phép nhắc đúng giờ'));
    await tester.pumpAndSettle();
    expect(scheduler.openedExactAlarmSettingsCount, 1);

    scheduler.exactAlarmsGranted = true;
    await _leaveAndReturn(tester);
    expect(find.textContaining('chưa cho WholeWell nhắc đúng giờ'), findsNothing);
    expect(find.byType(NotificationSettingsScreen), findsOneWidget, reason: 'mở từ tab Tôi thì không tự đóng');
  });

  testWidgets(
    'màn Nhắc giờ: chưa bật giữ lời giới thiệu và lưu ý; đã bật chia hai nhóm, cảnh báo nằm trong nhóm Nhắc giờ',
    (tester) async {
      // Chưa bật: lời người dùng đọc trước khi đồng ý.
      final off = NotificationSettingsViewModel(
        settings: FakeSettingsRepository(),
        notifications: FakeNotificationService(),
      );
      addTearDown(off.dispose);
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: off));
      expect(find.text('Nhận thông báo khi tới giờ uống bổ sung, uống nước, tập.'), findsOneWidget);
      expect(find.textContaining('Nhắc uống nước hiện giờ và lượng nước'), findsOneWidget);
      expect(
        find.textContaining(
          'Thông báo nhắc uống bổ sung hiện tên sản phẩm và lượng đã đặt (ví dụ "2 viên"), cả trên màn hình khóa',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Thông báo sắp hết hiện tên sản phẩm và số còn lại'), findsOneWidget);
      expect(find.text('Khác'), findsNothing);

      // Đã bật: không còn đoạn giới thiệu và gạch đầu dòng ở đầu màn; ý của chúng nằm ở dòng phụ từng công tắc.
      final on = NotificationSettingsViewModel(
        settings: FakeSettingsRepository(SettingsData(notificationConsent: _notifications)),
        notifications: FakeNotificationService(),
      );
      addTearDown(on.dispose);
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: on));
      expect(find.text('Nhận thông báo khi tới giờ uống bổ sung, uống nước, tập.'), findsNothing);
      expect(find.textContaining('• '), findsNothing);
      expect(
        find.text(
          'Thông báo hiện tên sản phẩm và lượng đã đặt, cả trên màn hình khóa. Bấm "Đã uống" cần mở khóa máy trước khi '
          'ghi.',
        ),
        findsOneWidget,
      );
      expect(find.text('Hiện tên sản phẩm trên thông báo'), findsNothing, reason: 'chủ dự án bỏ công tắc 11/12/2026');

      double top(String text) => tester.getTopLeft(find.textContaining(text)).dy;
      final order = [
        tester.getTopLeft(find.text('Nhắc giờ').last).dy,
        top('Thông báo nhắc giờ'),
        top('Khác'),
        top('Báo khi sản phẩm sắp hết'),
      ];
      expect(order, [...order]..sort(), reason: 'thứ tự: nhóm, công tắc, nhóm Khác, sắp hết');
      expect(find.textContaining('Tên sản phẩm bổ sung sẽ hiển thị'), findsNothing, reason: 'không có thẻ cảnh báo');
    },
  );

  testWidgets('bật nhắc giờ lần đầu mà máy chưa cho nhắc đúng giờ: ở lại xin thêm, cấp xong thì đóng', (tester) async {
    final scheduler = FakeNotificationService(exactAlarmsGranted: false);
    final result = await _enableForFirstTime(tester, scheduler);
    expect(find.byType(NotificationSettingsScreen), findsOneWidget, reason: 'còn phải xin nhắc đúng giờ');

    await tester.tap(find.widgetWithText(FilledButton, 'Cho phép nhắc đúng giờ'));
    await tester.pumpAndSettle();
    expect(scheduler.openedExactAlarmSettingsCount, 1);
    await _leaveAndReturn(tester);
    expect(find.byType(NotificationSettingsScreen), findsOneWidget, reason: 'quay lại mà chưa cấp');

    scheduler.exactAlarmsGranted = true;
    await _leaveAndReturn(tester);
    expect(find.byType(NotificationSettingsScreen), findsNothing);
    expect(result(), isTrue);
  });

  testWidgets('bật nhắc giờ lần đầu mà từ chối quyền thông báo: vẫn có "Để sau" và "Mở cài đặt"; cấp xong thì đóng', (
    tester,
  ) async {
    final scheduler = FakeNotificationService(granted: false);
    final result = await _enableForFirstTime(tester, scheduler);
    expect(find.widgetWithText(TextButton, 'Để sau'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Mở cài đặt'));
    await tester.pumpAndSettle();
    expect(scheduler.openedSettingsCount, 1);
    await _leaveAndReturn(tester);
    expect(find.byType(NotificationSettingsScreen), findsOneWidget, reason: 'quay lại mà chưa cấp');
    scheduler.granted = true;
    await _leaveAndReturn(tester);
    expect(find.byType(NotificationSettingsScreen), findsNothing);
    expect(result(), isTrue);
  });

  testWidgets('bật nhắc giờ lần đầu: "Để sau" ở bước xin nhắc đúng giờ vẫn giữ nhắc giờ đã bật', (tester) async {
    final scheduler = FakeNotificationService(exactAlarmsGranted: false);
    final result = await _enableForFirstTime(tester, scheduler);

    await tester.tap(find.widgetWithText(TextButton, 'Để sau'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationSettingsScreen), findsNothing);
    expect(result(), isTrue);
    expect(scheduler.openedExactAlarmSettingsCount, 0);
  });

  testWidgets(
    'màn Nhắc giờ: đang lưu một công tắc thì công tắc khác không mờ, chạm thêm thì bỏ qua (chủ dự án báo nháy '
    '10/12/2026)',
    (tester) async {
      final settings = FakeSettingsRepository(SettingsData(notificationConsent: _notifications));
      final vm = NotificationSettingsViewModel(settings: settings, notifications: FakeNotificationService());
      addTearDown(vm.dispose);
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
      const reminders = 'Thông báo nhắc giờ';
      const lowStock = 'Báo khi sản phẩm sắp hết';
      Switch switchOf(String title) => tester.widget<Switch>(
        find.descendant(of: find.widgetWithText(SwitchRow, title), matching: find.byType(Switch)),
      );
      void expectNoneDimmed(String when) {
        for (final title in [reminders, lowStock]) {
          expect(switchOf(title).onChanged, isNotNull, reason: '$title không mờ $when');
        }
      }

      var gate = Completer<void>();
      settings.writeGate = gate.future;
      await tester.tap(find.text(lowStock));
      await tester.pump();
      expect(vm.setLowStock.running, isTrue);
      expectNoneDimmed('khi đang lưu "sắp hết"');
      await tester.tap(find.text(reminders));
      await tester.pump();
      expect(vm.disable.running, isFalse, reason: 'đang lưu thì chạm thêm bỏ qua');
      gate.complete();
      await tester.pumpAndSettle();
      expect(settings.writes, ['lowStock:off']);
      expect(switchOf(lowStock).value, isFalse);
      expect(vm.enabled, isTrue, reason: 'lần chạm lúc đang lưu không đổi gì');

      // Tắt nhắc giờ: công tắc gạt sang tắt ngay trong lúc hủy lịch, công tắc kia vẫn sáng.
      gate = Completer<void>();
      settings.writeGate = gate.future;
      await tester.tap(find.text(reminders));
      await tester.pump();
      expect(vm.disable.running, isTrue);
      expect(switchOf(reminders).value, isFalse);
      expectNoneDimmed('khi đang tắt nhắc giờ');
      gate.complete();
      settings.writeGate = null;
      await tester.pumpAndSettle();
      expect(vm.enabled, isFalse);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNotNull, reason: 'ô đồng ý không mờ');
    },
  );

  testWidgets('màn Quyền riêng tư: Drive, xuất dữ liệu, rút đồng ý đánh sẵn ô xóa bản trên Drive', (tester) async {
    final settings = FakeSettingsRepository(
      SettingsData(healthConsent: HealthConsentStatus('mvp-1', DateTime(2026, 11, 20, 8, 5)), driveConsent: _drive),
    );
    final backup = FakeBackupRepository()..driveAccount = const GoogleAuthAccount(id: '1', email: 'a@example.com');
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, PrivacyScreen(viewModel: _privacyVm(settings, backup, onboarding)));
    expect(find.text('20/11/2026 08:05'), findsOneWidget);
    expect(find.text('Google Drive: Đang bật (a@example.com)'), findsOneWidget);

    Future<void> export() async {
      await tester.tap(find.text('Xuất dữ liệu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xuất'));
      await tester.pumpAndSettle();
    }

    backup.exportResult = const Result.ok(null);
    await export();
    expect(find.byType(SnackBar), findsNothing, reason: 'hủy chọn chỗ lưu: không báo lỗi');

    backup.exportResult = const Result.error(UnknownException('x'));
    await export();
    expect(find.text('Chưa xuất được dữ liệu. Thử lại, hoặc chọn chỗ lưu khác.'), findsOneWidget);

    final withdraw = find.widgetWithText(ListTile, 'Rút đồng ý');
    expect(find.descendant(of: withdraw, matching: find.byIcon(AppDuotone.withdrawConsent.secondary)), findsOneWidget);
    await tester.tap(withdraw);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxRow>(find.byType(CheckboxRow)).value, isTrue);
    await tester.tap(_dialogButton('Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, isEmpty, reason: 'chưa gõ XÓA thì nút chưa bật');
    await _typeWipeWord(tester);
    await tester.tap(_dialogButton('Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe:drive']);
    expect(backup.calls, ['exportReadableJson', 'exportReadableJson']);
  });

  testWidgets('màn Quyền riêng tư: xuất nhật ký lỗi báo trống, đã lưu, lỗi; hủy không báo (error-log-export)', (
    tester,
  ) async {
    final errorLog = FakeErrorLogRepository(outcome: ErrorLogExportOutcome.empty);
    final vm = _privacyVm(
      FakeSettingsRepository(),
      FakeBackupRepository(),
      FakeOnboardingRepository(),
      errorLog: errorLog,
    );
    await pumpScreen(tester, PrivacyScreen(viewModel: vm));
    final row = find.widgetWithText(ListTile, 'Xuất nhật ký lỗi');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Tệp chữ để gửi khi app chạy sai. Không có dữ liệu sức khỏe.'), findsOneWidget);
    expect(find.descendant(of: row, matching: find.byIcon(AppDuotone.errorLog.secondary)), findsOneWidget);

    Future<void> tapRow() async {
      ScaffoldMessenger.of(tester.element(row)).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await tapRow();
    expect(find.text('Chưa có lỗi nào được ghi.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing, reason: 'không hỏi lại: tệp không có dữ liệu sức khỏe');

    errorLog.outcome = ErrorLogExportOutcome.saved;
    await tapRow();
    expect(find.text('Đã lưu nhật ký lỗi.'), findsOneWidget);

    errorLog.outcome = ErrorLogExportOutcome.cancelled;
    await tapRow();
    expect(find.byType(SnackBar), findsNothing, reason: 'hủy chọn chỗ lưu: không báo');

    errorLog.error = const UnknownException('x');
    await tapRow();
    expect(find.text('Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác.'), findsOneWidget);
    expect(errorLog.exports, 4);
  });

  testWidgets('màn Quyền riêng tư: đang xuất nhật ký lỗi thì các dòng khác vẫn bấm được, chạm thêm bị bỏ qua', (
    tester,
  ) async {
    final errorLog = _SlowErrorLogRepository();
    final vm = _privacyVm(
      FakeSettingsRepository(),
      FakeBackupRepository(),
      FakeOnboardingRepository(),
      errorLog: errorLog,
    );
    await pumpScreen(tester, PrivacyScreen(viewModel: vm));
    final row = find.widgetWithText(ListTile, 'Xuất nhật ký lỗi');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    expect(errorLog.exports, 1);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Xuất dữ liệu')).enabled, isTrue);
    errorLog.done.complete(const Result.ok(ErrorLogExportOutcome.cancelled));
    await tester.pumpAndSettle();
  });

  testWidgets('màn Quyền riêng tư: thẻ chờ xóa Drive; Drive tắt thì rút đồng ý không hỏi Drive', (tester) async {
    final backup = FakeBackupRepository()..setPendingDelete(active: true, needsReauth: true);
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, PrivacyScreen(viewModel: _privacyVm(FakeSettingsRepository(), backup, onboarding)));
    expect(find.text('Google Drive: chưa bật'), findsOneWidget);
    expect(find.text('Chưa có thông tin'), findsOneWidget);
    expect(find.text('Chưa xóa được bản trên Google Drive do hết phiên đăng nhập.'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxRow), findsNothing);
    await _typeWipeWord(tester);
    await tester.tap(_dialogButton('Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe']);
  });

  testWidgets('màn Nguồn số liệu: phiên bản gói, quy tắc lịch, tô nổi quy tắc được chọn', (tester) async {
    final rule = testPack.scheduleRules.first;
    await pumpScreen(tester, SourcesScreen(pack: testPack, highlightRuleId: rule.id));
    // Cuộn sẵn tới quy tắc được tô nổi.
    expect(find.text(rule.messageVi), findsOneWidget);
    // Ngày tra ghi kiểu dd/MM/yyyy, không để nguyên "YYYY-MM-DD" của gói (thử trên máy 11/12/2026).
    final p = rule.accessedDate.split('-');
    expect(find.textContaining('Tra ngày ${p[2]}/${p[1]}/${p[0]}'), findsWidgets);
    expect(find.textContaining('Tra ngày ${rule.accessedDate}'), findsNothing);
    await tester.scrollUntilVisible(find.text('Tất cả nguồn chuẩn'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Tất cả nguồn chuẩn'), findsOneWidget);
  });
}

class _SlowErrorLogRepository implements ErrorLogRepository {
  final done = Completer<Result<ErrorLogExportOutcome>>();
  int exports = 0;

  @override
  Future<Result<ErrorLogExportOutcome>> export() {
    exports++;
    return done.future;
  }
}
