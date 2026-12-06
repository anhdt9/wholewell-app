/// Giao diện sáng, tối hay theo máy (Tôi → Hiển thị, 06/12/2026): lưu, đọc, màn chọn và áp vào cả app.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/domain/models/app_theme_mode.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/display_settings_screen.dart';

import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

MeViewModel _vm(FakeSettingsRepository settings) {
  final vm = MeViewModel(
    settings: settings,
    schedules: FakeScheduleRepository(),
    notifications: FakeNotificationService(),
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('AppThemeMode: đọc giá trị lưu; thiếu hay lạ thì theo máy; theo máy thì xóa khóa', () {
    expect(AppThemeMode.fromStored(null), AppThemeMode.system);
    expect(AppThemeMode.fromStored('light'), AppThemeMode.light);
    expect(AppThemeMode.fromStored('dark'), AppThemeMode.dark);
    expect(AppThemeMode.fromStored('xyz'), AppThemeMode.system);
    expect([for (final m in AppThemeMode.values) m.stored], [null, 'light', 'dark']);
  });

  test('ViewModel: mặc định theo máy; chọn tối rồi sáng rồi theo máy thì lưu và đọc lại đúng', () async {
    final settings = FakeSettingsRepository();
    final vm = _vm(settings)..activate();
    await pumpEventQueue();
    expect(vm.themeMode, AppThemeMode.system);

    await vm.setThemeMode.execute(AppThemeMode.dark);
    expect((vm.themeMode, settings.data.uiState[UiStateKeys.themeMode]), (AppThemeMode.dark, 'dark'));
    await vm.setThemeMode.execute(AppThemeMode.light);
    expect((vm.themeMode, settings.data.uiState[UiStateKeys.themeMode]), (AppThemeMode.light, 'light'));
    await vm.setThemeMode.execute(AppThemeMode.system);
    expect((vm.themeMode, settings.data.uiState.containsKey(UiStateKeys.themeMode)), (AppThemeMode.system, false));
    expect(settings.writes, ['theme:dark', 'theme:light', 'theme:system']);
  });

  testWidgets('màn Hiển thị: nhóm Giao diện ba lựa chọn, mặc định theo hệ thống; chọn Tối thì lưu', (tester) async {
    usePhoneViewport(tester, size: const Size(400, 1200));
    final settings = FakeSettingsRepository();
    final vm = _vm(settings);
    await pumpScreen(tester, DisplaySettingsScreen(viewModel: vm));
    expect(find.text('Giao diện'), findsOneWidget);
    expect(find.text('Theo hệ thống'), findsOneWidget);
    expect(find.text('Sáng'), findsOneWidget);
    expect(find.text('Tối'), findsOneWidget);
    final radios = find.byType(RadioListTile<AppThemeMode>);
    expect(radios, findsNWidgets(3));

    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(settings.writes, ['theme:dark']);
    expect(vm.themeMode, AppThemeMode.dark);
  });

  testWidgets('cả app: chọn tối hay sáng thắng cài đặt của máy; theo máy thì đi theo máy', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: true);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    Brightness shown() => Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
    expect(shown(), Brightness.light);

    await state.settingsRepository.setThemeMode(AppThemeMode.dark);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark, reason: 'máy sáng nhưng chọn tối');

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await state.settingsRepository.setThemeMode(AppThemeMode.light);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light, reason: 'máy tối nhưng chọn sáng');

    await state.settingsRepository.setThemeMode(AppThemeMode.system);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark, reason: 'theo máy: máy đang tối');
  });
}
