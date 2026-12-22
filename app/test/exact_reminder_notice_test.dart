// Báo khi nhắc giờ có thể trễ (đặc tả exact-reminder-notice): thẻ ở Hôm nay và dòng phụ của hàng "Nhắc giờ" ở tab Tôi.
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';

import 'helpers/pump_app.dart';

const _title = 'Nhắc giờ có thể trễ';
const _body = 'Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ.';
const _allow = 'Cho phép nhắc đúng giờ';
const _later = 'Để sau';
const _hiddenSnack = 'Đã ẩn. Cần thì vào Tôi, mục Nhắc giờ.';
const _meOn = 'Đang bật';
const _meOff = 'Chưa bật';
const _meLate = 'Đang bật · có thể trễ';
const _meNoPermission = 'Đang bật · chưa có quyền thông báo';

/// Giờ lịch: đúng phút lúc chạy test, để thẻ lần uống kế tiếp luôn hiện (thẻ chỉ hiện từ 1 giờ trước giờ uống, đặc tả
/// next-dose-card); lịch cố định 07:00 làm test hỏng khi chạy trước 06:00.
final int _doseMinutes = clock.now().hour * 60 + clock.now().minute;
String get _nextDose =>
    'Lần uống ${(_doseMinutes ~/ 60).toString().padLeft(2, '0')}:${(_doseMinutes % 60).toString().padLeft(2, '0')}';

/// Đọc quyền báo thức chính xác lỗi khi [fail].
class _FailingPermissionService extends FakeNotificationService {
  _FailingPermissionService() : super(exactAlarmsGranted: false);

  bool fail = false;

  @override
  Future<bool> canScheduleExactAlarms() async {
    if (fail) throw PlatformException(code: 'channel-error');
    return super.canScheduleExactAlarms();
  }
}

/// Đã xong onboarding, có một sản phẩm với lịch lúc chạy test; [enabled] là đã bật nhắc giờ, [scheduleFrom] là ngày lịch bắt
/// đầu.
Future<AppBootstrap> _readyState(
  FakeNotificationService notifications, {
  bool enabled = true,
  DateTime? scheduleFrom,
}) async {
  final state = testApp(repo: memoryJournalRepository(), notifications: notifications);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  final product = await state.createProductWithIngredientsAndBox(
    name: 'Sản phẩm A',
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: const [],
    initialBoxRemaining: 30,
  );
  await state.addSchedule(product, _doseMinutes, 1, validFrom: dayKey(scheduleFrom ?? clock.now()));
  if (enabled) await state.grantNotificationConsent('notif-1');
  return state;
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(tabItem(label));
  await tester.pumpAndSettle();
}

/// Rời app (vd. sang cài đặt của máy) rồi quay lại.
Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

Future<String?> _hiddenFlag(AppBootstrap state) => state.journal.getUiState(UiStateKeys.lateReminderNoticeHidden);

