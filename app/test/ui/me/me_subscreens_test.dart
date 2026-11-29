// Màn con của tab Tôi (PR 6.8b): Hồ sơ, Giờ trong ngày, Nhắc giờ, Quyền riêng tư, Nguồn số liệu; ViewModel và màn
// dùng bản giả repository. Luồng thật (mở từ tab Tôi, nút Sửa trên Hôm nay) nằm ở
// test/meal_toggles_and_reminder_details_test.dart, test/eligibility_caution_water_test.dart.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/platform/notification_scheduler.dart';
import 'package:wholewell/ui/me/view_models/day_times_view_model.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/me/view_models/privacy_view_model.dart';
import 'package:wholewell/ui/me/view_models/profile_view_model.dart';
import 'package:wholewell/ui/me/widgets/privacy_screen.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_onboarding_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);
final _drive = HealthConsentStatus('drive-1', DateTime(2026, 11, 1));

ProfileViewModel _profileVm(FakeSettingsRepository settings, FakeOnboardingRepository onboarding) {
  final vm = ProfileViewModel(
    settings: settings,
    journalDay: FakeJournalDayRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 11, 30)),
    onboarding: onboarding,
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

PrivacyViewModel _privacyVm(FakeSettingsRepository settings, FakeBackupRepository backup, FakeOnboardingRepository o) {
  final vm = PrivacyViewModel(settings: settings, backup: backup, onboarding: o);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('Hồ sơ: điền sẵn từ cài đặt, kiểm tuổi theo gói dữ liệu, lưu kèm câu trả lời thận trọng', () async {
    final settings = FakeSettingsRepository(const SettingsData(profile: _profile, ageBumpedNotice: 31));
    final vm = _profileVm(settings, FakeOnboardingRepository());
    expect((vm.loaded, vm.profile, vm.caution, vm.driveEnabled), (true, _profile, false, false));
    expect(vm.suggestedLevel, isNull, reason: 'ngày đang xem chưa có buổi tập');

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

  testWidgets('màn Hồ sơ: lưu lỗi báo snack và ở lại; Xóa toàn bộ dữ liệu khi bật Drive hỏi xóa bản trên Drive', (
    tester,
  ) async {
    final settings = FakeSettingsRepository(SettingsData(profile: _profile, driveConsent: _drive));
    final onboarding = FakeOnboardingRepository()..wipeResult = const Result.ok(false);
    await pumpScreen(tester, ProfileScreen(viewModel: _profileVm(settings, onboarding)));
    expect(find.widgetWithText(TextField, '30'), findsOneWidget);

    settings.nextWriteError = const StorageException('đầy');
    await tester.scrollUntilVisible(find.text('Lưu'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    expect(find.text('Hồ sơ'), findsOneWidget);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Xóa toàn bộ dữ liệu'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Xóa toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa cả bản sao lưu trên Google Drive'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Xóa toàn bộ')).onPressed, isNull);

    await tester.tap(find.text('Xóa cả bản sao lưu trên Google Drive'));
    await tester.enterText(find.byType(TextField).last, 'XÓA');
    await tester.pump();
    await tester.tap(find.text('Xóa toàn bộ'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe:drive']);
    expect(find.text('Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.'), findsOneWidget);
  });

  test('Giờ trong ngày: đọc một lần, sửa bản nháp, lưu thì đánh dấu đã xác nhận', () async {
    final settings = FakeSettingsRepository();
    final vm = DayTimesViewModel(settings: settings);
    addTearDown(vm.dispose);
    expect(vm.loaded, isFalse);
    await pumpEventQueue();
    expect(vm.loaded, isTrue);

    vm.update((s) => s.copyWith(hasBreakfast: false, hasLunch: false, hasDinner: false));
    expect(vm.allMealsOff, isTrue);
    expect(settings.writes, isEmpty, reason: 'chưa lưu');

    await vm.save.execute();
    expect(settings.writes, ['dayTimes']);
    expect((settings.data.dayTimes.dayTimesConfirmed, settings.data.dayTimes.hasLunch), (true, false));
  });

  test('Nhắc giờ: bật xin quyền rồi lưu đồng ý; tắt hủy lịch rồi rút đồng ý; hiện tên sản phẩm', () async {
    final settings = FakeSettingsRepository();
    final scheduler = FakeNotificationScheduler(granted: false, exactAlarmsGranted: false)
      ..syncedSlots = const [
        ScheduledReminderSlot(timeOfDayMinutes: 480, itemCount: 1, scheduleIds: [1]),
      ];
    final vm = NotificationSettingsViewModel(settings: settings, notifications: scheduler);
    addTearDown(vm.dispose);
    await pumpEventQueue();
    expect((vm.enabled, vm.hasPermission, vm.exactAlarmsOk), (false, false, false));

    await vm.enable.execute();
    expect((vm.enable.result! as Ok<bool>).value, isFalse, reason: 'máy chưa cho quyền');
    expect(vm.enabled, isTrue, reason: 'đồng ý vẫn lưu như màn cũ');

    await vm.setShowDetails.execute(true);
    expect(vm.showDetails, isTrue);

    await vm.disable.execute();
    expect(scheduler.syncedSlots, isEmpty);
    expect(vm.enabled, isFalse);
    expect(settings.writes, ['notifications:grant:notif-1', 'dayTimes', 'notifications:withdraw']);

    await vm.openSystemSettings();
    expect(scheduler.openedSettingsCount, 1);
  });

  testWidgets('màn Quyền riêng tư: Drive, xuất dữ liệu, rút đồng ý đánh sẵn ô xóa bản trên Drive', (tester) async {
    final settings = FakeSettingsRepository(
      SettingsData(healthConsent: HealthConsentStatus('mvp-1', DateTime(2026, 11, 20, 8, 5)), driveConsent: _drive),
    );
    final backup = FakeBackupRepository()..driveAccount = const GoogleAuthAccount(id: '1', email: 'a@example.com');
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, PrivacyScreen(viewModel: _privacyVm(settings, backup, onboarding)));
    expect(find.text('20/11/2026 08:05'), findsOneWidget);
    expect(find.text('Google Drive: Đang bật (a@example.com)'), findsOneWidget);

    backup.exportResult = const Result.ok(null);
    await tester.tap(find.text('Xuất dữ liệu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục xuất'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa xuất được dữ liệu.'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.widgetWithText(FilledButton, 'Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe:drive']);
    expect(backup.calls, ['exportReadableJson']);
  });

  testWidgets('màn Quyền riêng tư: thẻ chờ xóa Drive; Drive tắt thì rút đồng ý không hỏi Drive', (tester) async {
    final backup = FakeBackupRepository()..setPendingDelete(active: true, needsReauth: true);
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, PrivacyScreen(viewModel: _privacyVm(FakeSettingsRepository(), backup, onboarding)));
    expect(find.text('Google Drive: chưa bật'), findsOneWidget);
    expect(find.text('Chưa có thông tin'), findsOneWidget);
    expect(find.text('Chưa xóa được bản trên Google Drive do hết phiên đăng nhập.'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Rút đồng ý'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe']);
  });

  testWidgets('màn Nguồn số liệu: phiên bản gói, quy tắc lịch, tô nổi quy tắc được chọn', (tester) async {
    final rule = testPack.scheduleRules.first;
    await pumpScreen(tester, SourcesScreen(pack: testPack, highlightRuleId: rule.id));
    expect(find.text('Phiên bản gói dữ liệu: ${testPack.version}'), findsOneWidget);
    expect(find.text(rule.messageVi), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Tất cả nguồn chuẩn'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Tất cả nguồn chuẩn'), findsOneWidget);
  });
}