void main() {
  testWidgets('đủ bốn điều kiện: Hôm nay có thẻ ngay trên lần uống kế tiếp; tab Tôi ghi có thể trễ', (tester) async {
    final state = await _readyState(FakeNotificationService(exactAlarmsGranted: false));
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(find.text(_title), findsOneWidget);
    expect(find.text(_body), findsOneWidget);
    expect(find.text(_allow), findsOneWidget);
    expect(find.text(_later), findsOneWidget);
    expect(tester.getTopLeft(find.text(_title)).dy, lessThan(tester.getTopLeft(find.text(_nextDose)).dy));

    await _openTab(tester, 'Tôi');
    expect(find.text(_meLate), findsOneWidget);
  });

  for (final (name, notifications, enabled, tomorrowOnly, subtitle) in [
    ('chưa bật nhắc giờ', () => FakeNotificationService(exactAlarmsGranted: false), false, false, _meOff),
    (
      'chưa có quyền gửi thông báo',
      () => FakeNotificationService(granted: false, exactAlarmsGranted: false),
      true,
      false,
      _meNoPermission,
    ),
    ('hôm nay không có lịch uống', () => FakeNotificationService(exactAlarmsGranted: false), true, true, _meOn),
    ('đã được đặt báo thức chính xác', FakeNotificationService.new, true, false, _meOn),
  ]) {
    testWidgets('$name: không có thẻ, tab Tôi như thường', (tester) async {
      final state = await _readyState(
        notifications(),
        enabled: enabled,
        scheduleFrom: tomorrowOnly ? clock.now().add(const Duration(days: 1)) : null,
      );
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text(_title), findsNothing);

      await _openTab(tester, 'Tôi');
      expect(find.text(subtitle), findsOneWidget);
      expect(find.text(_meLate), findsNothing);
    });
  }

  testWidgets('xem ngày khác hôm nay: không có thẻ; về hôm nay thì có lại', (tester) async {
    final state = await _readyState(FakeNotificationService(exactAlarmsGranted: false));
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect(find.text(_title), findsOneWidget);

    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);

    await state.setDay(clock.now());
    await tester.pumpAndSettle();
    expect(find.text(_title), findsOneWidget);
  });

  // Đặc tả ui-fixes-batch-3, mục A.
  testWidgets('thiếu quyền thông báo: tab Tôi báo (ưu tiên hơn có thể trễ); cấp rồi quay lại thì về "Đang bật"', (
    tester,
  ) async {
    final notifications = FakeNotificationService(granted: false, exactAlarmsGranted: false);
    final state = await _readyState(notifications);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _openTab(tester, 'Tôi');
    expect(find.text(_meNoPermission), findsOneWidget);
    expect(find.text(_meLate), findsNothing);

    notifications
      ..granted = true
      ..exactAlarmsGranted = true;
    await _resume(tester);
    expect(find.text(_meOn), findsOneWidget);
    expect(find.text(_meNoPermission), findsNothing);
  });

  testWidgets('"Cho phép nhắc đúng giờ" mở cài đặt; cấp rồi quay lại thì thẻ mất, tab Tôi về "Đang bật"', (
    tester,
  ) async {
    final notifications = FakeNotificationService(exactAlarmsGranted: false);
    final state = await _readyState(notifications);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _openTab(tester, 'Tôi');
    expect(find.text(_meLate), findsOneWidget);
    await _openTab(tester, 'Hôm nay');

    await tester.tap(find.text(_allow));
    await tester.pumpAndSettle();
    expect(notifications.openedExactAlarmSettingsCount, 1);

    // Quay lại mà chưa cấp: thẻ còn.
    await _resume(tester);
    expect(find.text(_title), findsOneWidget);

    notifications.exactAlarmsGranted = true;
    await _resume(tester);
    expect(find.text(_title), findsNothing);
    expect(find.text(_hiddenSnack), findsNothing);

    await _openTab(tester, 'Tôi');
    expect(find.text(_meOn), findsOneWidget);
    expect(find.text(_meLate), findsNothing);
  });

  testWidgets('"Để sau": thẻ ẩn hẳn, mở lại app vẫn ẩn; tab Tôi vẫn ghi có thể trễ', (tester) async {
    final notifications = FakeNotificationService(exactAlarmsGranted: false);
    final state = await _readyState(notifications);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await tester.tap(find.text(_later));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);
    expect(find.text(_hiddenSnack), findsOneWidget);
    expect(notifications.openedExactAlarmSettingsCount, 0);
    await _resume(tester);
    expect(find.text(_title), findsNothing);

    await _openTab(tester, 'Tôi');
    expect(find.text(_meLate), findsOneWidget);

    // Mở lại app trên cùng dữ liệu.
    await tester.pumpWidget(const SizedBox.shrink());
    final reopened = testApp(repo: state.journal, notifications: notifications);
    await reopened.start();
    await pumpWholeWellApp(tester, reopened);
    await tester.pumpAndSettle();
    expect(find.text(_nextDose), findsOneWidget);
    expect(find.text(_title), findsNothing);
    await _openTab(tester, 'Tôi');
    expect(find.text(_meLate), findsOneWidget);
  });

  testWidgets('đã cấp rồi bị thu hồi: thẻ hiện lại dù trước đó đã bấm "Để sau"', (tester) async {
    final notifications = FakeNotificationService(exactAlarmsGranted: false);
    final state = await _readyState(notifications);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_later));
    await tester.pumpAndSettle();
    expect(await _hiddenFlag(state), isNotNull);

    notifications.exactAlarmsGranted = true;
    await _resume(tester);
    expect(await _hiddenFlag(state), isNull);

    notifications.exactAlarmsGranted = false;
    await _resume(tester);
    expect(find.text(_title), findsOneWidget);
  });

  testWidgets('đọc quyền lỗi: coi như đã cấp, không báo, giữ ghi nhớ "Để sau"', (tester) async {
    final notifications = _FailingPermissionService()..fail = true;
    final state = await _readyState(notifications);
    await state.journal.setUiState(UiStateKeys.lateReminderNoticeHidden, '1');
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    expect(find.text(_title), findsNothing);
    expect(await _hiddenFlag(state), '1');
    await _openTab(tester, 'Tôi');
    expect(find.text(_meOn), findsOneWidget);

    // Đọc được lại: vẫn ẩn thẻ vì đã bấm "Để sau", tab Tôi báo.
    notifications.fail = false;
    await _resume(tester);
    expect(find.text(_meLate), findsOneWidget);
    await _openTab(tester, 'Hôm nay');
    expect(find.text(_title), findsNothing);
  });

  testWidgets('màn hẹp, cỡ chữ 200%: hai nút xếp dọc, đạt kiểm trợ năng', (tester) async {
    usePhoneViewport(tester);
    final state = await _readyState(FakeNotificationService(exactAlarmsGranted: false));
    await pumpApp(tester, state, testTodayScreen(state), textScale: 2);

    expect(find.text(_title), findsOneWidget);
    expect(tester.getTopLeft(find.text(_allow)).dy, greaterThan(tester.getBottomLeft(find.text(_later)).dy));
    expect(tester.takeException(), isNull);
  });
}
